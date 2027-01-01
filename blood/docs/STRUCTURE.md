# Structure

## The folders

What belongs to one app is in that app’s folder. What several apps share, or what is general by nature, is a package in `pkg`.

| Folder | What it is |
|---|---|
| `apps/code` | Miso Code, a window for Claude Code, Codex, OpenCode, Antigravity and Grok |
| `apps/text` | Miso Text |
| `apps/blocks` | Miso Blocks, a small window that says hello |
| `apps/pixelbook` | The gallery of the kit, and of what a chat of Miso Code can show |
| `pkg` | What two or more apps use |
| `tools` | The programs that work on this repository, which `scripts/tool.sh` builds and runs |

A package in the folder of an app is for that app alone. When a second one needs it, move it to `pkg`, or only its general part. `./b style` checks both. The few exceptions are in `tools/style/exceptions.blood`. Only the gallery may use the packages of an app, to show its parts.

## Find it

| You look for | It is in |
|---|---|
| What every app does with settings | `pkg/settings`, `pkg/settings/files` for the disk, `pkg/settings/rows` for the rows of their window, and `pkg/settings/window` for a whole window with pages, a search and the keys |
| The files of a project, for Miso Text | `apps/text/shared/project`, and `apps/text/server` for the program that reads and saves them. Its windows are `apps/text/client` |
| The icons of files, the tiles beside the pages of the settings, and the marks of the harnesses | `tools/icons`, which draws them for the packages in `pkg` that have them |
| Shells, and what runs in them | `pkg/shell`, `pkg/shell/live` for the program that has them, `pkg/shell/sessions` where they outlive a window, `pkg/shell/remote` for the app that shows them, `pkg/shell/tab` for the tab that one is in, and `pkg/shell/server` for the program that keeps them without a window |
| How every terminal looks, and what it does with keys and the mouse | `pkg/terminal/view`. `pkg/terminal` understands what programs write |
| The terminal of Miso Text | `apps/text/features/terminal`, a feature with only a `client`: the panel and its commands. `pkg/shell` runs the shell |
| What changed since the last commit in Miso Text | `apps/text/server/changes` asks git, `apps/text/client/document/head_text.blood` gives the text of the commit to the editor, `pkg/editor/changes.blood` has the marks, `apps/text/client/change_popover` shows the old lines, and `apps/text/client/explorer/changed_files.blood` marks the files |
| Going to where a name comes from in Miso Text | `apps/text/features/definitions`, a feature with all of its parts: `client` asks and shows the popover, `client/connection` is its end of the channel, `shared` has the service, `shared/symbols` reads the code and knows the answers, and `server` follows the files |
| Back and Forward in Miso Text | `apps/text/client/navigation_history` has the positions, and `apps/text/client/flows/navigation.blood` goes there |
| Finding words in all files of a project in Miso Text | `apps/text/features/search`, a feature with all of its parts: `client` has the page and its commands, `client/connection` its end of the channel, `shared` the service, and `server` goes through the files. `pkg/text/find_lines.blood` finds the lines |
| Which features Miso Text has, and what one can give the window or ask of it | `apps/text/client/features.blood` has the list, `apps/text/client/contributions` the words, and `apps/text/client/flows/feature_requests.blood` does what they ask. The pages of the sidebar are in `apps/text/client/sidebar.blood` |
| Which features Miso Code has, and what one can give the window or ask of it | `apps/code/client/features.blood` has the list, `apps/code/client/contributions` the words, and `apps/code/client/flows/inspector/feature_requests.blood` does what they ask |
| The pages of the web in tabs of Miso Code | `apps/code/features/browser`, a feature. `apps/code/live.blood` brings them to WebKit in the loop of the window |
| An open file of Miso Text: its text, its image, saving it | `apps/text/client/document`. `apps/text/client/tabs` has all that are open, and `apps/text/client/breadcrumbs` the path over them |
| What is in a folder of a project in Miso Text, as rows | `apps/text/client/folder_listing`, for the explorer and for the menus of the path |
| Made-up data for galleries and tests | `samples` in each feature, and `apps/code/samples` for Miso Code: it plays the server for the window, so only `main` and tests use it |
| The settings of Miso Code, and what each of them does | `apps/code/client/settings.blood` |
| The chats with agents, and everything about them that needs no program and no disk | `apps/code/server/chats` has all of them, and `apps/code/shared/conversation` the words for one |
| What a window sees of the files on the Mac of the agents | `apps/code/shared/files`, answered in `apps/code/server/file_requests` |
| The terminals of Miso Code | `apps/code/client/terminals` for the tabs. `pkg/shell/server` runs the shells, and `pkg/shell/sessions` has what both ends say and their screens |
| What a turn changed on the disk, and undoing it | `apps/code/server/changes`, with the only calls that write into a project in its `files.c`. `apps/code/server/turns/changes.blood` asks it around each turn, and `apps/code/server/file_requests/change_requests.blood` when a window does |
| The branches of a project, and the worktrees that new chats work in | `apps/code/server/branches` runs git, asked by `apps/code/server/file_requests/git_requests.blood`. `checkout.blood` in `apps/code/shared/conversation/chats` has the words for it, and `apps/code/client/new_chat` the bar where one chooses |
| What goes with a deleted chat | `apps/code/server/state/cleanups.blood` waits until its agent is gone and no other chat needs it. `apps/code/server/branches/remove_worktree.blood` deletes the worktree, and `apps/code/server/agent_sessions` what the harness keeps of the conversation |
| Forks of a chat, going back in it, and turns that run again | `apps/code/server/chats/forks.blood`, and `forks.blood` in `apps/code/shared/conversation` says where one can |
| What a harness is told and what its words mean, and how it is run | `apps/code/server/harness/claude`, `apps/code/server/harness/codex`, `apps/code/server/harness/opencode` and, for Antigravity, Grok and the Agent Client Protocol, `apps/code/server/harness/acp`, a package for each, with what they share in `apps/code/server/harness/io`. What Codex writes into its answers only for its own app is read in `apps/code/server/harness/codex/directives`. `apps/code/server/harness` chooses between them and is what the rest uses. A turn is in `apps/code/server/turns`: `run.blood` there begins and ends a turn, and `agent_connection.blood` hears the program and answers it. What is installed is found in `apps/code/server/harness/discovery`, newer versions of it in `apps/code/server/harness/updater`, and what all of them know together is in `apps/code/server/state` |
| A control, a color, a font size | `pkg/kit` |
| Markdown and blocks of code as they are drawn, selected and copied | `pkg/markdown`, and `pkg/text` for what reads them |
| How a video is shown and controlled, and what plays it | `pkg/video`, and `pkg/video/live` with the player of macOS |
| A chart, a sparkline, or the strip of bars in the frame HUD | `pkg/charts` |
| The code editor, and its Vim mode | `pkg/editor`, and `pkg/editor/vim` |
| The view of changes in files, and patches | `pkg/diff` |
| Where the letters of code are, where its lines wrap and its line numbers, for the editor and the diff | `pkg/kit/cells`, which also has the colors of code, and `pkg/kit/gutter.blood` |
| The queue between a window and its worker | `pkg/worker`, and `pkg/core` for the number that ties an answer to its request |
| How an app starts: `--help`, why it refuses, with or without a window, the person’s home | `pkg/dev_tools/start.blood` |
| A worker in another process | `pkg/remote`: the connection to it, the handshake, and what happens when it is lost |
| Random tests, and how a failure gets short | `pkg/random_tests`, and “Random steps” below |
| What Miso Text does when it is asked to quit while it saves | `apps/text/client/quitting`, asked by `apps/text/client/ending.blood` |
| Files that only this user can read | `pkg/private_files` |
| What the screens of Miso Code draw alike | `apps/code/client/chrome` |
| The files of a chat, as a tree and as tabs | `apps/code/client/tabs` |
| How a transcript looks, and how it is read, selected and scrolled | `apps/code/client/transcript`. It knows no conversation: `apps/code/client/conversation` makes its rows |
| The window as it was left, from one start to the next | `apps/code/client/flows/saved_window.blood` says what and when, `SavedTabs` in `apps/code/client/tabs/saved_tabs.blood` has the tabs, and `apps/code/client/window_file` the file |
| What is typed for a chat and not sent, from one start to the next | `apps/code/client/drafts/save_state.blood` says when, and `apps/code/client/saved_drafts/live` has the file |
| The messages that wait over the composer | `apps/code/client/queue`, and `apps/code/client/send.blood` for what happens with them |
| How the composer looks, and its text, files and pickers | `apps/code/client/composer` |
| A page of the gallery | `apps/pixelbook/sections/kit`, in the folder of its group, for the kit, and `apps/pixelbook/sections` for the other packages. A list beside each folder, such as `apps/pixelbook/sections/kit/controls.blood`, and the one in `apps/pixelbook/sections/catalog.blood` say what a page is called and which package it is about, and the sidebar shows them in that order. What a chat of Miso Code can show is in `apps/pixelbook/sections/conversation`, with its examples in `apps/code/samples/examples` |
| Layout, text, input, Metal, the Mac's window | `pkg/ui` |
| A page of the web in a window, and the native views that lie over the Metal layer | `pkg/web_view`, `pkg/web_view/live`, and `pkg/ui/window/surface_views.blood` for where the shell puts them |

