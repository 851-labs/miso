# Structure

## The folders

What belongs to one app is in that app’s folder. What several apps share, or what is general by nature, is a package in `pkg`.

| Folder | What it is |
|---|---|
| `apps/chat` | Miso’s chat with agents. It has no main of its own yet: its parts run in Pixelbook, its gallery |
| `apps/code` | Miso Code |
| `apps/file-explorer` | The File Explorer |
| `apps/git` | Miso Git |
| `apps/miso` | Miso, a window for the apps that you install in it |
| `apps/terminal` | Miso Terminal |
| `apps/pixelbook` | The gallery of the chat, which may use the chat’s packages |
| `apps/miso-ui` | The gallery of the kit. It also shows `apps/file-explorer/client/layouts` |
| `pkg` | What two or more apps use |

A package in the folder of an app is for that app alone. When a second one needs it, move it to `pkg`, or only its general part. `./b style` checks both. The few exceptions are in `GALLERIES`, `SHOWN` and `ALONE` in `scripts/style.py`.

## Find it

| You look for | It is in |
|---|---|
| One feature of the chat: accounts, server access, settings, files, the sidebar, places, decisions, changes | `apps/chat/NAME` |
| What every app does with settings | `pkg/settings`, `pkg/settings/files` for the disk, and `pkg/settings/rows` for the rows of their window |
| The files of a project, for Miso Code | `apps/code/shared/project`. Its windows are `apps/code/client/window` |
| The tiles beside the pages of Miso Code’s settings | `scripts/page_icons.py`, which draws them for `apps/code/client/page_icons` |
| Shells, and what runs in them | `pkg/shell`, and `pkg/shell/live` for this Mac |
| The terminal of Miso Code | `apps/code/client/window/console.blood` |
| The windows of Miso Terminal | `apps/terminal/client` |
| Messages that aren’t sent yet | `apps/chat/drafts` |
| The composer, sending a message, stopping a turn | `apps/chat/sending` |
| What the galleries show instead of a server | `apps/chat/samples`, and `samples` in each feature |
| The files of the whole Mac, for the File Explorer | `apps/file-explorer/shared/browser`, and `apps/file-explorer/client/outside` for Quick Look, the clipboard, sharing and drags out. `apps/file-explorer/client/panels` and `apps/file-explorer/client/drags` do what needs the window. `apps/file-explorer/client/views` remembers how each folder is shown |
| The list, the icon grid, the columns and the gallery of the File Explorer | `apps/file-explorer/client/layouts` draws them for any names. `apps/file-explorer/client/browser` fills them with files |
| The program that touches the files for the File Explorer | `apps/file-explorer/server`. It has no window, and `apps/file-explorer/shared/browser/asked.blood` is what both ends agree on |
| The program that `./b crash-trials` ends in the middle of file jobs, to look for losses | `apps/file-explorer/server/crash-tester`. It has no window |
| Branches, commits and changes of a git repository | `apps/git/shared/repository` |
| Conversations | `apps/chat/conversation`. The window around them is `apps/chat/window`, and what it draws is in `screens` there |
| A control, a color, a font size | `pkg/kit` |
| The code editor, and its Vim mode | `pkg/editor`, and `pkg/editor/vim` |
| The view of changes in files, and patches | `pkg/diff` |
| Where the letters of code are, where its lines wrap and its line numbers, for the editor and the diff | `pkg/kit/cells`, `pkg/kit/gutter.blood` and `pkg/kit/code_ink.blood` |
| The queue between a window and its worker | `pkg/worker`, and `pkg/core` for the tickets of answers |
| How an app starts: `--help`, why it refuses, with or without a window, the person’s home | `pkg/replay/start.blood` |
| A worker in another process | `pkg/remote`: the stream to it, the greeting, and what happens when it is lost |
| What every app does when it is asked to quit | `pkg/quitting` |
| The guard before an app that is tried out gets to real files | `pkg/trial` |
| Files that only this user can read | `pkg/private_files` |
| What several screens draw alike | `apps/chat/chrome` |
| How a transcript looks, and how it is read, selected and scrolled | `apps/chat/transcript`. It knows no conversation: `apps/chat/conversation/screens` makes its rows |
| How the composer looks, and its text, files and pickers | `apps/chat/composer`. It knows no account: `apps/chat/sending/screens` fills it in |
| Installing an app in Miso, and the file that an app is | `apps/miso/installed`. `apps/miso/commands.blood` does it in a terminal, and `miso.json` beside an app describes it |
| How the panes of Miso share its window | `apps/miso/layout` |
| An app of another process in a pane | `apps/miso/panes`, and `pkg/ui/mac/panes_mac.inc` with `guest_mac.inc` for the app's end |
| A shortcut | `apps/chat/shortcuts` |
| How the app talks to the server | `apps/chat/connection`, and `apps/chat/protocol` for what the server sends |
| Which window shows which project and account | `apps/chat/desk` |
| A page of the gallery | `apps/pixelbook/examples`, and the group in `apps/miso-ui/sections` for the kit |
| Layout, text, input, Metal, the Mac's window | `pkg/ui` |

