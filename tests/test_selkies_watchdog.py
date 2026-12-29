import os
from pathlib import Path
import shlex
import subprocess
import tempfile
import unittest


WATCHDOG = Path(__file__).resolve().parents[1] / "scripts/selkies-watchdog.sh"
STOP = "INFO:ws:Received STOP_VIDEO for 'primary'. Stopping stream."
START = "INFO:ws:Received START_VIDEO for 'primary'. Starting its stream."
CAPTURE_ERROR = "ERROR:ws:Failed to start capture for 'primary'."
FIRST_FRAME_WARNING = "WARN:ws:Capture for 'primary' (h264enc) has delivered no frame in 5 s;"


class WatchdogTest(unittest.TestCase):
    def run_service(self, service, diagnostics="printf 'snapshot\\n'"):
        with tempfile.TemporaryDirectory() as directory:
            entrypoint, probe = (Path(directory) / name for name in ("selkies", "diagnostics"))
            for path, body in ((entrypoint, service), (probe, diagnostics)):
                path.write_text("#!/bin/bash\nset -e\n" + body + "\n")
                path.chmod(0o755)

            with subprocess.Popen(
                ["bash", WATCHDOG, entrypoint, probe],
                env={**os.environ, "SELKIES_VIDEO_STOP_TIMEOUT": "1"},
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
            ) as process:
                try:
                    output, errors = process.communicate(timeout=8)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.communicate()
                    raise
                return process.pid, process.returncode, output, errors

    def test_client_pause_survives_old_deadline_and_resumes_in_same_process(self):
        pid, status, output, errors = self.run_service(
            f"printf 'before=%s\\n' \"$$\"\n"
            f"printf '%s\\n' {shlex.quote(STOP)}\n"
            f"sleep 2\n"
            f"printf '%s\\n' {shlex.quote(START)}\n"
            f"printf 'after=%s\\n' \"$$\""
        )
        self.assertEqual(status, 0)
        self.assertEqual(output.splitlines(), [f"before={pid}", STOP, START, f"after={pid}"])
        self.assertEqual(errors, "")

    def test_explicit_capture_and_input_failures_collect_one_snapshot(self):
        for message in (CAPTURE_ERROR, FIRST_FRAME_WARNING, "EventToCore: Not implemented yet"):
            with self.subTest(message=message):
                pid, status, output, errors = self.run_service(
                    f"printf 'pid=%s\\n' \"$$\"\n"
                    f"printf '%s\\n' {shlex.quote(message)} {shlex.quote(message)} >&2\n"
                    f"printf 'final line'\n"
                    f"exit 42"
                )
                self.assertEqual(status, 42)
                self.assertEqual(output.splitlines(), [f"pid={pid}", message, message, "final line"])
                self.assertEqual(errors.splitlines(), [
                    f"[selkies-watchdog] collecting diagnostics for: {message}", "snapshot"
                ])

    def test_unresponsive_diagnostics_cannot_keep_service_running(self):
        _, status, output, errors = self.run_service(
            f"printf '%s\\n' {shlex.quote(FIRST_FRAME_WARNING)}\n"
            f"printf '%s\\n' {shlex.quote(START)}\n"
            f"exit 42",
            diagnostics="exec sleep 60",
        )
        self.assertEqual(status, 42)
        self.assertEqual(output.splitlines(), [FIRST_FRAME_WARNING, START])
        self.assertIn("collecting diagnostics", errors)


if __name__ == "__main__":
    unittest.main()
