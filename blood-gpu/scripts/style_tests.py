#!/usr/bin/env python3
"""Tests of style.py, which ./b style runs first. A small workspace that keeps every rule must pass, and in a copy with
one offence after the other each must be found, by its rule and in its package, and nothing else. The pinned compiler
maps and lints both, so this also notices when it words something in a new way.

A new rule needs both here: something close to it that is fine in GOOD, and an offence in BAD."""
import contextlib
import io
import json
import pathlib
import re
import subprocess
import sys
import tempfile

import engine_files
import reach
import style

REPOSITORY = style.ROOT
LONG = "a" * 121

GOOD = {
    "b": f'''#!/bin/sh
set -eu
case "$1" in help) printf '  ./b %s\\n' 'check       all' 'build, lint, map, show   of the compiler'; exit ;; esac
root="{REPOSITORY}"
blood=$(sh "$root/scripts/toolchain.sh")
. "$root/scripts/compiler-env.sh"
cd "$(dirname "$0")"
case "$1" in
check) exec "$blood" "$@" ;;
esac
exec "$blood" "$@"
''',
    "workspace.blood": f'''Workspace {{
    members: ["apps/*", "pkg/*", "apps/one/*", "apps/one/notes/*", "apps/two/*"]
    toolchain: "{(REPOSITORY / "workspace.blood").read_text().split('toolchain: "')[1].split('"')[0]}"
}}
''',
    "README.md": '''[Structure](docs/STRUCTURE.md), `./b check`, `--loud NAME`, `MISO_QUIET=1` and `words.Word.of`.

```sh
./b check --loud a.txt   # `--never` and MISO_NEVER are only a remark
```
''',
    "docs/TOOLS.md": "```sh\n./b check  # all\n./b build\n./b lint\n./b map\n./b show\n```\n",
    "scripts/run.sh": 'test "$1" = --loud && echo "$MISO_QUIET"\n',
    "docs/STRUCTURE.md": '''See `apps/one/main.blood`, in `apps/one`, and `apps/NAME/main.blood`.

| Package | What it is | Uses |
|---|---|---|
| `apps/one` | An app | `one.notes`, `one.notes.live`, `one.notes.screens`, `words` |
| `apps/two` | Another | `words` |
| `pkg/words` | Shared | nothing |
| `pkg/ui` | The engine | nothing |

| Package | Folders |
|---|---|
| `apps/one` | `above`, files, `below` |
| `apps/two` | files |
''',
    "docs/ENGINE.md": '''## Files that only we have

| File | What it does |
|---|---|
| `extra.blood` | more |

## The rest
''',
    "scripts/upstream-files.txt": "pkg/ui/package.blood\npkg/ui/ui.blood\n",
    "pkg/ui/package.blood": 'Package { name: "ui", caps: [] }\n',
    "pkg/ui/ui.blood": f"namespace ui\n\n// {LONG}\npub enum Side {{ Left, Right, Middle }}\n",
    "pkg/ui/extra.blood": "namespace ui\n\npub fn two() -> u64 { 2 }\n",
    "pkg/words/package.blood": 'Package { name: "words", caps: [] }\n',
    "pkg/words/words.blood": f'''namespace words

pub enum Tone {{ Calm, Loud, Odd }}
pub enum Fault {{ Gone, Full(u64) }}
pub struct Word {{ pub text: str, priv weight: u64 }}
pub fn Word.of(text: str) -> Word {{ Word {{ text: text.clone(), weight: 1 }} }}
pub fn Word.weight(w: Word) -> u64 {{ w.weight }}
pub fn prose() -> str {{ "{LONG}" }}
pub fn many(a: u64, b: u64, c: u64, d: u64, e: u64, f: u64, g: u64, h: u64) -> u64 {{ a + b + c + d + e + f + g + h }}
pub fn level(t: Tone, n: u64) -> u64 {{
    let by_tone: u64 = match t {{
        .Calm => 1
        .Loud | .Odd => 2
    }}
    let by_number: u64 = match n {{
        0 => 1
        _ => 2
    }}
    by_tone + by_number + helped()
}}
pub fn checked(n: u64) -> Result<u64, Fault> {{ if n > 3 {{ .Err(.Full(n)) }} else {{ .Ok(n) }} }}
pub fn is_plain(t: Tone) -> bool {{ !(t is .Odd) }}
pub fn first(t: Option<str>) -> u64 {{
    match t {{
        .Some(_) => 1
        _ => 0
    }}
}}
''',
    "pkg/words/native.c": '''// The numbers of `native.blood`.
enum { MARK_ONE = 1, MARK_TWO };
// In the order of `Tone` in `words.blood`.
enum { TONE_CALM = 3, TONE_LOUD, TONE_ODD };
// In the order of `Fault` in `words.blood`.
enum { FAULT_GONE, FAULT_FULL };
static const int64_t FAR = 1ll << 40;
#define UI_WIDE 0x10u  // as WIDE
#define PREFIX ".part-"
#define UNSHARED 7
''',
    "pkg/words/native.blood": '''namespace words

pub const MARK_ONE: u64 = 1
pub const MARK_TWO: u64 = 1u64 << 1
pub const FAR: i64 = 1_099_511_627_776
pub const WIDE: u32 = 16u32
pub const PREFIX: str = ".part-"
''',
    "pkg/words/help.blood": "namespace words\n\nfn helped() -> u64 { one() }\npriv fn one() -> u64 { 1 }\n",
    "pkg/words/words_tests.blood": '''namespace words

fn weighed(text: str) -> u64 { Word.of(text).weight() }
test "a word has a weight" {
    assert weighed("a") == 1
    for n in [1u64, 2] { if n > 1 { assert checked(n) is .Ok(_) } }
}
''',
    "apps/one/package.blood": '''/// Joint: an app.
Package {
    name: "one"
    caps: [.Fs]
    deps: [
        Dep { name: "one.notes" }, Dep { name: "one.notes.live", caps: [.Fs] }, Dep { name: "one.notes.screens" }
        Dep { name: "words" }
    ]
}
''',
    "apps/one/main.blood": '''namespace one.main

fn main() {
    let n = one.notes.Note { title: "a" }
    let _ = dbg(one.notes.screens.drawn(n))
    let _ = dbg(one.below.under())
    let _ = dbg("${words.level(.Calm, 1)}")
    provide { std.sys.SystemFs } { let _ = dbg("${one.notes.live.is_kept(n)}") }
}
''',
    "apps/one/above/above.blood": "namespace one.above\n\npub fn over() -> str { one.below.under() }\n",
    "apps/one/below/below.blood": '''namespace one.below

pub fn under() -> str { "under" }
''',
    "apps/one/notes/package.blood": '/// Words: a note.\nPackage { name: "one.notes", caps: [], deps: [Dep { name: "words" }] }\n',
    "apps/one/notes/notes.blood": '''namespace one.notes

pub struct Note { pub title: str }
pub fn Note.word(n: Note) -> words.Word { words.Word.of(n.title) }
''',
    "apps/one/notes/screens/package.blood":
        '/// Tool: draws it.\nPackage { name: "one.notes.screens", caps: [], deps: [Dep { name: "one.notes" }] }\n',
    "apps/one/notes/screens/screens.blood": '''namespace one.notes.screens

pub fn drawn(n: one.notes.Note) -> str { n.title.clone() }
''',
    "apps/one/notes/live/package.blood":
        '/// Line: the disk.\nPackage { name: "one.notes.live", caps: [.Fs], deps: [Dep { name: "one.notes" }] }\n',
    "apps/one/notes/live/live.blood": '''namespace one.notes.live

pub fn is_kept(n: one.notes.Note) -> bool needs { std.sys.Fs } {
    // Whoever can't read it has no note either.
    std.sys.Fs.exists(n.title) ?? false
}
''',
    "apps/two/package.blood": '/// Joint: another.\nPackage { name: "two", caps: [], deps: [Dep { name: "words" }] }\n',
    "apps/two/main.blood": '''namespace two.main

fn main() { let _ = dbg("${words.level(.Loud, 0)} ${words.is_plain(.Odd)} ${words.first(.None)} ${words.prose()}") }
''',
}

