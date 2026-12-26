# ai-gitgen

Git에 아직 커밋하지 않은 변경을 읽고 한국어 커밋 메시지와 PR 초안을 만드는 터미널 도구입니다. **Python 3.10 이상과 Git**만 있으면 미리보기와 테스트를 실행할 수 있습니다.

[실제 미션 PR #3](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3) · [검증 결과와 보너스 증빙](docs/evidence.md) · [핵심 코드와 동료 평가 10문답](docs/review.md)

> **검증 범위**　자동 테스트와 실제 Git 저장소에서의 범위 확인을 마쳤습니다. OpenAI 키가 없어 모델 응답은 검증하지 못했습니다. 미션 PR은 변경 사항과 테스트 결과를 바탕으로 Codex가 직접 작성했습니다.

## 1. 시작하기

받은 `ai-gitgen` 폴더에서 실행합니다. macOS와 Linux 기준이며 아래 `python3`이 3.10 미만이면 `python3.12`처럼 설치된 버전을 지정하세요. 별도 패키지를 설치할 필요가 없습니다.

```bash
cd ai-gitgen
python3 --version
git --version
python3 -m venv .venv
source .venv/bin/activate
python -m unittest discover -v
python main.py --help
python main.py both --dry-run
```

깨끗한 저장소에서 `변경 사항이 없습니다`가 나오면 정상입니다. 변경이 있는 다른 프로젝트를 분석할 때는 가상환경을 활성화한 채 아래처럼 이동합니다.

```bash
GEN="$PWD/main.py"
cd /path/to/another-repository
python "$GEN" both --dry-run
```

미리보기는 변경 파일 목록, 실제 분석 대상, 제외 이유, 마스킹 건수, 전송할 분량을 **표준 오류(stderr)**에 표시합니다. 원본 diff와 키를 출력하지 않습니다. 다음은 미션 PR의 스테이징 상태에서 실제로 확인한 출력 일부입니다.

```text
선택 범위 · 스테이징
분석 대상 · 'README.md', 'budget_app/models.py', 'tests/test_cli.py'
파일 3/3개 · 전체 46/46줄 · 마스킹 0건 · 요청 본문 4309자
API 요청 시도 0회
```

### OpenAI 키 설정

실제 초안이 필요할 때 [OpenAI API 키](https://platform.openai.com/api-keys)를 발급받고 해당 프로젝트의 결제 및 모델 사용 권한을 확인합니다. 다음 명령은 현재 터미널에서만 키를 사용합니다. 입력 중에 화면에 표시되지 않습니다.

```bash
# macOS zsh
read -s "AI_API_KEY?OpenAI API key: " && export AI_API_KEY
echo
```

Bash에서는 `read -rs -p "OpenAI API key: " AI_API_KEY && export AI_API_KEY`를 사용합니다. 작업 후 `unset AI_API_KEY`로 지웁니다. 키를 코드나 설정 파일, 채팅, Git 기록에 붙여 넣지 마세요.

## 2. 초안 만들기

다음 예시는 이 도구의 루트에서 실행합니다. 다른 프로젝트에서는 `python main.py` 부분을 `python "$GEN"`으로 바꿉니다.

| 명령 | 표준 출력(stdout) | 정상 생성 시 요청 |
| --- | --- | ---: |
| `python main.py commit` | 변경 요약과 Commit Message | 1회 |
| `python main.py pr` | 변경 요약과 PR Title, PR Body | 1회 |
| `python main.py both` | 위 항목을 한꺼번에 출력 | 1회 |
| `python main.py both --dry-run` | 없음. 분석 범위는 stderr로 확인 | 0회 |

```bash
python main.py both --why "설정 누락 시 사용자가 원인을 알 수 있게 한다"
python main.py commit --model gpt-5.4-mini --temperature 0.2 --max-tokens 800
python main.py pr --convention team --safe-mode --max-files 5 --max-lines 100
```

### 출력 예시

아래는 형식을 보여 주는 **작성 예시**입니다. `commit`은 요약과 커밋 구역만, `pr`은 요약과 PR 두 구역만 보여 줍니다.

```text
변경 요약
CSV에서 금액을 정수로 바꿀 수 없는 행 처리

--------------------

Commit Message
fix: CSV 금액 변환 실패 시 해당 행만 건너뛰기

- 입력 오류로 분류해 다음 거래를 계속 읽도록 변경

--------------------

PR Title
fix: 긴 금액 때문에 CSV 가져오기가 중단되는 문제 수정

--------------------

PR Body
## Why
- 금액 변환이 실패하면 뒤의 정상 거래까지 누락됩니다.

## What
- 금액 변환 오류를 기존 행별 오류 처리로 전달합니다.

## How to Test
- 한도 초과 금액과 정상 거래가 있는 CSV 가져오기 → 정상 거래 한 건만 저장됩니다.
```

## 3. 분석 범위와 옵션

| Git 상태 | 처리 |
| --- | --- |
| 스테이징한 변경이 있음 | `git diff --cached`만 선택합니다. 같은 파일에서 이후에 수정한 부분도 빠집니다. |
| 스테이징한 변경이 없음 | `git diff`로 추적 파일의 작업 중 변경을 읽습니다. |
| 미추적 파일 | 이름만 표시합니다. 포함하려면 내용을 검토하고 직접 `git add -- <파일>`을 실행합니다. |
| 변경 없음, 미추적만 있음, 보호 파일 또는 바이너리만 있음 | 이유를 안내하고 키 없이 종료합니다. |
| 저장소 밖, 하위 폴더, 병합 충돌 | 루트 위치나 충돌을 확인하도록 안내하고 오류로 종료합니다. |

`pr`도 같은 로컬 변경을 분석합니다. 이미 커밋한 브랜치 전체의 차이는 포함되지 않습니다. 도구는 `git status`와 `git diff`만 호출합니다. 스테이징, 커밋, 푸시, PR 등록은 사용자가 검토한 후 별도로 진행합니다.

| 옵션 | 기본값 | 용도 |
| --- | --- | --- |
| `--why` | 없음 | 변경 이유를 데이터로 전달 |
| `--model`, `-model` | `gpt-5.4-mini` | `gpt-5.4-nano`도 선택 가능 |
| `--temperature`, `-temperature` | 0.2 | 0~2 사이의 생성 무작위성. 낮추면 일관된 표현을 유도 |
| `--max-tokens`, `-max-tokens` | 800 | 응답의 최대 토큰 수 1~128000. 너무 작으면 JSON이 잘릴 수 있음 |
| `--convention` | `default` | 접두사 없는 제목을 요청. `team`은 아래 규칙으로 요청하고 검사 |
| `--safe-mode`, `-safe-mode` | 켜짐 | 개인정보 추가 마스킹과 파일·줄 제한 |
| `--no-safe-mode` | 꺼짐 | 추가 보호 해제. 합성 데이터 실험에만 권장 |
| `--max-files`, `--max-lines` | 10, 200 | 안전 모드의 파일 수와 전체 줄 수 상한. 양의 정수 |
| `--dry-run` | 꺼짐 | 전송 전에 대상과 분량만 확인 |

### 안전 정책과 비용

- 항상 `.env*`, 자격증명·개인키·인증서 파일, 바이너리를 제외합니다. 경로, 추가·삭제·문맥 행, 변경 이유에서 알려진 키 형태와 Bearer 토큰, 비밀번호를 가립니다.
- 안전 모드가 켜져 있으면 이메일과 전화번호도 가립니다. 파일 헤더와 위치 정보는 줄 수에서 제외하고 코드와 문맥을 합쳐 셉니다. 7번째 파일 일부만 포함되어도 전체 200줄에 도달하면 멈춥니다.
- 두 모드 모두 지시문과 JSON 형식을 포함한 **요청 본문 24,000자**가 상한입니다. 초과하면 앞에서부터 들어가는 온전한 줄만 보냅니다. 제한 적용 시 부분 요약임을 알립니다. 마스킹 수는 최종 본문의 `[가림]` 표시 수입니다.
- 정규식은 새로운 비밀 형식, 여러 행에 분산된 값, 개인정보를 놓칠 수 있습니다. 일반 숫자를 전화번호로 오인할 수도 있습니다. 외부 전송 권한을 확인하고 실제 diff를 직접 검토하세요.
- 실제 생성에는 [모델별 입력·출력 토큰 요금](https://openai.com/api/pricing/)이 발생할 수 있습니다. 글자 수와 토큰 수는 다릅니다. `both`는 한 번에 요청하며 30초 타임아웃을 설정하고 자동으로 재시도하지 않습니다.

## 4. 팀 컨벤션

[Codyssey_Mission_B2-1](https://github.com/Cerhovah/Codyssey_Mission_B2-1)의 PR 등록 전 `main`을 조사했습니다. 기준 커밋은 [affdb1b](https://github.com/Cerhovah/Codyssey_Mission_B2-1/commit/affdb1b27321f4de8dbd170bf51c6b9709ae38c3)입니다.

| 표본 | 관찰한 내용 |
| --- | --- |
| 최근 커밋 10건 | `feat:` 5건, `docs:` 4건, `fix:` 1건. 모두 스코프 없이 한국어로 변경 내용을 짧게 서술 |
| 기존 PR 2건 [#1](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/1) · [#2](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/2) | 둘 다 `docs:`로 시작. 한국어 존댓말로 범위와 검증 결과를 설명하며 체크박스 없음 |
| PR 템플릿 | 기본 브랜치의 추적 파일에서 발견되지 않음 |

**적용 규칙**　`team`은 커밋과 PR 제목에 `feat: `, `fix: `, `docs: ` 중 하나와 한국어 요약을 요구합니다. PR에 세 종류를 모두 허용하는 것은 커밋 관행을 확장한 제안입니다. 본문에 체크박스를 강제하지 않습니다. 두 모드 모두 과제 형식에 맞춰 커밋은 50자 권장·최대 72자, PR은 최대 80자로 제한합니다. PR의 세 헤더도 과제에서 정한 형식입니다.

## 5. 코드 읽는 순서

| 파일 | 확인할 내용 |
| --- | --- |
| [main.py](main.py) | 옵션 확인, 키가 필요 없는 조기 종료, 요청 횟수, stdout과 stderr 분리 |
| [changes.py](changes.py) | NUL 문자로 경로를 구분하고 상태 두 칸으로 범위를 선택 |
| [safety.py](safety.py) | 보호 파일 제외 → 마스킹 → 파일·줄·문자 제한 |
| [api.py](api.py) | 고정 지시문과 사용자 데이터를 분리해 HTTPS POST로 전송하고 응답 JSON 해석 |
| [drafts.py](drafts.py) | 제목과 필수 배열을 검사한 뒤 구분선과 불릿을 붙여 출력 |

[Chat Completions REST API](https://developers.openai.com/api/reference/resources/chat/subresources/completions/methods/create/)에 Bearer 인증으로 요청합니다. [GPT-5.4 mini](https://developers.openai.com/api/docs/models/gpt-5.4-mini)와 [nano](https://developers.openai.com/api/docs/models/gpt-5.4-nano)에서 `reasoning_effort`는 `none`으로 고정하고 출력 한도는 `max_completion_tokens`로 보냅니다. [JSON 스키마](https://developers.openai.com/api/docs/guides/structured-outputs)는 구조를 지정하고, 파이썬 검사는 빈 제목과 누락된 불릿 등을 걸러냅니다. 사실관계는 사람이 다시 확인해야 합니다.

실행 성공은 종료 코드 0, Git·키·요청·응답 오류는 1, 잘못된 옵션은 2입니다. 401은 키, 403은 권한, 429는 한도, 5xx는 서버 상태를 확인하세요. 연결 실패와 시간 초과는 따로 안내합니다.

## 6. 검증하기

```bash
python -m unittest discover -v
python -m unittest tests.test_safety.SafetyTests.test_synthetic_comparison
```

테스트는 임시 Git 저장소를 만들고 HTTPS 연결을 모의 객체로 교체합니다. 키와 과금 없이 실행할 수 있습니다. [증빙 문서](docs/evidence.md)에서 실제 PR, 안전 모드 비교 수치, 실호출 미검증 항목을 확인할 수 있습니다.
