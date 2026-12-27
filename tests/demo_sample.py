"""발표용 예제. 임시 Git에서 main()을 호출하고 HTTPS 연결만 모의 처리한다."""

import os
import tempfile
from pathlib import Path
from unittest.mock import patch

import main
from tests.test_cli import answer, git


def prepare():
    git("init", "-q")
    Path("amount.py").write_text(
        "def parse_amount(text):\n"
        "    try:\n"
        "        return int(text)\n"
        "    except ValueError:\n"
        "        raise ValueError('금액을 확인하세요')\n",
        encoding="utf-8",
    )
    Path("README.md").write_text("오류가 있는 CSV 행은 건너뜁니다.\n문의 help@example.invalid\n", encoding="utf-8")
    Path(".env.demo").write_text("MODE=demo\n", encoding="utf-8")
    git("add", "-f", "--", ".env.demo", "README.md", "amount.py")
    # 같은 파일을 한 번 더 고치되 스테이징하지 않는다.
    Path("README.md").write_text("아직 검토 중인 원고입니다.\n", encoding="utf-8")


def run():
    original = Path.cwd()
    with tempfile.TemporaryDirectory() as folder:
        try:
            os.chdir(folder)
            prepare()
            with patch("api.http.client.HTTPSConnection") as https:
                response = https.return_value.getresponse.return_value
                response.status = 200
                response.read.return_value = answer()
                return main.main()
        finally:
            os.chdir(original)


if __name__ == "__main__":
    # 상위 저장소의 인덱스나 사용자 Git 설정을 임시 저장소로 가져오지 않는다.
    for key in list(os.environ):
        if key.startswith("GIT_"):
            del os.environ[key]
    os.environ.update(AI_API_KEY="offline-demo", GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull)
    raise SystemExit(run())
