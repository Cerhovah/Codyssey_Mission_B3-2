# 검증 기록과 보너스 증빙

[사용법](../README.md) · [코드 해설과 10문답](review.md) · [실제 PR #3](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3)

| 평가 항목 | 확인한 결과 | 확인하지 못한 부분 |
| --- | --- | --- |
| 기본 기능 | Python 3.12.13, Git 2.53.0에서 자동 테스트 36개 통과, 실패 0개 | OpenAI 실제 응답 |
| 보너스 ① 이전 미션 | 실제 오류 재현, 수정, 새 브랜치, 원격 커밋과 PR 등록, 원격 복제 후 재검사 | 커밋 전 생성기 응답으로 작성한 초안과 최종본 비교 |
| 보너스 ② 팀 컨벤션 | 최근 커밋 10건과 PR 2건 조사, 프롬프트와 제목 검증, 같은 입력 확인 | 기본·팀 규칙의 실제 모델 출력 비교 |
| 보너스 ③ 안전 모드 | 합성 파일 12개로 모의 전송 직전 ON/OFF 비교 | 과제 요구 범위의 모의 검증 완료 |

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

### 커밋 전 생성기 실행 기록

B2-1 루트에서 A의 `main.py`를 절대 경로로 호출했습니다. 세 실행 모두 모델 설정 `gpt-5.4-mini`, temperature 0.2, 한도 800토큰, 안전 모드 ON, 동일한 스테이징 3파일·46줄이었습니다. **실제 호출된 모델은 없습니다.** 키 검사에서 종료했으며 생성기 stdout은 세 번 모두 0바이트였습니다.

| 명령 | 요청 본문 크기 | API 시도 | 종료 코드 |
| --- | ---: | ---: | ---: |
| `both --dry-run` | 4,309자 | 0 | 0 |
| `commit --convention team --safe-mode` | 4,012자 | 0 | 1 |
| `pr --convention team --safe-mode` | 4,134자 | 0 | 1 |
| `commit --convention default --safe-mode` | 3,976자 | 0 | 1 |

아래 초안은 **Codex가 변경을 읽고 커밋 전에 직접 작성해 작업 트리 밖에 보관한 문안**입니다. CLI 실호출 증빙은 미완료입니다.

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
<summary>원격에 등록한 최종 커밋과 PR 전문</summary>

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
- `python3.12 scripts/verify.py`로 전체 검사를 실행합니다. Python 3.12.13에서 단위 테스트 59개와 실행 시나리오 8개가 모두 통과했습니다.
```

</details>

### 직접 작성한 초안을 검토하고 수정한 7가지

1. 제목의 ‘긴 금액’을 ‘정수 변환 한도’로 구체화해 실패 기준을 드러냈습니다.
2. 제목에 ‘해당 행만 건너뛰기’를 넣어 나머지 거래가 처리됨을 알렸습니다.
3. 중단 원인에 `int()`와 `ValueError`를 명시해 숫자 형식 자체가 맞아도 실패하는 이유를 설명했습니다.
4. Why에 4,300자리 한도와 5,000자리 입력, 변경 전 종료 코드 1을 추가해 실험 조건을 남겼습니다.
5. What에 `parse_amount`와 `ValidationError`를 명시해 기존 CSV의 행별 처리를 재사용하는 범위를 밝혔습니다.
6. 한도가 설정되지 않은 환경에서 회귀 검사가 생략될 수 있음을 적어 결과 해석을 도왔습니다.
7. 막연한 테스트 지시를 실제 명령과 저장 번호·금액, 전체 검증 결과로 바꿔 다른 사람이 재현할 수 있게 했습니다.

## 2. 팀 컨벤션

[README의 표본과 적용 규칙](../README.md#4-팀-컨벤션)을 참고하세요. 변경 전과 같은 Git 트리를 별도 작업 폴더에 재현하고 두 요청의 사용자 메시지와 모델 설정이 같은지 비교했습니다. 제목에 대한 지시만 바뀌었습니다.

| 항목 | default | team |
| --- | --- | --- |
| 실제로 조립한 지시 | 제목은 접두사 없이 간결한 한국어로 써라. | 제목은 모두 feat: / fix: / docs: 중 하나로 시작하고 스코프 없이 한국어로 간결하게 써라. |
| 프로그램의 검증 | 한 줄, 빈 값 금지, 최대 길이 | 기본 검사와 함께 접두사 및 한글 확인 |
| 실제 생성된 제목 | 없음 · 키 미설정 | 없음 · 키 미설정 |

`tests.test_cli.RequestTests.test_team_prompt_same_input`은 같은 데이터에 지시만 달라지는지 검사합니다. `tests.test_drafts.DraftTests.test_team_prefix_included_in_limit`은 스코프가 붙거나 한글이 빠진 팀 제목을 거절하는지 검사합니다.

### 키를 준비한 뒤 같은 입력으로 다시 실행하기

아래는 **사후 재현** 절차입니다. PR을 등록한 뒤에 얻은 결과는 당시 커밋 전 생성 기록과 구분해 보관해야 합니다. [키 설정](../README.md#openai-키-설정)을 마친 뒤 A 루트에서 새 임시 복제본을 준비합니다. 정상 성공 시 유료 API 요청이 총 3회 발생합니다.

```bash
source .venv/bin/activate
GEN="$PWD/main.py"
WORK="$(mktemp -d)"
git clone https://github.com/Cerhovah/Codyssey_Mission_B2-1.git "$WORK/mission"
cd "$WORK/mission"
git switch --detach affdb1b27321f4de8dbd170bf51c6b9709ae38c3
git restore --source=a9a0fd66b4b1620d231297985fa7c677525cf270 --staged --worktree -- README.md budget_app/models.py tests/test_cli.py
git write-tree
python "$GEN" both --dry-run
```

트리 ID가 위 기록과 같고 3파일·46줄로 표시되면 다음을 실행합니다. 출력 파일은 복제본 바깥에 저장됩니다.

```bash
python "$GEN" commit --convention team --safe-mode > "$WORK/commit-team.txt"
python "$GEN" pr --convention team --safe-mode > "$WORK/pr-team.txt"
python "$GEN" commit --convention default --safe-mode > "$WORK/commit-default.txt"
unset AI_API_KEY
echo "$WORK"
```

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
- 정상 응답을 모의한 테스트에서 `commit`, `pr`, `both`는 실행당 1회씩 요청했습니다. 인증·한도·서버·네트워크 오류도 재시도 없이 1회였습니다. 실제 모델 응답의 정확도와 비용은 측정하지 않았습니다.