An app that works with files, programs or the network has two ends, and a folder for each:

| Folder | Holds |
|---|---|
| `apps/NAME` | How it starts: `main.blood`, `args.blood`, `package.blood` and `miso.json`. It gives the client what it runs on |
| `apps/NAME/client` | What a person sees and touches, and what only the Mac in front of them has: the clipboard, drags, Quick Look. `client/connection` asks the server |
| `apps/NAME/server` | What reads and changes files and runs programs. It has no window |
| `apps/NAME/shared` | What both know: the questions and answers between them, the types in these, the services, and samples of them. Keep it small |

The client and the server never use each other, only `shared`: so they can be two programs, on two computers. Those of the File Explorer are two already, and in Miso Code and Miso Git the server still runs in the background of the app. Miso Terminal has only a client, as its shells run in `pkg/shell/live`, which Miso Code has too. Inside each folder there is a folder for each feature that keeps its own state and can be drawn or tested without the rest. The rest stays together. `./b style` checks the sides.

The chat is a client of Miso’s own server, and has one folder for each feature, with up to three small packages:

| Folder | Package | Holds |
|---|---|---|
| `apps/chat/accounts` | `chat.accounts` | State, rules, the service, and samples of it for galleries and tests |
| `apps/chat/accounts/screens` | `chat.accounts.screens` | What is drawn |
| `apps/chat/accounts/live` | `chat.accounts.live` | The layer that does the real work |

A feature has a `live` only when that has a worker or system calls of its own. Five features of the chat only follow the connection to the server, so their layers are in `apps/chat/desk`, and `Links` there holds them.

`./b style` checks that a model uses only models, that screens never use a live package, and that no packages go in a circle.

**The name of a package is its path** without `apps` or `pkg`, with a dot for each `/` and `_` for `-`: `apps/file-explorer/server/browser` is `file_explorer.server.browser`, and `pkg/settings/files` is `settings.files`. So a name says where to look. `./b style` checks that too.

## A part of the screen

Every part that keeps state has the same shape, from a menu in the kit to the whole window.

- `struct State` holds what it remembers. It has no handles and does no work of its own. What excludes each other is an enum, except where a case would hold text that is being edited: Blood can’t change a case in place, so every edit would take the text out and put it back, and one forgotten step would lose it. Such a state is a struct, with a function that says which kind it is.
- `enum Msg` lists what can happen to it.
- `on(mut s, move m, mut cmds)` is the only place that changes the state. Timers, focus, scrolling and the clipboard go through `cmds`.
- `draw(s, p, …, mut v)` reads the state and builds the frame. `p` is the palette. It changes nothing.
- `enum Out`, returned by `on`, tells the owner what it can't do itself, such as opening Settings. The owner decides.

The owner joins a part with `v.scope(key, OwnerMsg.Part)` for drawing and `cmds.scope(OwnerMsg.Part)` for messages. What lies over the whole window, such as an open menu, is in a separate `draw_over`.

## Add something

- **A control or a token** that two screens need: `pkg/kit`, with a section in Miso UI.
- **An app:** see below.
- **A feature:** a folder in its app’s folder and, for the chat, a story in Pixelbook. If it has `screens` or `live`, `workspace.blood` gets a line for the folder. [SERVICES.md](SERVICES.md) has the pattern.
- **A flag, a replay step or a number in the report:** `pkg/replay`.
- **What every app needs** of layout, text, input or rendering: `pkg/ui`. It follows upstream, so keep changes there small.

### An app

A folder in `apps` with a `main.blood` that uses `pkg/replay` is an app: `./b NAME`, `./b drive start NAME` and `./b help` find it by themselves. `apps/git` is the one to look at.

