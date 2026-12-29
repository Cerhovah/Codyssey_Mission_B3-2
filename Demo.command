#!/bin/zsh
# Finder에서 더블클릭하거나 저장소 루트에서 ./Demo.command 로 실행한다.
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
if [[ -z "${DEMO_PYTHON:-}" ]]; then
    echo 'Python 3.10 이상이 필요합니다. README의 설치 방법을 확인하세요.' >&2
    exit 1
fi
if ! xcrun --find swiftc >/dev/null 2>&1; then
    echo 'Swift가 필요합니다. xcode-select --install 로 명령줄 도구를 설치하세요.' >&2
    exit 1
fi
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
# 시연 도중 편집한 Python 코드는 diff로만 읽고, 실행에는 시작 시점의 모듈을 사용한다.
mkdir "$work/demo" "$work/tests"
cp tests/{__init__,test_cli,test_drafts,test_safety}.py "$work/tests/"
cp main.py changes.py api.py safety.py drafts.py "$work/"
cp demo/{bridge.py,rehearse.py,live.py,Live.html,live.js,live.css} "$work/demo/"
compiler=(env -u AI_API_KEY xcrun swiftc -swift-version 5 -target "$(uname -m)-apple-macosx13.0" demo/Bridge.swift)
echo 'ai-gitgen 실습을 준비합니다. 첫 빌드에는 시간이 걸릴 수 있습니다.'
case "${1:-}" in
    ''|--demo) "${compiler[@]}" demo/{LiveDemo,Diagram,Commands,Showcase}.swift -o "$work/ai-gitgen" ;;
    --advanced) "${compiler[@]}" demo/advanced/Showcase.swift -o "$work/ai-gitgen" ;;
    --check)
        unset AI_API_KEY
        "${compiler[@]}" -typecheck demo/advanced/Showcase.swift
        "${compiler[@]}" tests/AdvancedTests.swift -o "$work/advanced-check"
        "$work/advanced-check"
        "${compiler[@]}" -D CHECK demo/{LiveDemo,Diagram,Commands,Showcase}.swift tests/DemoTests.swift -o "$work/ai-gitgen" ;;
    *) echo '사용법  ./Demo.command [--demo | --advanced | --check]' >&2; exit 2 ;;
esac
"$work/ai-gitgen" "$@"
