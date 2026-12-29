"""AI가 준 값을 검증하고 복사할 텍스트만 조립한다."""

import re
import unicodedata


def clean(value):
    if not isinstance(value, str):
        raise ValueError("응답 필드의 문자열 형식이 잘못되었습니다.")
    text = "".join(" " if unicodedata.category(c).startswith("C") else c for c in value)
    text = " ".join(text.split())
    if not text:
        raise ValueError("비어 있는 제목 또는 본문 항목이 있습니다.")
    return text


def title(value, maximum, team):
    text = clean(value)
    if len(text) > maximum:
        prefix = text[:maximum - 1]
        word_end = text.rfind(" ", 0, maximum)
        if word_end > len("docs: "):
            prefix = text[:word_end]
        text = prefix.rstrip() + "…"
    if team and not re.fullmatch(r"(feat|fix|docs): .*[가-힣].*", text):
        raise ValueError("팀 제목은 feat: / fix: / docs: 와 한국어 요약이 필요합니다.")
    return text


def bullets(values, section):
    if not isinstance(values, list) or not values:
        raise ValueError(f"{section}에 불릿이 필요합니다.")
    if section == "changes" and len(values) > 2:
        raise ValueError("커밋 변경점은 1~2개여야 합니다.")
    result = []
    for value in values:
        line = re.sub(r"^[-*•](?:\s+|$)", "", clean(value))
        if not line:
            raise ValueError(f"{section}에 빈 불릿이 있습니다.")
        if section == "how_to_test":
            condition, _, expected = line.partition("→")
            if not condition.strip() or not expected.strip():
                raise ValueError("How to Test는 '조건 → 기대 결과' 형식으로 작성해야 합니다.")
        result.append("- " + line)
    return "\n".join(result)


def render(draft, command, team):
    # 전부 검증한 뒤 한꺼번에 출력해야 실패한 응답의 앞부분이 남지 않는다.
    try:
        sections = ["변경 요약\n" + clean(draft["summary"])]
        if command in ("commit", "both"):
            commit = draft["commit"]
            heading = title(commit["title"], 72, team)
            body = bullets(commit["changes"], "changes")
            sections.append(f"Commit Message\n{heading}\n\n{body}")
        if command in ("pr", "both"):
            pr = draft["pr"]
            sections.append("PR Title\n" + title(pr["title"], 80, team))
            parts = []
            for key, name in (("why", "Why"), ("what", "What"), ("how_to_test", "How to Test")):
                parts.append(f"## {name}\n" + bullets(pr[key], key))
            sections.append("PR Body\n" + "\n\n".join(parts))
        return "\n\n--------------------\n\n".join(sections)
    except (TypeError, KeyError):
        raise ValueError("필수 응답 필드가 없거나 형식이 잘못되었습니다.") from None
