# ai-gitgen

커밋하기 전에 실행하면 바뀐 코드를 읽고 **한국어 커밋 메시지와 PR(Pull Request) 초안**을 보여 줍니다. 실제 커밋과 GitHub PR 등록은 직접 진행하세요.

**현장 시연은 저장소 루트에서 `./Demo.command --demo`로 시작하세요.** macOS 13 이상에서 Git, Swift 컴파일러, Python 3.10 이상이 필요합니다. [시연 순서와 터미널 명령](docs/live-demo.md#현장-시연-10단계) · [Swift 시연 화면](docs/swift-commands.png)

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

### API 키 없이 써 보기

`main.py`가 있는 폴더에서 실행하세요.

```bash
python3 -m tests.demo_sample both
```

`Commit Message`, `PR Title`, `PR Body`가 보이면 성공입니다. 예제는 미리 준비한 답변을 보여 줍니다. `API 요청 시도 1회`가 표시돼도 외부로 전송하지 않습니다.

## 2. 내 변경 내용 확인하기

이 저장소에서 파일을 수정하고 저장한 뒤 실행하세요. `--dry-run`을 붙이면 OpenAI에 코드를 보내지 않고 분석할 파일과 줄 수를 확인할 수 있습니다.

```bash
python3 main.py both --dry-run
```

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

### 결과 예시

CSV 파일에서 금액이 잘못된 행만 건너뛰도록 코드를 수정한 경우입니다.

```text
변경 요약
금액을 읽을 수 없는 행은 건너뛰고 다음 거래를 저장합니다.

--------------------

Commit Message
CSV에서 금액이 잘못된 행 건너뛰기

- 금액 변환에 실패해도 다음 행을 계속 읽도록 수정

--------------------

PR Title
잘못된 금액 때문에 CSV 가져오기가 중단되는 문제 수정

--------------------

PR Body
## Why
- 한 행의 금액이 잘못되면 뒤에 있는 정상 거래도 저장되지 않았습니다.

## What
- 금액을 읽을 수 없는 행만 건너뛰도록 수정했습니다.

## How to Test
- 금액이 잘못된 행 다음에 정상 거래가 있는 CSV를 불러오기 → 정상 거래만 저장됩니다.
```

`How to Test`는 AI가 제안한 확인 방법입니다. PR을 올리기 전에 직접 테스트하세요.

## 4. 팀 컨벤션

제목 앞에 `feat:`, `fix:`, `docs:`를 붙이려면 `--convention team`을 사용하세요.

```bash
python3 main.py both --convention team
```

같은 변경으로 만든 [기본 커밋 메시지](docs/drafts/commit-default.txt), [팀 규칙을 적용한 커밋 메시지](docs/drafts/commit-team.txt)와 [PR 초안](docs/drafts/pr-team.txt)을 비교해 보세요.

## 주의사항

- PR 초안도 **커밋 전 변경만** 설명합니다. 이미 커밋한 내용은 포함하지 않습니다.
- 기본 설정에서는 `.env` 파일과 개인키 등을 제외하고 최대 10개 파일, 총 200줄까지 읽습니다. `부분 요약`이 뜨면 일부 변경이 빠진 상태입니다. `git add`로 필요한 변경만 골라 다시 확인하세요.
- 병합 충돌이 있으면 분석이 중단됩니다. `git status`로 충돌한 파일을 확인하세요.
- 전체 옵션은 `python3 main.py --help`로 볼 수 있습니다.

## Swift 실시간 실습

macOS 13 이상에서 Swift 컴파일러가 설치돼 있다면 `./Demo.command`로 실습 앱을 열 수 있습니다. **실습 사본 → 한 줄 수정**을 누르면 API 키 없이 변경 내용과 예시 초안을 볼 수 있습니다. [실습 방법 보기](docs/live-demo.md)

### 현장 시연

```zsh
./Demo.command --check
./Demo.command --demo
```

첫 명령은 키 없이 시연과 출력 규칙을 검사합니다. 두 번째 명령은 [시연 명령어](demo/Commands.swift) 화면을 엽니다. 기본 앱에서도 상단 **시연 명령어**로 열 수 있습니다.

- **연습**에서 **다음**을 누르면 임시 Git 사본으로 변경 없음, 한 줄 수정, 스테이징과 전송 범위를 확인합니다. 05~07은 예시 응답으로 CLI를 실행합니다. **전체 로그**로 구분선과 요청 기록을 확인하고 **결과 복사**로 현재 보이는 내용을 복사하세요.
- **실제 API**를 보여 줄 때는 04에서 키를 설정하고 **실제 API 선택**을 누릅니다. 05~07에서 **API 실행**을 누를 때마다 사본의 변경을 OpenAI에 한 번 보냅니다. 세 명령을 모두 실행하면 최대 3회이며 비용이 발생할 수 있습니다. 터미널에서 복사한 명령을 실행하면 별도 요청입니다.
- 08~10은 키 누락, 모의 인증·네트워크 오류, 제목 길이와 PR 불릿 검증, GitHub 반영 확인 순서입니다. [터미널에서 그대로 따라 하기](docs/live-demo.md#현장-시연-10단계)

![Swift 시연에서 같은 Git 변경으로 연습한 PR 초안과 복사 가능한 명령](docs/swift-commands.png)

### 고급 실습 · 직접 편집과 두 요청 비교

`./Demo.command --advanced`로 열고 **라이브**에서 `timeout=30`을 `timeout=60`으로 바꿔 보세요. API 키를 입력하고 **A/B 비교**를 실행하면 같은 변경에 대해 설정을 달리한 두 초안을 볼 수 있습니다. 비교 한 번에 API 요청이 2회 발생합니다.

[실행 및 테스트 기록](docs/evidence.md) · [코드 설명](docs/review.md) · [터미널 화면](docs/terminal.md)
