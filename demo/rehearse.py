"""같은 Git 변경으로 CLI를 연습한다. 네트워크 전송만 예시 응답으로 바꾼다."""

import json
import os
import re
import sys
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import main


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


def offline(body, _key):
    request = json.loads(body)
    data = json.loads(request["messages"][1]["content"])
    return rehearsal(data, request["temperature"], request["max_completion_tokens"])


if __name__ == "__main__":
    print("연습용 응답 · 아래 요청 횟수는 모의 호출입니다. 외부 전송 0회", file=sys.stderr)
    os.environ.pop("AI_API_KEY", None)
    with patch.object(main, "require_key", return_value="offline"), patch.object(main, "send", offline):
        sys.exit(main.main())
