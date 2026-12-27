#!/bin/zsh
# Finder에서 더블클릭하거나 저장소 루트에서 ./Demo.command 로 실행한다.
set -eu
cd "${0:A:h}"
unset AI_API_KEY DEMO_PYTHON
export PATH="$PWD/.venv/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
for candidate in python python3 python3.{14..10}; do
    if command -v "$candidate" >/dev/null && "$candidate" -c 'import sys; sys.exit(sys.version_info < (3, 10))' 2>/dev/null; then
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
trap 'rm -f "$work/ai-gitgen"; rmdir "$work"' EXIT
case "${1:-}" in
    '') source_file=demo/Showcase.swift ;;
    --check) source_file=tests/DemoTests.swift ;;
    *) echo '사용법  ./Demo.command [--check]' >&2; exit 2 ;;
esac
echo 'ai-gitgen 시연을 준비합니다. 첫 빌드에는 시간이 걸릴 수 있습니다.'
xcrun swiftc -target "$(uname -m)-apple-macosx13.0" demo/Playback.swift "$source_file" -o "$work/ai-gitgen"
"$work/ai-gitgen"
