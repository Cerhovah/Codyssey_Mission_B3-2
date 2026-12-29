"""같은 Git 변경으로 CLI를 연습한다. 네트워크 전송만 예시 응답으로 바꾼다."""

import json
import os
import sys
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import main
from demo.bridge import rehearsal


def offline(body, _key):
    request = json.loads(body)
    data = json.loads(request["messages"][1]["content"])
    return rehearsal(data, request["temperature"], request["max_completion_tokens"])


if __name__ == "__main__":
    print("연습용 응답 · 아래 요청 횟수는 모의 호출입니다. 외부 전송 0회", file=sys.stderr)
    os.environ.pop("AI_API_KEY", None)
    with patch.object(main, "require_key", return_value="offline"), patch.object(main, "send", offline):
        sys.exit(main.main())
