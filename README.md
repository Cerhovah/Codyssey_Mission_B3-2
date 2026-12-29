# ai-gitgen

커밋하기 전에 실행하면 바뀐 코드를 읽고 **한국어 커밋 메시지와 PR(Pull Request) 초안**을 보여 줍니다. 실제 커밋과 GitHub PR 등록은 직접 진행하세요.

**현장 시연**은 저장소 루트에서 `./Demo.command`로 시작하세요. **한 줄 수정**을 누르면 AI가 읽을 코드의 기본 한도가 200줄에서 100줄로 바뀝니다. AI가 이 변경을 어떻게 설명하는지 확인하세요.

[시연 목록 11단계](docs/live-demo.md) · [동료평가 18문항](docs/review.md)

![한 줄 수정 후 실제 Git 변경과 비교 설정](docs/swift-demo.png)

## 1. 빠른 시작

### 설치하기

macOS 또는 Linux에서 [Python 3.10 이상](https://www.python.org/downloads/)과 [Git](https://git-scm.com/downloads/)이 필요합니다. 추가로 설치할 Python 패키지는 없습니다.

터미널에서 버전을 확인하세요.

```bash
python3 --version
git --version
```

`python3`이 3.9 이하로 나오고 Python 3.12가 설치돼 있다면 아래 명령에서 `python3` 대신 `python3.12`를 쓰세요.

처음이라면 다음 두 줄로 저장소를 내려받고 폴더로 이동하세요.

```bash
git clone https://github.com/Cerhovah/Codyssey_Mission_B3-2.git
cd Codyssey_Mission_B3-2
```

## Swift 실시간 실습

macOS 13 이상에서 `./Demo.command`를 실행하거나 Finder에서 더블클릭합니다. Swift가 없으면 `xcode-select --install`로 명령줄 도구를 설치하세요.

1. **한 줄 수정**을 누릅니다. 임시 Git 사본의 `main.py`에서 `--max-lines`가 200에서 100으로 바뀝니다.
2. **API 키 입력 → 수동 연결 → A 생성**을 누릅니다. 커밋 메시지와 PR 초안을 한 번에 받습니다.
3. **온도 0.9 → B 생성**으로 표현을 비교합니다. **한도 250 → B 생성**을 누르면 온도는 A와 같아지고 출력 한도만 줄어듭니다.
4. 위쪽 **시연 목록**을 누르면 [11단계 명령과 결과](docs/live-demo.md)가 열립니다. 닫으면 첫 창으로 돌아갑니다.

두 화면은 입력한 키를 앱 안에서 함께 사용합니다. 키를 파일에 저장하지 않습니다. 터미널에 `AI_API_KEY`를 설정했다면 같은 터미널에서 앱을 실행해도 됩니다. 키 없이 Git 변경과 가림 처리를 볼 수 있습니다. 수동 연결에서는 생성 버튼을 누를 때마다 OpenAI에 한 번 요청하며 비용이 발생할 수 있습니다.

## 2. 내 변경 내용 확인하기

이 저장소에서 파일을 수정하고 저장한 뒤 실행하세요. `--dry-run`을 붙이면 OpenAI에 코드를 보내지 않고 분석할 파일과 줄 수를 확인할 수 있습니다.

```bash
python3 main.py both --dry-run
```

- `--file main.py`를 붙이면 해당 파일만 읽습니다. 다른 파일의 변경은 시연에 섞이지 않습니다.
- 처음 내려받은 직후에는 `변경 사항이 없습니다`가 나오는 게 정상입니다.
- `git add`로 선택한 변경이 있으면 그 부분만 읽습니다. 없으면 Git이 이미 관리하는 파일에서 수정한 내용을 읽습니다.
- 새 파일을 포함하려면 `git add -- 파일명`을 실행한 뒤 다시 확인하세요.

<details>
<summary>다른 프로젝트에서 사용하기</summary>

이 도구의 폴더에서 시작하세요. `~/my-project`는 작업 중인 프로젝트의 `.git`이 있는 폴더로 바꾸세요.

```bash
GEN="$PWD/main.py"
cd ~/my-project
python3 "$GEN" both --dry-run
```

이후에도 같은 터미널에서 `main.py` 대신 `"$GEN"`을 쓰면 됩니다.

</details>

## 3. 커밋 메시지와 PR 초안 만들기

### OpenAI 키 설정

[OpenAI API 키](https://platform.openai.com/api-keys)를 준비하세요. 아래 명령을 실행한 뒤 키를 붙여넣고 Enter를 누르세요. 입력 중에 키가 보이지 않는 것이 정상입니다.

```bash
read -rs AI_API_KEY && export AI_API_KEY
```

이 명령은 zsh와 Bash에서 환경변수 `AI_API_KEY`를 설정합니다. 새 터미널을 열면 다시 설정하세요. 키를 코드나 README에 적지 마세요.

### 실행하기

**초안을 만들면 파일 경로와 변경 내용, 주변 코드가 OpenAI로 전송되며 비용이 발생할 수 있습니다.** 자동으로 가리지 못한 비밀번호나 개인정보가 없는지 먼저 확인하세요.

- `git add`로 변경을 선택했다면 `git diff --cached`로 확인하세요.
- 그 외에는 `git diff`로 확인하세요.

두 초안을 한 번에 만들려면 다음 명령을 실행하세요.

```bash
python3 main.py both
```

| 원하는 결과 | 실행 명령 |
| --- | --- |
| 커밋 메시지만 | `python3 main.py commit` |
| PR 제목과 본문만 | `python3 main.py pr` |
| 다른 프로젝트에서 둘 다 | `python3 "$GEN" both` |

모델, 표현의 다양성, 출력 토큰 상한을 바꿀 수 있습니다. 기본값은 각각 `gpt-5.4-mini`, `0.2`, `800`입니다. 아래 예시도 실제 API 요청입니다.

```bash
python3 main.py both -model gpt-5.4-nano -temperature 0.7 -max-tokens 1200
```

커밋 제목은 한 줄 50자를 권장하고 72자를 넘으면 줄입니다. PR 제목은 최대 80자입니다. PR 각 섹션에 불릿이 없거나 응답이 잘리면 오류 원인을 출력하고 생성을 중단합니다.

작업을 마친 뒤에는 `unset AI_API_KEY`로 키를 지울 수 있습니다.

### 출력 형식 예시

시연에서 바꾼 한 줄로 설명한 출력 형식입니다. 실제 문구는 요청마다 달라질 수 있습니다.

```text
변경 요약
안전 모드에서 읽을 변경 내용의 기본 한도를 200줄에서 100줄로 줄였습니다.

--------------------

Commit Message
기본 분석 한도를 100줄로 줄이기

- main.py의 --max-lines 기본값을 200에서 100으로 변경

--------------------

PR Title
안전 모드에서 기본으로 읽는 변경 내용을 100줄로 제한

--------------------

PR Body
## Why
- 기존에는 줄 수를 따로 지정하지 않으면 최대 200줄을 읽었습니다.

## What
- --max-lines 기본값을 100으로 바꿨습니다.

## How to Test
- python3 main.py --help 실행 → --max-lines 설명에 기본값 100 표시
```

`How to Test`는 AI가 제안한 확인 방법입니다. PR을 올리기 전에 직접 테스트하세요.

## 4. 팀 컨벤션

제목 앞에 `feat:`, `fix:`, `docs:`를 붙이려면 `--convention team`을 사용하세요.

```bash
python3 main.py both --convention team
```

이전 가계부 미션에서 자주 쓴 세 가지 접두사 뒤에 범위 표기 없이 한국어 제목을 씁니다. PR 본문은 존댓말로 쓰고 체크박스 없이 Why, What, How to Test 순서로 정리합니다. [팀 규칙 근거](docs/evidence.md#2-팀-컨벤션과-실제-api-출력)

같은 변경으로 만든 [기본 커밋 메시지](docs/drafts/commit-default.txt), [팀 규칙을 적용한 커밋 메시지](docs/drafts/commit-team.txt)와 [PR 초안](docs/drafts/pr-team.txt)을 비교해 보세요.

## 주의사항

- PR 초안도 **커밋 전 변경만** 설명합니다. 이미 커밋한 내용은 포함하지 않습니다.
- 기본 설정에서는 `.env` 파일과 개인키 등을 제외하고 최대 10개 파일, 총 200줄까지 읽습니다. `부분 요약`이 뜨면 일부 변경이 빠진 상태입니다. `git add`로 필요한 변경만 골라 다시 확인하세요.
- 병합 충돌이 있으면 분석이 중단됩니다. `git status`로 충돌한 파일을 확인하세요.
- 전체 옵션은 `python3 main.py --help`로 볼 수 있습니다.

## 동료평가와 보너스 과제

[실습 순서](docs/live-demo.md) · [동료평가 18문항](docs/review.md) · [이전 PR과 보너스 증빙](docs/evidence.md)

실습 전에는 `./Demo.command --check`로 키 없이 점검할 수 있습니다. 기존 고급 비교 도구는 `./Demo.command --advanced`로 따로 열 수 있습니다.
