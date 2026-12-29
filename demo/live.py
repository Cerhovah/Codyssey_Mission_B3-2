"""One local JSON request per process. Only 'generate' contacts OpenAI."""
import ast
import hashlib
import json
import os
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager, redirect_stderr
from io import StringIO
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import api
import main
from changes import git
from drafts import render
from safety import MAX_CHARS, MASK

# Read the real function as text. Edited code is never imported or executed.
SOURCE = (ROOT / 'api.py').read_text(encoding='utf-8')
NODE = next(n for n in ast.parse(SOURCE).body if isinstance(n, ast.FunctionDef) and n.name == 'send')
EXAMPLE = ast.get_source_segment(SOURCE, NODE)


@contextmanager
def workspace(req):
    if req['source'] == 'repo':
        yield
        return
    code = req['code']
    if req['source'] != 'lab' or not isinstance(code, str) or len(code) > 40000:
        raise ValueError('편집 범위를 확인하세요. 최대 40,000자입니다.')
    home = Path.cwd()
    with tempfile.TemporaryDirectory() as tmp:
        try:
            os.chdir(tmp)
            # Use an isolated real Git index as the baseline for git diff.
            git('init', '-q', '--template=')
            path = Path('api.py')
            path.write_text(SOURCE, encoding='utf-8')
            git('add', '-f', '--', 'api.py')
            # diff --cached would select the entire new file without a baseline.
            tree = git('write-tree').decode().strip()
            commit = git('-c', 'user.email=lab@example.invalid', '-c', 'user.name=Lab',
                         'commit-tree', tree, '-m', 'Example baseline').decode().strip()
            git('update-ref', 'HEAD', commit)
            staged = req.get('stage')
            if staged is not None:
                if not isinstance(staged, str) or len(staged) > 40000:
                    raise ValueError('인덱스의 실습 코드가 너무 깁니다.')
                path.write_text(SOURCE.replace(EXAMPLE, staged, 1), encoding='utf-8')
                git('add', '--', 'api.py')
            path.write_text(SOURCE.replace(EXAMPLE, code, 1), encoding='utf-8')
            yield
        finally:
            os.chdir(home)


def snapshot(req):
    command = req['command']
    convention = req['convention']
    if command not in ('commit', 'pr', 'both') or convention not in ('team', 'default'):
        raise ValueError('생성 형식을 확인하세요.')
    args = main.options([command, '--convention', convention])
    report = {}
    with workspace(req), redirect_stderr(StringIO()):
        body = main.prepare(args, report)
    if not body:
        return report, None
    base = json.loads(body)
    data = json.loads(base['messages'][1]['content'])
    report.update(files=data['files'], model=base['model'],
                  fingerprint=hashlib.sha256(body.encode()).hexdigest(),
                  prompt=base['messages'][0]['content'])
    return report, base


def configure(base, config):
    t, n = config['temperature'], config['tokens']
    if type(t) not in (int, float) or not 0 <= t <= 2 or type(n) is not int or not 1 <= n <= 4096:
        raise ValueError('temperature 0~2 · max-tokens 1~4096 정수')
    body = json.dumps(dict(base, temperature=t, max_completion_tokens=n), ensure_ascii=False)
    if len(body) > MAX_CHARS:
        raise ValueError('요청이 24,000자를 초과합니다. 변경 범위를 줄이세요.')
    return body


def generate(body, key, command, team):
    start = time.monotonic()
    result = {}
    try:
        raw = api.send(body, key)
        envelope = json.loads(raw)
        if isinstance(envelope, dict) and isinstance(envelope.get('usage'), dict):
            tokens = envelope['usage'].get('completion_tokens')
            if type(tokens) is int:
                result['tokens'] = tokens
        draft = api.parse_response(raw)
        output = render(draft, command, team).replace(key, MASK)
        result.update(text=output, chars=len(output), bullets=output.count('\n- '))
    except (json.JSONDecodeError, UnicodeError, TypeError, AttributeError, IndexError, KeyError):
        result['error'] = '응답 구조 오류'
    except ValueError as exc:
        result['error'] = str(exc).replace(key, MASK)
    result['seconds'] = round(time.monotonic() - start, 2)
    return result


def handle(req):
    action = req['action']
    if action == 'init':
        return {'example': EXAMPLE, 'start': NODE.lineno}
    if action not in ('preview', 'generate'):
        raise ValueError('지원하지 않는 요청입니다.')
    report, base = snapshot(req)
    if action == 'preview':
        return report
    if not base or req.get('fingerprint') != report['fingerprint']:
        raise ValueError('입력이 바뀌었습니다. 변경분을 새로 확인하세요.')
    configs = req['configs']
    if not isinstance(configs, list) or len(configs) not in (1, 2):
        raise ValueError('실험 설정을 확인하세요.')
    bodies = [configure(base, c) for c in configs]
    if len(configs) == 2:
        a, b = configs
        if sum(a[k] != b[k] for k in ('temperature', 'tokens')) != 1:
            raise ValueError('한 번에 한 변수만 다르게 설정하세요.')
    key = main.require_key()
    # Both runs use the very same captured input, even if a file changes mid-call.
    with ThreadPoolExecutor(max_workers=len(bodies)) as pool:
        futures = [pool.submit(generate, body, key, req['command'], req['convention'] == 'team')
                   for body in bodies]
        return {'runs': [f.result() for f in futures], 'fingerprint': report['fingerprint']}


if __name__ == '__main__':
    try:
        request = json.load(sys.stdin)
        os.environ['AI_API_KEY'] = request.pop('_key', '')
        if request.get('source') == 'lab':
            os.environ.update(GIT_CONFIG_NOSYSTEM='1', GIT_CONFIG_GLOBAL=os.devnull)
        result = handle(request)
    except (OSError, KeyError, TypeError, UnicodeError, json.JSONDecodeError):
        result = {'error': '경로 또는 요청을 확인하세요.'}
    except ValueError as error:
        result = {'error': str(error)}
    print(json.dumps(result, ensure_ascii=True))