# Each offence as (its rule, its package, words of what is said about it, the file, the text to put at its end). With
# `old` before that text, it takes the place of `old`.
BAD = [
    ("long", "pkg/words", "words.blood:", "pkg/words/words.blood", f"pub const {LONG}: u64 = 1\n"),
    ("long", "pkg/words", "help.blood:", "pkg/words/help.blood", f"// {LONG}\n"),
    ("params", "pkg/words", "too_many takes 9", "pkg/words/words.blood",
        "pub fn too_many(\n    a: u64, b: u64, c: u64\n    d: u64, e: u64, f: u64, g: u64, h: u64, i: u64\n) -> u64 {\n"
        "    a + b + c + d + e + f + g + h + i\n}\n"),
    ("pipes", "pkg/words", "write |u64| with an arrow", "pkg/words/words.blood",
        "pub fn worked(work: |u64| -> u64) -> u64 { work(1) }\n"),
    ("lint", "pkg/words", "conditional_assert", "pkg/words/words_tests.blood",
        'test "a check: in a branch. words.b" { for n in [1u64, 2] { if n > 1 { assert checked(n) is .Ok(_) } } }\n'),
    ("lint", "pkg/words", "assertless_test", "pkg/words/words_tests.blood",
        'test "nothing is checked" { let _ = level(.Calm, 2) }\n'),
    ("lint", "pkg/words", "unused_local", "pkg/words/words.blood",
        "pub fn idle() -> u64 {\n    let rest: u64 = 1\n    2\n}\n"),
    ("lint", "apps/one/notes/live", "unused_needs", "apps/one/notes/live/live.blood",
        "pub fn asks_much() -> u64 needs { std.sys.Fs } { 1 }\n"),
    ("lint", "apps/one/notes/live", "unused_fails", "apps/one/notes/live/live.blood",
        "pub enum Lost { Once }\npub fn never_fails() -> u64 fails { Lost } { 1 }\n"),
    ("uses", "apps/one", "one/below uses apps/one/above", "apps/one/below/below.blood",
        "pub fn upwards() -> u64 { one.above.high() }\n"),
    ("uses", "apps/one", "no place for `aside`", "apps/one/main.blood",
        "pub fn sideways() -> u64 { one.aside.far() }\n"),
    ("uses", "apps/one", "lists `ghost`", "docs/STRUCTURE.md", ("`below` |", "`below`, `ghost` |")),
    ("uses", "apps/two", "names `idle`", "apps/two/package.blood",
        ('Dep { name: "words" }', 'Dep { name: "words" }, Dep { name: "idle" }')),
    ("uses", "apps/two", "name different packages", "apps/two/package.blood", ""),
    ("uses", "pkg/words", "name different packages", "docs/STRUCTURE.md",
        ("| Shared | nothing |", "| Shared | `ui` |")),
    ("layers", "apps/one/notes", "is a model package and uses `one.marks.screens`", "apps/one/notes/package.blood",
        ('[Dep { name: "words" }', '[Dep { name: "words" }, Dep { name: "one.marks.screens" }')),
    ("layers", "apps/one/notes", "`std.sys.Fs` belongs", "apps/one/notes/notes.blood",
        "pub fn asks_disk() -> bool needs { std.sys.Fs } fails { std.sys.IoError } { std.sys.Fs.exists(\"a\")? }\n"),
    ("layers", "apps/one/notes", "`std.sys.Fs` belongs", "apps/one/notes/notes.blood", ""),
    ("layout", "pkg/idle", "only two needs it", "pkg/idle/package.blood", 'Package { name: "idle", caps: [] }\n'),
    ("layout", "pkg/misnamed", "is called `other`", "pkg/misnamed/package.blood",
        'Package { name: "other", caps: [] }\n'),
    ("layout", "pkg/misnamed", "no app needs it", "pkg/misnamed/package.blood", ""),
    ("layout", "apps/two", "which belongs to one", "apps/two/package.blood",
        ('"idle" }', '"idle" }, Dep { name: "one.notes" }, Dep { name: "two.words" }')),
    ("layout", "apps/one/notes/deep", "only `screens` and `live`", "apps/one/notes/deep/package.blood",
        '/// Words: deep.\nPackage { name: "one.notes.deep", caps: [] }\n'),
    ("layout", "strays", "packages are in", "strays/a.blood", "namespace strays\n"),
    ("cases", "pkg/words", "`!` before several cases", "pkg/words/words.blood",
        "pub fn is_calm(t: Tone) -> bool { !(t is .Loud | .Odd) }\n"),
    ("cases", "pkg/words", "`_` stands for cases of Tone", "pkg/words/words.blood",
        "pub fn rest(t: Tone) -> u64 {\n    match t {\n        .Calm => 1\n        _ => 2\n    }\n}\n"),
    ("cases", "pkg/words", "`other` stands for cases of Fault", "pkg/words/words.blood",
        "pub fn named(f: Fault) -> u64 { match f { .Full(n) => n, other => if other is .Gone { 1 } else { 2 } } }\n"),
    ("cases", "pkg/words", "a list of all cases of Tone", "pkg/words/words.blood",
        "pub fn tones() -> Vec<Tone> { [.Calm, .Loud, .Odd] }\n"),
    ("dropped", "apps/one/notes/live", "a failure is dropped", "apps/one/notes/live/live.blood",
        "\n\n\npub fn is_there(path: str) -> bool needs { std.sys.Fs } { std.sys.Fs.exists(path) ?? false }\n"),
    ("dropped", "apps/one/notes/live", "a failure is dropped", "apps/one/notes/live/live.blood",
        "\n\n\npub fn remove(path: str) needs { std.sys.Fs } { std.sys.Fs.remove(path) ?? () }\n"),
    ("worded", "pkg/words", "only a sentence", "pkg/words/words.blood",
        'pub fn told(n: u64) -> Result<u64, str> { if n > 3 { .Err("full") } else { .Ok(n) } }\n'),
    ("bare", "pkg/words", "alone is used only in its file", "pkg/words/help.blood", "fn alone() -> u64 { 2 }\n"),
    ("bare", "pkg/words", "abroad is used by another package", "pkg/words/help.blood", "fn abroad() -> u64 { 2 }\n"),
    ("tests", "pkg/words", "has tried", "pkg/words/help.blood", 'test "it is tried" { assert tried() == 3 }\n'),
    ("fields", "pkg/words", "Open.a is open", "pkg/words/words.blood", "pub struct Open { a: u64, pub b: u64 }\n"),
    ("engine", "pkg/ui", "more.blood is ours alone", "pkg/ui/more.blood", "namespace ui\n"),
    ("engine", "pkg/ui", "ui.blood is upstream's too", "docs/ENGINE.md",
        ("| `extra.blood` |", "| `extra.blood`, `ui.blood`, `gone.blood` |")),
    ("engine", "pkg/ui", "gone.blood is gone", "docs/ENGINE.md", ""),
    ("caps", "apps/two", "has no `caps`", "apps/two/package.blood", ("caps: [], ", "")),
    ("caps", "apps/one", "has .Net, which nothing", "apps/one/package.blood",
        ("caps: [.Fs]\n", "caps: [.Fs, .Net]\n")),
    ("caps", "apps/one", "gives `words` .Fs", "apps/one/package.blood",
        ('Dep { name: "words" }', 'Dep { name: "words", caps: [.Fs] }')),
    ("numbers", "pkg/words", "MARK_THREE has no `const` in native.blood", "pkg/words/native.c",
        ("MARK_TWO }", "MARK_TWO, MARK_THREE }")),
    ("cached", "pkg/words", "no test that links it is cached", "pkg/words/native.c",
     ("// The numbers of", "__attribute__((constructor)) static void f(void) {}\n// The numbers of")),
    ("numbers", "pkg/words", "the cases of `Tone`", "pkg/words/native.c",
        ("TONE_LOUD, TONE_ODD", "TONE_ODD, TONE_LOUD")),
    ("numbers", "pkg/words", "the cases of `Fault`", "pkg/words/native.c", ("FAULT_FULL", "FAULT_FULL = 5")),
    ("numbers", "pkg/words", "FAR is 1099511627776, and 5 in", "pkg/words/native.blood", ("1_099_511_627_776", "5")),
    ("numbers", "pkg/words", "UI_WIDE is 16, and 17 in", "pkg/words/native.blood", ("16u32", "17u32")),
    ("numbers", "pkg/words", "PREFIX is .part-, and .piece- in", "pkg/words/native.blood", (".part-", ".piece-")),
    ("kinds", "apps/one/notes", "is a Words and uses apps/one/marks/screens, a Part", "apps/one/notes/notes.blood", ""),
    ("kinds", "apps/two/words", "begins without its kind", "apps/two/words/package.blood",
        'Package { name: "two.words", caps: [] }\n'),
    ("kinds", "apps/two/words", "hides the package `words`", "apps/two/words/package.blood", ""),
    ("kinds", "apps/one/notes", "`std.sys.Fs` in Words", "apps/one/notes/notes.blood", ""),
    ("kinds", "apps/one/notes", "`pub fn State.on` in Words", "apps/one/notes/takes.blood", ""),
    ("kinds", "apps/one/notes", "`on` takes 4 things (a, b, c, d)", "apps/one/notes/takes.blood",
        "namespace one.notes\n\npub struct State { pub open: bool }\npub fn State.on(mut s: State, a: u8, b: u8, c: u8, d: u8) {}\n"),
    ("joint", "apps/two", "State holds 62 fields", "apps/two/state.blood", ""),
    ("room", "apps/two", "11 files side by side", "apps/two/f1.blood", ""),
    ("room", "apps/two", "f1.blood has 402 lines", "apps/two/f1.blood", ""),
    ("joint", "apps/two", "flows beside its own files", "apps/two/f1.blood", ""),
    ("joint", "apps/two", "State has 31 fields", "apps/two/state.blood", ""),
    ("joint", "apps/one", "writes `mine.open`", "apps/one/mine.blood",
        "namespace one.main\n\npub struct State {\n    pub mine: one.notes.State\n}\n"
        "pub fn State.shut(mut s: State) { s.mine.open = false }\n"),
    ("near", "apps/two", "is `words` here", "apps/two/f1.blood", ""),
    ("docs", "docs", "there is no gone.blood", "docs/ENGINE.md", ""),
    ("docs", "docs", "there is no nowhere.blood", "docs/STRUCTURE.md", "\nSee `nowhere.blood`.\n"),
    ("docs", "docs", "there is no one/main.blood", "docs/STRUCTURE.md", "\nSee `one/main.blood`.\n"),
    ("docs", "docs", "there is no apps/three", "docs/STRUCTURE.md", "\nSee `apps/three`.\n"),
    ("docs", "docs", "there is no docs/GONE.md", "README.md", "\n[Gone](docs/GONE.md)\n"),
    ("docs", "docs", "./b has no dance", "README.md", "\n```sh\n./b dance\n```\n"),
    ("docs", "docs", "./b help leaves out sing", "b", ("\ncheck) exec", "\nsing) ;;\ncheck) exec")),
    ("docs", "docs", "no block of commands has ./b sing", "b", ""),
    ("docs", "docs", "./b help has hum, and ./b doesn't", "b", ("'check       all'", "'check       all' 'hum  a tune'")),
    ("docs", "docs", "nothing takes --silent", "README.md", "\n`--silent` helps.\n"),
    ("docs", "docs", "nothing takes -AppleLoud", "README.md", "\n`-AppleLoud Always` too.\n"),
    ("docs", "docs", "nothing reads MISO_SILENT", "README.md", "\n`MISO_SILENT=1` too.\n"),
    ("docs", "docs", "nothing is called words.Word.weigh", "README.md", "\n`words.Word.weigh()` does it.\n"),
    ("docs", "docs", "nothing compiles this code", "docs/STRUCTURE.md", "\n```blood\nfn a() {}\n```\n"),
]
# What the offences above need around them.
AROUND = {
    "workspace.blood": ('"apps/one/notes/*"', '"apps/one/notes/*", "apps/one/marks/*"'),
    "apps/one/marks/screens/package.blood": '/// Part: marks.\nPackage { name: "one.marks.screens", caps: [] }\n',
    "apps/one/marks/screens/screens.blood": "namespace one.marks.screens\n\npub fn mark() -> u64 { 1 }\n",
    "apps/one/notes/notes.blood": "pub fn Note.marked(n: Note) -> u64 { one.marks.screens.mark() }\n",
    "apps/one/above/above.blood": "pub fn high() -> u64 { 1 }\n",
    "apps/one/aside/aside.blood": "namespace one.aside\n\npub fn far() -> u64 { 1 }\n",
    "pkg/words/words_tests.blood": "fn tried() -> u64 { 3 }\n",
    "apps/two/main.blood": "pub fn others() -> u64 { words.abroad() + one.notes.Note { title: \"\" }.title.len() }\n",
    "apps/two/words/words.blood": "namespace two.words\n\npub const TWO: u64 = 2\n",
    "apps/two/f1.blood": "namespace two\n\npub fn f1() -> u64 { two.words.TWO }\n" + "// more\n" * 399,
    **{f"apps/two/f{n}.blood": f"namespace two\n\npub fn f{n}() -> u64 {{ {n} }}\n" for n in range(2, 10)},
    "apps/two/state.blood":
        "namespace two\n\npub struct State {\n    pub held: Held\n" + "".join(f"    pub a{n}: u64\n" for n in range(30)) + "}\n"
        + "pub struct Held {\n" + "".join(f"    pub b{n}: u64\n" for n in range(31)) + "}\n",
    "pkg/idle/idle.blood": "namespace idle\n\npub fn one() -> u64 { 1 }\n",
    "pkg/misnamed/misnamed.blood": "namespace other\n",
    "apps/one/notes/deep/deep.blood": "namespace one.notes.deep\n",
}