An app that works with files, programs or the network has two ends, and a folder for each:

| Folder | Holds |
|---|---|
| `apps/NAME` | How it starts: `main.blood`, `args.blood` and `package.blood`. It gives the client what it runs on |
| `apps/NAME/client` | What a person sees and touches, and what only the Mac in front of them has: the clipboard, drags, Quick Look. `client/connection` asks the server |
| `apps/NAME/server` | What reads and changes files and runs programs. It has no window |
| `apps/NAME/shared` | What both know: the questions and answers between them, the types in these, the services, and samples of them. Keep it small |

The client and the server never use each other, only `shared`: so they can be two programs, on two computers. They are two already on this Mac: the app starts its server and speaks to it over a connection, as [SERVICES.md](SERVICES.md) says under “A worker in another process”. Shells are in `pkg/shell/live`, as the server of Miso Text and `pkg/shell/server` both have them. Inside each folder are packages, as the next part says. `./b style` checks the sides.

In `pkg`, `./b style` checks that a model uses only models, and that screens never use a live package. The compiler refuses packages that go in a circle.

**The name of a package is its path** without `apps` or `pkg`, with a dot for each `/` and `_` for `-`: `apps/pixelbook` is `pixelbook`, and `pkg/settings/files` is `settings.files`. So a name says where to look. `./b style` checks that too.

