"""Git 변경을 읽어 한국어 커밋과 PR 초안을 출력하는 CLI."""

import argparse
import os
import sys
from collections import Counter

from api import MODELS, encode_request, parse_response, send
from changes import read_status, select
from drafts import render
from safety import MASK, clean_files, exclusion, limit, mask


def info(message):
    print(message, file=sys.stderr)


def options(argv):
    parser = argparse.ArgumentParser(
        description="저장소 루트에서 커밋 전 로컬 변경을 분석합니다.",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
        allow_abbrev=False,
    )
    parser.add_argument("command", choices=["commit", "pr", "both"], help="커밋 / PR / 둘 다")
    parser.add_argument("--file", help="이 파일만 분석 (저장소 루트 기준 경로)")
    parser.add_argument("--why", default="", help="변경 이유 (선택)")
    parser.add_argument("--model", "-model", choices=MODELS, default=MODELS[0], help="OpenAI 모델")
    parser.add_argument("--temperature", "-temperature", type=float, default=0.2, help="무작위성 0~2")
    parser.add_argument("--max-tokens", "-max-tokens", type=int, default=800, help="출력 토큰 한도 1~128000")
    parser.add_argument("--convention", choices=["default", "team"], default="default", help="제목 규칙")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--safe-mode", "-safe-mode", action="store_true", default=True, help="개인정보와 규모 보호")
    group.add_argument("--no-safe-mode", action="store_false", dest="safe_mode", default=argparse.SUPPRESS, help="추가 보호 끄기")
    parser.add_argument("--max-files", type=int, default=10, help="안전 모드 파일 수")
    parser.add_argument("--max-lines", type=int, default=200, help="안전 모드 전체 diff 줄 수")
    parser.add_argument("--dry-run", action="store_true", help="전송 없이 범위만 확인")
    args = parser.parse_args(argv)
    if not 0 <= args.temperature <= 2:
        parser.error("--temperature는 0~2 범위여야 합니다.")
    if not 1 <= args.max_tokens <= 128_000:
        parser.error("--max-tokens는 1~128000 범위여야 합니다.")
    if args.max_files < 1 or args.max_lines < 1:
        parser.error("--max-files와 --max-lines는 양의 정수여야 합니다.")
    return args


def prepare(args, report=None):
    changes = read_status()
    if args.file:
        changes = [c for c in changes if c.path == args.file]
    if report is not None:
        report.update(changed=len(changes), untracked=sum(c.status == "??" for c in changes))
    if not changes:
        info("변경 사항이 없습니다")
        return None

    info("변경 파일 (Git 상태)")
    for change in changes:
        label = "[보호 파일]" if exclusion(change) == "보호 파일" else mask(change.label, True)
        info(f"  {change.status} {label!r}")
    selected, staged, unstaged = select(changes)
    if any(c.status == "??" for c in changes):
        info("미추적 파일은 제외합니다. 필요하면 직접 git add -- <파일> 후 다시 실행하세요.")
    if report is not None:
        report.update(selected=len(selected), staged=staged, unstaged=unstaged)
    if not selected:
        return None

    info("선택 범위 · " + ("스테이징" if staged else "미스테이징"))
    if staged and unstaged:
        info("미스테이징 변경은 이번 분석에서 제외합니다.")
    if not args.safe_mode:
        info("안전 모드 OFF · 이메일과 전화번호가 전송될 수 있습니다.")

    files, reasons = clean_files(selected, staged, args.safe_mode)
    if report is not None:
        report.update(excluded=dict(Counter(reasons)))
    for reason, count in Counter(reasons).items():
        info(f"{reason} 제외 {count}개")
    if not files:
        info("분석 가능한 파일이 없습니다. 파일 0개 · 전체 0줄 · 마스킹 0건")
        return None

    def encode(data):
        return encode_request(args, data)

    data = limit(files, mask(args.why, args.safe_mode), args, encode)
    included = data["files"]
    total = sum(len(f["diff"]) for f in files)
    lines = sum(len(f["diff"]) for f in included)
    body = encode(data)
    info("분석 대상 · " + ", ".join(repr(mask(f["path"], True)) for f in included))
    info(f"파일 {len(included)}/{len(files)}개 · 전체 {lines}/{total}줄 · "
         f"마스킹 {body.count(MASK)}건 · 요청 본문 {len(body)}자")
    if report is not None:
        report.update(lines=lines, total=total, masks=body.count(MASK), partial=data["partial"])
    if data["partial"]:
        info(f"부분 요약 · 제한으로 파일 {len(files)-len(included)}개, 총 {total-lines}줄 제외")
    if not included:
        info("요청 크기 안에 들어가는 변경이 없습니다.")
        return None
    return body


def require_key():
    key = os.getenv("AI_API_KEY", "").strip()
    if not key:
        raise ValueError("환경변수 AI_API_KEY에 OpenAI API 키를 설정하세요.")
    if not key.isascii() or not key.isprintable() or " " in key:
        raise ValueError("AI_API_KEY 형식을 확인하세요.")
    return key


def main(argv=None, *, on_prepared=None):
    attempts = 0
    try:
        args = options(argv)
        body = prepare(args)
        if body and on_prepared:
            on_prepared(body)
        if not body or args.dry_run:
            return 0
        key = require_key()
        attempts = 1
        raw = send(body, key)
        draft = parse_response(raw)
        output = render(draft, args.command, args.convention == "team")
        print(output.replace(key, MASK))
        return 0
    except ValueError as error:
        info(f"오류 · {error}")
        return 1
    finally:
        info(f"API 요청 시도 {attempts}회")


if __name__ == "__main__":
    sys.exit(main())