def written(folder, files):
    for path, text in files.items():
        file = folder / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text)
    (folder / "b").chmod(0o755)
    subprocess.run(["git", "init", "-q", folder], check=True)


def changed(files, changes):
    files = dict(files)
    for path, change in changes:
        if isinstance(change, tuple):
            assert files[path].count(change[0]) == 1, (path, change)
            files[path] = files[path].replace(*change)
        else:
            files[path] = files.get(path, "") + change
    return files


def findings(folder):
    """What style.py finds when `folder` is the repository, as (rule, package, message)."""
    folder = folder.resolve()
    style.ROOT = engine_files.ROOT = folder
    style.STRUCTURE = folder / "docs/STRUCTURE.md"
    engine_files.GUIDE = folder / "docs/ENGINE.md"
    engine_files.UPSTREAM = folder / "scripts/upstream-files.txt"
    style.ALONE = {"pkg/ui": "the engine"}
    style.KINDS = {"pkg/words": "model"}
    return [(rule, where, one) for (where, rule), all_ in style.findings(False).items() for one in all_]


# For the rule `reach`: an item, who uses it, and what is wrong with that. The compiler needs minutes to say who uses
# what, so here a table says it.
REACH = [
    ("pub fn T.f(t: T) {}", "a.T.f", {"pkg/b/b.blood"}, None),
    ("fn T.f(t: T) {}", "a.T.f", {"pkg/b/b.blood"}, "make it `pub`"),
    ("fn g() {}", "a.g", {"pkg/a/more.blood"}, None),
    ("pub fn g() {}", "a.g", {"pkg/a/more.blood"}, "leave out `pub`"),
    ("priv fn h() {}", "a.h", {"pkg/a/a.blood"}, None),
    ("fn h() {}", "a.h", {"pkg/a/a.blood"}, "make it `priv`"),
    ("priv fn i() {}", "a.i", set(), "take it out"),
]
# A caller in another package that the compiler names for two methods `look`, because it doesn't know whose it is.
CLAIMED = {"pkg/a/a.blood": "namespace a\n\nfn T.look(t: T) {}\n"}
CLAIMED_TOO = {"pkg/ui/ui.blood": "namespace ui\n\npub fn View.look(v: View) {}\n"}