## Packages in an app

A folder is a package that does one thing. Its name says what, the first line of its `package.blood` says it in a sentence, and the compiler keeps others out. `./b tree` prints these lines for all apps, and `./b tree code` for one. Each begins with the kind of the package, as in `/// Part: what the turns of a chat changed.`

| Kind | What it is | May use, of its app |
|---|---|---|
| Words | What two ends say to each other: ids, records, a `service` with what can be asked, and its `samples` | words |
| Tool | Does one thing for whoever calls it, and knows nothing of who that is, such as `apps/code/client/chrome`. It may have a service of its own with its layers | words, tools |
| Model | What is known now, and who may change it: the answers of a service, or the state that a server guards | words, tools, models |
| Part | What a person sees and would name, such as `apps/code/client/sidebar` | words, tools, models, parts |
| Subject | One job of a server | words, tools, models, subjects |
| Adapter | The layer behind a service: a connection, the disk, the clipboard | words, tools, models |
| Composition | Puts the others together: a window, or a `main` | all, and only a composition uses a composition |

Packages in `pkg` are for all of them, and tests may use anything.

1. **What must be kept is a package.** Only that seals `priv` fields, makes `deps` say what is used, and refuses circles. A folder inside a package only sorts files. It is for packages with more than 10 files, and for folders that callers name as a namespace, such as `kit.list`. The first line of its main file says what is in it.
2. **A part never names a composition.** It is given what it needs, asks services through `needs`, and says with `Out` what others should do. To change another part it has that one in `deps` and takes it as a `mut` argument.
3. **What is known has one owner.** The model has the answers, and nothing that a person chose. What is chosen belongs to the part with the list. Arguments are single fields of the composition, as in `s.changes.on(s.server_data, move m, mut c)`, never a method of the whole composition, which Blood refuses, and never copies. Or they are one struct such as `SidebarInput` in `apps/code/client/sidebar/state.blood`, made in the call, with a `view` of whatever is long.
4. **A composition has the same files everywhere:** `state`, `update` with an arm for each message and what each `Out` means, `window` or `draw`, `commands`, `menus`, `settings`, `layout` for where things are, and flows. A flow goes through several parts and has a file with its name, such as `send`. More than three flows go to `flows/`. What only a flow remembers is one struct in its file, and one field of the `State`.
5. **A file is named for what it holds.** What shows has a file for each thing on screen, with its drawing and its messages, such as `list` and `sheet`. A small package is one file with its own name.
6. **Room:** at most 10 files side by side and 400 lines in one, without tests. More than three files of tests go to `tests/`. Only the galleries in `apps/pixelbook/sections` may have more files, one for each page.
7. **One thing has one name on every side,** and no package in an app is called like one in `pkg`, which it would hide.
8. **Near names are short.** In `miso_code.client` it is `changes.State`. This works for packages below, and not for those beside or above.
9. **Tests live with what they test.** Tests of a composition see a part by what shows, or through a `pub fn` whose comment says that it is for tests.
10. **In a server the model has the state and guards it.** A subject takes what it changes as `mut`. If the state is in a lock, it takes the `Mutex`, copies out, works without the lock, and puts back. Moving code changes no check of a sandbox.

**When not to cut.** A cut is right if one sentence says what the package is, its `on` takes at most three things from the composition or one struct, and the composition gets shorter by more than the glue is long. Otherwise it stays a file or a flow, and that is no fault. This beats the numbers.

`./b style` checks the kinds, who uses whom, that words are only words and an `on` takes little, the room, the files of compositions, that no composition writes into the state of a part, and near names. `tools/style/shape` has these rules.

## A part of the screen

Every part that keeps state has the same shape, from a menu in the kit to the whole window.

- `struct State` holds what it remembers. It has no handles and does no work of its own. What excludes each other is an enum, except where a case would hold text that is being edited: Blood can’t change a case in place, so every edit would take the text out and put it back, and one forgotten step would lose it. Such a state is a struct, with a function that says which kind it is.
- `enum Msg` lists what can happen to it.
- `on(mut s, move m, mut cmds)` is the only place that changes the state. Timers, focus, scrolling and the clipboard go through `cmds`.
- `draw(s, p, …, mut v)` reads the state and builds the frame. `p` is the palette. It changes nothing.
- `enum Out`, returned by `on`, tells the owner what it can't do itself, such as opening Settings. The owner decides.

