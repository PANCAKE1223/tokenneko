import datetime as dt
import tempfile, json, unittest, sys
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
import pulse


def seed(root):
    sessions = root / "sessions"
    sessions.mkdir(parents=True)
    now = dt.datetime.now(dt.timezone.utc)
    titles = []
    for i, n in enumerate([23, 56, 34, 78, 48, 86, 67]):
        tid = str(i) * 36
        titles.append(dict(id=tid, thread_name=f"Demo {i}"))
        t = now - dt.timedelta(days=6 - i)
        counts = dict(
            input_tokens=n * 900, cached_input_tokens=n * 700, output_tokens=n * 100
        )
        event = dict(
            type="token_count",
            info=dict(total_token_usage=counts),
            rate_limits=dict(
                primary=dict(
                    used_percent=32,
                    window_minutes=300,
                    resets_at=int(now.timestamp() + 10700),
                ),
                secondary=dict(
                    used_percent=43,
                    window_minutes=10080,
                    resets_at=int(now.timestamp() + 345600),
                ),
            ),
        )
        with (sessions / (tid + ".jsonl")).open("w") as f:
            for p in [
                dict(type="task_started"),
                dict(type="function_call_output", output="PRIVATE_TEXT"),
                event,
                event,
            ]:
                print(json.dumps(dict(timestamp=t.isoformat(), payload=p)), file=f)
    (root / "session_index.jsonl").write_text("\n".join(map(json.dumps, titles)))


class TestPulse(unittest.TestCase):
    def test_stats(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(
            pulse, "root", Path(folder)
        ):
            self.assertEqual(pulse.scan(7)["all"]["total"], 0)
            seed(pulse.root)
            result = pulse.scan(7)
            self.assertEqual(result["all"]["total"], 392000)
            self.assertEqual(result["all"]["tasks"], 7)
            self.assertNotIn("PRIVATE_TEXT", json.dumps(result))
            today = pulse.scan(1)
            self.assertEqual(today["all"]["fresh"], 13400)
            self.assertEqual(next(iter(today["top"].values())), [["Demo 6", 67000]])
            with patch.object(pulse.subprocess, "run") as run:
                run.return_value.returncode = 0
                run.return_value.stdout = "OK"
                pulse.advise(pulse.scan(7, True), True)
                self.assertIn("plain English", run.call_args.kwargs["input"])
                self.assertIn("5+ tool calls", run.call_args.kwargs["input"])
                pulse.advise(result)
                prompt = run.call_args.kwargs["input"]
                for secret in ["Demo", "PRIVATE_TEXT", folder]:
                    self.assertNotIn(secret, prompt)
