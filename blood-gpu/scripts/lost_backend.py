"""Ends one of the two processes of the File Explorer in the middle of a big copy, and looks for what is lost, left behind
or done twice. ./b crash-trials runs it first.

Everything happens in new folders in the temporary directory, made like those of ./b drive box. `crash_tester` stands in
for the app: it asks through the same code, and says what it hears.
"""
import os
import pathlib
import shutil
import signal
import subprocess
import sys
import tempfile
import time

FILES = 8000
TRIES = 6


class Box:
    def __init__(self, programs):
        self.tester, self.backend = programs
        self.top = pathlib.Path(os.path.realpath(tempfile.mkdtemp(prefix=f"miso-backend-{os.getpid()}-")))
        self.home, self.data, self.list = self.top / "home", self.top / "data", self.top / "list"
        for folder in (self.home, self.data):
            folder.mkdir()
            (folder / ".miso-throwaway").write_text(str(folder))
        self.big, self.into = self.home / "big", self.home / "into"
        self.into.mkdir()
        self.big.mkdir()
        for n in range(FILES):
            (self.big / f"{n}.txt").write_text(f"file {n}\n")

    def start(self, *lines):
        self.list.write_text("".join("\t".join(map(str, line)) + "\n" for line in lines))
        call = [self.tester, self.home, self.data, "", self.list, self.backend]
        return subprocess.Popen(call, stderr=subprocess.PIPE, text=True, env={"PATH": "/usr/bin:/bin"})

    def is_copying(self):
        """Whether some of it is there and not all."""
        for part in self.into.glob(".miso-*"):
            try:
                if 10 < sum(1 for _ in os.scandir(part)) or any(10 < len(os.listdir(d)) for d in part.iterdir() if d.is_dir()):
                    return True
            except FileNotFoundError:
                pass
        return False

    def faults(self):
        out = [f"{n}.txt isn't as it was" for n in range(FILES) if not is_whole(self.big, n)]
        for copy in self.into.iterdir():
            if copy.name != "big" and copy.name != "new":
                out.append(f"left behind: {copy.name}")
            if copy.name == "big" and not all(is_whole(copy, n) for n in range(FILES)):
                out.append("half a copy")
        return out[:5]


def is_whole(folder, n):
    try:
        return (folder / f"{n}.txt").read_text() == f"file {n}\n"
    except FileNotFoundError:
        return False


def child_of(process):
    """The backend that a tester has now."""
    found = subprocess.run(["pgrep", "-P", str(process.pid)], capture_output=True, text=True).stdout.split()
    return int(found[0]) if found else 0


def until(what, seconds=60):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if what():
            return True
        time.sleep(0.001)
    return False


def is_running(pid):
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False


def lose_backend(box, wait):
    """The app goes on, says that nobody knows how the copy ended, and never copies by itself again."""
    app = box.start(("skip", "copy", box.into, box.big), ("skip", "folder", box.into), ("skip", "look", box.big))
    if not until(box.is_copying):
        app.kill()
        return ["the copy never began"]
    time.sleep(wait)
    os.kill(child_of(app), signal.SIGKILL)
    said = app.communicate(timeout=120)[1]
    out = box.faults()
    if app.returncode != 0:
        out.append(f"the app ended with {app.returncode}")
    if "copy Fault.Unknown" not in said:
        # It can have been done just before.
        out.append(f"the app didn't say that the end is unknown: {said}")
    if not (box.into / "new").is_dir():
        out.append("the next job wasn't done")
    if f" {FILES} items" not in said:
        out.append(f"the folder wasn't shown again: {said}")
    return out


def lose_app(box, wait):
    """The backend stops its job as if somebody had stopped it, and ends."""
    app = box.start(("skip", "copy", box.into, box.big))
    if not until(box.is_copying):
        app.kill()
        return ["the copy never began"]
    time.sleep(wait)
    backend = child_of(app)
    app.kill()
    app.communicate()
    if not until(lambda: not is_running(backend), 30):
        os.kill(backend, signal.SIGKILL)
        return ["the backend stayed"]
    return box.faults()


def refuse(box):
    """The backend looks at its folders itself."""
    (box.home / ".miso-throwaway").unlink()
    app = box.start(("skip", "folder", box.into))
    said = app.communicate(timeout=60)[1]
    done = (box.into / "new").exists() or app.returncode == 0
    return ["a folder without a marker was used"] if done or "the backend refuses" not in said else []


def main():
    programs = [str(pathlib.Path(p).resolve()) for p in sys.argv[1:3]]
    wrong = []
    for turn in range(TRIES):
        for lose in (lose_backend, lose_app):
            box = Box(programs)
            try:
                wrong += [f"{lose.__name__} {turn}: {fault}" for fault in lose(box, turn * 0.02)]
            finally:
                shutil.rmtree(box.top, ignore_errors=True)
    box = Box(programs)
    try:
        wrong += [f"refuse: {fault}" for fault in refuse(box)]
    finally:
        shutil.rmtree(box.top, ignore_errors=True)
    print("\n".join(wrong + [f"{TRIES * 2 + 1} lost processes, {len(wrong)} faults"]))
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
