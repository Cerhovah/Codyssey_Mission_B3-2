# ai-gitgen

커밋하기 전에 실행하면 바뀐 코드를 읽고 **한국어 커밋 메시지와 PR(Pull Request) 초안**을 보여 줍니다. 실제 커밋과 GitHub PR 등록은 직접 진행하세요.

**현장 시연**은 저장소 루트에서 `./Demo.command`로 시작하세요. 무료배송 기준을 3만 원에서 2만 원으로 바꾸면 2만 5천 원짜리 운동화의 배송비가 달라집니다. [다섯 화면으로 따라 하기](docs/live-demo.md) · [동료평가 18문항](docs/review.md)

![배송비가 3천 원에서 0원으로 바뀌는 화면](docs/swift-demo.png)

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

macOS 13 이상과 Swift 컴파일러가 필요합니다. Swift를 찾지 못하면 `xcode-select --install`로 명령줄 도구를 설치하세요. Python CLI는 Swift 없이도 실행됩니다.

```zsh
./Demo.command
```

1. **코드 고치기**에서 오른쪽의 30000을 20000으로 바꾸고 저장합니다.
2. **보낼 내용**에서 코드 옆에 있던 연습용 이메일과 키가 가려지는지 확인합니다.
3. **AI가 쓴 글**에서 실제 커밋 메시지와 PR 설명을 받습니다. [키 설정](#openai-키-설정)이 필요합니다.
4. **다시 써 보기**에서 표현이나 길이를 바꿔 같은 코드에 대해 두 번 쓴 글을 비교합니다.
5. **직접 확인**에서 배송비를 계산하고 AI의 설명과 맞는지 봅니다.

실제로 [demo/delivery.py](demo/delivery.py) 한 줄을 바꿉니다. **원래대로**를 누르면 그 금액을 복원합니다. 창만 닫으면 변경이 남습니다. `./Demo.command --demo`도 같은 화면을 엽니다.

첫 작성은 커밋과 PR을 각각 한 번 요청하고 비교는 누를 때마다 PR만 한 번 요청합니다. API 비용이 발생할 수 있습니다. 키가 없으면 초안을 만들지 않습니다. 키 없이도 코드 수정, 가리기와 배송비 계산이 가능합니다.

## 2. 내 변경 내용 확인하기

이 저장소에서 파일을 수정하고 저장한 뒤 실행하세요. `--dry-run`을 붙이면 OpenAI에 코드를 보내지 않고 분석할 파일과 줄 수를 확인할 수 있습니다.

```bash
python3 main.py both --dry-run
```

- `--file demo/delivery.py`를 붙이면 해당 파일만 읽습니다. 다른 파일의 변경은 시연에 섞이지 않습니다.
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

무료배송 기준을 바꿨을 때의 형식입니다. 실제 문구는 요청마다 달라질 수 있습니다.

```text
변경 요약
무료배송 기준을 30,000원에서 20,000원으로 낮췄습니다.

--------------------

Commit Message
feat: 무료배송 기준을 2만 원으로 낮추기

- 2만 원 이상 주문하면 배송비가 0원이 되도록 변경

--------------------

PR Title
feat: 2만 원 이상 주문에 무료배송 적용

--------------------

PR Body
## Why
- 이전에는 25,000원짜리 운동화를 주문해도 배송비를 냈습니다.

## What
- 무료배송 기준을 30,000원에서 20,000원으로 낮췄습니다.

## How to Test
- 19,999원과 20,000원 주문의 배송비를 계산하기 → 각각 3,000원과 0원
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
