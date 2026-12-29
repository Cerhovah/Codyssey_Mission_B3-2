<h1 align="center">ai-gitgen</h1>

<p align="center">
  <strong>커밋 직전의 변경을 읽고, 한국어 커밋 메시지와 PR 초안을 한 번에 만듭니다.</strong><br>
  Python 3.10+ &nbsp;·&nbsp; 표준 라이브러리 &nbsp;·&nbsp; 안전 모드 기본 적용
</p>

<p align="center">
  <a href="#swift-자동-시연">Swift 자동 시연</a> &nbsp;·&nbsp;
  <a href="#1-빠른-시작">빠른 시작</a> &nbsp;·&nbsp;
  <a href="#2-명령어">명령어</a> &nbsp;·&nbsp;
  <a href="docs/evidence.md">과제 증빙</a> &nbsp;·&nbsp;
  <a href="docs/review.md">리뷰 10문답</a>
</p>

## Swift 자동 시연

macOS에서 저장소의 **`Demo.command`를 더블클릭**하거나 아래 명령을 실행하세요. 처음이라면 [빠른 시작](#1-빠른-시작)에서 저장소부터 복제하세요.

```bash
./Demo.command
```

준비가 끝나면 명령과 결과가 **5초마다** 바뀝니다. 8단계에 약 40초가 걸리고 마지막 화면에서 멈춥니다. 토론할 때는 **스페이스바**를 누르세요. 다시 누르면 남은 시간부터 이어집니다.

![ai-gitgen Swift 시연 창에서 실행 명령과 결과, 단계 목록, 일시정지와 남은 시간을 보여 주는 화면](docs/swift-demo.png)

| 동작 | 조작 |
| --- | --- |
| 일시정지 · 이어보기 | <kbd>Space</kbd> 또는 가운데 버튼 |
| 이전 · 다음 단계 | <kbd>←</kbd> <kbd>→</kbd> 또는 양쪽 화살표 |
| 특정 단계로 이동 | 왼쪽 목록에서 선택 |
| 처음으로 이동 | <kbd>R</kbd> 또는 처음으로 버튼 |
| 끝난 뒤 다시 재생 | <kbd>Space</kbd> 또는 다시 보기 버튼 |

일시정지 중에 다른 단계로 이동해도 멈춘 상태가 유지됩니다. 새 단계는 다시 5초부터 시작합니다. [단계별 토론 질문](docs/review.md#동료-평가-시연-순서)도 준비했습니다.

<details>
<summary><strong>시연하는 명령과 결과의 출처</strong> · API 키와 네트워크 없이 실행</summary>

[Swift 프로그램](demo/Showcase.swift)은 시작할 때 [8단계 명령 목록](demo/Playback.swift)을 읽고 결과를 준비합니다. 실제로 실행한 명령, 모의 응답, 이전에 저장한 API 출력을 화면 오른쪽 위에서 구분합니다. 이동하거나 다시 재생할 때는 준비해 둔 결과를 사용합니다.

| 순서 | 보여 주는 내용 | 결과를 얻는 방법 |
| --- | --- | --- |
| 01–02 | 스테이징 우선 선택, 파일 제외, 7줄 중 3줄만 포함 | [임시 저장소](tests/demo_sample.py)에서 Python CLI의 `--dry-run` 실행 |
| 03–05 | 기본 커밋, 팀 커밋, PR 제목과 본문 | 같은 B2-1 변경으로 생성해 둔 [실제 응답 3개](docs/drafts) 표시 |
| 06 | `both`로 커밋과 PR을 한 번에 출력 | 임시 저장소에서 HTTPS 연결을 모의 객체로 교체해 실행 |
| 07–08 | 안전 모드 비교, 전체 테스트 | 합성 데이터 검사와 `unittest` 실행 |

01·02·06의 `python -m tests.demo_sample`은 연습용 저장소를 만들고 [main.py](main.py)의 `main()`을 호출합니다. 발표자의 파일이나 스테이징 영역은 변경하지 않습니다. 06의 요청 1회는 모의 연결에서 센 값입니다. 화면은 읽기 쉽도록 빈 줄과 구분선을 생략하며 06에서는 반복되는 파일 목록을 접습니다.

**실행 환경**은 macOS 13 이상, Swift 컴파일러, Python 3.10 이상, Git입니다. Swift가 없다면 터미널에서 `xcode-select --install`을 실행하세요. 첫 빌드는 시간이 걸릴 수 있습니다. 창을 열지 않고 시연 순서와 결과를 확인하려면 `./Demo.command --check`를 실행하세요.

</details>

## 1. 빠른 시작

Python CLI에는 Swift가 필요하지 않습니다. macOS와 Linux에서 Python 3.10 이상과 Git을 준비하세요. 추가 패키지를 설치할 필요가 없습니다.

```bash
git clone https://github.com/Cerhovah/Codyssey_Mission_B3-2.git
cd Codyssey_Mission_B3-2
python3 --version
git --version
python3 -m venv .venv
source .venv/bin/activate
python main.py both --dry-run
```

이미 복제했다면 저장소 루트에서 시작하세요. 기본 Python이 3.10 미만이면 `python3.12 -m venv .venv`처럼 설치된 버전을 지정합니다.

> [!TIP]
> 복제 직후에 `변경 사항이 없습니다`가 나오는 것은 정상입니다. `python -m tests.demo_sample both --dry-run`으로 예제 변경 7줄과 마스킹 결과를 바로 확인할 수 있습니다.

### OpenAI 키 설정

새로운 초안을 생성할 때만 [OpenAI API 키](https://platform.openai.com/api-keys)가 필요합니다. 현재 셸에 맞는 명령 **하나**를 사용하세요. 입력한 키는 화면에 표시되지 않습니다.

```bash
# macOS · zsh
read -s "AI_API_KEY?OpenAI API key: " && export AI_API_KEY
```

```bash
# Bash
read -rs -p "OpenAI API key: " AI_API_KEY && export AI_API_KEY
```

작업 후 `unset AI_API_KEY`로 지웁니다. 키는 파일, 채팅, Git 기록에 남기지 마세요.

### 다른 저장소에서 사용하기

가상환경을 활성화한 상태에서 스크립트의 절대 경로를 저장한 뒤 분석할 프로젝트의 루트로 이동합니다. 먼저 미리보기로 전송 범위를 확인하세요.

```bash
GEN="$PWD/main.py"
cd /path/to/another-repository
python "$GEN" both --dry-run
```

변경을 직접 검토하고 외부 전송이 가능하면 `python "$GEN" both --convention team`으로 두 초안을 생성합니다.

## 2. 명령어

| 명령 | 얻을 수 있는 결과 | 정상 생성 시 API |
| --- | --- | ---: |
| `python main.py commit` | 요약과 커밋 제목·본문 | 1회 |
| `python main.py pr` | 요약과 PR 제목·본문 | 1회 |
| `python main.py both` | 요약, 커밋, PR을 한 응답으로 생성 | 1회 |
| `python main.py both --dry-run` | 전송 대상, 제외 사유, 마스킹과 제한 결과 | 0회 |

복사할 초안은 **stdout**으로, 미리보기·경고·오류·요청 횟수는 **stderr**로 보냅니다. 프로그램은 `git status`와 `git diff`만 호출합니다. 커밋, 푸시, PR 등록은 검토 후 별도로 진행하세요.

```bash
python main.py both --why "금액 오류가 있어도 다음 거래를 저장한다"
python main.py commit --model gpt-5.4-mini --temperature 0.2 --max-tokens 800
python main.py pr --convention team --safe-mode --max-files 5 --max-lines 100
```

같은 diff에서 옵션 하나씩 바꿔 실험하고 설정을 기록할 수 있도록 생성 옵션을 CLI에 노출했습니다.

- **`--temperature`**는 표현의 다양성을 조절합니다. 기본값 0.2는 일관된 표현을 유도합니다. 값을 높이면 더 다양한 제목을 탐색할 수 있습니다.
- **`--max-tokens`**는 생성 토큰의 상한입니다. 기본값은 800이며, 너무 낮으면 PR의 기대 결과까지 쓰기 전에 JSON이 잘릴 수 있습니다. 입력과 출력은 모델의 컨텍스트 창을 공유합니다. 미리보기에서 빠진 diff는 출력 한도를 늘려도 되살릴 수 없습니다.

[생성 옵션과 설계 결합도](docs/review.md#temperature와-표현의-일관성) · [입력 누락과 출력 절단 구별하기](docs/review.md#max-tokens와-컨텍스트) · [실제 커밋과 PR의 stdout](docs/evidence.md#저장한-stdout-원문)

<details>
<summary><strong>옵션 전체 보기</strong> · 기본값과 입력 범위</summary>

| 옵션 | 기본값 | 설명 |
| --- | --- | --- |
| `--why` | 없음 | 변경 이유를 데이터로 전달 |
| `--model`, `-model` | `gpt-5.4-mini` | `gpt-5.4-nano`도 지원 |
| `--temperature`, `-temperature` | 0.2 | 0~2 사이의 무작위성. 낮추면 일관된 표현을 유도 |
| `--max-tokens`, `-max-tokens` | 800 | 출력 한도 1~128,000토큰. 너무 작으면 JSON이 잘릴 수 있음 |
| `--convention` | `default` | `team` 선택 시 팀 제목 규칙 검사 |
| `--safe-mode`, `-safe-mode` | 켜짐 | 개인정보 마스킹과 파일·줄 제한 |
| `--no-safe-mode` | 꺼짐 | 추가 보호 해제. 합성 데이터 실험에만 권장 |
| `--max-files`, `--max-lines` | 10, 200 | 안전 모드에서 허용할 파일 수와 전체 줄 수. 양의 정수 |
| `--dry-run` | 꺼짐 | 전송 없이 분석 범위만 확인 |

`python main.py --help`에서도 확인할 수 있습니다.

</details>

<details>
<summary><strong>출력 보기</strong> · 미리보기 실측과 both 형식 예시</summary>

B2-1에서 `both --dry-run`을 실행한 결과 일부입니다. [전체 화면](docs/screenshots/scope.png)

```text
선택 범위 · 스테이징
분석 대상 · 'README.md', 'budget_app/models.py', 'tests/test_cli.py'
파일 3/3개 · 전체 46/46줄 · 마스킹 0건 · 요청 본문 4309자
API 요청 시도 0회
```

아래는 `both`의 **형식 예시**입니다. `commit`은 요약과 커밋 구역만, `pr`은 요약과 PR 두 구역만 출력합니다.

```text
변경 요약
CSV 금액 변환 오류 처리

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

</details>

## 3. 분석 범위와 안전 정책

**다음 커밋에 들어갈 변경을 우선합니다.** `pr`도 같은 로컬 변경을 설명합니다. 이미 커밋한 브랜치 전체는 분석하지 않습니다.

| Git 상태 | 선택 기준 |
| --- | --- |
| 스테이징한 변경이 있음 | `git diff --cached`만 읽습니다. 같은 파일에서 나중에 수정한 부분도 제외합니다. |
| 스테이징한 변경이 없음 | `git diff`로 추적 파일의 작업 중 변경을 읽습니다. |
| 미추적 파일 | 이름만 표시합니다. 포함하려면 검토 후 직접 `git add -- <파일>`을 실행합니다. |
| 분석 가능한 변경이 없음 | 이유를 안내하고 키 검사나 요청 없이 종료합니다. |
| 저장소 밖, 하위 폴더, 병합 충돌 | 저장소 루트나 충돌을 확인하도록 안내하고 오류로 종료합니다. |

| 보호 항목 | 안전 모드 ON | 안전 모드 OFF |
| --- | --- | --- |
| `.env*`, 개인키·인증서, 자격증명 파일, 바이너리 | 제외 | 제외 |
| 알려진 키 형태·Bearer 토큰·비밀번호 | 마스킹 | 마스킹 |
| 이메일·전화번호 | 마스킹 | 유지될 수 있음 |
| 파일·줄 기본 한도 | 10파일 · 전체 200줄 | 적용 안 함 |
| 지시문과 JSON을 포함한 요청 본문 | 최대 24,000자 | 최대 24,000자 |

경로, 추가·삭제·문맥 행과 변경 이유를 검사합니다. 제한에 걸리면 들어가는 줄까지만 전송하고 부분 요약임을 알립니다. 마스킹 수는 전송 본문에 들어간 `[가림]` 수입니다.

> [!IMPORTANT]
> 정규식은 새로운 비밀 형식이나 여러 줄로 나뉜 값을 놓칠 수 있습니다. 전송 전에 원본 diff를 직접 확인하세요. 실제 생성에는 [모델별 토큰 요금](https://openai.com/api/pricing/)이 적용될 수 있습니다. 글자 수와 토큰 수는 다릅니다.

## 4. 팀 컨벤션

[Codyssey_Mission_B2-1의 같은 변경](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3/files)을 두 규칙으로 실행했습니다.

| 규칙 | 실제 커밋 제목 |
| --- | --- |
| [기본 규칙](docs/drafts/commit-default.txt) | 금액 자릿수 초과 행 건너뛰기 |
| [팀 규칙](docs/drafts/commit-team.txt) | **fix:** 금액 자릿수 제한 오류 처리 |

`team`은 `feat: `, `fix: `, `docs: ` 중 하나와 스코프 없는 한국어 제목을 요구합니다. 두 모드 모두 커밋은 50자 권장·최대 72자, PR은 최대 80자입니다. 초과하면 접두사와 말줄임표(`…`)를 포함해 한도 안으로 줄입니다. PR 본문에는 **Why → What → How to Test** 순서로 불릿을 붙입니다. How to Test의 각 항목에는 `조건 → 기대 결과`가 필요합니다.

<details>
<summary>규칙을 정한 근거 · 커밋 10건과 PR 2건</summary>

[기준 커밋 affdb1b](https://github.com/Cerhovah/Codyssey_Mission_B2-1/commit/affdb1b27321f4de8dbd170bf51c6b9709ae38c3)까지 최근 커밋 10건은 `feat:` 5건, `docs:` 4건, `fix:` 1건이었습니다. 모두 스코프 없이 한국어로 짧게 서술했습니다.

[기존 PR #1](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/1)과 [#2](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/2)는 모두 `docs:`로 시작했습니다. 한국어 존댓말로 범위와 검증 결과를 설명했고 체크박스는 없었습니다. 기본 브랜치에서 PR 템플릿은 발견되지 않았습니다.

PR에도 접두사 세 종류를 허용하는 규칙은 커밋 관행을 확장한 제안입니다. 체크박스는 강제하지 않으며, 제목 길이와 PR 헤더 순서는 과제 형식을 따릅니다.

</details>

## 5. 코드 읽는 순서

| 순서 | 파일 | 핵심 역할 |
| --- | --- | --- |
| 01 | [main.py](main.py) | 옵션을 읽고 키 없이 종료할 상황을 판별합니다. |
| 02 | [changes.py](changes.py) | NUL 문자로 경로를 구분하고 상태 두 칸으로 입력 범위를 고릅니다. |
| 03 | [safety.py](safety.py) | 보호 파일을 제외하고 가린 뒤 전송 크기를 제한합니다. |
| 04 | [api.py](api.py) | 지시문과 데이터를 분리해 HTTPS로 보내고 응답 JSON을 읽습니다. |
| 05 | [drafts.py](drafts.py) | 제목과 불릿을 검사하고 복사할 문자열을 조립합니다. |

프롬프트는 diff와 변경 이유에서 어떤 내용을 뽑을지 지시하고, JSON 스키마는 필드와 자료형을 정합니다. 파이썬은 각 값이 유효한지 확인한 뒤 제목과 불릿을 조립합니다. 이렇게 분리하면 Git 수집 방식은 그대로 두고 팀 규칙을 바꾸거나, API를 호출하지 않고도 잘못된 응답을 테스트할 수 있습니다. [자동 재생성 대신 후처리를 선택한 이유](docs/review.md#자동-재생성-대신-후처리를-선택한-이유)를 정확도·제어성·효율성으로 나눠 설명했습니다.

<details>
<summary>REST 요청과 오류 처리</summary>

[Chat Completions API](https://developers.openai.com/api/reference/resources/chat/subresources/completions/methods/create/)에 Bearer 인증으로 한 번 요청합니다. [GPT-5.4 mini](https://developers.openai.com/api/docs/models/gpt-5.4-mini)와 [nano](https://developers.openai.com/api/docs/models/gpt-5.4-nano)에서 `reasoning_effort`는 `none`, 출력 한도는 `max_completion_tokens`로 보냅니다. 30초 타임아웃을 적용하고 자동 재시도하지 않습니다.

[JSON 스키마](https://developers.openai.com/api/docs/guides/structured-outputs)는 필요한 필드를 지정하고 파이썬은 빈 제목, 누락된 불릿, 잘린 응답을 검사합니다. 최종 사실관계는 사람이 검토합니다.

### 종료 코드와 오류 예시

| 상황 | stderr 메시지 또는 확인 사항 | 종료 코드 | API 시도 |
| --- | --- | ---: | ---: |
| 변경 없음 | `변경 사항이 없습니다` · 키 검사 없이 정상 종료 | 0 | 0회 |
| 미리보기 또는 분석 대상 없음 | 선택 범위와 제외 사유 확인 | 0 | 0회 |
| 초안 생성 성공 | stdout에 완성된 초안 출력 | 0 | 1회 |
| 분석할 변경이 있고 키가 없는 일반 실행 | `오류 · 환경변수 AI_API_KEY에 OpenAI API 키를 설정하세요.` | 1 | 0회 |
| Git 오류 또는 요청 준비 실패 | 저장소 루트·충돌·변경 이유 길이 확인 | 1 | 0회 |
| HTTP 오류 | 401 인증, 403 권한, 429 요청 한도, 5xx 서버 상태 확인 | 1 | 1회 |
| 네트워크 오류 | `API 연결 실패` 또는 `API 요청 시간 초과` | 1 | 1회 |
| 잘린 응답 또는 초안 검증 실패 | `출력이 잘렸습니다. --max-tokens를 늘리세요.` 또는 필드 오류 | 1 | 1회 |
| 잘못된 옵션 | 예를 들어 `--temperature 2.1`은 허용 범위 초과 | 2 | 0회 |

실패하면 stdout은 비어 있습니다. 실행 직후 `echo $?`로 종료 코드를 확인하세요.

</details>

## 6. 검증과 제출 자료

```bash
python -m unittest discover -q
python -m unittest tests.test_safety.SafetyTests.test_synthetic_comparison
```

| 확인 항목 | 결과 |
| --- | --- |
| [Swift 시연 검사](tests/DemoTests.swift) | `./Demo.command --check`로 5초 전환, 일시정지와 재개, 이동, 종료, 다시 보기, 8단계 출력 확인 |
| [자동 테스트](docs/evidence.md#생성-옵션과-응답-검증) | Python 3.12.13에서 39개 통과 · 실패 0개 |
| [실제 API 출력](docs/drafts) | 커밋 2건 · PR 1건. `both`는 모의 응답과 미리보기로 확인 |
| [이전 미션 PR #3](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3) | CSV 오류 수정 · 테스트 59개와 실행 시나리오 8개 통과 |
| [안전 모드 실험](docs/evidence.md#3-안전-모드-비교) | 합성 360줄 중 ON 200줄, OFF 360줄 포함 · 두 모드 모두 가짜 토큰 0개 잔존 |

최초 PR은 키가 없어 직접 작성했습니다. 이후 동일한 변경에서 실제 초안을 얻어 AI가 제안한 정상 CSV 검사를 실행하고 결과를 PR에 추가했습니다. [작성 시점과 최종 PR 비교](docs/evidence.md)에 과정을 기록했습니다.

[터미널 기록과 검증 화면 8장](docs/terminal.md) · [코드 해설과 동료 평가 10문답](docs/review.md)
