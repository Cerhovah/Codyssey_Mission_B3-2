# 보너스 과제 검증 기록

> 초기 CLI 제출 시점의 기록입니다. 이후 추가한 Swift 라이브 시연과 A/B 비교 방법은 [현재 실행 안내](../README.md#swift-라이브-시연)에서 확인하세요. 아래의 저장된 초안은 파라미터 비교 결과가 아닙니다.

[README](../README.md) · [터미널 기록과 화면 8장](terminal.md) · [코드 리뷰 10문답](review.md) · [실제 PR #3](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3)

| 항목 | 확인한 결과 | 증빙 |
| --- | --- | --- |
| 필수 기능 | Python 3.12.13, Git 2.53.0 · 새 복제본에서 자동 테스트 36개 통과, 실패 0개 | [테스트 화면](screenshots/tests.png) |
| ① 이전 미션 | 오류 재현 및 수정, PR #3 등록, 테스트 59개와 실행 시나리오 8개 통과 | [수정 전후](screenshots/csv.png) · [GitHub 화면](screenshots/github-pr.png) |
| ② 팀 컨벤션 | 커밋 10건과 PR 2건 조사, 같은 변경으로 기본·팀 커밋과 팀 PR 생성 | [커밋 비교](screenshots/commit.png) · [PR 초안](drafts/pr-team.txt) |
| ③ 안전 모드 | 합성 12파일을 모의 전송 직전에 확인. 가짜 토큰이 두 모드 모두 0개 남음 | [비교 수치](#3-안전-모드-비교) |

> **생성 시점**　최초 커밋과 PR 등록 때에는 API 키가 없어 직접 작성한 초안을 사용했습니다. 이후 같은 Git 변경을 복원해 AI 출력을 얻었고, 제안된 테스트를 실행한 뒤 PR 본문을 보완했습니다. 최초 커밋 메시지를 AI 초안에서 작성했다는 증빙은 없습니다.

## 1. 이전 미션의 실제 PR

### 선정 근거

개인 계정 `Cerhovah`가 소유한 `Codyssey_Mission_*` 저장소 13개 중 GitHub에 크기가 0으로 표시된 6개를 우선 제외하고 7개 후보의 파일 구성을 확인했습니다.

| 후보 | 비교한 내용 |
| --- | --- |
| B1-1, N01 | 추적 파일에서 Python 코드를 찾지 못했습니다. |
| B6-1, B7-1 | SQLite 자료와 발표 도구, 또는 여러 서버 구성요소가 포함되어 있습니다. |
| N02, N03 | 게임과 시뮬레이터를 확인했습니다. 독립된 테스트 디렉터리가 없었습니다. |
| **B2-1** | Python 표준 라이브러리 기반 가계부입니다. 임시 CSV로 오류를 재현할 수 있고 기존 테스트와 실행 검증 스크립트가 있습니다. 한국어 커밋 관행도 뚜렷합니다. |

### 원격 확인

- [PR #3](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3) · `fix/csv-amount-conversion` → `main` · 확인 당시 열림, 미병합
- [기준 커밋 affdb1b](https://github.com/Cerhovah/Codyssey_Mission_B2-1/commit/affdb1b27321f4de8dbd170bf51c6b9709ae38c3) → [변경 커밋 a9a0fd6](https://github.com/Cerhovah/Codyssey_Mission_B2-1/commit/a9a0fd66b4b1620d231297985fa7c677525cf270)
- [변경 파일](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3/files) 3개 · `README.md`, `budget_app/models.py`, `tests/test_cli.py` · 26줄 추가, 2줄 삭제
- 커밋 전 인덱스와 원격 커밋의 Git 트리 ID가 `0db83fc9afe1b4fad164dc09631b2a7ca685c5e8`로 일치했습니다. 별도로 GitHub에서 PR 제목, 본문, 대상 브랜치와 파일 목록을 다시 조회했습니다.

### 오류 재현과 회귀 검사

테스트용 CSV는 헤더 다음에 5,000자리 금액과 1,200원 거래를 차례대로 넣었습니다. Python 3.12.13의 정수 변환 한도는 4,300자리였습니다.

| 검사 | 변경 전 | 변경 후 |
| --- | --- | --- |
| 동일 CSV 가져오기 | 종료 1, 예상하지 못한 ValueError, 정상 거래도 미저장 | 종료 0, `imported=1, skipped=1`, 2행 오류 안내, `TX-000001`에 1,200원 저장 |
| 추가한 회귀 테스트 | 기존 코드에서 실패 1개 | 통과 1개 |
| `python3.12 scripts/verify.py` | 원본 테스트 58개, 실행 시나리오 8개 통과 | 테스트 59개, 실행 시나리오 8개 통과. 원격 브랜치를 새로 복제한 뒤에도 동일 |

회귀 테스트는 실행 환경의 변환 한도보다 한 자리 긴 값을 생성합니다. 한도가 없거나 CSV 필드 제한 때문에 그 길이를 사용할 수 없으면 건너뜁니다.

```bash
git clone --branch fix/csv-amount-conversion https://github.com/Cerhovah/Codyssey_Mission_B2-1.git
cd Codyssey_Mission_B2-1
python3.12 -m unittest tests.test_cli.RoundTripScenario.test_import_skips_amount_over_digit_limit
python3.12 scripts/verify.py
```

정상 거래만 있는 CSV도 검증했습니다. 수정 전후 모두 종료 0, `imported=1, skipped=0`이었고 `TX-000001`에 1,200원이 저장됐습니다. [비교 화면](screenshots/csv.png)과 [전체 검사](screenshots/regression.png)를 참조하세요.

### AI 초안과 최종 PR을 비교한 7가지

[저장한 팀 PR 초안](drafts/pr-team.txt)과 [GitHub 최종 본문](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3)을 대조했습니다. 1~5번과 7번은 최초 등록본에도 있던 차이입니다. 6번은 AI 초안을 검토한 뒤 실제로 추가한 내용입니다.

1. 초안의 ‘금액 자릿수 초과’에 CSV와 정수 변환 한도를 명시해 어떤 작업에서 생기는 문제인지 좁혔습니다.
2. Why에서 문서 정리 필요성 대신 5,000자리 값 뒤의 정상 거래도 저장되지 않는 실제 영향을 설명했습니다.
3. 한도 4,300자리와 변경 전 종료 코드 1을 적어 재현 조건을 구체화했습니다.
4. ‘별도 오류로 처리’라는 표현에 `parse_amount`, `ValueError`, `ValidationError`를 명시해 기존 행별 처리와 연결했습니다.
5. 한도 초과 시나리오에 테스트 명령과 `TX-000001`을 적어 다음 거래에 번호가 올바르게 붙는지 확인할 수 있게 했습니다.
6. 초안이 제안한 **정상 금액만 넣는 검사**를 두 버전에서 실행했습니다. ‘기대한 값’이라는 표현을 실제 CSV 행과 `imported=1, skipped=0`으로 바꿔 PR에 추가했습니다.
7. 전체 검사 명령과 통과 수를 기재하고, 환경에 따라 회귀 테스트가 생략되는 조건도 남겼습니다.

<details>
<summary>Codex에서 직접 작성한 커밋·PR 초안</summary>

```text
fix: 긴 금액 입력 오류 처리

- 정수 변환 오류를 입력 오류로 바꿉니다.
- CSV 가져오기 테스트와 설명을 추가합니다.
```

```markdown
fix: 긴 금액 입력 오류 처리

## Why
- 너무 긴 금액을 입력하면 CSV 가져오기가 중단됩니다.

## What
- 정수 변환 오류를 처리하고 문서와 테스트를 추가했습니다.

## How to Test
- 긴 금액이 포함된 CSV를 가져와 다음 거래가 저장되는지 확인합니다.
```

</details>

<details>
<summary>원격에 등록한 커밋과 최종 PR 전문</summary>

```text
fix: CSV 금액이 정수 변환 한도를 넘으면 해당 행만 건너뛰기

- parse_amount에서 정수 변환 실패를 입력 오류로 처리
- 다음 정상 거래의 번호와 금액을 검증하고 README에 동작 설명

verify: PASS (unittest 59, smoke 1, 3, 4, 5, 6, 7, 9, 10)
```

```markdown
fix: CSV 금액이 정수 변환 한도를 넘으면 해당 행만 건너뛰기

## Why

- 금액이 숫자로만 이루어져도 Python의 정수 변환 자릿수 제한을 넘으면 `int()`에서 `ValueError`가 발생합니다.
- Python 3.12.13의 기본 한도 4,300자리에서 5,000자리 금액 뒤에 1,200원 거래를 넣어 확인했습니다. 수정 전에는 종료 코드 1로 가져오기가 중단되어 정상 거래까지 누락됐습니다.

## What

- `parse_amount`에서 문자열을 정수로 변환하는 부분만 감싸고, 변환 실패를 기존 `ValidationError`로 전달합니다. CSV 가져오기는 해당 행의 번호와 이유를 표시하고 다음 행을 처리합니다.
- README에 동작을 설명하고 현재 실행 환경의 한도보다 한 자리 긴 금액으로 회귀 테스트를 추가했습니다. 정수 변환 한도가 없거나 CSV 필드 한도가 더 작으면 이 테스트를 건너뜁니다.

## How to Test

- 저장소 루트에서 `python3.12 -m unittest tests.test_cli.RoundTripScenario.test_import_skips_amount_over_digit_limit`를 실행합니다. 2행만 건너뛰고 `imported=1, skipped=1`을 출력하며, 다음 1,200원 거래가 `TX-000001`로 저장돼야 합니다.
- 정상 거래만 있는 경우도 확인했습니다. 빈 가계부에 `date,type,category,amount,memo,tags` 헤더와 `2024-01-11,expense,food,1200,,` 한 행을 가져오면 수정 전후 모두 `imported=1, skipped=0`으로 1,200원이 저장됩니다.
- `python3.12 scripts/verify.py`로 전체 검사를 실행합니다. Python 3.12.13에서 단위 테스트 59개와 실행 시나리오 8개가 모두 통과했습니다.
```

</details>

## 2. 팀 컨벤션과 실제 API 출력

[커밋 10건과 PR 2건에서 관찰한 규칙](../README.md#4-팀-컨벤션)을 적용했습니다. 세 출력은 같은 B2-1 스테이징 변경 3파일·46줄, `gpt-5.4-mini`, temperature 0.2, 최대 800토큰, 안전 모드 ON에서 얻었습니다. 요청 모델명은 실행 코드의 기본값 기준입니다. [Git 트리 확인](screenshots/scope.png)에서 변경 범위를 확인할 수 있습니다.

| 명령 | 제목 원문 | 저장한 출력 | 성공한 요청 |
| --- | --- | --- | ---: |
| `commit --convention team` | fix: 금액 자릿수 제한 오류 처리 | [478바이트](drafts/commit-team.txt) | 1회 |
| `pr --convention team` | fix: 금액 자릿수 초과 행 건너뛰기 | [1,095바이트](drafts/pr-team.txt) | 1회 |
| `commit --convention default` | 금액 자릿수 초과 행 건너뛰기 | [442바이트](drafts/commit-default.txt) | 1회 |

기본 커밋은 사용자에게 보이는 동작을 강조했고 팀 커밋은 오류 처리를 강조했습니다. 팀 제목에는 `fix: `가 붙고 스코프가 없었습니다. 두 커밋 모두 본문이 2개 불릿이고 팀 PR은 Why, What, How to Test를 순서대로 포함했습니다. 한 쌍의 출력만으로 모든 표현 차이가 규칙 때문에 생겼다고 단정할 수는 없습니다.

- **성공한 실행**은 커밋 2회와 PR 1회입니다. [.command 실행 기록](terminal.md)과 [한 번만 요청하는 코드](../api.py), 보관된 stdout 3개를 대조했습니다. 키, 인증 헤더와 전체 응답 JSON은 보관하지 않았습니다.
- 앞선 별도 실행은 출력 파일이 0바이트라 요청 여부를 알 수 없습니다. 표는 성공 건수만 다룹니다. 전체 과금 횟수나 금액은 확인하지 않았습니다.
- `both --dry-run`은 실제로 요청 0회를 확인했습니다. `both`의 생성 결과는 모의 HTTPS 응답으로 검증했습니다.
- [요청 테스트](../tests/test_cli.py)는 두 커밋 요청에서 입력이 같은지, [형식 테스트](../tests/test_drafts.py)는 팀 접두사와 한글 검증이 적용되는지 검사합니다.

![기본 커밋과 팀 커밋의 실제 출력](screenshots/commit.png)

[팀 PR 초안 전체 화면](screenshots/pr-draft.png) · [최종 PR 화면](screenshots/github-pr.png)

## 3. 안전 모드 비교

[합성 입력 테스트](../tests/test_safety.py)에서 파일 12개를 각각 30줄로 만들었습니다. 각 줄에는 가상 이메일 한 개와 가짜 토큰 한 개를 넣었습니다. 같은 Git 인덱스에서 모드만 바꾸고, `HTTPSConnection.request`를 모의 객체로 교체해 전송 직전 본문을 검사했습니다. 실제 네트워크 요청은 0회입니다.

| 안전 모드 | 포함 파일 | 포함 줄 | 마스킹 수 | 남은 가상 이메일 | 남은 가짜 토큰 |
| --- | ---: | ---: | ---: | ---: | ---: |
| ON | 7 / 12 | 200 / 360 | 400 | 0 | 0 |
| OFF | 12 / 12 | 360 / 360 | 360 | 360 | 0 |

ON은 6파일 × 30줄에 다음 파일 20줄을 더했습니다. 전송할 줄마다 이메일과 토큰을 한 번씩 가려 400건입니다. OFF에서는 토큰만 가려 360건입니다. 10파일 제한은 파일마다 한 줄만 넣은 별도 테스트에서 확인했습니다. 정규식은 모든 비밀을 탐지하지 못하므로 실제 자료를 OFF로 시험하지 마세요.

```bash
python -m unittest tests.test_safety.SafetyTests.test_synthetic_comparison
python -m unittest discover -v
```

## 4. 자동 검사 범위

- [Git·요청 테스트](../tests/test_cli.py)는 임시 저장소의 첫 커밋 전 상태, 한글과 공백, 이름 변경, 혼합 변경, 키 누락, HTTP 오류, 연결 실패, 시간 초과, 재요청 여부를 확인합니다.
- [출력 테스트](../tests/test_drafts.py)는 커밋 50·72·73자와 PR 80·81자, 잘못된 타입, 빈 필드, 거부 응답을 확인합니다.
- [안전 테스트](../tests/test_safety.py)는 이름을 바꾼 보호 파일, 경로와 각 행, 변경 이유, 전체 파일·줄 제한과 두 모드의 24,000자 상한을 확인합니다.
- 정상 응답을 모의한 테스트에서 `commit`, `pr`, `both`는 실행당 1회씩 요청했습니다. 인증·한도·서버·네트워크 오류도 재시도 없이 1회였습니다. 모델 호출 비용은 별도로 측정하지 않았습니다.

## 5. 같은 변경으로 재현하기

### 무료 검사

`ai-gitgen` 루트에서 가상환경을 활성화하고 실행합니다. [CSV 확인용 스크립트](verify_csv.py)는 B2-1의 두 버전에서 각각 임시 가계부를 만들어 결과를 비교합니다. 재현 환경은 정수 변환 한도가 4,300자리인 Python 3.12입니다.

```bash
source .venv/bin/activate
GEN="$PWD/main.py"
WORK="$(mktemp -d)"
git clone https://github.com/Cerhovah/Codyssey_Mission_B2-1.git "$WORK/mission"
git -C "$WORK/mission" switch --detach a9a0fd66b4b1620d231297985fa7c677525cf270
git -C "$WORK/mission" worktree add --detach "$WORK/baseline" affdb1b27321f4de8dbd170bf51c6b9709ae38c3
python docs/verify_csv.py "$WORK/baseline" "$WORK/mission"
cd "$WORK/baseline"
git restore --source=a9a0fd66b4b1620d231297985fa7c677525cf270 --staged --worktree -- README.md budget_app/models.py tests/test_cli.py
git write-tree
python "$GEN" both --dry-run
```

트리 ID는 `0db83fc9afe1b4fad164dc09631b2a7ca685c5e8`, 분석 범위는 3파일·46줄입니다. 테스트 후 원본 GitHub 저장소에 푸시할 필요는 없습니다.

### 선택 검사 · 실제 AI 요청

출력은 이미 [drafts](drafts)에 있습니다. 새로 비교하려면 위와 같은 터미널에서 [키를 설정](../README.md#openai-키-설정)하고 실행합니다. 정상 실행 시 유료 요청이 총 3회 발생하며 매번 문구가 달라질 수 있습니다.

```bash
python "$GEN" commit --convention team --safe-mode > "$WORK/commit-team.txt"
python "$GEN" pr --convention team --safe-mode > "$WORK/pr-team.txt"
python "$GEN" commit --convention default --safe-mode > "$WORK/commit-default.txt"
unset AI_API_KEY
echo "$WORK"
```
