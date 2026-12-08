#!/usr/bin/env python3
"""Nested check of the shell's lock screen: the island morphs into the unlock dialog and
back without a visible handoff, and `wedgewood-lock`'s watchdog keeps the session locked
when the shell goes away. Run under Xvfb:

    xvfb-run -a -s '-screen 0 1280x900x24 +extension GLX' \\
        env WEDGEWOOD_NESTED_TEST=1 NIRI_TEST_BIN=~/Projects/niri/target/release/niri \\
        python3 tests/lock_nested.py

Uses Wedgewood Access's nested harness and its fixture PAM service (never host credentials).
"""
import os
import pathlib
import shutil
import signal
import subprocess
import sys
import time
import unittest

SHELL = pathlib.Path(__file__).resolve().parents[1]
ACCESS = pathlib.Path(os.getenv("WEDGEWOOD_ACCESS", pathlib.Path.home() / "Projects/lockscreen"))
sys.path.insert(0, str(ACCESS / "tests"))
import test_nested as harness  # noqa: E402

NIRI_CONFIG = """skip-lock-surface-fade
layer-rule {
    match namespace="^island-handoff$"
    skip-lock-transition true
}
"""
FILMSTRIP = pathlib.Path(os.getenv("LOCK_FILMSTRIP", "/tmp/shell-lock-filmstrip"))


