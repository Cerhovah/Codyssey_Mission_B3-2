"""Swift 실습용 입출력. 분석 대상의 코드는 실행하지 않고 이 저장소의 CLI 모듈만 불러온다."""

import io
import json
import os
import re
import subprocess
import sys
from contextlib import redirect_stderr
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

import api
import main
from drafts import render
from safety import MASK, MAX_CHARS


def setup(folder):
    # 앱에서 새로 만든 빈 디렉터리에만 기준 커밋을 만든다.
    if any(folder.iterdir()):
        raise ValueError("실습 폴더가 비어 있지 않습니다.")
    for name in ("main.py", "api.py", "drafts.py", "safety.py", "changes.py"):
        source = subprocess.check_output(["git", "show", "HEAD:" + name])
        (folder / name).write_bytes(source)
    (folder / ".gitignore").write_text("__pycache__/\n")
    for command in (["init", "-q", "-b", "main"], ["add", "."],
                    ["-c", "user.name=Practice", "-c", "user.email=practice@example.invalid",
                     "commit", "-qm", "실습 시작"]):
        subprocess.run(["git", *command], cwd=folder, check=True, capture_output=True)
    return {"baseline": (folder / "main.py").read_text(encoding="utf-8")}


def preview():
    log = io.StringIO()
    report = {}
    with redirect_stderr(log):
        body = main.prepare(main.options(["both", "--convention", "team", "--dry-run"]), report)
    data = json.loads(json.loads(body)["messages"][1]["content"]) if body else None
    return {"data": data, "log": log.getvalue().strip(), "staged": report.get("staged", False)}


def rehearsal(data, temperature, tokens):
    """발표 연습용 고정 예시. 실제 샘플링이나 토큰 수를 추정하지 않는다."""
    if tokens <= 64:
        return b'{"choices":[{"finish_reason":"length"}]}'
    files = data["files"]
    title = "docs: 변경 파일 검토 예시"
    change = f"선택한 파일 {len(files)}개의 변경을 검토합니다."
    why = "실제 변경 이유는 원본에서 확인해야 합니다."
    test = "git diff 확인 → 선택한 파일과 일치"
    if len(files) == 1 and files[0]["path"] == "main.py":
        lines = [line for line in files[0]["diff"] if line.startswith(("+", "-"))]
        matches = [re.search(r'"--max-lines", type=int, default=(\d+),', line) for line in lines]
        if len(matches) == 2 and all(matches) and lines[0].startswith("-") and lines[1].startswith("+"):
            before, after = (int(match[1]) for match in matches)
            title = (f"feat: 기본 분석 범위를 {after}줄로 조정" if temperature < 0.8
                     else f"feat: 안전 모드에서 읽을 diff 기본 한도를 {after}줄로 변경")
            change = f"--max-lines 기본값을 {before}줄에서 {after}줄로 변경합니다."
            why = "안전 모드에서 한 번에 분석하는 변경량을 조절합니다."
            test = f"{Path(sys.executable).name} main.py --help 실행 → --max-lines 기본값 {after} 표시"
    draft = {"summary": change, "commit": {"title": title, "changes": [change]},
             "pr": {"title": title, "why": [why], "what": [change], "how_to_test": [test]}}
    return json.dumps({"choices": [{"finish_reason": "stop",
                                    "message": {"content": json.dumps(draft)}}]}).encode()


def generate(request):
    data = request["data"]
    temp, tokens = request["temperature"], request["tokens"]
    args = main.options(["both", "--convention", "team", "--temperature", str(temp),
                         "--max-tokens", str(tokens)])
    if not data["files"]:
        raise ValueError("분석할 변경이 없습니다.")
    # 미리보기 때 가린 동일 데이터를 사용한다. 옵션 크기 차이로 입력을 다시 자르지 않는다.
    body = api.encode_request(args, data)
    if len(body) > MAX_CHARS:
        raise ValueError("옵션 변경으로 본문이 24,000자를 넘었습니다. 변경 범위를 줄이세요.")
    live = request["live"]
    key = main.require_key() if live else ""
    if key and key in body:
        raise ValueError("키가 변경 내용에 포함되어 전송을 중단했습니다.")
    result = {"attempted": live}
    try:
        raw = api.send(body, key) if live else rehearsal(data, temp, tokens)
        envelope = json.loads(raw)
        usage = envelope.get("usage") if isinstance(envelope, dict) else None
        if isinstance(usage, dict):
            result["used"] = usage.get("completion_tokens")
        draft = api.parse_response(raw)
        text = render(draft, "both", True)
        if key:
            text = text.replace(key, MASK)
        summary, commit, title, pr = text.split("\n\n--------------------\n\n")
        result.update(summary=summary.partition("\n")[2], commit=commit.partition("\n")[2],
                      title=title.partition("\n")[2], pr=pr.partition("\n")[2])
    except json.JSONDecodeError:
        result["error"] = "응답 구조가 잘못되었거나 JSON이 잘렸습니다."
    except ValueError as error:
        result["error"] = str(error)
    return result


def dispatch(request):
    key = request.pop("key", "").strip()
    os.environ.pop("AI_API_KEY", None)
    action = request["action"]
    if action == "setup":
        return setup(Path(request["folder"]))
    if key:
        os.environ["AI_API_KEY"] = key
    if action == "preview":
        os.chdir(request["folder"])
        return preview()
    if action == "generate":
        return generate(request)
    raise ValueError("지원하지 않는 작업입니다.")


if __name__ == "__main__":
    try:
        response = dispatch(json.load(sys.stdin))
    except ValueError as error:
        response = {"error": str(error)}
    except (OSError, subprocess.SubprocessError):
        response = {"error": "Git 저장소와 main.py, 폴더 접근 권한을 확인하세요."}
    print(json.dumps(response, ensure_ascii=True))