def reach_mistakes():
    """What the rule `reach` says wrongly or not at all."""
    asked = reach.callers
    for item, name, files, words in REACH:
        reach.callers = lambda root, names: {name: {(file, "caller") for file in files}}
        package = lambda path: path.rsplit("/", 1)[0]
        sources = {"pkg/a/a.blood": f"namespace a\n\n{item}\n"}
        found = [line for _, line in reach.wrong(None, sources, package, lambda where: False)]
        if len(found) != bool(words) or (words and words not in found[0]):
            yield f"reach says {found} of `{item}`, not {words}"
    reach.callers = lambda root, names: {name: {("pkg/b/b.blood", "b.f")} for name in names}
    found = [line for _, line in reach.wrong(None, CLAIMED, package, lambda where: False, CLAIMED_TOO)]
    if found:
        yield f"reach says {found} of a caller that two methods claim"
    reach.callers = lambda root, names: {name: set() for name in names}
    waits = {"pkg/a/a.blood": "namespace a\n\npub fn T.go(t: T) {}\n\npub fn line() {}\n\npub fn T.stay(t: T) {}\n"}
    told = reach.promised("Call `T.go`. `a` has a `line()`.")
    found = [line for _, line in reach.wrong(None, waits, package, lambda where: False, told=told)]
    if len(found) != 1 or "T.stay" not in found[0]:
        yield f"reach says {found} where docs/SERVICES.md names T.go and line"
    reach.callers = asked