The owner joins a part with `v.scope(key, OwnerMsg.Part)` for drawing and `cmds.scope(OwnerMsg.Part)` for messages. What lies over the whole window, such as an open menu, is in a separate `draw_overlays`.

## Words that all apps use

A name is the word that a developer would search for: no metaphors, a noun for a type, a verb with its object for a function, a unit in a constant, and one word for one idea. These are taken. Look here before you name something.

| Word | What it is | For example |
|---|---|---|
| `Request` | What an app asks a worker or a server, with its `RequestId` | `miso_text.shared.project.Request` |
| `RequestBody` | What it asks for, with the arguments, as an enum | `shell.sessions.RequestBody` |
| `RequestId`, `request_id` | The number that ties an answer to its request | `core.RequestId` |
| `ServerMessage` | All that a server sends: answers, and what it says by itself | `miso_code.shared.conversation.ServerMessage` |
| `Response` | What comes back when each request has an answer, and nothing else comes | `miso_text.features.definitions.shared.Response` |
| `Event` | One thing that happened, often inside a message | `shell.Event` |
| `ClientEnd`, `WorkerEnd` | The two ends of the queue to a worker | `pkg/worker/channel.blood` |
| `open_channel` | Makes both ends for one worker | `settings.files.open_channel` |
| `run_worker` | The task that does the jobs of the queue | `settings.files.run_worker` |
| `run_proxy_worker` | The same task when another process does the jobs | `remote.run_proxy_worker` |
| `Client` | A window that is connected to a server, in that server | `Client` in `apps/code/server/state/state.blood` |
| `ServerState` | All that a server knows, behind a lock | `miso_code.server.state.ServerState` |
| `Daemon` | A server that goes on without the app that started it | `remote.daemon.Daemon` |
| `ReconnectState` | What an app remembers for the case that its server is lost | `remote.ReconnectState` |
| `State`, `Msg`, `Out` | What a part remembers, what can happen to it, and what its owner has to do | `miso_code.client.sidebar.State` |
| `on`, `draw` | Changes the state for a message, and builds the frame from it | `apps/code/client/sidebar` |
| `on_…` | Handles what its name says, such as `on_response` | `miso_text.client.document.State.on_response` |
| `Command` | What a person can do in a window, from a menu, a key or the palette. `for_kit` gives its title and keys | `Command` in `apps/text/client/commands.blood` |
| `Inbox` | The service with what came in and nobody took yet | `miso_text.shared.project.Inbox` |
| `take_…` | Hands over what waits, which is then gone from there | `take_messages` of `miso_text.shared.project.Inbox` |
| `flush` | Waits until everything so far is done or saved, but not after a deadline | `worker.ClientEnd.flush` |
| `Options` | What the owner of a control or a view chooses for it | `editor.Options` |
| `Snapshot` | How something was at one moment | `miso_code.server.changes.Snapshot` |
| `…Error` | Why something failed. As a text it is `reason` | `disk.MoveError` |
| `is_…`, `has_…`, `can_…` | A `bool` | `Setting.can_run_code` in `pkg/settings/catalog.blood` |
| `…_id`, `…_index` | What names a thing, and its place in a list | `client_id`, `item_index` |
| `MAX_…`, `MIN_…` | A limit | `worker.MAX_QUEUED_JOBS` |
| `…_MS`, `…_NS`, `…_BYTES`, `…_WIDTH` | The unit or the direction of a number, also in small letters, as in `deadline_ms` | `core.QUIT_TIMEOUT_MS` |
| `Fake…`, `…Mock` | Stands in for the real thing: `Fake…` in tests, `…Mock` as a layer in `samples` | `disk.FakeDisk`, `miso_text.shared.project.samples.ProjectMock` |

## Add something

- **A control or a token** that two screens need: `pkg/kit`, with a section in Pixelbook.
- **An app:** see below.
- **A feature of Miso Text** that has a page, commands or a server of its own: see below.
- **Another feature:** a package in `client`, `server` or `shared` of its app, of one of the kinds above. A folder with packages in it needs a line in `workspace.blood`. [SERVICES.md](SERVICES.md) has the pattern.
- **A flag, a replay step or a number in the report:** `pkg/dev_tools`.
- **What every app needs** of layout, text, input or rendering: `pkg/ui`. It follows upstream, so keep changes there small.

### An app

A folder in `apps` with a `main.blood` that uses `pkg/dev_tools` is an app: `./b NAME`, `./b drive start NAME` and `./b help` find it by themselves. `apps/blocks` is the smallest one, and `apps/text` has a server.

