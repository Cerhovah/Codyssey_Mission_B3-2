"""제외와 마스킹을 먼저 하고, 정제된 데이터에만 크기 제한을 적용한다."""

import os
import re
from pathlib import PurePosixPath

from changes import read_patch

MAX_CHARS = 24_000
MASK = "[가림]"
SENSITIVE = re.compile(
    r"^(\.env.*|\.netrc|\.npmrc|\.pypirc|\.git-credentials|\.ssh|\.aws|id_(rsa|dsa|ecdsa|ed25519).*"
    r"|(auth|tokens?|keys?)([.].*)?|.*(credential|secret|private[_-]?key|service[_-]?account|api[_-]?key).*"
    r"|.*\.(pem|key|p12|pfx|crt|cer|der|jks|p7b|p7c|ppk|p8))$",
    re.I,
)
BINARY = (".png", ".jpg", ".jpeg", ".gif", ".pdf", ".zip", ".gz", ".exe", ".webp")
SECRETS = [
    re.compile(r"(?i)\bbearer\s+[^\s\"',;]+"),
    re.compile(
        r"""(?ix)(?:api[_ -]?key|password|passwd|pwd|token|secret)["']?\s*[:=]\s*"""
        r"""(?:"[^"\n]*"|'[^'\n]*'|[^\s,;]+)"""
    ),
    re.compile(r"(?:sk-|gh[pousr]_|github_pat_|AIza|AKIA)[\w-]{8,}"),
]
EMAIL = re.compile(r"[\w.%+-]+@[\w.-]+\.[a-zA-Z]{2,}")
PHONE = re.compile(r"(?<!\d)(?:\+?\d{1,3}[-. ]?)?\(?\d{2,4}\)?[-. ]?\d{3,4}[-. ]?\d{4}(?!\d)")


def mask(text, safe):
    key = os.getenv("AI_API_KEY", "").strip()
    if key:
        text = text.replace(key, MASK)
    for pattern in SECRETS:
        text = pattern.sub(MASK, text)
    if safe:
        if "@" in text:
            text = EMAIL.sub(MASK, text)
        text = PHONE.sub(MASK, text)
    return text


def exclusion(change):
    for path in (change.path, change.old_path):
        if re.search(r"[\udc80-\udcff]", path):
            return "해석할 수 없는 경로"
        if any(SENSITIVE.fullmatch(part) for part in PurePosixPath(path).parts):
            return "보호 파일"
        if path.lower().endswith(BINARY):
            return "바이너리"
    return ""


def clean_files(selected, staged, safe):
    files = []
    reasons = []
    for change in selected:
        reason = exclusion(change)
        if reason:
            reasons.append(reason)
            continue
        lines = read_patch(change, staged)
        if lines is None:
            reasons.append("바이너리")
            continue
        if any(re.search(r"-----BEGIN .*?(PRIVATE KEY|CERTIFICATE)-----", line) for line in lines):
            reasons.append("개인키·인증서")
            continue
        files.append({
            "path": mask(change.label, safe),
            "status": change.status[0 if staged else 1],
            "diff": [mask(line, safe) for line in lines],
        })
    return files, reasons


def limit(files, why, args, encode):
    """encode는 실제 요청 JSON을 만든다. 두 모드 모두 헤더와 JSON 문법까지 센다."""
    data = {"why": why, "files": [], "partial": False}
    if len(encode(data)) > MAX_CHARS:
        raise ValueError("변경 이유가 너무 깁니다. --why를 줄이세요.")
    count = 0
    for file in files:
        lines = file["diff"]
        if args.safe_mode:
            if len(data["files"]) >= args.max_files or count >= args.max_lines:
                data["partial"] = True
                break
            lines = lines[:args.max_lines - count]

        item = {**file, "diff": lines}
        data["files"].append(item)
        # 큰 diff는 마지막 파일의 앞부분 중 요청 크기에 맞는 최대 줄 수를 찾는다.
        if len(encode(data)) > MAX_CHARS:
            low, high = 0, len(lines)
            while low < high:
                mid = (low + high + 1) // 2
                item["diff"] = lines[:mid]
                if len(encode(data)) <= MAX_CHARS:
                    low = mid
                else:
                    high = mid - 1
            if low:
                item["diff"] = lines[:low]
            else:
                data["files"].pop()
            data["partial"] = True
            break
        count += len(lines)
        if len(lines) < len(file["diff"]):
            data["partial"] = True
            break
    return data
