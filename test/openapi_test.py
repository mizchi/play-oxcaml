import os
import subprocess
import sys
import tempfile
from pathlib import Path

from server_test import running_server


if __name__ == "__main__":
    executable, spec, *command = sys.argv[1:]
    hooks = Path(__file__).with_name("openapi_hooks.py").resolve()
    with tempfile.TemporaryDirectory(prefix="play-oxcaml-openapi-") as work:
        with running_server(Path(executable).resolve()) as (_, port):
            subprocess.run(
                [*command, str(Path(spec).resolve()), "--url", f"http://127.0.0.1:{port}"],
                cwd=work,
                env={**os.environ, "SCHEMATHESIS_HOOKS": str(hooks), "PYTHONDONTWRITEBYTECODE": "1"},
                check=True,
                timeout=60,
            )