1. `apps/NAME/package.blood`: the name, `entry`, `caps`, and what it uses, with `ui`, `kit` and `dev_tools` among it. Its first line is what `./b help` says of the app. Keep the empty `ffi` of `apps/blocks/package.blood`, which `./b drive` needs.
2. `apps/NAME/client`: `State` with a `dev_tools.tools.DevTools`, `Msg`, `windows`, `draw_window` and `on`. In `apps/text/client` they are in `state.blood`, `window.blood` and `update.blood`. `apps/NAME/main.blood` has `main`, which joins the ends. `pkg/dev_tools/start.blood` has what every `main` begins with.
3. Its first feature: what it knows and asks for in `apps/NAME/shared/FEATURE`, what it draws in `apps/NAME/client/FEATURE`, and what does the work in `apps/NAME/server/FEATURE`. `apps/NAME/client/connection` joins the last two. `workspace.blood` gets `"apps/NAME/*"`, and `"apps/NAME/client/*"` and the like for the folders in them.
4. On this page: a row in the first table.
5. `./b check` and `./b style` say what is still missing.

### A feature of Miso Text

A feature has one folder, `apps/text/features/NAME`, with `client`, `shared` and `server` in it like an app, and a `README.md`. `apps/text/features/search` is the example. The window knows none of them by name: a feature lists what it has as data, and asks for what only the window can do.

1. `client`: `State`, `Msg`, `on` and `draw` as in any part, a `Command` with its `contribution()`, and a `pane()` if it has a page in the sidebar. The words for these are in `apps/text/client/contributions`.
2. `shared` and `server`, if it asks a server for something: see “A service”.
3. `apps/text/client/features.blood`: one field in `Features`, and one case in `FeatureMsg`, `FeatureCommand` and `FeaturePane`. The compiler then names each `match` that misses it. The lists in `feature_commands`, `Features.update` and `take_feature_message` need a line too.
4. `apps/text/main.blood` and `apps/text/server/main.blood`, if it has a server: its channel, its layer, its mock in `samples.blood`, and its role.

`./b style` refuses a feature that uses another one, or more of its app than `shared` and the packages of the kind Tool, such as `client/contributions`, and any package but a composition that uses a feature.

### A feature of Miso Code

As in Miso Text, with its own `apps/code/client/contributions` and `apps/code/client/features.blood`. What differs comes from the tabs beside the conversation:

- **A feature has tabs, and no page in a sidebar.** It offers a `TabChoice` for the palette that opens a tab, makes what is in the tab in `open_tab`, and gives it an id. The window has all the rest: the order of the tabs, which one is selected, closing them, and which of their parts is to have the keyboard. That wish is only in `tabs.State`, as a `TabPart`, and ends when the tab is left. A feature asks with `FocusTab` and remembers nothing of it.
- **Each chat has its own `Features`,** beside its tabs, and they go together. So a message for a feature says for which chat it is, and comes to the right one when another chat shows by then. `HostRequest` works for that chat too, and the window itself moves only if the chat is the one that shows.
- **Closing goes through the feature.** When a person closes its tabs, `close_tabs` gets all of them at once and may ask first. What may go comes back as `CloseTab`. A tab that went in another way is forgotten in `keep_tabs`, after every message. What comes later for it finds nothing.
- **A feature hears which tab was selected or left** as a `TabEvent`, in the order in which it happened.
- **`TabContent` is what the next start gets** of a tab: a word for its kind, and a value. Saved windows have the word, so it never changes. A tab of a kind that no feature knows is left out.

`apps/code/client/tests/feature_tabs_tests.blood` has these rules as tests without a window.

### A setting

In Miso Code: an entry in `entries()` in `apps/code/client/settings.blood`, and the line that reads it. In Miso Text: the same in `apps/text/client/settings.blood`, and the line reads it with `s.settings.is_on`, `number` or `choice`. The row in the Settings window, the settings file and its checks come from the entry. Miso Text also searches it, and `code --settings` prints all of them. A setting that could make something run gets `can_run_code: true`, so that a project can't choose it. A new command gets its row on the page with the keyboard shortcuts by itself.

### A service

In the feature's folder:

1. `service.blood`: what can be asked, and what comes back.
2. `samples`: the mock, and one contract that every working layer has to keep.
3. `live`: the layer, if it has work of its own, with a `worker.ClientEnd` for its jobs and a worker that does them. `apps/code/client/saved_drafts/live` is the shortest one.

### A transcript row

1. What an agent does is an `Event` in `apps/code/shared/conversation/events.blood`, and what is kept of it a `Block` in `conversation.blood` beside it. `apps/code/client/conversation/row_tree.blood` decides where the block goes in its turn.
2. `row_of` in `apps/code/client/conversation/rows.blood` turns it into a `Row` of `apps/code/client/transcript`. Use one of the kinds there are, if one fits.
3. A new look is a `RowKind` with a constructor in `apps/code/client/transcript/rows/rows.blood`. The compiler then asks for its text in `Row.parse_doc`, its height in `layout.blood` and its drawing in `view.blood`.

### A host function

1. Declare it in `WindowHost` in `pkg/ui/host/abi.blood`, with its C name, and write it in `pkg/ui/mac/shell_mac.m` or an `.inc` beside it.
2. Run `./b headers`, and add the C name to `all_blood_ui_syms` in `pkg/ui/window_host_tests.blood`, in the order of `WindowHost`.
3. What only one package needs is no host function: that package has a `.m` file and an `extern service` of its own. Each function in it has an `@autoreleasepool` around its body, because Blood's threads never empty one. `disk.leaves_pool_empty` tests that.
4. Several values together are a struct with `@repr(C, nopad) @derive(abi.C, Copy, Eq)`. The package's `records_c_header` lists its structs, `scripts/headers.sh` writes them to `records_gen.h`, and a live test compares the two.

