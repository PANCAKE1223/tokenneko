"""Exercise the packaged server with synthetic data only."""

import json, os, subprocess, tempfile
from pathlib import Path
from urllib.request import urlopen, Request
from urllib.error import HTTPError
from test_pulse import seed

with tempfile.TemporaryDirectory() as tmp:
    seed(Path(tmp))
    with subprocess.Popen(
        ["dist/tokenneko.app/Contents/MacOS/PulseService", "--child"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        env=dict(os.environ, CODEX_HOME=tmp),
    ) as service:
        try:
            url = service.stdout.readline().decode().strip()
            assert url.startswith("http://127.0.0.1:")
            assert b"tokenneko" in urlopen(url + "pet").read()
            assert b"tokenneko" in urlopen(url).read()
            assert json.load(urlopen(url + "7"))["all"]["total"] == 392000
            import re

            for page in ["en/", "en/pet"]:
                html = urlopen(url + page).read().decode()
                assert "lang=en" in html
                assert not re.search("[一-龥]", html.replace("中文", ""))
            assert "5+ tool calls" in json.load(urlopen(url + "en/7"))["groups"]
            for req in [
                url.rsplit("/", 2)[0] + "/7",
                Request(url + "7", data=b"", headers={"Origin": "https://example.org"}),
            ]:
                try:
                    urlopen(req)
                    raise AssertionError("Unexpected access")
                except HTTPError as error:
                    assert error.code == 403
        finally:
            service.stdin.close()
            service.wait(timeout=15)
        assert service.returncode == 0
print("Service smoke test passed")
