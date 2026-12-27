# 터미널 실행 기록과 검증 화면

[README](../README.md) · [보너스 증빙](evidence.md) · [평가 대비 10문답](review.md)

2026년 12월 27일 한국 시간 기준입니다. 사용한 명령, 자동으로 실행된 작업, 다시 검증한 결과를 구분했습니다. 프로젝트와 무관한 셸 기록과 인증 정보는 포함하지 않았습니다.

## 1. 사용자가 실행한 명령

VS Code 통합 터미널의 저장 기록에서 다음 세 항목을 확인했습니다. 개인 홈 경로는 `~`로 통일했습니다. 저장 기록은 명령별 실행 횟수나 당시 화면 전체를 보존하지 않습니다.

```zsh
source ~/ai-gitgen/.venv/bin/activate
~/codyssey-review/publish.command
~/codyssey-review/verify-api.command
```

| 명령 | 수행한 작업 | 확인한 근거 |
| --- | --- | --- |
| `source` | Python 가상환경 활성화 | 해당 환경의 Python 3.12.13으로 실행 |
| `publish.command` | 계정·비공개 여부 확인, 브랜치 업로드, 재복제 검사 | GitHub의 `Cerhovah/ai-gitgen` · `PRIVATE` · `main` · 최초 제출본 [0081844](https://github.com/Cerhovah/ai-gitgen/commit/0081844dd392d0b9d64c39820e658ec084e0bbae) |
| `verify-api.command` | B2-1의 기준 커밋과 스테이징 트리 확인, 미리보기, 초안 세 개 저장 | [팀 커밋](drafts/commit-team.txt) · [팀 PR](drafts/pr-team.txt) · [기본 커밋](drafts/commit-default.txt) |

두 `.command` 파일은 제출 당시 이 Mac에서만 사용한 도우미입니다. 재현할 때는 [독립 실행 절차](evidence.md#5-같은-변경으로-재현하기)를 사용하세요. 최초 업로드를 반복할 필요는 없습니다.

### 작업 순서

| 시각 | 기록 |
| --- | --- |
| 07:35~07:36 | B2-1에서 키 없이 세 명령을 실행했습니다. 각 요청 0회, 종료 1이었습니다. 직접 작성한 문안으로 커밋과 PR #3을 등록했습니다. |
| 10:41 | GitHub에 비공개 제출 저장소가 생성됐습니다. 초기 브랜치는 `main`, `feature/git-drafts`, `test/git-and-safety`, `docs/mission-guide`였습니다. |
| 10:53:23 | 앞선 실행 폴더에 빈 `commit-team.txt`만 남았습니다. 원인과 요청 여부를 확인할 수 없어 성공 횟수에 넣지 않았습니다. |
| 10:53:39~10:53:45 | 다음 실행에서 팀 커밋, 팀 PR, 기본 커밋 출력이 차례로 저장됐습니다. 파일 수정 시각 기준입니다. |
| 이후 검수 | 원격 두 저장소를 다시 복제하고 테스트와 CSV 비교를 재실행했습니다. 정상 거래만 넣는 검사를 PR #3 본문에 반영했습니다. |

## 2. 검증 화면 8장

터미널은 별도 zsh 세션을 xterm.js에 연결해 캡처했습니다. ①의 명령 목록과 ④·⑤의 초안은 **저장된 자료를 다시 열어 본 화면**입니다. 나머지 터미널 명령은 검수 중 실행했습니다. ⑧은 GitHub에 열린 실제 PR 화면입니다. 캡처를 위해 API를 다시 호출하지 않았습니다.

### ① 실행 명령과 비공개 저장소

`history.txt`는 위 세 명령을 발췌한 임시 파일입니다. 아래 커밋 ID는 증빙을 추가하기 전 최초 제출본을 가리킵니다.

![명령 세 개와 GitHub의 PRIVATE 표시 및 최초 main 커밋](screenshots/commands.png)

### ② 새 복제본의 테스트와 안전 모드

`python -m unittest discover -q`에서 36개가 통과했습니다. ON과 OFF의 차이는 합성 데이터로 검증했습니다.

![테스트 36개 통과, ON 7개 파일 200줄과 OFF 12개 파일 360줄](screenshots/tests.png)

### ③ 실제 PR과 생성기 입력 비교

`git write-tree` 결과가 PR 커밋의 트리와 같습니다. 코드 추가·삭제 28줄에 문맥 18줄을 더한 46줄이 분석 대상입니다.

![Git 트리 일치와 3파일 46줄 미리보기](screenshots/scope.png)

### ④ 기본 규칙과 팀 규칙의 커밋 초안

![저장한 기본 규칙 커밋과 팀 규칙 커밋 전체 출력](screenshots/commit.png)

### ⑤ 팀 규칙의 PR 초안

두 번째 테스트 항목에서 정상 금액만 입력해 보도록 제안했습니다. ⑥에서 해당 결과를 확인할 수 있습니다.

![실제 PR 생성 결과의 제목과 Why, What, How to Test](screenshots/pr-draft.png)

### ⑥ B2-1 변경 전후 비교

[CSV 검증 코드](verify_csv.py)는 두 버전을 각각 별도 임시 가계부로 실행합니다. 첫 번째 종료 코드 1은 원래 오류를 재현한 결과입니다.

![한도 초과 거래가 섞인 CSV와 정상 거래만 있는 CSV의 처리 결과](screenshots/csv.png)

### ⑦ 이전 미션 전체 검사

![a9a0fd6에서 단위 테스트 59개와 실행 시나리오 8개 통과](screenshots/regression.png)

### ⑧ 실제 GitHub PR

[PR #3의 최신 상태 확인](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3) · [변경 파일 3개](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3/files)

![GitHub에서 열려 있는 PR과 확인한 정상 CSV 결과가 포함된 본문](screenshots/github-pr.png)