1. `apps/NAME/package.blood`: the name, `entry`, `caps`, and what it uses, with `ui`, `kit` and `replay` among it. Its first line is what `./b help` says of the app. Keep the empty `ffi` of `apps/git/package.blood`, which `./b drive` needs.
2. `apps/NAME/client`: `State` with a `replay.tools.Tools`, `Msg`, `windows`, `draw_window` and `on`. In `apps/git/client` they are in `state.blood`, `window.blood` and `update.blood`. `apps/NAME/main.blood` has `main`, which joins the ends. Take over the half of it that shows samples, and of `configure` in `args.blood` what reads the options. `pkg/replay/start.blood` has what every `main` begins with.
3. Its first feature: what it knows and asks for in `apps/NAME/shared/FEATURE`, what it draws in `apps/NAME/client/FEATURE`, and what does the work in `apps/NAME/server/FEATURE`. `apps/NAME/client/connection` joins the last two. `workspace.blood` gets `"apps/NAME/*"`, and `"apps/NAME/client/*"` and the like for the folders in them.
4. On this page: a row in the first table, one with what it uses and one with its folders.
5. `./b check` and `./b style` say what is still missing.

### A setting

In the File Explorer: an entry in `entries()` in `apps/file-explorer/client/settings.blood`, and the line that reads it. In Miso Code: an entry in `entries()` in `apps/code/client/window/settings/settings.blood`, and the line that reads it with `s.settings.is_on`, `number` or `word`. The row in the Settings window, the settings file and its checks come from the entry. Miso Code also searches it, and `code --settings` prints all of them. A setting that could make something run gets `runs: true`, so that a project can't choose it. A new command gets its row on the page with the keyboard shortcuts by itself.

In the chat, with the same `settings.Settings` below:

1. Add a field to `Preferences` in `apps/chat/settings/preferences.blood`, with its entry there.
2. Give it a row in `apps/chat/settings/screens/pages.blood`, and a `Msg` in `settings.blood` beside it that returns `Out.Prefer`.
3. Apply it in `Window.heed_settings` in `apps/chat/window/screens/window.blood`. The test "the window heeds every preference" fails until it knows the new one.

### A service

In the feature's folder:

1. `service.blood`: what can be asked, and what comes back.
2. `samples`: the mock, and one contract that every working layer has to keep.
3. `live`: the layer, if it has work of its own, with a `worker.Line` for its jobs and a worker that does them. `apps/file-explorer/client/views/live` is the shortest one.

### A transcript row

1. What the server or a sample says is a `Block` in `apps/chat/conversation/conversation.blood`. `transcript_plan.blood` beside it decides where the block goes in its turn.
2. `row_of` in `apps/chat/conversation/screens/rows.blood` turns it into a `chat.transcript.Row`. Use one of the shapes there are, if one fits.
3. A new look is a `Shape` with a constructor in `apps/chat/transcript/rows/rows.blood`. The compiler then asks for its text in `Row.read`, its height in `layout.blood` and its drawing in `view.blood`.

### A server command

1. Add it to `Command` in `apps/chat/connection/sync/method.blood`, with the server's method and grant.
2. Build its body in `apps/chat/connection/sync/writes.blood`, with `Api.prepare`, and test the bytes in `writes_tests.blood`.
3. What a person asks for is a call of the feature’s service. Its live layer checks it against the last snapshot and makes a `Job` of it, which `apps/chat/connection/link/jobs.blood` runs. `apps/chat/desk/sending` shows both.

### A host function

1. Declare it in `WindowHost` in `pkg/ui/host/abi.blood`, with its C name, and write it in `pkg/ui/mac/shell_mac.m` or an `.inc` beside it.
2. Run `./b headers`, and add the C name to `all_blood_ui_syms` in `pkg/ui/window_host_tests.blood`, in the order of `WindowHost`.
3. What only one package needs is no host function: that package has a `.m` file and an `extern service` of its own. Each function in it has an `@autoreleasepool` around its body, because Blood's threads never empty one. `disk.is_tidy` tests that.

### A symbol

Add it to `Symbol` and `Symbol.info` in `pkg/kit/symbols/symbol.blood`. `swift scripts/symbol-width.swift chevron.up` prints the width that `info` wants.

## Who may use a name

- `pub`: another package uses it.
- `priv`: only its file uses it.
- Neither: other files of the package use it. The compiler takes that for public today, so nothing but this rule keeps other packages away from it.

`./b style` finds a function or constant without either that only its file mentions, and any name without either that another package names in full. It can't see a method called on a value. `./b style --reach` can: it asks the compiler, takes some minutes, and also finds what nothing uses. Where the compiler doesn't know the type of a value it names every method with that name, so the rule asks for `pub` only where one method alone has the caller. Run it after larger changes.

## Maps

