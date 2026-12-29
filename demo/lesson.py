"""무료배송 실습. 같은 저장소에서 실제 CLI 진입점을 실행한다."""

import io
import json
import os
import re
import shlex
import subprocess
import sys
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import api
import main
from changes import git

FILE = Path("demo/delivery.py")
LIMIT = re.compile(r"^무료배송_기준 = ([1-9][0-9]{0,6})$", re.M)
WHY = "무료배송 기준이 달라져서 주문할 때 배송비를 새 기준에 맞게 계산해야 합니다."
DIVIDER = "\n\n--------------------\n\n"


def inspect_file():
    if FILE.is_symlink() or FILE.parent.is_symlink() or not FILE.is_file():
        raise ValueError("demo/delivery.py가 있는 프로젝트 루트에서 열어 주세요.")
    status = git("status", "--porcelain=v1", "--", str(FILE)).decode().rstrip()
    if status not in ("", " M " + str(FILE)):
        raise ValueError("delivery.py는 Git에 등록되어 있고 스테이징 전이어야 합니다.")
    source = FILE.read_text(encoding="utf-8")
    matches = LIMIT.findall(source)
    if len(matches) != 1:
        raise ValueError("무료배송_기준에 1~9999999 사이의 숫자를 넣어 주세요.")
    now = before = int(matches[0])
    diff = git("diff", "--no-ext-diff", "--no-textconv", "--no-color", "--", str(FILE)).decode()
    if status:
        lines = [s for s in diff.splitlines() if s.startswith(("+", "-"))][2:]
        if (len(lines) != 2 or not lines[0].startswith("-") or not LIMIT.fullmatch(lines[0][1:])
                or lines[1] != f"+무료배송_기준 = {now}"):
            raise ValueError("다른 수정도 발견했습니다. 파일을 보호하려고 멈췄어요. 기준 금액만 바꿔 주세요.")
        before = int(lines[0].split(" = ")[1])
    return source, before, now, status, diff


def run_cli(command, request, log, *, preview=False, missing=False):
    """사용자가 확인한 입력과 지금 CLI가 보내려는 입력이 같은지 전송 직전에 검사한다."""
    args = [command, "--file", str(FILE), "--convention", "team", "--why", WHY]
    if preview:
        args.append("--dry-run")
    if command == "pr":
        args += ["-temperature", str(request["temperature"]), "-max-tokens", str(request["tokens"])]
    out, err = io.StringIO(), io.StringIO()
    prepared = {}

    def check(body):
        instructions, data = json.loads(body)["messages"]
        prepared.update(prompt=instructions["content"], content=data["content"])
        if not preview and prepared["content"] != request.get("content"):
            raise ValueError("보낼 내용이 바뀌었습니다. 2단계에서 다시 확인하세요.")

    key = os.environ.pop("AI_API_KEY", None) if missing else None
    try:
        with redirect_stdout(out), redirect_stderr(err):
            code = main.main(args, on_prepared=check)
    finally:
        if key:
            os.environ["AI_API_KEY"] = key
    prefix = "env -u AI_API_KEY " if missing else ""
    log.append(f"$ {prefix}{shlex.join([Path(sys.executable).name, 'main.py', *args])}\n"
               + err.getvalue() + out.getvalue())
    if code:
        raise ValueError(next((line.removeprefix("오류 · ") for line in err.getvalue().splitlines()
                               if line.startswith("오류 · ")), "실행에 실패했습니다."))
    if preview:
        return prepared
    if not out.getvalue():
        raise ValueError("변경 사항이 없습니다. 1단계에서 금액을 바꿔 주세요.")
    return [part.partition("\n")[2] for part in out.getvalue().strip().split(DIVIDER)]


def handle(request):
    action = request["action"]
    log, reply = [], {}
    if action == "probe":
        # 명시적으로 선택한 인증 오류 실습. 키, 프롬프트, Git 내용 없이 빈 JSON만 보낸다.
        try:
            api.send("{}", "")
            result = "인증 없이 응답을 받았습니다. 연결 설정을 확인하세요."
        except ValueError as error:
            result = str(error)
        return {"attempts": 1, "probe": result, "log": f"키 없이 빈 요청 1회 → {result}"}
    try:
        source, before, now, status, diff = inspect_file()
        if action != "open" and (request.get("current") != now or request.get("before") != before):
            raise ValueError("파일이 바뀌었습니다. 다시 읽기를 눌러 주세요.")
        if action == "save":
            amount = request["amount"]
            if type(amount) is not int or not 1 <= amount <= 9999999:
                raise ValueError("1~9999999 사이의 숫자를 입력해 주세요.")
            if FILE.read_bytes() != source.encode():
                raise ValueError("다른 수정이 있습니다. 다시 읽기를 눌러 주세요.")
            FILE.write_text(LIMIT.sub(f"무료배송_기준 = {amount}", source), encoding="utf-8")
            source, before, now, status, diff = inspect_file()

        if action in ("open", "save", "preview"):
            # 알려진 실습용 문구만 원문으로 보여 주고 다른 민감정보는 화면에서도 가린다.
            diff = "\n".join(line if line in (" # 문의 shop@example.invalid", " # API_KEY=<예시>")
                             else main.mask(line, True) for line in diff.splitlines())
            log.append(f"$ git status --short -- {FILE}\n{status}\n$ git diff -- {FILE}\n{diff}")
            prepared = run_cli("commit", request, log, preview=True)
            reply.update(before=before, current=now, status=status, diff=diff, **prepared)
            if prepared:
                reply["safe"] = json.loads(prepared["content"])["files"][0]["diff"]
        elif action == "commit":
            summary, commit = run_cli("commit", request, log)
            reply.update(summary=summary, commit=commit)
        elif action == "pr":
            if not 0 <= request["temperature"] <= 2 or not 1 <= request["tokens"] <= 128000:
                raise ValueError("온도는 0~2, 글의 한도는 1~128000 사이에서 정해 주세요.")
            summary, title, body = run_cli("pr", request, log)
            reply.update(summary=summary, title=title, body=body)
        elif action == "review":
            if not diff:
                raise ValueError("변경 사항이 없습니다.")
            # 이 저장소의 배송비 계산만 실행한다. 모델이 제안한 명령은 실행하지 않는다.
            process = subprocess.run([sys.executable, "-I", "-B", str(FILE)], capture_output=True,
                                     text=True, check=True, timeout=4,
                                     env={k: v for k, v in os.environ.items() if k != "AI_API_KEY"})
            log.append(f"$ {Path(sys.executable).name} {FILE}\n" + process.stdout)
            reply["checks"] = process.stdout.splitlines()
            try:
                run_cli("commit", request, log, missing=True)
            except ValueError as error:
                reply["missing"] = str(error)
        else:
            raise ValueError("지원하지 않는 작업입니다.")
    except ValueError as error:
        reply["error"] = str(error)
    except (KeyError, TypeError, OSError, subprocess.SubprocessError):
        reply["error"] = "파일과 Git 상태를 확인한 뒤 다시 시도하세요."
    reply["log"] = "\n".join(log)
    reply["attempts"] = reply["log"].count("API 요청 시도 1회")
    return reply


if __name__ == "__main__":
    request = json.load(sys.stdin)
    os.environ["AI_API_KEY"] = request.pop("key", "").strip()
    print(json.dumps(handle(request)))