# What `outside` finds in a model, word by word.
OUTSIDE = """std.sys.Fs.stat(p) std.sys.FsSys std.sys.SystemFs std.sys.Net.dial(p) std.sys.Process.run(c) std.sys.Host
std.sys.Clock.now() std.sys.Env.var(p) std.sys.Random.next() std.sys.Stdio.eprintln(p) std.sys.command(p)
std.sys.read_text(p) std.sys.write_atomic(p) std.sys.spawn(c) std.process.exit(1) std.tasks.sleep(1) http.get(p)"""
INSIDE = "std.time.millis(1) std.sync.Mutex.new(1) std.path.join(p, p) std.json.decode(p) my.http"
# A line, and whether `dropped` finds something in it.
DROPS = [
    *((f"    let n = {call}(p) ?? 0", True) for call in (
        "std.sys.Fs.stat", "std.sys.Net.dial", "std.sys.Poll.wait", "std.sys.Process.run", "std.sys.Random.next",
        "std.sys.read_text", "std.sys.write_atomic", "std.sys.spawn", "private_files.read", "std.json.decode",
        "std.json.decode<Vec<u8>>")),
    ("    let n = words.many(p) ?? 0", False),
    ("    let _ = try save(p)", True),
    ("    save(p) ?? ()", True),
    ("    let n = try { save(p)? } catch { std.sys.IoError { .. } => 0 }", True),
    ("    let n = try { save(p)? } catch { std.sys.IoError { .. } => fail .Gone }", False),
    ("    let n = std.sys.Fs.stat(p) ?? fail .Gone", False),
    ("    let n = std.sys.Fs.stat(p) ?? return .Err(.Gone)", False),
    ("    let n = std.sys.Fs.stat(p) ?? return .None", True),
    ("    let n = std.sys.Fs.stat(p) ?? .None", True),
    ('    let n = std.sys.Fs.stat(p) ?? return "It is gone"', False),
    ('    let n = std.sys.Fs.stat(p) ?? return ""', True),
    ('    let n = (std.sys.Fs.stat(p) ?? 0) + (many(p) ?? return "It is gone")', True),
    ('    let n = std.sys.Fs.stat(p) ?? told("It is gone")', True),
    ("    let n = std.json.decode<Word>(p) ?? return .None", False),
    ("    // Nobody misses an old one.\n    let n = std.sys.Fs.stat(p) ?? 0", False),
    ("    // Nobody misses an old one.\n\n    let n = std.sys.Fs.stat(p) ?? 0", False),
    ("    // Nobody misses an old one.\n\n\n    let n = std.sys.Fs.stat(p) ?? 0", True),
    ("    // For now\n    let n = std.sys.Fs.stat(p) ?? 0", True),
]
WORDED = [("Result<u64, str>", 1), ("Result<Vec<u64>, str>", 1), ("Result<(u64, Word), str>", 1), ("Result<(), str>", 1),
          ("Result<str, Fault>", 0), ("Result<Vec<str>, Fault>", 0)]
