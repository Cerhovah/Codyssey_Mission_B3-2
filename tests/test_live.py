"""Exercise the same entry point as the desktop app with a fake network only."""
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from demo.live import EXAMPLE, handle
from tests.test_cli import answer, git


class LiveTests(unittest.TestCase):
    def setUp(self):
        self.req = dict(source="lab", action="preview", command="both", convention="team",
                        code=EXAMPLE.replace("timeout=30", "timeout=60"))
        self.a = {"temperature": 0.2, "tokens": 800}
        key = patch.dict(os.environ, AI_API_KEY="example-only", GIT_CONFIG_GLOBAL=os.devnull)
        key.start()
        self.addCleanup(key.stop)
        mock = patch("api.send", return_value=answer())
        self.send = mock.start()
        self.addCleanup(mock.stop)

    def generate(self, *configs):
        info = handle(self.req)
        return handle(dict(self.req, action='generate', configs=list(configs), fingerprint=info['fingerprint']))

    def test_lab_edit_and_restore(self):
        cwd = Path.cwd()
        self.assertEqual(handle(dict(self.req, code=EXAMPLE))['changed'], 0)
        self.req["code"] += '\n# demo@example.invalid example-only'
        preview = handle(self.req)
        self.assertNotIn('demo@example.invalid', str(preview))
        self.assertNotIn('example-only', str(preview))
        self.assertIn('timeout=60', str(preview['files']))
        self.assertEqual(Path.cwd(), cwd)
        self.send.assert_not_called()

    def test_lab_stage_then_continue_editing(self):
        self.req.update(stage=self.req["code"], code=EXAMPLE.replace("timeout=30", "timeout=90"))
        info = handle(self.req)
        self.assertTrue(info["staged"] and info["unstaged"])
        self.assertIn("timeout=60", str(info["files"]))
        self.assertNotIn("timeout=90", str(info["files"]))
        self.send.assert_not_called()

    def test_modes(self):
        for mode in ['both','commit','pr']:
            self.req['command'] = mode
            self.send.return_value = answer(mode)
            run = self.generate(self.a)['runs'][0]
            self.assertEqual('PR Body' in run['text'], mode != 'commit')
            self.assertEqual('Commit Message' in run['text'], mode != 'pr')
            self.assertEqual(run['chars'], len(run['text']))
            self.assertNotIn('tokens', run)
        self.assertEqual(self.send.call_count, 3)

    def test_pair_changes_exactly_one_parameter(self):
        for field, setting, value in [('temperature','temperature',0.9), ('tokens','max_completion_tokens',250)]:
            self.send.reset_mock()
            result = self.generate(self.a, dict(self.a, **{field:value}))
            self.assertEqual(len(result['runs']), 2)
            first, second = [json.loads(c.args[0]) for c in self.send.call_args_list]
            self.assertEqual({first.pop(setting), second.pop(setting)}, {self.a[field], value})
            self.assertEqual(first, second)

    def test_partial_failure_retains_usage_and_other_result(self):
        def fake(body, key):
            if json.loads(body)['max_completion_tokens'] == 5:
                return b'{"choices":[{"finish_reason":"length"}],"usage":{"completion_tokens":5}}'
            return answer()
        self.send.side_effect = fake
        a, b = self.generate(self.a, dict(self.a,tokens=5))['runs']
        self.assertIn('PR Title', a['text'])
        self.assertIn('잘렸습니다', b['error'])
        self.assertEqual(b['tokens'], 5)

    def test_invalid_configs_block_all_requests(self):
        for b in [self.a, dict(temperature=1,tokens=400), dict(self.a,tokens=-1),
                  dict(self.a,temperature=2.1),dict(self.a,tokens=4097)]:
            with self.assertRaises(ValueError):
                self.generate(self.a, b)
        self.send.assert_not_called()

    def test_no_key(self):
        del os.environ["AI_API_KEY"]
        with self.assertRaisesRegex(ValueError,'AI_API_KEY'):
            self.generate(self.a)
        self.send.assert_not_called()

    def test_real_index_and_changed_input(self):
        with tempfile.TemporaryDirectory() as tmp:
            cwd = Path.cwd()
            try:
                os.chdir(tmp)
                git('init','-q')
                file = Path('new.py')
                file.write_text('print(1)\n')
                git('add','new.py')
                file.write_text('print(2)\n')
                self.req.update(source='repo')
                first = handle(self.req)
                self.assertTrue(first['staged'] and first['unstaged'])
                self.assertEqual(first['files'][0]['diff'], ['+print(1)'])
                git('add','new.py')
                with self.assertRaisesRegex(ValueError, '입력이 바뀌'):
                    handle(dict(self.req,action='generate',configs=[self.a],fingerprint=first['fingerprint']))
                self.assertEqual(file.read_text(),'print(2)\n')
                self.send.assert_not_called()
            finally:
                os.chdir(cwd)