class ShellLockTest(harness.NestedTest):
    def start_shell(self, log):
        env = dict(self.env, QS_HELIDE_SOCKET=str(self.temp / "no-helide.sock"),
                   QS_SYNERGY_SOCKET=str(self.temp / "synergy.sock"))
        return self.enterContext(self.process(["quickshell", "--path", str(self.shell)], env, log))

    def keep_logs(self):
        logs = FILMSTRIP / "logs" / self._testMethodName
        logs.mkdir(parents=True, exist_ok=True)
        for log in self.temp.glob("*.log"):
            shutil.copy(log, logs / log.name)

    def setUp(self):
        super().setUp()
        # Cleanups run last-in first-out: copy the logs before the processes stop.
        self.addCleanup(self.keep_logs)
        self.fixture_locker()  # Writes the fixture PAM service into self.temp.
        self.shell = self.temp / "shell"
        # For niri's lock-before-sleep, which runs wedgewood-lock.
        self.env["WEDGEWOOD_SHELL_PATH"] = str(self.shell)
        shutil.copytree(SHELL, self.shell, ignore=shutil.ignore_patterns(".git", "__pycache__", "native"))
        native = SHELL / "native"
        if native.exists():
            (self.shell / "native").symlink_to(native, target_is_directory=True)
        # The checkout's LockSession, on the fixture PAM service.
        lock = self.shell / "lock/ShellLock.qml"
        lock.write_text(lock.read_text().replace('"file:///usr/local/share/wedgewood-access/auth"', f'"file://{ACCESS}/auth"'))
        shell = self.shell / "shell.qml"
        text = shell.read_text()
        assert "component.createObject(this, {})" in text
        shell.write_text(text.replace("component.createObject(this, {})",
                                      f'component.createObject(this, {{ pamDirectory: "{self.temp}", pamService: "fixture" }})'))

    def start(self, config="", start_locked=False, without_access=False):
        if without_access:
            lock = self.shell / "lock/ShellLock.qml"
            lock.write_text(lock.read_text().replace(f'"file://{ACCESS}/auth"', '"file:///nonexistent/auth"'))
        if start_locked:
            (self.runtime / "niri-start-locked").touch()
        self.start_niri(NIRI_CONFIG + config)
        self.shell_proc = self.start_shell("shell.log")
        out = subprocess.check_output(["niri", "msg", "--json", "focused-output"], env=self.env, text=True)
        import json
        mode = json.loads(out)["logical"]
        self.size = (mode["width"], mode["height"])
        # The island: the clock pill centred at the top of the bar.
        w, h = 300, 42
        self.island = (w, h, (self.size[0] - w) // 2, 8)
        if without_access:
            harness.wait_until(lambda: b"Shell lock unavailable" in (self.temp / "shell.log").read_bytes(),
                               seconds=15)
        else:
            harness.wait_until(lambda: self.ipc("state"), seconds=15)
        if not start_locked:
            time.sleep(3)  # Let start-up alerts pass.
            self.reference = self.crop(*self.island)

    def ipc(self, *args):
        proc = subprocess.run(["quickshell", "ipc", "--path", str(self.shell), "call", "wedgewoodLock", *args],
                              env=self.env, capture_output=True, text=True, timeout=3)
        # (A missing target still exits 0, with "Target not found.")
        words = proc.stdout.split()
        return words if proc.returncode == 0 and len(words) == 2 else None

    def crop(self, w, h, x, y):
        return subprocess.check_output(["import", "-silent", "-window", self.window, "-crop", f"{w}x{h}+{x}+{y}",
                                        "-depth", "8", "rgb:-"], timeout=5)

    def frame(self, name):
        FILMSTRIP.mkdir(exist_ok=True)
        subprocess.run(["import", "-silent", "-window", self.window, str(FILMSTRIP / f"{name}.png")], timeout=5)

    def diff(self, raw):
        # Mean absolute difference from the bar's island, per channel (0..255).
        return sum(abs(a - b) for a, b in zip(raw, self.reference)) / len(raw)

    def lock(self, *args):
        return self.enterContext(self.process([str(ACCESS / "bin/wedgewood-lock"), *args], self.env,
                                              "wedgewood-lock.log"))

    def dialog_open(self):
        # The dialog's surface colour (Theme.surface, near #0e1017) fills the centre, with
        # its light clock and text on it.
        raw = self.crop(300, 240, self.size[0] // 2 - 150, self.size[1] // 2 - 160)
        px = [raw[i:i + 3] for i in range(0, len(raw), 3)]
        surface = sum(1 for p in px if max(abs(a - b) for a, b in zip(p, (14, 16, 23))) < 10)
        light = sum(1 for p in px if min(p) > 150)
        return surface > len(px) * 0.5 and light > 50

    def settles(self, samples, what):
        # Once the dialog has collapsed into the island, the region stays the island through
        # the handoff and the desktop's zoom (no blink, no jump).
        settled = next((i for i, (_, d) in enumerate(samples) if d < 6), None)
        self.assertIsNotNone(settled, f"{what}: never became the bar's island")
        worst = max(d for _, d in samples[settled:])
        self.assertLess(worst, 6, f"{what}: the island changed after the dialog collapsed into it ({worst:.1f})")

    def unlock_samples(self, seconds=2.5, shots=8, name="2-unlock"):
        samples, start, shot = [], time.monotonic(), 0
        while time.monotonic() - start < seconds:
            t = time.monotonic() - start
            samples.append((t, self.crop(*self.island)))
            if shot < shots and t > 0.1 * shot:
                self.frame(f"{name}-{shot}")
                shot += 1
        return samples

    def unlock(self):
        self.key("key", "Return")  # Start the PAM conversation.
        time.sleep(0.5)
        self.type_and_submit("fixture-pass")

    def test_island_morphs_into_the_dialog_and_back(self):
        self.start()
        background = self.crop(1, 1, self.size[0] // 2, self.size[1] // 2 - 40)
        watchdog = self.lock()
        samples = []
        start = time.monotonic()
        shots = 0
        while time.monotonic() - start < 1.2:
            t = time.monotonic() - start
            samples.append((t, self.diff(self.crop(*self.island))))
            if shots < 8 and t > 0.08 * shots:
                self.frame(f"1-lock-{shots}")
                shots += 1
        self.frame("1-locked")
        harness.wait_until(lambda: (self.ipc("state") or [None, None])[1] == "locked")
        self.assertTrue(self.dialog_open(), f"no dialog at the centre (before: {tuple(background)})")
        print("\nlocking, island region vs the bar's island:",
              " ".join(f"{t:.2f}s:{d:.0f}" for t, d in samples))
        # Once the dialog has left, the island region is the wallpaper, not the island.
        self.assertGreater(samples[-1][1], 8, "the island stayed in the bar")

        self.unlock()
        samples = [(t, self.diff(raw)) for t, raw in self.unlock_samples()]
        print("unlocking, island region vs the bar's island:",
              " ".join(f"{t:.2f}s:{d:.0f}" for t, d in samples))
        self.settles(samples, "unlocking")
        self.assertEqual(watchdog.wait(timeout=5), 0)
        self.assertEqual(self.ipc("state")[1], "unlocked")

    def test_boot_login(self):
        # The session starts locked; the shell takes the boot lock and opens the dialog with
        # face authentication (here, the fixture's password prompt) already started.
        self.start(start_locked=True)
        ack = self.runtime / "niri-started-locked"
        self.assertTrue(ack.exists())
        watchdog = self.lock("--startup")
        harness.wait_until(self.dialog_open, seconds=8)
        self.frame("4-boot")
        harness.wait_until(lambda: self.ipc("state")[1] == "locked")
        time.sleep(0.8)
        self.type_and_submit("fixture-pass")
        raws = self.unlock_samples(name="4-boot-unlock")
        self.assertEqual(watchdog.wait(timeout=5), 0)
        harness.wait_until(lambda: not ack.exists(), seconds=3)
        time.sleep(0.5)
        self.reference = self.crop(*self.island)  # The bar's island, after the handoff.
        samples = [(t, self.diff(raw)) for t, raw in raws]
        print("\nboot unlock, island region vs the bar's island:", " ".join(f"{t:.2f}s:{d:.0f}" for t, d in samples))
        self.settles(samples, "boot unlock")

    def test_waking_opens_the_dialog(self):
        self.start_fake_logind()
        self.start(f'lock-before-sleep "{ACCESS / "bin/wedgewood-lock"}"\n')
        harness.wait_until(lambda: self.logind_events("inhibit"))
        self.logind("Sleep")
        harness.wait_until(lambda: self.logind_events("released"), seconds=6)
        self.assertEqual(self.ipc("state")[1], "locked")
        self.assertTrue(harness.is_black(self.pixel()))
        time.sleep(0.5)
        self.assertFalse(self.dialog_open())
        self.logind("Wake")
        woke = time.monotonic()
        harness.wait_until(self.dialog_open, seconds=4)
        print(f"\ndialog open {time.monotonic() - woke:.2f}s after waking")
        self.frame("5-woke")
        time.sleep(0.6)
        self.unlock()
        harness.wait_until(lambda: self.ipc("state")[1] == "unlocked", seconds=6)

    def test_restarted_shell_takes_the_lock_back(self):
        self.start()
        watchdog = self.lock()
        harness.wait_until(lambda: (self.ipc("state") or [None, None])[1] == "locked")
        token = self.ipc("state")[0]
        self.shell_proc.send_signal(signal.SIGKILL)
        self.shell_proc.wait()
        self.shell_proc = self.start_shell("shell-2.log")
        state = harness.wait_until(lambda: (s := self.ipc("state")) and s[0] != token and s[1] == "locked" and s,
                                   seconds=15)
        print(f"\nrestarted shell holds the lock: {state}")
        self.assertIsNone(watchdog.poll())
        time.sleep(1.5)  # The dialog fades in and opens.
        self.unlock()
        self.assertEqual(watchdog.wait(timeout=8), 0)

    def test_standalone_lock_screen_takes_over_without_the_shell(self):
        self.start()
        watchdog = self.lock()
        harness.wait_until(lambda: (self.ipc("state") or [None, None])[1] == "locked")
        self.shell_proc.send_signal(signal.SIGKILL)
        self.shell_proc.wait()
        standalone = "/usr/local/share/wedgewood-access/lock.qml"
        harness.wait_until(lambda: self.lock_secure(standalone), seconds=12)
        self.frame("3-standalone")
        print("\nthe standalone lock screen holds the lock")
        subprocess.run(["quickshell", "kill", "--path", standalone], env=self.env, capture_output=True, timeout=5)
        watchdog.wait(timeout=5)

    def test_shell_runs_without_wedgewood_access(self):
        self.start(without_access=True)
        self.assertIsNone(self.ipc("state"))
        self.assertIn(b"Shell lock unavailable", (self.temp / "shell.log").read_bytes())
        self.assertGreater(self.diff(bytes(len(self.reference))), 8, "no bar")
        watchdog = self.lock()
        standalone = "/usr/local/share/wedgewood-access/lock.qml"
        harness.wait_until(lambda: self.lock_secure(standalone), seconds=8)
        subprocess.run(["quickshell", "kill", "--path", standalone], env=self.env, capture_output=True, timeout=5)
        watchdog.wait(timeout=5)


# Only this file's tests (not the harness's own, which this class inherits).
for _name in dir(harness.NestedTest):
    if _name.startswith("test_"):
        setattr(ShellLockTest, _name, None)

if __name__ == "__main__":
    unittest.main(argv=[sys.argv[0], *(sys.argv[1:] or ["ShellLockTest"])], verbosity=2)