### A symbol

Add it to `Symbol` and `Symbol.info` in `pkg/kit/symbols/symbol.blood`. `swift scripts/symbol-width.swift chevron.up` prints the width that `info` wants.

## Who may use a name

- `pub`: another package uses it.
- `priv`: of a function, only its file uses it. Of a field, only its package does.
- Neither: other files of the package use it. The compiler takes that for public today, so nothing but this rule keeps other packages away from it.

`./b style` finds a function or constant without either that only its file mentions, and any name without either that another package names in full. It can't see a method called on a value. `./b style --reach` can: it asks the compiler, takes some minutes, and also finds what nothing uses. Where the compiler doesn't know the type of a value it names every method with that name, so the rule asks for `pub` only where one method alone has the caller. Run it after larger changes.

## Maps

`Map` and `Set` can be made slow by whoever picks the keys, and a cloned repository or an unpacked archive picks the names of its files. So keys from outside go into a `std.BTreeMap` or a `std.BTreeSet`: names and paths from a disk or a repository, words of a text, links, and the ids that a list, a grid or a tree of the kit is given, which are often paths. For 10,000 paths that takes 4 ms and not 0.5, when the content of a view changes and not in its frames; for 100,000 it is 65 and 7.

`Map` and `Set` are for numbers and ids that are ours, and for keys that are few whatever comes in. The second kind says so beside the map. The standard library's map with a secret key needs chance, which only the live part has.

## Tests

Tests sit beside the code as `*_tests.blood`. A few short ones stand at the end of the file they test instead. They are in the namespace of the code they test. In `kit` itself, whose folders share one namespace, a test file has its own, named after the file: `kit.forms_tests`. They run a real `ui.Scene` and find things by key or by accessible name. `kit.testing.TestWindow` opens a page in a window that nobody sees, and clicks, types and waits in it. Whatever scrolls has a test with its `points_without_wheel`, which tries the wheel all over an area and names the points where nothing moves.

### Live tests

An ordinary test uses only made-up layers, such as `std.sys.MemFs`, `std.sys.Clock.Test` and the mocks in `samples`, so its result only depends on the code. A test that uses the real Mac has `@tag("live")` before its name: real files, processes, sockets, terminals, threads, clocks, or a window, letters or pasteboard of macOS, even off screen. `./b test` leaves it out, see [TOOLS.md](TOOLS.md).

Keep a live test for what is only true of the real thing: locks, a crash in the middle of a save, what macOS says of changes, our C. Try everything else on made-up layers. A live test of the mock’s contract checks that both do the same.

`apps/code/server/turns/tests/real_harness_tests.blood` runs the real harnesses of this Mac against a made-up model, see “A made-up model” in [TOOLS.md](TOOLS.md). Each runs in a sandbox with an empty home: it reaches only this Mac, and neither your home nor your keychain. A harness that isn’t here is left out. `MISO_TEST_HARNESSES` names folders with more of them.

`./b style` asks the compiler which tests provide something live, also through a layer made of others, and refuses one without the tag and one that has it for nothing. A mock that keeps its data in a `Mutex` isn’t live, although Blood keeps no result of its tests. `tools/style/live_tags.blood` lists what counts.

### Tests that run again only after a change

`./b test` keeps the verdict of a test that passed, and runs it again once anything that it can reach has changed: Blood, C, a header, or how it is built. It does that only for a test that can't come out differently, and judges by all the code that the test could get to, also by a line that never runs. These keep a test from it, with Blood 0.0.28:

- What it is about: files, processes, time, C, allocations. Such a test has to run each time.
- `Mutex`, `Atomic` and `Cell`, and so every mock layer that keeps something. Most tests of the windows of Miso Code and Miso Text have one. Only Blood can change that. In Miso Code nothing else is in the way.
- `ui.Scene.new` and `ui.Scene.open`. A test takes `ui.Scene.headless`, as `kit.testing.TestWindow` does.
- `dbg`. Compare texts in the `assert`: it prints both.
- `clear` of a `str`, which goes through an atomic cell. Write `text = ""`. `clear` of a `Vec` is fine.
- `sort_by_key`, `std.path.join`, `std.enc.push_percent` and its `push_percent_decode_lossy`, `std.text.reserve` and `std.text.with_capacity`, which ask the allocator. `sort_by` does the same as the first. The others matter only where many tests reach them and nothing else is in the way. One such call in `text_rules.path_of_link` kept all tests from it that draw Markdown, 159 of them.

`./b test PATH --json` says for each test its `tier`, and whether it was `cached`. `Pure` and `TargetPure` can be.

### Random steps

`pkg/random_tests` runs a test many times with random steps, from a fixed seed. When one goes wrong, it takes out steps and makes numbers smaller for as long as the same thing still goes wrong, and the test fails with what is left:

