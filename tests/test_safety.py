"""실제 요청 직전의 본문만 모의 HTTPS 연결에서 검사한다."""

from pathlib import Path

from tests.test_cli import GitCase, git


class SafetyTests(GitCase):
    def test_only_protected_and_binary(self):
        for name in (".env.dev", "id_rsa", "client.crt", "credentials.json", "login.pem"):
            self.write(name, "전송 금지")
        Path("binary").write_bytes(b"\x00data")
        git("add", "-f", ".")
        for flag in ("--safe-mode", "--no-safe-mode"):
            self.cli("both", flag, calls=0)
            self.assertIn("보호 파일 제외 5개", self.err)
            self.assertIn("바이너리 제외 1개", self.err)
            self.assertNotIn("전송 금지", self.err)

    def test_rename_from_protected_file(self):
        self.write(".env")
        git("add", "-f", ".")
        git("commit", "-m", "base")
        git("mv", ".env", "normal.txt")
        self.cli("both", calls=0)
        self.assertIn("보호 파일", self.err)

    def test_binary_only(self):
        Path("unknown").write_bytes(b"abc\0xyz")
        git("add", ".")
        self.cli("pr", calls=0)
        self.assertIn("바이너리", self.err)

    def test_mixed_paths_old_context_new_and_why(self):
        name = "first@example.invalid.txt"
        self.write(name, "password='hidden old text'\n010-1234-5678\n")
        git("add", ".")
        git("commit", "-m", "base")
        self.write(name, 'API_KEY="fakevalue"\n010-1234-5678\nBearer fake-personal-token\n')
        self.write("document", "-----BEGIN PRIVATE KEY-----\ndummy\n")
        git("add", ".")
        for flag in ("--safe-mode", "--no-safe-mode"):
            self.cli("both", flag, "--why", "password=redacted123 " + self.key)
            payload = str(self.data)
            for part in ("hidden old", "fakevalue", "fake-personal", "redacted123", "dummy"):
                self.assertNotIn(part, payload)
            self.assertEqual("010-1234" in payload, flag == "--no-safe-mode")
            self.assertEqual("first@example" in payload, flag == "--no-safe-mode")
            self.assertNotIn("first@example", self.err)

    def test_explicit_limits(self):
        for name in ("a", "b", "c"):
            self.write(name, "one\ntwo\nthree\n")
        git("add", ".")
        self.cli("pr", "--max-files", "2", "--max-lines", "4")
        self.assertEqual([len(f["diff"]) for f in self.files], [3, 1])
        self.assertTrue(self.data["partial"])
        self.assertIn("부분 요약", self.err)
        self.cli("commit", "--max-files", "1")
        self.assertEqual(len(self.files), 1)
        self.assertIn("파일 2개", self.err)

    def test_body_limit_in_both_modes(self):
        self.write(content=('가"\\' * 500 + "\n") * 50)
        git("add", ".")
        for flag in ("--no-safe-mode", "--safe-mode"):
            self.cli("both", flag)
            self.assertTrue(self.data["partial"])
            self.assertTrue(0 < len(self.files[0]["diff"]) < 50)

    def test_synthetic_comparison(self):
        # 같은 스테이징 영역에서 모드만 바꾼다. 가상 주소와 합성 토큰만 쓴다.
        token = "sk-" + "FAKE0123456789"
        for number in range(12):
            email = f"person{number}@example.invalid"
            self.write(f"demo{number:02}.txt", f"{email} {token}\n" * 30)
        git("add", ".")
        for mode in ("ON", "OFF"):
            self.cli("both", "--safe-mode" if mode == "ON" else "--no-safe-mode")
            count = len(self.files)
            lines = sum(len(f["diff"]) for f in self.files)
            masks = str(self.data).count("[가림]")
            emails = str(self.data).count("@example.invalid")
            tokens = str(self.data).count(token)
            result = (count, lines, masks, emails, tokens)
            print(f"{mode} | 파일 {count} | 줄 {lines} | 마스킹 {masks} | 이메일 {emails} | 토큰 {tokens}")
            expected = (7, 200, 400, 0, 0) if mode == "ON" else (12, 360, 360, 360, 0)
            self.assertEqual(result, expected)
            self.assertEqual(self.data["partial"], mode == "ON")

    def test_ten_file_default_after_exclusion(self):
        for number in range(11):
            self.write(f"test{number:02}.txt", "한 줄\n")
        self.write(".env.local", "이 파일은 포함하지 않습니다")
        git("add", "-f", ".")
        self.cli("both")
        self.assertEqual(len(self.files), 10)
        self.assertTrue(self.data["partial"])
        self.assertIn("보호 파일 제외 1개", self.err)
        self.assertIn("파일 1개", self.err)

    def test_secrets_in_paths_and_why_even_when_off(self):
        token = "sk-" + "mock123456789"
        self.write(f"{token}.txt", "예시\n")
        git("add", ".")
        for flag in ("--safe-mode", "--no-safe-mode"):
            self.cli("pr", flag, "--why", "Bearer " + token)
            self.assertNotIn(token, str(self.data) + self.err)
            self.assertIn("[가림]", self.files[0]["path"])
            self.assertIn("[가림]", self.data["why"])
