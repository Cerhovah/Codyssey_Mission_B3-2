"""B2-1 검증 전용. 수정 전후 두 폴더에서 임시 CSV를 가져와 결과를 비교한다."""

import json
from pathlib import Path
import subprocess
import sys
import tempfile


HEADER = "date,type,category,amount,memo,tags\n"
NORMAL = "2024-01-11,expense,food,1200,,\n"
TOO_LONG = "2024-01-10,expense,food," + "9" * 5000 + ",,\n"


def run_import(folder, data):
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(tmp, "sample.csv")
        source.write_text(HEADER + data, encoding="utf-8")
        result = subprocess.run(
            [sys.executable, "-m", "budget_app", "--data-dir", tmp, "import", "--from", str(source)],
            cwd=folder, capture_output=True, text=True,
        )
        lines = Path(tmp, "transactions.jsonl").read_text(encoding="utf-8").splitlines()
        return result, [json.loads(line) for line in lines]


def compare(before, after):
    for label, data in [("한도 초과 + 정상", TOO_LONG + NORMAL), ("정상만", NORMAL)]:
        print("CSV 입력 ·", label)
        for stage, folder in [("수정 전", before), ("수정 후", after)]:
            result, rows = run_import(folder, data)
            print(f"  {stage} · 종료 {result.returncode} · 저장 {len(rows)}건")
            for line in (result.stdout + result.stderr).splitlines():
                if line.startswith(("[완료]", "[오류]", "  - ")):
                    print("   ", line.strip())

            if stage == "수정 전" and data != NORMAL:
                assert result.returncode == 1 and not rows and "ValueError" in result.stderr
            else:
                assert result.returncode == 0 and len(rows) == 1
                assert (rows[0]["id"], rows[0]["amount"]) == ("TX-000001", 1200)
                skipped = 0 if data == NORMAL else 1
                assert f"imported=1, skipped={skipped}" in result.stdout
                print("   ", rows[0]["id"], rows[0]["amount"], "원")


if __name__ == "__main__":
    if len(sys.argv) != 3 or getattr(sys, "get_int_max_str_digits", lambda: 0)() != 4300:
        sys.exit("자릿수 제한 4300인 Python에서 verify_csv.py <수정 전 폴더> <수정 후 폴더>를 실행하세요.")
    compare(sys.argv[1], sys.argv[2])