`Map` and `Set` can be made slow by whoever picks the keys, and a cloned repository or an unpacked archive picks the names of its files. So keys from outside go into a `std.BTreeMap` or a `std.BTreeSet`: names and paths from a disk or a repository, words of a text, links, and the ids that a list, a grid or a tree of the kit is given, which are often paths. For 10,000 paths that takes 4 ms and not 0.5, when the content of a view changes and not in its frames; for 100,000 it is 65 and 7.

`Map` and `Set` are for numbers and ids that are ours, and for keys that are few whatever comes in. The second kind says so beside the map. The standard library's map with a secret key needs chance, which only the live part has.

## Tests

Tests sit beside the code as `*_tests.blood`. A few short ones stand at the end of the file they test instead. They are in the namespace of the code they test. In `kit` itself, whose folders share one namespace, a test file has its own, named after the file: `kit.forms_tests`. They run a real `ui.Scene` and find things by key or by accessible name. `kit.testing.Desk` opens a page in a window that nobody sees, and clicks, types and waits in it.

## The packages

A package uses only those below it, and a folder in a package only those after it. `files` are those beside `package.blood`, and those in a folder that has no namespace of its own and no place in the table. `./b style` compares both tables with the code, so change them together. The packages inside the folder of an app need no row in the first: their folder says whether they are a model, `screens` or `live`, and with it what they may use, and their `package.blood` lists it.

| Package | What it is | Uses |
|---|---|---|
| `apps/file-explorer` | The File Explorer: a window with a file browser in each tab | `core`, `ui`, `kit`, `replay`, `file_explorer.shared.browser`, `file_explorer.client`, `file_explorer.client.connection`, `file_explorer.client.pictures`, `file_explorer.client.outside`, `file_explorer.client.outside.live`, `file_explorer.client.drags`, `file_explorer.client.panels`, `file_explorer.client.views`, `file_explorer.client.views.live`, `file_explorer.server.browser`, `remote`, `disk`, `settings`, `settings.files`, `worker`, `bell`, `trial` |
| `apps/pixelbook` | Every part of the app on a page of its own | `chat.window.screens`, `replay`, `kit`, `chat.transcript`, `chat.composer`, `chat.window`, `chat.conversation`, `chat.ids`, `chat.decisions`, `chat.drafts`, `chat.sidebar`, `chat.accounts`, `chat.server`, `chat.chrome`, `chat.changes.screens`, `chat.conversation.screens`, `chat.accounts.screens`, `chat.server.screens`, `chat.settings`, `chat.files`, `chat.settings.screens`, `chat.sidebar.screens`, `chat.sending.screens`, `chat.samples`, `chat.shortcuts`, `text`, `ui` |
| `apps/code` | Miso Code, an editor for the files of one folder | `ui`, `kit`, `core`, `replay`, `code.client.window`, `code.client.connection`, `code.shared.project`, `code.shared.definitions`, `shell`, `shell.live`, `settings`, `disk`, `code.server.project`, `code.server.definitions`, `settings.files`, `worker`, `bell` |
| `apps/git` | Miso Git, a window on a git repository with Lazygit's panels and keys | `ui`, `replay`, `git.client`, `git.client.connection`, `git.shared.repository`, `git.server.repository`, `disk`, `core`, `worker`, `bell`, `trial` |
| `apps/miso` | Miso, a window whose panes are apps of other processes | `miso.panes`, `miso.layout.live`, `miso.layout`, `miso.installed.live`, `miso.installed`, `quitting`, `replay`, `kit`, `disk`, `bell`, `worker`, `wording`, `core`, `ui` |
| `apps/miso/layout` | The tabs of Miso and the panes in them, as plain data | |
| `apps/miso/installed` | The apps that are installed in Miso, and the service that installs and removes them | `core` |
| `apps/terminal` | Miso Terminal, shells in tabs | `miso_terminal.client`, `replay`, `shell.live`, `shell`, `bell`, `ui` |
| `apps/miso-ui` | Every control of the kit, the editor, the diff and the file views on one page | `replay`, `file_explorer.client.layouts`, `terminal`, `editor`, `diff`, `kit`, `brand`, `tree_icons`, `file_icons`, `text`, `ui` |
| `pkg/replay` | How an app starts, the options that all share, the frame HUD, replays, captures, the picture check and the bench report | `kit`, `ui` |
| `pkg/brand` | The marks of companies and tools | `kit`, `ui` |
| `pkg/tree_icons` | An icon in one or two colors for each kind of file, from Pierre's set, for trees and tabs | `kit` |
| `pkg/file_icons` | An icon in many colors for each kind of file and folder, from Material Icon Theme | `kit` |
| `pkg/interface_icons` | A few symbols of our own, for what no SF Symbol shows | `kit` and `ui` in tests |
| `pkg/quitting` | Quitting an app that still has something to do: it waits a little, then asks | `core`, `ui` |
| `pkg/block` | What a tool that fills a pane says to the app around it: its name, commands, toolbar and wishes | `kit`, `ui` |
| `pkg/editor` | An editor of code, and in `vim` the keys of Vim for it | `kit`, `text`, `ui` |
| `pkg/diff` | What changed in files, in one column or side by side, and the patches of picked lines | `kit`, `text`, `ui` |
| `pkg/kit` | Our tokens and controls | `terminal`, `text`, `ui`, and `appkit` in tests |
| `pkg/settings/rows` | A row with a control for each setting, and what is wrong with their file | `kit`, `settings`, `ui` |
| `pkg/settings/files` | The files with settings on this Mac's disk | `worker`, `private_files`, `core`, `disk`, `settings` |
| `pkg/shell` | Shells and other programs on pseudo-terminals, as an app asks for them | nothing |
| `pkg/shell/live` | Those programs on this Mac | `shell`, `worker` |
| `pkg/settings` | The settings of an app: what can be set, what holds, and the service that keeps the files | `core` |
| `pkg/disk` | Moving files without taking the place of others, and the Trash | nothing |
| `pkg/bell` | Wakes the window of an app from its workers | `worker` |
| `pkg/worker` | A queue to a worker in the background, and what comes back from it | nothing |
| `pkg/remote` | A `worker.Line` whose worker is in another process, over a stream | `worker` |
| `pkg/trial` | Which folders an app may use while someone tries it out: throwaway ones, and never a real home | `wording` |
| `pkg/wording` | Small text rules that several models share | nothing |
| `pkg/private_files` | Files of an app that only this user can read or change | nothing |
| `pkg/core` | Tickets, which bring the answer of a service back to what asked, and how long an app that quits waits | nothing |
| `pkg/text` | Markdown and source highlighting, without drawing | nothing |
| `pkg/terminal` | What command-line programs write, and the screen of a terminal, without drawing | nothing |
| `pkg/appkit` | AppKit's own colors and fonts, to hold the tokens against | nothing |
| `pkg/ui` | The engine: layout, text, input, motion, accessibility, the Metal renderer and the macOS host | `abi` |

