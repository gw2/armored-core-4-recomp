"""The version number is the same wherever it is said: python -I tests/version_test.py        (tools\\run_tests.ps1 -Documents runs it)

VERSION at the top of the repository is the one place it is set. The build takes it from there (the game shows it and logs it), the newest
version in CHANGELOG.md is this one, and ROADMAP.md says it is the current one. And all of it is in a Git repository."""
import os, re, subprocess, unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read(*path):
    with open(os.path.join(ROOT, *path), encoding="utf-8") as f:
        return f.read()


class Version(unittest.TestCase):
    def setUp(self):
        self.version = read("VERSION").strip()

    def test_the_file(self):
        self.assertRegex(self.version, r"^\d+\.\d+\.\d+[a-z]?$")

    def test_the_changelog(self):
        numbered = re.findall(r"(?m)^## (\d+\.\d+\.\d+[a-z]?)(?:\s|$)", read("CHANGELOG.md"))
        self.assertEqual(numbered[0], self.version, "the newest version in CHANGELOG.md")
        order = [(*map(int, re.findall(r"\d+", n)), n) for n in numbered]
        self.assertEqual(max(order)[-1], self.version, "a higher number stands further down in CHANGELOG.md")

    def test_the_roadmap(self):
        text = read("ROADMAP.md")
        self.assertEqual(re.findall(r"\*\*Current version: ([^*]+)\*\*", text), [self.version])
        self.assertEqual(re.findall(r"today main has AC4 (\d+\.\d+\.\d+[a-z]?)", text), [self.version])

    def test_the_build(self):
        cmake = read("ac4", "CMakeLists.txt")
        self.assertRegex(cmake, r'file\(STRINGS "\$\{CMAKE_CURRENT_LIST_DIR\}/\.\./VERSION" AC4_RECOMP_VERSION')
        self.assertIn('AC4_RECOMP_VERSION="${AC4_RECOMP_VERSION}"', cmake)
        self.assertIn('AC4_RECOMP_VERSION)', read("ac4", "src", "ac4_app.h"))

    def test_git_has_it(self):
        git = lambda *a: subprocess.run(["git", "-C", ROOT, *a], capture_output=True, text=True, check=True).stdout.strip()
        self.assertEqual(git("ls-files", "VERSION", "CHANGELOG.md", "ROADMAP.md").split(), ["CHANGELOG.md", "ROADMAP.md", "VERSION"])
        self.assertEqual(git("show", "HEAD:VERSION"), self.version, "VERSION is changed and not committed")


if __name__ == "__main__":
    unittest.main()
