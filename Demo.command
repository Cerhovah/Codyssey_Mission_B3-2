#!/bin/zsh
set -eu
cd "${0:A:h}"
export PATH="$PWD/.venv/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
unset DEMO_PYTHON
for candidate in python python3 python3.{14..10}; do
    if command -v "$candidate" >/dev/null && "$candidate" -I -c 'import sys; sys.exit(sys.version_info < (3, 10))' 2>/dev/null; then
        export DEMO_PYTHON="$(command -v "$candidate")"
        break
    fi
done
if ! (( $+DEMO_PYTHON )); then
    echo 'Python 3.10 이상이 필요합니다.' >&2
    exit 1
fi
if ! xcrun --find swiftc >/dev/null 2>&1; then
    echo 'xcode-select --install 로 Swift를 설치하세요.' >&2
    exit 1
fi
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/demo"
cp main.py changes.py api.py safety.py drafts.py "$work/"
cp demo/lesson.py "$work/demo/"
compiler=(env -u AI_API_KEY xcrun swiftc -swift-version 5 -target "$(uname -m)-apple-macosx13.0" demo/Bridge.swift)
echo '무료배송 실습을 여는 중입니다.'
case "$*" in
    ''|--demo) ;;
    --check)
        unset AI_API_KEY
        cp demo/{live.py,Live.html,live.js,live.css} "$work/demo/"
        "${compiler[@]}" -typecheck demo/advanced/Showcase.swift
        "${compiler[@]}" tests/AdvancedTests.swift -o "$work/advanced-check"
        "$work/advanced-check"
        compiler+=(-D CHECK tests/DemoTests.swift) ;;
    --advanced)
        cp demo/{live.py,Live.html,live.js,live.css} "$work/demo/"
        "${compiler[@]}" demo/advanced/Showcase.swift -o "$work/advanced"
        "$work/advanced"
        exit ;;
    *) echo '사용법  ./Demo.command [--demo | --check | --advanced]' >&2; exit 2 ;;
esac
"${compiler[@]}" demo/{LiveDemo,Showcase,Steps}.swift -o "$work/ai-gitgen"
"$work/ai-gitgen"
