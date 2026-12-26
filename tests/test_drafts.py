import json
import unittest

from api import parse_response
from drafts import render, title
from tests.test_cli import answer


class DraftTests(unittest.TestCase):
    def test_commit_lengths(self):
        for length in (50, 72, 73):
            text = title("가" * length, 72, False)
            self.assertEqual(len(text), min(72, length))
            self.assertEqual(text.endswith("…"), length > 72)

    def test_pr_lengths(self):
        for length in (80, 81):
            text = title("가" * length, 80, False)
            self.assertEqual(len(text), 80)
            self.assertEqual(text.endswith("…"), length == 81)

    def test_one_line_and_control(self):
        self.assertEqual(title("  a\n \x00b\t c  ", 72, False), "a b c")

    def test_word_boundary(self):
        self.assertEqual(title("기존 단어 유지 " + "가" * 80, 72, False), "기존 단어 유지…")

    def test_team_prefix_included_in_limit(self):
        self.assertEqual(len(title("fix: " + "가" * 90, 72, True)), 72)
        for text in ("refactor: 수정", "fix(cli): 수정", "fix: test", "fix:  "):
            with self.assertRaises(ValueError):
                title(text, 72, True)

    def test_missing_wrong_or_empty(self):
        for value in ("", None, 1, [], [" "], ["- "], ["valid", 1]):
            for key in ("why", "what", "how_to_test"):
                draft = parse_response(answer())
                draft["pr"][key] = value
                with self.assertRaises(ValueError):
                    render(draft, "both", False)
        for value in ("", "   ", [], None, 3, " \n\t"):
            with self.assertRaises(ValueError):
                title(value, 72, False)
        for value in (None, [], {}, {"summary": "한 줄", "commit": {}}):
            with self.assertRaises(ValueError):
                render(value, "both", False)

    def test_bad_changes(self):
        draft = parse_response(answer())
        for changes in ([], ["1", "2", "3"], [False]):
            draft["commit"]["changes"] = changes
            with self.assertRaises(ValueError):
                render(draft, "commit", False)

    def test_refusal(self):
        response = json.loads(answer())
        response["choices"][0]["message"]["refusal"] = "no"
        with self.assertRaises(ValueError):
            parse_response(json.dumps(response))

    def test_empty_test_condition_or_result(self):
        for line in ("긴 금액 → ", "→ 정상 처리"):
            draft = parse_response(answer())
            draft["pr"]["how_to_test"] = [line]
            with self.assertRaises(ValueError):
                render(draft, "pr", False)
