# 한 줄을 고치면 AI가 설명을 써 줍니다

저장소 루트에서 `./Demo.command`를 실행합니다. 처음에는 **핵심 시연 창 하나**만 열립니다.

## 첫 창에서 직접 비교하기

**한 줄 수정 → API 키 입력 → 수동 연결 → A 생성**을 누르세요. 실습 사본의 `main.py`에서 AI가 읽을 코드의 기본 한도가 200줄에서 100줄로 바뀝니다. 오른쪽에서 커밋과 PR을 확인하세요.

- **온도 0.9 → B 생성**으로 같은 변경을 다른 표현으로 썼는지 봅니다.
- **한도 250 → B 생성**으로 온도를 원래 값으로 돌리고 답변 분량만 제한합니다.

A는 왼쪽에 남습니다. 결과가 비슷할 수도 있습니다. 답변이 끊기면 오류가 표시됩니다. 기본값 800으로 다시 시도할 수 있습니다.

## 시연 목록에서 순서대로 확인하기

상단 **시연 목록**을 누르세요. 별도 Git 사본으로 같은 한 줄을 다시 보여 줍니다. **다음**으로 이동하거나 왼쪽 번호를 선택하세요. 06~09는 **AI 실행**을 누를 때만 한 번씩 유료 요청합니다. 돌아가면 이번 실행에서 받은 결과를 다시 볼 수 있습니다.

![시연 목록의 명령어와 실제 변경 전후](swift-commands.png)

| 순서 | 실행하는 명령 | 확인할 결과 |
| --- | --- | --- |
| 01 | `python3 main.py commit` | 변경 사항이 없습니다. 요청 0회 |
| 02 | 자동 수정 후 `git diff -U0 -- main.py` | 빨간 200과 초록 100 |
| 03 | `git status --short` | `M main.py` 한 개 |
| 04 | `python3 main.py both --dry-run --why 'demo@example.invalid API_KEY=EXAMPLE'` | 예시 이메일과 키 두 곳이 가려짐 |
| 05 | `env -u AI_API_KEY python3 main.py commit` | 키 누락 오류와 요청 0회. **API 오류 검사**는 모의 인증·연결 오류 확인 |
| 06 | `python3 main.py commit` | 제목 한 줄과 핵심 변경 |
| 07 | `python3 main.py pr --temperature 0.2 --max-tokens 800` | 제목과 Why, What, How to Test에 각각 한 개 이상의 불릿 |
| 08 | `python3 main.py pr --temperature 0.9 --max-tokens 800` | 07과 표현 비교 |
| 09 | `python3 main.py pr --temperature 0.2 --max-tokens 250` | 07과 길이 비교 또는 잘림 오류 |
| 10 | `python3 -m unittest tests.test_drafts -v` | 커밋 제목 최대 72자, PR 제목 최대 80자와 필수 항목 검사 |
| 11 | `python3 main.py --help` | 실제 기본값 100과 AI 설명 대조 |

![가려진 입력과 실제 전송 전 점검 결과](swift-flow.png)

앱을 실행한 터미널에도 명령과 결과가 나옵니다. **폴더 이동 명령 복사**로 다른 터미널에서 실습 폴더로 이동할 수 있습니다. 01의 결과는 수정 전 기록입니다. 02 이후에는 이미 수정한 상태입니다. 앱에서 입력한 키는 다른 터미널에 전달되지 않습니다. [터미널 키 설정](../README.md#openai-키-설정) 후 생성 명령을 다시 실행하면 비용이 추가됩니다.

[평가 18문항](review.md) · [실제 PR #3](https://github.com/Cerhovah/Codyssey_Mission_B2-1/pull/3) · [보너스 증빙](evidence.md)