PIPES = [("fn a(send: |move Msg| -> Out) {", 1), ("fn a(go: || -> (), of: |u64, str| -> u64) {", 2),
         ("v.scope(\"a\", |m: Msg| -> Out { .In(m) }) { mut v => s.draw(mut v) }", 1), ("let f = |a, b| a + b", 1),
         (".A | .B => f(|x| x + 1)", 1), ("one(), || two()", 1), ("a || b && (c || d) | e", 0), (".A\n    | .B(_) => 1", 0),
         ("let text = \"(|a| b)\" // f(|a| b)", 0), ("fn a(send: (move Msg) -> Out, of: u64 -> str) {", 0),
         ("on({ (m: Msg) -> Out => .In(m) }, { => 1 })", 0)]
# Whom a package of each kind may use.
KINDS = {("model", "model"), ("screens", "model"), ("screens", "screens"), ("live", "model"), ("live", "live")}


# What stands above and in the line of an alert, and whether `asks` has something to say. The app has the test "a late
# yes" and one with a long name, and another app has the test "elsewhere".
LONG_NAME = "a yes to what was asked hits nothing else, " + "whatever changed meanwhile, " * 3 + "ever"
ASKED = [
    ('// Answered late: "a late yes"', None),
    ("// Only tells.", None),
    ('// Why it asks at all.\n    // Answered late: "a late yes"\n    // Answered late: "it is tagged"', None),
    (f'// Answered late: "{LONG_NAME[:60]}\n    // {LONG_NAME[60:]}"', None),
    ("", "name the test"),
    ("// It is for whatever is there by then.", "name the test"),
    ("// Only tells who did it", "name the test"),
    ('// Answered late: "a late yes"\n', "name the test"),
    ('// Answered late: ""', "has no test"),
    ('// Answered late: "a later yes"', "has no test"),
    ('// Answered late: "elsewhere"', "has no test"),
    ('// Answered late: "a late yes"\n    // Answered late: "gone"', 'has no test "gone"'),
]
ALERTS = ['let a = ui.Alert.new<Msg>("Erase?", "")', 'cmds.alert(ui.Alert.new(t, x))', 'kit.dialog(mut v, "d", m, o, p, f) { mut v, w =>']


