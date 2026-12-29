"""Ends the servers of Miso Code, Miso Text, Miso Git and Miso Terminal, and the apps, in the middle of their
work, and looks for what is lost or left behind. ./b crash-trials runs it.

The apps have no window, and everything happens in a new folder in /tmp.
"""
import json
import os
import pathlib
import shutil
import signal
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
wrong = []
# What `./b drive` calls an app, where that is something else.
NAMES = {"agents": "code"}


def drive(*words):
    done = subprocess.run([sys.executable, ROOT / "scripts/drive.py", *map(str, words)], capture_output=True, text=True)
    return done.stdout + done.stderr


def check(what, is_so, more=""):
    """`more` tells about a fault. The tree of an app comes as a function, since asking for it waits for the app."""
    print(f"{'ok' if is_so else 'WRONG'}: {what}")
    if not is_so:
        wrong.append(what)
        print(more() if callable(more) else more)
    return is_so


def until(what, seconds=10):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if what():
            return True
        time.sleep(0.05)
    return False


def children(pid):
    """What a process started, by its command line."""
    found = subprocess.run(["pgrep", "-P", str(pid)], capture_output=True, text=True).stdout.split()
    return {int(p): subprocess.run(["ps", "-o", "command=", "-p", p], capture_output=True, text=True).stdout.strip() for p in found}


def server(app, part=""):
    """The process of a server, once it is there."""
    out = []
    until(lambda: out.extend(p for p, words in children(app).items() if f".server {part}".strip() in words) or out)
    return out[0] if out else 0


def is_running(pid):
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False


class App:
    def __init__(self, app, *flags):
        self.name = f"lost-{app}-{os.getpid()}"
        self.said = drive("start", app, *flags, "--light", "--name", self.name)
        lock = pathlib.Path(os.environ.get("TMPDIR") or "/tmp") / "miso-drive" / f"{self.name}.lock"
        self.pid = int(lock.read_text() or 0)

    def do(self, *lines):
        return drive("do", *lines, "--name", self.name)

    def tree(self):
        return drive("tree", "--full", "--name", self.name)

    def shows(self, words, seconds=10):
        return until(lambda: words in self.tree(), seconds)

    def stop(self):
        return drive("stop", self.name)


def text(top):
    folder, data = top / "lamp", top / "data"
    folder.mkdir()
    data.mkdir()
    (folder / "a.txt").write_text("one\n")
    app = App("text", folder, "--data", data)
    check("the project is there", app.shows("a.txt"), app.said)
    app.do("press a.txt", "key cmd+down", "type two", "key cmd+s")
    check("a save arrives", until(lambda: "two" in (folder / "a.txt").read_text()))

    files = server(app.pid, "files")
    os.kill(files, signal.SIGKILL)
    (folder / "meanwhile.txt").write_text("new\n")
    check("the files come back, with what changed meanwhile", app.shows("meanwhile.txt"), app.tree)
    app.do("key cmd+down", "type three", "key cmd+s")
    check("a save arrives there too", until(lambda: "three" in (folder / "a.txt").read_text()), app.tree)
    (folder / "later.txt").write_text("new\n")
    check("it tells what changes from then on", app.shows("later.txt"), app.tree)

    # It gets the save, and never answers.
    files = server(app.pid, "files")
    os.kill(files, signal.SIGSTOP)
    app.do("type four", "key cmd+s")
    time.sleep(0.3)
    os.kill(files, signal.SIGKILL)
    check("nobody says that it was saved", app.shows("it may be saved or not"), app.tree)
    check("and it wasn't written by itself", "four" not in (folder / "a.txt").read_text())
    app.do("pick 0")
    app.do("key cmd+s")
    check("the text is still there to be saved", until(lambda: "four" in (folder / "a.txt").read_text()), app.tree)

    os.kill(server(app.pid, "definitions"), signal.SIGKILL)
    check("the definitions start again", server(app.pid, "definitions") > 0)

    app.do("key ctrl+`")
    shells = server(app.pid, "shells")
    check("a shell runs", until(lambda: children(shells)))
    shell = next(iter(children(shells)), 0)
    os.kill(shells, signal.SIGKILL)
    check("a lost shell is told", app.shows("The shell is gone"), app.tree)
    check("it ends too", until(lambda: not is_running(shell)))

    app.do("press a.txt", "key cmd+down", "type five", "key cmd+s")
    everybody = list(children(app.pid))
    app.stop()
    check("what was saved right before the end is there", "five" in (folder / "a.txt").read_text())
    check("no server stays", until(lambda: not any(map(is_running, everybody))))

    app = App("text", folder, "--data", data)
    everybody = list(children(app.pid))
    os.kill(app.pid, signal.SIGKILL)
    check("three servers end when the app is lost", len(everybody) == 3 and until(lambda: not any(map(is_running, everybody))))


