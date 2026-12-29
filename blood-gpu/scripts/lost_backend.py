"""Ends one of the three processes of the File Explorer in the middle of a big copy, and looks for what is lost, left behind
or done twice. ./b crash-trials runs it first.

Everything happens in new folders in /tmp, made like those of ./b drive box. `crash_tester` stands in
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
        self.tester = programs[0]
        # The usual folder is so long a way that the server would have its socket somewhere else.
        self.top = pathlib.Path(os.path.realpath(tempfile.mkdtemp(prefix=f"miso-backend-{os.getpid()}-", dir="/tmp")))
        self.home, self.data, self.list = self.top / "home", self.top / "data", self.top / "list"
        for folder in (self.home, self.data):
            folder.mkdir()
            (folder / ".miso-throwaway").write_text(str(folder))
        # A copy of its own, so that a trial can put another one in its place.
        self.backend = self.top / "it.server"
        shutil.copy2(programs[1], self.backend)
        self.disk = ""
        self.big, self.into = self.home / "big", self.home / "into"
        self.into.mkdir()
        self.big.mkdir()
        for n in range(FILES):
            (self.big / f"{n}.txt").write_text(f"file {n}\n")

    def start(self, *lines):
        self.list.write_text("".join("\t".join(map(str, line)) + "\n" for line in lines))
        call = [self.tester, self.home, self.data, self.disk, self.list, self.backend]
        return subprocess.Popen(call, stderr=subprocess.PIPE, text=True, env={"PATH": "/usr/bin:/bin"})

    def servers(self):
        """The ones that go on without a window."""
        found = subprocess.run(["pgrep", "-f", f"{self.backend} --serve"], capture_output=True, text=True).stdout
        return [int(pid) for pid in found.split()]

    def end(self):
        for pid in self.servers():
            os.kill(pid, signal.SIGKILL)
        shutil.rmtree(self.top, ignore_errors=True)

    def next_says(self, choice="skip"):
        """What a window hears that comes now."""
        return self.start((choice, "next")).communicate(timeout=120)[1]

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
    """The way to the backend that a tester has now."""
    found = subprocess.run(["pgrep", "-P", str(process.pid)], capture_output=True, text=True).stdout.split()
    return int(found[0]) if found else 0


def until(what, seconds=60):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if what():
            return True
        time.sleep(0.001)
    return False


def lose_backend(box, wait):
    """The app goes on, says that nobody knows how the copy ended, and never copies by itself again."""
    app = box.start(("skip", "copy", box.into, box.big), ("skip", "folder", box.into), ("skip", "look", box.big))
    if not until(box.is_copying):
        app.kill()
        return ["the copy never began"]
    time.sleep(wait)
    for pid in box.servers():
        os.kill(pid, signal.SIGKILL)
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
    """The copy goes on without a window. The next one sees it end, and can take it back."""
    app = box.start(("skip", "copy", box.into, box.big))
    if not until(box.is_copying):
        app.kill()
        return ["the copy never began"]
    time.sleep(wait)
    app.kill()
    app.communicate()
    said = box.next_says()
    out = box.faults()
    if not (box.into / "big").is_dir():
        out.append("the copy didn't go on")
    if "next: a copy, 0 troubles , undoes true" not in said:
        out.append(f"the next window didn't hear of it: {said}")
    return out


def lose_way(box, wait):
    """As if the app was gone. It comes back at once, and never copies twice."""
    app = box.start(("skip", "copy", box.into, box.big))
    if not until(box.is_copying):
        app.kill()
        return ["the copy never began"]
    time.sleep(wait)
    os.kill(child_of(app), signal.SIGKILL)
    app.communicate(timeout=120)
    # It waits until nothing is copied any more.
    if not until(lambda: (box.into / "big").is_dir(), 30):
        return ["the copy didn't go on"]
    return box.faults()


def lose_asking_app(box, wait):
    """Its question waits for the next window."""
    (box.into / "big").mkdir()
    (box.into / "big" / "mine").write_text("mine")
    # Without an answer it asks forever, so this one is ended while it waits.
    app = box.start(("wait", "copy", box.into, box.big))
    time.sleep(1.5 + wait)
    app.kill()
    app.communicate()
    if len(list(box.into.iterdir())) != 1:
        return ["it went on without an answer"]
    said = box.next_says("both")
    out = []
    if "next: a copy, 0 troubles " not in said:
        out.append(f"the next window wasn't asked: {said}")
    if [e.name for e in (box.into / "big").iterdir()] != ["mine"]:
        out.append("what was there is another one")
    copy = box.into / "big 2"
    if not copy.is_dir() or not all(is_whole(copy, n) for n in range(FILES)):
        out.append("the copy isn't whole")
    return out


def update(box, wait):
    """Another program comes in the place of the server while it copies. A window has the new one at once, the old one
    ends its copy, and then itself."""
    app = box.start(("skip", "copy", box.into, box.big))
    if not until(box.is_copying):
        app.kill()
        return ["the copy never began"]
    time.sleep(wait)
    old = box.servers()
    app.kill()
    app.communicate()
    newer = box.top / "newer"
    shutil.copy2(box.backend, newer)
    os.replace(newer, box.backend)
    said = box.start(("skip", "folder", box.home)).communicate(timeout=60)[1]
    out = [] if (box.home / "new").is_dir() else [f"the new one did nothing: {said}"]
    if not until(lambda: not set(old) & set(box.servers()), 60):
        out.append("the old one stayed")
    if not (box.into / "big").is_dir():
        out.append("the old one didn't end its copy")
    return out + box.faults()


def fill_disk(box):
    """The disk is full once no window is there. What is on it goes again, and the next window hears why."""
    box.disk = box.home / "far"
    box.disk.mkdir()
    image = box.top / "far.sparseimage"
    subprocess.run(["hdiutil", "create", "-quiet", "-size", "60m", "-fs", "HFS+", "-type", "SPARSE", image], check=True)
    subprocess.run(["hdiutil", "attach", "-quiet", "-nobrowse", "-noautoopen", "-mountpoint", box.disk, image], check=True)
    try:
        app = box.start(("skip", "copy", box.disk, box.big))
        if not until(lambda: any(box.disk.glob(".miso-*"))):
            app.kill()
            return ["the copy never began"]
        app.kill()
        app.communicate()
        with open(box.disk / "filler", "wb") as filler:
            try:
                while filler.write(b"x" * 65536):
                    filler.flush()
            except OSError:
                pass
        said = box.next_says()
        out = [f"left behind: {e.name}" for e in box.disk.glob("*") if e.name != "filler"]
        out += [f"left behind: {e.name}" for e in box.disk.glob(".miso-*")]
        if "next: a copy, 1 troubles Fault.NoRoom, undoes false" not in said:
            out.append(f"the next window didn't hear of it: {said}")
        return out + box.faults()
    finally:
        for pid in box.servers():
            os.kill(pid, signal.SIGKILL)
        until(lambda: not box.servers(), 10)
        subprocess.run(["hdiutil", "detach", "-quiet", "-force", box.disk], check=False)


def leave(box):
    """Without a window and a job the server ends after a while, and leaves nothing."""
    box.start(("skip", "folder", box.into)).communicate(timeout=60)
    if not box.servers():
        return ["it ended at once"]
    if not until(lambda: not box.servers(), 30):
        return ["the server stayed"]
    return [f"left behind: {e.name}" for e in box.data.iterdir() if e.name.startswith("s-")]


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
    trials = [(lose, turn) for turn in range(TRIES) for lose in (lose_backend, lose_app, lose_way)]
    trials += [(lose, turn) for turn in range(2) for lose in (lose_asking_app, update)] + [(t, None) for t in (fill_disk, leave, refuse)]
    for trial, turn in trials:
        box = Box(programs)
        try:
            found = trial(box) if turn is None else trial(box, turn * 0.02)
            wrong += [f"{trial.__name__} {turn or 0}: {fault}" for fault in found]
        finally:
            box.end()
    print("\n".join(wrong + [f"{len(trials)} lost processes, {len(wrong)} faults"]))
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