```
editor: mark
    text:   b {\n    a(b)
    did: type a
    did: mark 3 0
    did: read again a)
    seed 871, with 17 of 72 draws
    MISO_REPLAY=bt1_6_editor_5496500031892354270_0_2_4_5_3_z2_15_0_3_0_15_5_14_z3
```

First the name of the test and what is wrong, then where it began and each step. To take exactly these steps again, put the last line before the command: `MISO_REPLAY=bt1_… ./b test pkg/editor/any_tests.blood`. Only the test with that name replays. Once the mistake is gone, it says `editor: nothing is wrong in this replay`. A token is of the test as it is now: after a change to what a step draws, take a new one.

To write such a test:

- `random_tests.check_trials` gives each trial a tape, and its body answers with what is wrong, or `""`. Say it with a return, because an `assert` or a stop in the middle ends everything before a shorter way is found. A test that stops that way names no steps.
- What comes before a colon is the name of the failure, as in `rows: line 3`. A shorter trial counts only if it fails by the same name, so what differs from time to time goes after the colon.
- Take the steps with `random_tests.run_steps`, and lists with `t.vec`: then one of them can be left out without a change to the others. A step draws all its numbers from the tape, and does nothing when it can’t be taken now.
- Say each step with `t.show`.
- `max_shrink_runs` limits how often a failure runs again. Set it lower where one trial takes long.

A test of one made-up text or value, without steps, can stay with `verify.property`. That shrinks it by itself, but its token goes into the test, as `replay:`.

## The packages

A package uses only those below it, and a folder in a package only those after it. `files` are those beside `package.blood`, and those in a folder that has no namespace of its own and no place in the table. `./b style` compares both tables with the code, so change them together. The packages in `apps` need no row: their kind says what they may use, their `package.blood` lists it, and `./b tree` prints them.