def git(top):
    drive("box", top / "box")
    repo = top / "box/home/lamp"

    def run(*words):
        subprocess.run(["git", "-C", repo, "-c", "user.name=T", "-c", "user.email=t@example.com", *words], check=True, capture_output=True)

    repo.mkdir()
    run("init", "-b", "main")
    run("config", "user.name", "T")
    run("config", "user.email", "t@example.com")
    (repo / "a.txt").write_text("one\n")
    run("add", ".")
    run("commit", "-m", "One")
    app = App("git", "--repo", repo)
    check("the repository is there", app.shows('"One"'), app.said)
    os.kill(server(app.pid), signal.SIGKILL)
    (repo / "meanwhile.txt").write_text("new\n")
    check("git comes back, with what changed meanwhile", app.shows("meanwhile.txt"), app.tree)

    # The hook keeps git at work until the server is gone.
    hook = repo / ".git/hooks/pre-commit"
    hook.write_text(f"#!/bin/sh\ntouch '{top}/began'\nsleep 2\n")
    hook.chmod(0o755)
    run("add", ".")
    app.shows("1 of 1 staged")
    app.do("key c", "type Two")
    runs = server(app.pid)
    # `do` answers only when git is done.
    asking = subprocess.Popen([sys.executable, ROOT / "scripts/drive.py", "do", "press Commit", "--name", app.name],
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    check("a commit begins", until((top / "began").exists), app.tree)
    os.kill(runs, signal.SIGKILL)
    asking.wait()
    check("nobody says that it worked", app.shows("Nobody knows whether that worked"), app.tree)
    check("it shows once git is done with it", app.shows('"Two"'), app.tree)
    log = subprocess.run(["git", "-C", repo, "log", "--format=%s"], capture_output=True, text=True).stdout.split()
    check("it was done once", log == ["Two", "One"], log)
    everybody = list(children(app.pid))
    os.kill(app.pid, signal.SIGKILL)
    check("its server ends when the app is lost", bool(everybody) and until(lambda: not any(map(is_running, everybody))))


def terminal(top):
    home = top / "home"
    home.mkdir()
    data = home / ".miso-shells"
    keeper = lambda: int((data / "server.pid").read_text()) if (data / "server.pid").exists() else 0
    app = App("terminal", home, "--home", home)
    try:
        lost_shells(app, home, keeper)
    finally:
        subprocess.run([ROOT / "build/shell.server", "--end", "--data", data])


def lost_shells(app, home, keeper):
    shells = keeper()
    check("the shell runs", until(lambda: children(shells)), app.said)
    app.do("type echo one > said", "key enter")
    check("it hears what is typed", until((home / "said").exists))
    shell = next(iter(children(shells)), 0)
    os.kill(shells, signal.SIGKILL)
    check("a lost shell is told", app.shows("The shell is gone"), app.tree)
    app.do("key cmd+t")
    check("the next one runs", until(lambda: keeper() != shells and children(keeper())), app.tree)
    again = keeper()
    app.do("type echo two > again", "key enter")
    check("it hears what is typed too", until((home / "again").exists), app.tree)
    check("a shell ends with its server", until(lambda: not is_running(shell)))
    app.do("type i=0; while sleep 0.1; do i=$((i+1)); echo $i > count; echo \"\x1b[31mcount $i\"; done", "key enter")
    count = lambda: int((home / "count").read_text().strip() or 0) if (home / "count").exists() else 0
    check("a counter runs", until(lambda: count() > 3), app.tree)
    os.kill(app.pid, signal.SIGKILL)
    until(lambda: not is_running(app.pid))
    was = count()
    check("it goes on when the app is lost", until(lambda: count() > was + 5))
    drive("stop", app.name)
    app = App("terminal", "--home", home)
    check("the next window has it, and what it wrote before", app.shows(f"count {was}"), app.tree)
    check("the server is the same", keeper() == again)
    app.do("key ctrl+c", "type echo three > third", "key enter")
    check("it hears what is typed there", until((home / "third").exists), app.tree)
    app.stop()


def code(top):
    """Miso Code itself, with a chat that has no agent: a shell beside it, the server of the chats, and the one of the shells."""
    folder, data, home = top / "lamp", top / "data", top / "home"
    for one in (folder, data / "chats", home):
        one.mkdir(parents=True)
    data.chmod(0o700)
    chat = {"id": {"text": "1"}, "harness": "Codex", "folder": str(folder), "title": "Lamp work", "changed": int(time.time())}
    (data / "chats/1.chat").write_text("Miso Agents 3\n" + json.dumps({"chat": chat}))
    # Without a home there are no agents to find.
    os.environ["MISO_PERSON_HOME"] = str(home)
    shells_in = data / "shells"
    keeper = lambda: int((shells_in / "server.pid").read_text()) if (shells_in / "server.pid").exists() else 0
    try:
        shells_beside(App("code", "--data", data), folder, data, keeper)
    finally:
        del os.environ["MISO_PERSON_HOME"]
        subprocess.run([ROOT / "build/shell.server", "--end", "--data", shells_in])
        # That of the chats goes on without a window, for the agents.
        if (data / "server.pid").exists():
            os.kill(int((data / "server.pid").read_text()), signal.SIGTERM)


def shells_beside(app, folder, data, keeper):
    chats = lambda: int((data / "server.pid").read_text()) if (data / "server.pid").exists() else 0
    check("the chat is there", app.shows("Lamp work"), app.said)
    check("nothing runs shells yet", not keeper())
    app.do("press Lamp work, Codex", "key cmd+t")
    check("a terminal can be opened", app.shows("Terminal"), app.tree)
    app.do("key enter")
    check("the shell runs", until(lambda: keeper() and children(keeper())), app.tree)
    # Otherwise what is typed would be a message to an agent.
    if not until(lambda: in_terminal(app)):
        return check("the terminal has the keyboard", False, app.tree)
    app.do("type i=0; while sleep 0.1; do i=$((i+1)); echo $i > count; echo count $i; done", "key enter")
    count = lambda: int((folder / "count").read_text().strip() or 0) if (folder / "count").exists() else 0
    check("a counter runs, in the folder of the chat", until(lambda: count() > 3), app.tree)
    (was, again) = (chats(), keeper())
    os.kill(was, signal.SIGKILL)
    check("the chats get another server", until(lambda: chats() not in (0, was) and is_running(chats())), app.tree)
    at = count()
    check("the counter goes on", until(lambda: count() > at + 5) and keeper() == again)
    check("the window still shows it", app.shows(f"count {count()}"), app.tree)
    os.kill(app.pid, signal.SIGKILL)
    until(lambda: not is_running(app.pid))
    at = count()
    check("it goes on when the app is lost too", until(lambda: count() > at + 5))
    drive("stop", app.name)
    app = App("code", "--data", data)
    app.shows("Lamp work")
    app.do("press Lamp work, Codex")
    check("the next window has its tab", app.shows('radio group "Tabs"'), app.tree)
    app.do("key ctrl+tab")
    check("the next window has what it wrote before", app.shows(f"count {at}"), app.tree)
    if check("the terminal has the keyboard there too", until(lambda: in_terminal(app)), app.tree):
        app.do("key ctrl+c", "type echo three > third", "key enter")
        check("it hears what is typed there", until((folder / "third").exists), app.tree)
    app.stop()


# In place of Claude Code. It works for about ten seconds, and writes down what it hears.
CLAUDE = """#!/usr/bin/python3
import json, os, sys, time
if "--replay-user-messages" not in sys.argv:
    sys.exit(1)
def say(**one):
    print(json.dumps(one), flush=True)
def heard(line):
    with open("asked", "a") as f:
        f.write(line)
heard(sys.stdin.readline())
with open("agents", "a") as f:
    f.write(f"{os.getpid()}\\n")
say(type="system", subtype="init", session_id="s1")
for n in range(100):
    say(type="assistant", message={"id": f"m{n}", "content": [{"type": "text", "text": f"Step {n}."}]})
    time.sleep(0.1)
say(type="assistant", message={"id": "n", "content": [{"type": "text", "text": "All done."}]})
say(type="result", subtype="success", is_error=False, session_id="s1")
for line in sys.stdin:
    heard(line)
with open("ends", "a") as f:
    f.write("end\\n")
"""


def agents(top):
    """An agent of Miso Code, whose server ends again and again while it works, and then the app too."""
    folder, data, home = top / "lamp", top / "data", top / "home"
    for one in (folder, data / "chats", home / "programs"):
        one.mkdir(parents=True)
    data.chmod(0o700)
    chat = {"id": {"text": "1"}, "harness": "Claude", "folder": str(folder), "title": "Lamp work", "changed": int(time.time())}
    (data / "chats/1.chat").write_text("Miso Agents 3\n" + json.dumps({"chat": chat}))
    # These come before any real ones, so that no real agent ever runs here.
    for name in ("claude", "codex", "opencode"):
        program = home / "programs" / name
        program.write_text(CLAUDE if name == "claude" else "#!/bin/sh\nexit 1\n")
        program.chmod(0o700)
    for file in (".zprofile", ".zshrc", ".profile", ".bash_profile"):
        (home / file).write_text(f"export PATH='{home}/programs':$PATH\n")
    os.environ["MISO_PERSON_HOME"] = str(home)
    chats = lambda: int((data / "server.pid").read_text()) if (data / "server.pid").exists() else 0
    try:
        agent_goes_on(App("code", "--data", data), folder, data, chats)
    finally:
        del os.environ["MISO_PERSON_HOME"]
        if is_running(chats()):
            os.kill(chats(), signal.SIGTERM)


def chat_in(data):
    return json.loads((data / "chats/1.chat").read_text().split("\n", 1)[1])


def said(data):
    """The answers in the chat."""
    blocks = [e["block"] for e in chat_in(data).get("entries", [])]
    return [b["Reply"]["0"] for b in blocks if "Reply" in b]


def agent_goes_on(app, folder, data, chats):
    lines = lambda name: (folder / name).read_text().splitlines() if (folder / name).exists() else []
    check("the chat of the agent is there", app.shows("Lamp work"), app.said)
    app.do("press Lamp work, Claude Code", "type Hello lamp", "key enter")
    if not check("the agent works", until(lambda: lines("agents")), app.tree):
        return
    agent = int(lines("agents")[0])
    check("what it says is written down", until(lambda: "Step 3." in said(data)), said(data))
    # After four quick ends the app would wait for the person.
    for wait in (0, 0.05, 0.9):
        time.sleep(wait)
        was = chats()
        os.kill(was, signal.SIGKILL)
        check("the chats get another server", until(lambda: chats() not in (0, was) and is_running(chats())), app.tree)
    check("the agent goes on", is_running(agent) and not lines("ends"))
    os.kill(app.pid, signal.SIGKILL)
    until(lambda: not is_running(app.pid))
    drive("stop", app.name)
    os.kill(chats(), signal.SIGKILL)
    check("it goes on when nothing of Miso Code is there", until(lambda: lines("ends"), 1) or is_running(agent))
    time.sleep(1)
    app = App("code", "--data", data)
    check("the next window hears of its end", app.shows("Lamp work, Claude Code, unread", 20), app.tree)
    app.do("press Lamp work, Claude Code, unread")
    check("it shows what the agent said last", app.shows("All done."), app.tree)
    check("the turn is over", until(lambda: chat_in(data)["runs"] == []))
    texts = said(data)
    check("everything that it said is there once", texts == [f"Step {n}." for n in range(100)] + ["All done."], texts)
    check("it was asked once", len(lines("asked")) == 1 and "Hello lamp" in lines("asked")[0], lines("asked"))
    check("one agent ran, to its own end", len(lines("agents")) == 1 and lines("ends") == ["end"])
    check("nothing is left of it", not list((data / "turns").iterdir()) and not is_running(agent))
    app.stop()


def in_terminal(app):
    return any('text entry area "Terminal"' in line and "(focused)" in line for line in app.tree().splitlines())


def main():
    for part in (text, git, terminal, code, agents):
        # The path of a socket has room for 104 characters, and the person's own temporary folder takes half of them.
        top = pathlib.Path(os.path.realpath(tempfile.mkdtemp(prefix=f"miso-lost-{os.getpid()}-", dir="/tmp")))
        try:
            part(top)
        finally:
            drive("stop", f"lost-{NAMES.get(part.__name__, part.__name__)}-{os.getpid()}")
            shutil.rmtree(top, ignore_errors=True)
    print(f"{len(wrong)} faults")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