| Package | Folders |
|---|---|
| `apps/pixelbook` | files, `gallery`, `catalog`, `examples`, `benchmarks`, `stress`, `samples`, `story` |
| `apps/code` | files |
| `apps/file-explorer` | files |
| `apps/git` | files |
| `apps/miso-ui` | files, `window`, `page`, `sections`, `parts` |
| `apps/chat/samples` | `demo`, files |
| `apps/chat/window/screens` | files, `setup` |
| `pkg/settings` | `samples`, files |
| `pkg/text` | `markdown`, files, `code` |
| `pkg/editor` | `vim`, files |
| `pkg/kit` | `testing`, `dock`, `panes`, `markdown`, `terminal`, `navigation`, `strip`, `bars`, `panels`, `pages`, `toolbar`, `pickers`, `commands`, `overlays`, `viewer`, `images`, `tree`, `list`, `charts`, `display`, `controls`, `symbols`, `scroll`, `reorder`, `cells`, files |
| `apps/chat/desk` | files, `changes`, `conversation`, `decisions`, `sending`, `sidebar` |
| `apps/chat/connection` | `view`, `link`, `sync`, `service`, files |
| `apps/chat/window` | `samples`, files, `workspace` |

In `apps/chat/window`, `apps/file-explorer/client/layouts` and `pkg/kit` a folder is a namespace too, such as `chat.window.workspace`, `file_explorer.client.layouts.grid` or `kit.list`. Only what is in `controls`, `display`, `overlays`, `pickers`, `symbols`, `toolbar` and beside `package.blood` is in `kit` itself.

Blood has packages for four things that we do ourselves:

- **Pictures.** Its `image` writes PNG files without a palette, which keeps the approved pictures small, and brings every other format along. `pkg/replay` needs one format.
- **Watching folders.** Its `watch` refuses a folder that isn't there yet, and tells of single files. `disk.Watch` waits for the folder, tells which folders to read again, and can be stopped from another thread.
- **Comparing texts.** Its `diff` is as fast, and also tells more than 1500 changes apart, where ours calls everything between them new. But for its interface to C it asks for `allow_ffi` and ten callbacks, which the kit would have to grant.
- **Searching in lists.** Its `fuzzy` takes letters in the order they were typed. `pkg/kit/overlays/matching.blood` takes words in any order, finds them in hints and keywords, ignores accents, and drops matches that are too scattered.