| Package | What it is | Uses |
|---|---|---|
| `pkg/dev_tools` | How an app starts, the options that all share, the frame HUD, replays, captures, the picture check and the bench report | `charts`, `kit`, `ui` |
| `pkg/charts` | Lines, areas and bars on an axis, sparklines, and a history of thin bars | `kit`, `ui` |
| `pkg/brand_icons` | An icon for each company and tool that Miso works with, from their logos | `kit`, `ui` |
| `pkg/pierre_icons` | An icon in one or two colors for each kind of file, from Pierre's set, for trees and tabs | `kit`, `ui` |
| `pkg/material_icons` | An icon in many colors for each kind of file and folder, from Material Icon Theme | `kit`, `ui` |
| `pkg/file_icons` | The sets of icons that a person can choose for files and folders | `pierre_icons`, `material_icons`, `kit` |
| `pkg/editor` | An editor of code, and in `vim` the keys of Vim for it | `diff`, `kit`, `kit.cells`, `text`, `ui`, and `random_tests` in tests |
| `pkg/diff` | What changed in files, in one column or side by side, and the patches of picked lines | `kit`, `kit.cells`, `text`, `ui`, and `random_tests` in tests |
| `pkg/terminal/view` | Draws the screen of a terminal, and turns keys, the mouse and the clipboard into what its program reads | `terminal`, `kit`, `ui`, and `random_tests` in tests |
| `pkg/video/live` | Plays the video that is open in a window with the player of macOS, for its loop, and paints the first picture of any video | `video`, `ui` |
| `pkg/video` | A player for videos: what a window knows of the one that is open, and how it is drawn | `kit`, `ui` |
| `pkg/markdown` | Markdown, plain words and code as they are drawn, selected and copied | `kit`, `text`, `text_rules`, `ui`, and `random_tests` in tests |
| `pkg/kit/cells` | Lines of source code as they are drawn: where each letter is, where a long line wraps, and the colors | `kit`, `text`, `ui` |
| `pkg/kit` | Our tokens and controls | `abi`, `ui`, and `appkit` and `random_tests` in tests |
| `pkg/settings/rows` | A row with a control for each setting, and what is wrong with their file | `kit`, `settings`, `ui` |
| `pkg/settings/page_icons` | A small tile in colors of its own for each page of the settings of an app | `kit` |
| `pkg/settings/window` | The window with a person's settings: a list of pages, a search, and the keys of all commands | `settings`, `settings.rows`, `settings.page_icons`, `kit`, `ui` |
| `pkg/settings/files` | The files with settings on this Mac's disk | `worker`, `private_files`, `core`, `disk`, `settings` |
| `pkg/shell` | Shells and other programs on pseudo-terminals, as an app asks for them | `remote.wire_tests` in tests |
| `pkg/shell/tab` | A terminal as one of the tabs of a window: its shell, its name, and what closing it asks | `shell`, `shell.sessions`, `terminal`, `terminal.view`, `kit`, `ui`, `text_rules` |
| `pkg/shell/live` | Those programs on this Mac, and what they say over a connection | `shell`, `worker`, `remote` |
| `pkg/shell/sessions` | Shells that a server keeps for windows that come and go: their requests, the messages of the server, and what is on each screen | `core`, `shell`, `terminal`, `remote.wire_tests` in tests |
| `pkg/shell/client` | The client of an app for them | `core`, `shell`, `shell.sessions`, `worker`, `remote`, `terminal` in tests |
| `pkg/shell/server` | The program that runs them, for all apps | `shell`, `shell.sessions`, `shell.live`, `worker`, `remote`, `remote.daemon` |
| `pkg/shell/remote` | The client of an app for that connection | `shell`, `worker`, `remote` |
| `pkg/settings` | The settings of an app: what can be set, what holds, and the service that keeps the files | `core` |
| `pkg/disk` | Moving and copying files without replacing others, the Trash, and watching folders for changes | `abi`, and `test_disks` in tests |
| `pkg/file_clipboard` | Files on the clipboard: what an app can ask of it | nothing |
| `pkg/file_clipboard/live` | The clipboard of this Mac | `file_clipboard` |
| `pkg/window_wake` | Wakes the window of an app from its workers | `worker` |
| `pkg/web_view` | Pages of the web for the tabs of an app: what the app keeps of one, and what its address field makes of words | `kit`, `ui` |
| `pkg/web_view/live` | Those pages in WebKit, for the loop of a window that is on screen | `web_view`, `ui` |
| `pkg/updates` | New versions of an app: which releases there are, and what is said about them | nothing |
| `pkg/updates/live` | Finds, downloads and checks a new version on GitHub, and puts it in the place of the app | `updates`, `worker`, `private_files` |
| `pkg/updates/notice` | What an app says about them: the command, the button and the answers | `updates`, `ui` |
| `pkg/worker` | A queue to a worker in the background, and what comes back from it | nothing |
| `pkg/remote` | A `worker.ClientEnd` whose worker is in another process, over a connection | `worker` |
| `pkg/remote/daemon` | A server that goes on without the app that started it, and how an app connects to it | `remote`, `worker`, `private_files` |
| `pkg/random_tests` | For tests: random steps, and the few of them that break something, to be taken again | nothing |
| `pkg/test_disks` | For tests: small empty disks of any file system | nothing |
| `pkg/remote/wire_tests` | For tests: what two processes say to each other, as bytes and back | nothing |
| `pkg/file_names` | The files of a folder by name, and which ones a part of a name means | `text_rules` |
| `pkg/file_names/live` | The files that git knows in a folder on this Mac, or all of them | `text_rules`, `safe_git.live` |
| `pkg/safe_git/live` | Runs git: to read a repository, or to change it as the person would, with a time limit | `safe_git`, `private_files` |
| `pkg/safe_git` | How git reads a repository without running what that names | nothing |
| `pkg/text_rules` | Small text rules that several models share | nothing |
| `pkg/private_files` | Files of an app that only this user can read or change | nothing |
| `pkg/core` | The number that ties an answer to its request, and how long an app that quits waits | nothing |
| `pkg/text` | Markdown and source highlighting, without drawing | nothing |
| `pkg/terminal` | What command-line programs write, and the screen of a terminal, without drawing | nothing |
| `pkg/appkit` | AppKit's own colors and fonts, to hold the tokens against | nothing |
| `pkg/ui` | The engine: layout, text, input, motion, accessibility, the Metal renderer and the macOS host | `abi` |

| Package | Folders |
|---|---|
| `apps/pixelbook` | files, `window`, `page`, `sections`, `parts` |
| `pkg/file_clipboard` | `samples`, files |
| `pkg/settings` | `samples`, files |
| `pkg/shell` | `samples`, files |
| `pkg/text` | `markdown`, files, `code` |
| `pkg/editor` | `vim`, files |
| `pkg/kit` | `testing`, `dock`, `panes`, `navigation`, `tab_bar`, `bars`, `viewer`, `toolbar`, `pickers`, `commands`, `overlays`, `images`, `tree`, `list`, `display`, `controls`, `symbols`, `scroll`, `reorder`, files |

In `pkg/kit` a folder is a namespace too, such as `kit.list`. Only what is in `controls`, `display`, `overlays`, `pickers`, `symbols`, `toolbar` and beside `package.blood` is in `kit` itself.

Blood has packages for four things that we do ourselves:

- **Pictures.** Its `image` writes PNG files without a palette, which keeps the approved pictures small, and brings every other format along. `pkg/dev_tools` needs one format.
- **Watching folders.** Its `watch` refuses a folder that isn't there yet, and tells of single files. `disk.Watch` waits for the folder, tells which folders to read again, and can be stopped from another thread.
- **Comparing texts.** Its `diff` is as fast, and also tells more than 1500 changes apart, where ours calls everything between them new. But for its interface to C it asks for `allow_ffi` and ten callbacks, which the kit would have to grant.
- **Searching in lists.** Its `fuzzy` takes letters in the order they were typed. `pkg/kit/overlays/matching.blood` takes words in any order, finds them in hints and keywords, ignores accents, and drops matches that are too scattered. `pkg/file_names` knows paths: the name of a file counts more than its folders.
