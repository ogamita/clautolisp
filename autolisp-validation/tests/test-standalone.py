"""Exercise a relocated ALV executable without a Lisp launcher or user init."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def test_program(source):
    with tempfile.TemporaryDirectory(prefix="alv test ") as directory:
        root = Path(directory)
        program = shutil.copy2(source, root / source.name)
        env = dict(os.environ, HOME=directory, PATH=directory)
        preview = ["--profile", "syntax-preview"]

        def check(args, status, diagnostic="", output=""):
            result = subprocess.run(
                [program, *args], cwd=root, env=env, capture_output=True,
                encoding="utf-8", timeout=30, stdin=subprocess.DEVNULL,
            )
            if (result.returncode != status or diagnostic not in result.stderr
                    or output not in result.stdout or (not output and result.stdout)):
                raise AssertionError(f"{args}: expected {status}, got {result!r}")

        (root / "entrée test.lsp").write_bytes(b"(setq x 1)\r\n")
        (root / "-bad.lsp").write_bytes(b"(if t 1 2 3)")
        (root / "invalid.lsp").write_bytes(b";\xff")
        check(["--help"], 0, output="Usage: alv")
        check([], 2, "No input files")
        check(["--unknown"], 2, "Unknown option")
        check(["entrée test.lsp"], 2, "required correctness coverage")
        check([*preview, "entrée test.lsp"], 0, "syntax-preview")
        check([*preview, "entrée test.lsp", "--", "-bad.lsp"], 1, "ALV-SYN-003")
        check([*preview, "missing.lsp"], 2, "ALV-INPUT")
        check([*preview, "invalid.lsp"], 2, "byte offset 1 [ALV-READ-001]")
        check([*preview, "--encoding", "cp1252", "invalid.lsp"], 0, "syntax-preview")
        print(f"{source.name}: standalone checks passed")


if __name__ == "__main__":
    for argument in sys.argv[1:]:
        test_program(Path(argument))
