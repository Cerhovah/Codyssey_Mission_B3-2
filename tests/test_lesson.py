"""실제 Git 파일과 CLI를 사용한다. 유료 요청의 응답만 단위 테스트에서 격리한다."""

import json
import os
from pathlib import Path

from demo.lesson import FILE, handle
from tests.test_cli import GitCase, answer, git, sample_draft

SOURCE = (Path(__file__).resolve().parents[1] / FILE).read_text(encoding="utf-8")


class LessonTests(GitCase):
    def setUp(self):
        super().setUp()
        FILE.parent.mkdir()
        FILE.write_text(SOURCE)
        git("add", ".")
        git("commit", "-qm", "원래 배송비")
        self.start = handle({"action": "open"})
        self.req = dict(before=self.start["before"], current=self.start["current"], temperature=0.2, tokens=800)
        changed = self.run_step("save", amount=19000 if self.req["current"] == 20000 else 20000)
        self.req.update(current=changed["current"], content=changed["content"])

    def run_step(self, action, **values):
        return handle({**self.req, "action": action, **values})

    def test_real_file_and_masked_context(self):
        self.assertIn("변경 사항이 없습니다", self.start["log"])
        self.write("unrelated.py", "unrelated")
        git("add", "unrelated.py")
        preview = self.run_step("preview")
        self.assertIn("+무료배송_기준", preview["diff"])
        self.assertIn("shop@example.invalid", preview["diff"])
        self.assertEqual(preview["content"].count("[가림]"), 2)
        for value in ("shop@", "<예시>", "unrelated", self.key):
            self.assertNotIn(value, preview["content"])
        self.assertEqual(preview["attempts"], 0)

    def test_commit_pr_and_same_data(self):
        for command, temp, tokens in (("commit", 0.2, 800), ("pr", 0.2, 800),
                                      ("pr", 0.9, 800), ("pr", 0.2, 250)):
            self.response.read.return_value = answer(command)
            result = self.run_step(command, temperature=temp, tokens=tokens)
            self.assertEqual(result["attempts"], 1)
            self.assertNotIn("error", result)
            self.assertIn("Commit Message" if command == "commit" else "PR Body", result["log"])
            sent = json.loads(self.conn.request.call_args.args[2])
            self.assertEqual(sent["messages"][1]["content"], self.req["content"])
            self.assertEqual((sent["temperature"], sent["max_completion_tokens"]), (temp, tokens))
        self.assertEqual(self.conn.request.call_count, 4)

    def test_no_fallback_or_retry(self):
        self.response.status = 401
        result = self.run_step("commit")
        self.assertIn("인증 실패", result["error"])
        self.assertNotIn("commit", result)
        self.response.status = 200
        self.response.read.return_value = b'{"choices":[{"finish_reason":"length"}]}'
        truncated = self.run_step("pr", tokens=64)
        self.assertIn("잘렸습니다", truncated["error"])
        self.assertNotIn("body", truncated)
        bad = sample_draft()
        bad["pr"]["why"] = []
        self.response.read.return_value = answer(draft=bad)
        self.assertIn("error", self.run_step("pr"))
        self.assertEqual(self.conn.request.call_count, 3)

    def test_auth_probe_contains_no_code_or_key(self):
        self.response.status = 401
        result = self.run_step("probe")
        self.assertIn("인증 실패", result["probe"])
        _, _, body, headers = self.conn.request.call_args.args
        self.assertEqual(body, b"{}")
        self.assertNotIn(self.key, str(headers))
        self.assertEqual(result["attempts"], 1)

    def test_review_and_restore(self):
        review = self.run_step("review")
        self.assertIn("AI_API_KEY", review["missing"])
        self.assertEqual(os.environ["AI_API_KEY"], self.key)
        self.assertTrue(review["checks"][0].endswith("배송비 0원"))
        self.assertTrue(review["checks"][1].endswith("배송비 3,000원"))
        self.assertTrue(review["checks"][2].endswith("배송비 0원"))
        self.assertIn("변경 사항이 없습니다", self.run_step("save", amount=self.req["before"])["log"])
        self.assertEqual(FILE.read_text(), SOURCE)
        self.conn.request.assert_not_called()

    def test_external_edit_blocks_send_and_save(self):
        self.assertIn("error", self.run_step("commit", content="old"))
        edited = FILE.read_text().replace(str(self.req["current"]), "17000")
        FILE.write_text(edited)
        for action in ("pr", "save"):
            self.assertIn("error", self.run_step(action, amount=18000))
        self.assertEqual(FILE.read_text(), edited)
        git("add", str(FILE))
        self.assertIn("error", self.run_step("open"))
        self.conn.request.assert_not_called()