def asked_mistakes():
    """What the rule `asks` says wrongly or not at all."""
    tests = {
        "apps/a/b/b_tests.blood": f'test "a late yes" {{}}\n@tag("x") test "it is tagged" {{}}\ntest "{LONG_NAME}" {{}}\n',
        "apps/z/z_tests.blood": 'test "elsewhere" {}\n',
    }

    def said(path, text):
        texts = {**tests, path: text}
        return [line for _, line in style.asks({one: style.split(text)[0] for one, text in texts.items()}, texts)]
    for alert in ALERTS:
        for above, words in ASKED:
            found = said("apps/a/screens/a.blood", f"fn a() {{\n    let b = 1\n    {above}\n    {alert}\n}}\n")
            if len(found) != bool(words) or words and words not in found[0]:
                yield f"asks says {found} of {alert} under {above!r}, not {words}"
        for free in ("apps/a/samples/a.blood", "apps/a/a_tests.blood", "apps/pixelbook/a.blood"):
            if said(free, f"fn a() {{\n    {alert}\n}}\n"):
                yield f"asks finds {alert} in {free}"
    for name, count in (("in the package", 0), ("a late yes", 1)):
        text = f'// Answered late: "{name}"\nui.Alert.new()\ntest "in the package" {{}}\n'
        if len(said("pkg/leaving/leaving.blood", text)) != count:
            yield f"asks looks for the test of a package in the wrong place: {name}"
    if said("apps/a/a.blood", 'test "at the end" {}\n// Answered late: "at the end"\nui.Alert.new()\n'):
        yield "asks doesn't see a test beside the alert"


def pattern_mistakes():
    """What the rules that go by words miss of all the words they know, or find where nothing is."""
    kept, style.KINDS = style.KINDS, {"pkg/a": "model", "pkg/s": "screens", "pkg/l": "live"}
    for one in OUTSIDE.split():
        for where, finds in (("pkg/a", 1), ("pkg/s", 1), ("pkg/l", 0), ("pkg/unknown", 0)):
            if len(list(style.outside(f"{where}/a.blood", one))) != finds:
                yield f"layers finds {one} in {where} wrongly" if not finds else f"layers doesn't find {one} in {where}"
    yield from (f"layers says {one}" for one in style.outside("pkg/a/a.blood", INSIDE))
    style.KINDS = kept
    for line, finds in DROPS:
        if len(list(style.dropped("a.blood", line, style.split(line)[0]))) != finds:
            yield f"dropped {'misses' if finds else 'finds'} {line.strip()}"
    for text, finds in WORDED:
        if len(list(style.worded("a.blood", f"fn a() -> {text} {{"))) != finds:
            yield f"worded {'misses' if finds else 'finds'} {text}"
    for text, finds in PIPES:
        if len(list(style.pipes("a.blood", style.split(text)[0]))) != finds:
            yield f"pipes {'misses' if finds else 'finds'} {text}"
    for mine in ("model", "screens", "live"):
        for theirs in ("model", "screens", "live"):
            if style.crosses(mine, theirs) == ((mine, theirs) in KINDS):
                yield f"layers is wrong about a {mine} package that uses a {theirs} one"
        if not style.crosses(mine, None):
            yield f"layers lets a {mine} package use one whose kind nobody said"
    if style.crosses(None, "live"):
        yield "layers finds something in an app"


