"""Swift 실습용 입출력. 분석 대상의 코드는 실행하지 않고 이 저장소의 CLI 모듈만 불러온다."""

import io
import json
import os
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
    (folder / "tests").mkdir()
    for name in ("__init__.py", "test_cli.py", "test_drafts.py"):
        (folder / "tests" / name).write_bytes((ROOT / "tests" / name).read_bytes())
    (folder / ".gitignore").write_text("__pycache__/\n")
    for command in (["init", "-q", "-b", "main"], ["add", "."],
                    ["-c", "user.name=Practice", "-c", "user.email=practice@example.invalid",
                     "commit", "-qm", "실습 시작"]):
        subprocess.run(["git", *command], cwd=folder, check=True, capture_output=True)
    return {"baseline": (folder / "main.py").read_text(encoding="utf-8")}


def preview(why=""):
    log = io.StringIO()
    report = {}
    with redirect_stderr(log):
        body = main.prepare(main.options(["both", "--convention", "team", "--dry-run", "--why", why]), report)
    data = json.loads(json.loads(body)["messages"][1]["content"]) if body else None
    return {"data": data, "log": log.getvalue().strip(), "staged": report.get("staged", False)}


def generate(request):
    data = request["data"]
    temp, tokens = request["temperature"], request["tokens"]
    args = main.options(["both", "--convention", "team", "--temperature", str(temp),
                         "--max-tokens", str(tokens)])
    if not request.get("live"):
        raise ValueError("실제 생성에는 AI_API_KEY가 필요합니다.")
    if not data["files"]:
        raise ValueError("분석할 변경이 없습니다.")
    # 미리보기 때 가린 동일 데이터를 사용한다. 옵션 크기 차이로 입력을 다시 자르지 않는다.
    body = api.encode_request(args, data)
    if len(body) > MAX_CHARS:
        raise ValueError("옵션 변경으로 본문이 24,000자를 넘었습니다. 변경 범위를 줄이세요.")
    key = main.require_key()
    if key and key in body:
        raise ValueError("키가 변경 내용에 포함되어 전송을 중단했습니다.")
    result = {"attempted": True}
    try:
        raw = api.send(body, key)
        envelope = json.loads(raw)
        usage = envelope.get("usage") if isinstance(envelope, dict) else None
        if isinstance(usage, dict):
            result["used"] = usage.get("completion_tokens")
        draft = api.parse_response(raw)
        text = render(draft, "both", True)
        if key:
            text = text.replace(key, MASK)
        summary, commit, title, pr = text.split("\n\n--------------------\n\n")
        result.update(log=text, summary=summary.partition("\n")[2], commit=commit.partition("\n")[2],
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
        return preview(request.get("why", ""))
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
