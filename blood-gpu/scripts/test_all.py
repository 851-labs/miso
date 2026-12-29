"""./b test without a path: all tests, in groups side by side. Blood runs the programs that it makes of the tests one
after another, so a test that waits for git or a disk would hold up all the others while most of the Mac does nothing.

Each group has a store of its own in Blood's cache, which its slot names. Two of those that compile much run at once,
because each takes gigabytes of memory. Those that mostly wait run beside them."""

import pathlib
import re
import signal
import subprocess
import sys
import tempfile
import threading
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
# What mostly waits, and what compiles much and is a group of its own. The rest is a group for each of the two folders.
WAITING = {"git": ["plugins/git"], "files": ["plugins/file-explorer", "pkg/diff"]}
LARGE = {"ui": ["pkg/ui"]}
AT_ONCE = 2
# In seconds. Beside others a test takes longer than alone, and that is no failure.
LIMIT = 90


def has_tests(folder):
    """Any file can have some, not only those that end in _tests."""
    return any(re.search(r'^\s*test "', file.read_text(), re.M) for file in folder.rglob("*.blood"))


def tested(top):
    """The folders in `top` that have tests, as paths of the workspace."""
    return [f"{top.name}/{folder.name}" for folder in sorted(top.iterdir()) if folder.is_dir() and has_tests(folder)]


def groups(root=ROOT):
    """The large ones first, for the longest to begin soonest: the name of each, its paths and whether it waits."""
    own = {path for paths in [*WAITING.values(), *LARGE.values()] for path in paths}
    rest = {top: [path for path in tested(root / top) if path not in own] for top in ("pkg", "apps", "plugins")}
    return [(name, paths, False) for name, paths in {**LARGE, **rest}.items() if paths] + [
        (name, paths, True) for name, paths in WAITING.items()]


def main(options):
    places, failed, running = threading.Semaphore(AT_ONCE), [], []
    began = time.monotonic()

    def run(name, paths, waits, out):
        if not waits:
            places.acquire()
        try:
            started = time.monotonic()
            command = [str(ROOT / "b"), "test", *paths, "--slot", f"all-{name}", "--timeout", str(LIMIT), *options]
            process = subprocess.Popen(command, cwd=ROOT, stdout=out, stderr=subprocess.STDOUT)
            running.append(process)
            result = process.wait()
        finally:
            if not waits:
                places.release()
        out.seek(0)
        said = out.read()
        count = re.findall(r"listed=.*", said)
        if result != 0:
            failed.append(name)
            print(said, end="")
        print(f"{name}: {'ok' if result == 0 else 'FAILED'} in {time.monotonic() - started:.0f} s, "
              f"{count[-1] if count else 'no count'}", flush=True)

    def stop(*_):
        for process in running:
            process.terminate()
        sys.exit(130)

    signal.signal(signal.SIGINT, stop)
    signal.signal(signal.SIGTERM, stop)
    threads = []
    for name, paths, waits in groups():
        out = tempfile.TemporaryFile("w+", errors="replace")
        threads.append(threading.Thread(target=run, args=(name, paths, waits, out), daemon=True))
        threads[-1].start()
    for thread in threads:
        while thread.is_alive():
            thread.join(0.2)
    print(f"{'FAILED: ' + ', '.join(sorted(failed)) if failed else 'ok'}: all tests in {time.monotonic() - began:.0f} s")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
