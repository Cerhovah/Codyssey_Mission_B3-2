#!/bin/zsh
set -eu
cd "${0:A:h}"
unset DEMO_PYTHON
export PATH="$PWD/.venv/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
for candidate in python python3 python3.{14..10}; do
    if command -v "$candidate" >/dev/null && "$candidate" -I -c 'import sys; sys.exit(sys.version_info < (3, 10))' 2>/dev/null; then
        export DEMO_PYTHON="$(command -v "$candidate")"
        break
    fi
done
[[ -n "${DEMO_PYTHON:-}" ]] || { echo 'Python 3.10 이상이 필요합니다.'; exit 1; }
xcrun --find swiftc >/dev/null || { echo 'Swift 컴파일러가 필요합니다.'; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/demo"
# Freeze the trusted program at launch. Later edits are only read as Git data.
cp main.py api.py changes.py drafts.py safety.py "$work/"
cp demo/{live.py,Live.html,live.js,live.css} "$work/demo/"
case "${1:-}" in
    '') source_file=demo/Showcase.swift ;;
    --check)
        unset AI_API_KEY
        xcrun swiftc -swift-version 5 -target "$(uname -m)-apple-macosx13.0" -typecheck demo/Bridge.swift demo/Showcase.swift
        source_file=tests/DemoTests.swift ;;
    *) echo '사용법  ./Demo.command [--check]'; exit 2 ;;
esac
echo 'ai-gitgen · 라이브 시연 준비 중'
env -u AI_API_KEY xcrun swiftc -swift-version 5 -target "$(uname -m)-apple-macosx13.0" demo/Bridge.swift "$source_file" -o "$work/ai-gitgen"
"$work/ai-gitgen"
