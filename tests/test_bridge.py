"""Swift가 쓰는 Python 경로를 실제 Git과 모의 HTTPS 연결로 확인한다."""

import json
import os

from demo import bridge
from tests.test_cli import GitCase, answer, git, sample_draft


class BridgeTests(GitCase):
    def setUp(self):
        super().setUp()
        self.write("code.py", "limit = 100\n# open@example.invalid\n")
        self.write(".env", "not for upload")
        git("add", "-f", ".")
        self.data = bridge.preview()["data"]

    def generate(self, temp=0.2, tokens=800, live=True):
        return bridge.generate(dict(data=self.data, temperature=temp, tokens=tokens, live=live))

    def test_same_masked_snapshot_and_options(self):
        self.assertEqual(len(self.data["files"]), 1)
        self.assertIn("[가림]", str(self.data))
        self.write("code.py", "later unreviewed change")
        raw = json.loads(answer())
        raw["usage"] = {"completion_tokens": 257}
        self.response.read.return_value = json.dumps(raw).encode()
        for temp, tokens in [(0.2, 800), (0.9, 800), (0.2, 64)]:
            result = self.generate(temp, tokens)
            self.assertEqual(result["used"], 257)
            self.assertIn("fix:", result["commit"])
            self.assertIn("## How to Test", result["pr"])
            req = json.loads(self.conn.request.call_args.args[2])
            self.assertEqual(req["temperature"], temp)
            self.assertEqual(req["max_completion_tokens"], tokens)
            self.assertEqual(json.loads(req["messages"][1]["content"]), self.data)
        self.assertEqual(self.conn.request.call_count, 3)

    def test_offline_and_missing_key_do_not_send(self):
        del os.environ["AI_API_KEY"]
        self.assertFalse(self.generate(live=False)["attempted"])
        self.assertIn("잘렸습니다", self.generate(tokens=64, live=False)["error"])
        with self.assertRaisesRegex(ValueError, "AI_API_KEY"):
            self.generate()
        self.conn.request.assert_not_called()

    def test_errors_have_no_partial_output_or_retry(self):
        draft = sample_draft()
        draft["pr"]["why"] = []
        for payload in (answer(draft=draft), b'{"choices":[{"finish_reason":"length"}]}', b"bad"):
            self.response.read.return_value = payload
            result = self.generate()
            self.assertTrue(result["attempted"])
            self.assertIn("error", result)
            self.assertNotIn("commit", result)
        self.assertEqual(self.conn.request.call_count, 3)

    def test_key_not_in_result_or_request_body(self):
        draft = sample_draft()
        draft["summary"] = self.key
        self.response.read.return_value = answer(draft=draft)
        result = self.generate()
        self.assertEqual(result["summary"], "[가림]")
        self.assertNotIn(self.key, self.conn.request.call_args.args[2].decode())
