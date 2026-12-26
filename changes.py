"""현재 Git 루트에서 다음 커밋 후보만 읽는다."""

import os
import subprocess
from dataclasses import dataclass
from pathlib import Path


@dataclass
class Change:
    status: str
    path: str
    old_path: str = ""

    @property
    def label(self):
        if self.old_path:
            return f"{self.old_path} → {self.path}"
        return self.path


def git(*args):
    env = os.environ.copy()
    env.pop("AI_API_KEY", None)
    # 경로의 *나 :를 Git 패턴으로 해석하지 않는다. 인덱스 갱신도 생략한다.
    env.update(LC_ALL="C", GIT_LITERAL_PATHSPECS="1", GIT_OPTIONAL_LOCKS="0")
    try:
        result = subprocess.run(["git", *args], capture_output=True, env=env)
    except OSError:
        raise ValueError("Git을 실행할 수 없습니다. 설치와 PATH를 확인하세요.") from None
    if result.returncode:
        raise ValueError("Git 명령 실패. 저장소 루트와 접근 권한을 확인하세요.")
    return result.stdout


def read_status():
    if not (Path(".git").is_file() or Path(".git").is_dir()):
        raise ValueError(".git이 있는 저장소 루트에서 실행하세요.")
    raw = git("status", "--porcelain=v1", "-z", "--untracked-files=all")
    entries = iter(os.fsdecode(raw).split("\0"))
    changes = []
    for item in entries:
        if not item:
            continue
        # -z에서는 XY, 공백, 새 경로, NUL, (이전 경로, NUL) 순서다.
        code, path = item[:2], item[3:]
        old = next(entries) if "R" in code or "C" in code else ""
        changes.append(Change(code, path, old))
    return changes


def select(changes):
    if any("U" in c.status or c.status in ("AA", "DD") for c in changes):
        raise ValueError("병합 충돌을 해결한 뒤 다시 실행하세요.")
    tracked = [c for c in changes if c.status != "??"]
    staged = [c for c in tracked if c.status[0] != " "]
    unstaged = [c for c in tracked if c.status[1] != " "]
    return staged or unstaged, bool(staged), bool(unstaged)


def read_patch(change, staged):
    args = ["diff", "--no-color", "--no-ext-diff", "--no-textconv", "--patch"]
    if staged:
        args.append("--cached")
    paths = [change.path]
    if change.old_path:
        paths.append(change.old_path)
    raw = git(*args, "--", *paths)
    if b"\0" in raw or b"\nBinary files " in raw or b"\nGIT binary patch" in raw:
        return None

    # 파일 헤더는 정제한 경로로 대체한다. 본문의 +, -, 문맥 공백은 유지한다.
    lines = []
    in_hunk = False
    for line in raw.decode("utf-8", errors="replace").split("\n"):
        if line.startswith("diff --git "):
            in_hunk = False
        elif line.startswith("@@ "):
            in_hunk = True
        elif in_hunk and line.startswith(("+", "-", " ")):
            lines.append(line)
    return lines