def ends(call):
    """Whether something ends without a failure, and what it prints."""
    said = io.StringIO()
    try:
        with contextlib.redirect_stdout(said):
            call()
    except SystemExit as end:
        return not end.code, said.getvalue() + str(end.code)
    return True, said.getvalue()


# What there is, what is allowed, the options, whether that passes, and what is allowed afterwards.
RUNS = [
    ({"long": 2}, {"long": 2}, [], True, {"long": 2}),
    ({"long": 3}, {"long": 2}, [], False, {"long": 2}),
    ({"long": 1}, {}, [], False, {}),
    ({}, {"long": 2}, [], True, {"long": 2}),
    ({"long": 1}, {"long": 2}, ["--shrink"], True, {"long": 1}),
    ({"long": 3}, {"long": 2}, ["--shrink"], False, {"long": 2}),
    ({"long": 1}, {}, ["--shrink"], False, {}),
    ({"long": 1, "params": 1}, {"long": 1}, ["--shrink"], False, {"long": 1}),
    ({}, {"long": 2, "reach": 3}, ["--shrink"], True, {"reach": 3}),
    ({"reach": 1}, {"reach": 3}, ["--shrink", "--reach"], True, {"reach": 1}),
]


def run_mistakes(folder):
    """What `main` does wrong with what is found and allowed, and whether a lint that didn't run passes."""
    kept = style.findings, style.ALLOWANCE, style.ROOT, sys.argv
    style.ALLOWANCE = folder / "allowance.json"
    for found, allowed, options, passes, after in RUNS:
        style.findings = lambda with_reach: {("pkg/a", rule): [f"{rule} {n}" for n in range(count)] for rule, count in found.items()}
        style.ALLOWANCE.write_text(json.dumps({"pkg/a": allowed} if allowed else {}))
        sys.argv = ["style.py", *options]
        ok, said = ends(style.main)
        left = json.loads(style.ALLOWANCE.read_text()).get("pkg/a", {})
        if ok != passes or left != after or not passes and "pkg/a has" not in said:
            yield f"{found} with {allowed} allowed and {options}: passes is {ok}, and {left} is allowed then"
    style.ROOT = folder
    for says, code, passes in (("", 0, True), ("", 1, False), ("a.b: warning lint[x]: y", 1, True),
                               ("a.b: warning lint[x]: y\n[check] rejected z", 1, False)):
        (folder / "b").write_text(f"#!/bin/sh\nprintf '%s' '{says}'\nexit {code}\n")
        (folder / "b").chmod(0o755)
        if ends(style.linted)[0] != passes:
            yield f"a lint that says {says!r} and ends with {code} {'fails' if passes else 'passes'}"
    style.findings, style.ALLOWANCE, style.ROOT, sys.argv = kept


def main():
    wrong = [*reach_mistakes(), *asked_mistakes(), *pattern_mistakes()]
    with tempfile.TemporaryDirectory(prefix="miso-style-") as top:
        wrong += run_mistakes(pathlib.Path(top))
    with tempfile.TemporaryDirectory(prefix="miso-style-") as top:
        good, bad = pathlib.Path(top, "good"), pathlib.Path(top, "bad")
        written(good, GOOD)
        wrong += [f"found in what keeps the rules: {one}" for one in findings(good)]
        written(bad, changed(GOOD, [*((path, text) for *_, path, text in BAD), *AROUND.items()]))
        left = findings(bad)
    for rule, where, words, *_ in BAD:
        match = next((one for one in left if one[:2] == (rule, where) and words in one[2]), None)
        if match:
            left.remove(match)
        else:
            wrong.append(f"not found: {rule} in {where}: {words}")
    wrong += [f"found, and nothing in BAD says so: {one}" for one in left]
    rules = set(re.findall(r"^  ([a-z]+) {2,}\w", style.__doc__, re.M))
    wrong += [f"BAD has nothing for the rule {rule}" for rule in sorted(rules - {rule for rule, *_ in BAD} - {"reach", "asks"})]
    if wrong:
        sys.exit("\n".join(["style_tests: style.py doesn't find what it should", *wrong]))
    print(f"ok: style_tests, {len(BAD) + sum(bool(words) for *_, words in REACH)} offences found")


if __name__ == "__main__":
    main()
