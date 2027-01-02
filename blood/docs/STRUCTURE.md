# Structure

## The folders

What belongs to one app is in that app’s folder. What several apps share, or what is general by nature, is a package in `pkg`.

| Folder | What it is |
|---|---|
| `apps/code` | Miso Code, a window for Claude Code, Codex, OpenCode, Antigravity and Grok |
| `apps/text` | Miso Text |
| `apps/blocks` | Miso Blocks, a small window that says hello |
| `apps/pixelbook` | The gallery of the kit, and of what a chat of Miso Code can show |
| [`pkg`](../pkg/README.md) | Shared packages, with a guide by task |
| [`pkg/upstream`](../pkg/upstream/) | Copies of packages from Blood that we upgrade together |
| `tools` | The programs that work on this repository, which `scripts/tool.sh` builds and runs |

A package in the folder of an app is for that app alone. When a second one needs it, move it to `pkg`, or only its general part. `./b style` checks both. The few exceptions are in `tools/style/exceptions.blood`. Only the gallery may use the packages of an app, to show its parts.

## Shared packages

Start with the name a caller would look up. Keep a small capability in one file. Group related files in a plain folder when they share private state and dependencies. Before adding a manifest, name the caller that benefits from the split. A program can parse terminal output without linking a window. A screen can format dates with `text.format` without importing the Markdown parser.

Check both `./b tree pkg/NAME --users` and `./b tree pkg/NAME --deps`. If two parts always travel together, check whether joining them would add a capability, native dependency or test dependency to any caller. Keep separate executables and test helpers independent. When speed is the reason to split, compare the same focused tests before and after. Otherwise a file or folder usually suffices.

- Put the simplest useful API at the root. The first sentence of the manifest tells a caller what it does. Name children for the part they add. A folder such as `pkg/fs` can group packages without defining a package itself.
- A model uses only models. A view can use models and other screens. A live implementation can use models and other live packages. A host integration such as `pkg/web_view/webkit` uses the screen and model APIs from the window loop. Screens cannot import it back. Give each package its kind in `tools/style/exceptions.blood`.
- Name an implementation for its responsibility or dependency. `settings.files` owns disk access and `video.avfoundation` hosts the native player. Use `view` for optional rendering and `client` and `server` for process endpoints.
- Keep tests beside the code. Put a reusable in-memory implementation beside its service, such as `pkg/settings/memory.blood`. Keep scripted scenarios in the app’s `simulation` folder. Import test helpers under `pkg/testing`, including the protocol checks in `pkg/testing/wire`, through `test_deps`.
- Count production use by distinct apps, including indirect use. A demo in Pixelbook, a repository tool or a test alone doesn't make a second product. Explain any independent reason for a single consumer beside that package's exception. Revisit it when a second app adopts it.

Keep product decisions in the app. Text owns when a project's shell ends. Code owns which terminal tabs to restore. Both use the same parser in `pkg/terminal`, drawing in `pkg/terminal/view` and programs in `pkg/shell`.

## Follow a message in Miso Code

When you press Send, two things can be true at once. The message can appear in the queue while the window still needs a copy for recovery.

1. [Send](../apps/code/client/chat/send.blood) reads the draft and chooses whether to start a chat, send a message or steer a running turn. [The drafts](../apps/code/client/chat/messages/drafts/returned_messages.blood) keep the message that a new chat begins with until that chat is there, and [SendState](../apps/code/client/chat/messages/sending.blood) keeps the messages in existing chats. An animation needs only the text and where it came from.
2. [ChatService](../apps/code/protocol/chats/service.blood) returns a request ID. The [connection](../apps/code/client/connection/chat_client.blood) sends the request. The [pending messages model](../apps/code/client/chat/messages/pending_messages/) keeps the message with its attachments.
3. [The server](../apps/code/server/chats/received_messages.blood) decides whether to queue the message or start a turn. A queue ID identifies a waiting message within one chat. The request ID ties replies to the window that sent it.
4. [The window](../apps/code/client/server_updates.blood) routes each reply. A queue notification lets the person edit the waiting message. A save confirmation releases the recovery copy unless an edit still needs it. [Recovery](../apps/code/client/chat/messages/recovery.blood) puts the text back in the right draft on failure, even after a switch to another chat.

For a change to the order of replies, start with the [model tests](../apps/code/client/chat/messages/pending_messages/pending_messages_tests.blood). For a change to focus, attachments or the draft someone sees, start with the [window tests](../apps/code/client/chat/messages/tests/returned_messages_tests.blood).

### Reading long chats

The server keeps the complete conversation. A window follows the [most recent complete turns](../apps/code/protocol/chats/turns/history.blood), up to 256 entries or about 2,000,000 bytes. The last turn stays together even when it exceeds either limit. These are estimates for transcript entries. They exclude attachments loaded separately, the queue, rendered views and transport buffers. The [1,000-turn regression](../apps/code/protocol/chats/turns/history_tests.blood) compares a fresh subscription with a window that has followed every update.

[Earlier messages](../apps/code/client/chat/conversation/history.blood) keeps one additional read-only page and a stack of entry positions. It can split a large turn between entries. An entry too large for the connection gets a notice in its place. Latest returns to the current subscription. A pending page can never replace the live queue, interrupt a reply or reopen a chat after the reader leaves.

## Find it

| You look for | It is in |
|---|---|
| What every app does with settings | `pkg/settings`, `pkg/settings/files` for the disk, `pkg/settings/appearance` for the shared choices of appearance, theme and icons, `pkg/settings/window` for the window, its pages, rows, icons and search |
| When to check for app updates and how to install them | [Schedule](../pkg/updates/schedule.blood) decides when to check. [The macOS worker](../pkg/updates/macos/) checks, downloads and verifies releases. |
| Copying and pasting files | `pkg/fs/clipboard` defines the operations and has an in-memory clipboard. `pkg/fs/clipboard/macos` uses the Mac pasteboard. |
| Listing files and respecting Git exclusions | `pkg/fs/names/scan` |
| The files of a project, for Miso Text | `apps/text/protocol/project`, and `apps/text/server` for the program that reads and saves them. Its windows are `apps/text/client` |
| The icons of files and of Git, the tiles beside the pages of the settings, and the marks of the harnesses | `tools/icons`, which draws them for the packages in `pkg` that have them |
| Shells and their lifetimes | `pkg/shell` defines the requests and events. `pkg/shell/processes` runs programs. Text owns its [shell connection](../apps/text/client/connection/shells/). Code uses `pkg/shell/client` to reach `pkg/shell/server` for persistent sessions. |
| How every terminal looks, and what it does with keys and the mouse | `pkg/terminal/view`. `pkg/terminal` understands what programs write |
| What changed since the last commit in Miso Text | `apps/text/server/changes` asks git, `apps/text/client/editor/document/head_text.blood` gives the text of the commit to the editor, `pkg/editor/changes.blood` has the marks, `apps/text/client/editor/change_popover` shows the old lines, and `apps/text/client/sidebar/explorer/changed_files.blood` marks the files. The tab with the changes of a file is `apps/text/client/editor/file_changes`. The repository itself, with the index, is read by `apps/text/server/source_control`, and `apps/text/protocol/source_control` has the words for it. The branch and pulling are `apps/text/client/sidebar/source_control` |
| Back and Forward in Miso Text | `apps/text/client/editor/navigation_history` has the positions, and `apps/text/client/editor/navigation.blood` goes there |
| The features | In Miso Text: Search and Source Control in `apps/text/client/sidebar`, Definitions and Breadcrumbs, the path over a file, in `apps/text/client/editor`, and the terminal in `apps/text/client/terminal_panel`. In Miso Code: Browser and Terminal in `apps/code/client/side_panel` |
| Which features an app has, and what one can give the window or ask of it | “Features” below. What they ask is done in `apps/text/client/window/feature_requests.blood` and in `apps/code/client/side_panel/feature_requests.blood` |
| The pages of the sidebar of Miso Text | `apps/text/client/sidebar/sidebar.blood` |
| An open file of Miso Text: its text, its image, saving it | `apps/text/client/editor/document`. Its preview is `apps/text/client/editor/file_preview`, drawn with `pkg/markdown` or, for HTML, `pkg/web_view`. `apps/text/client/editor/tabs` has all that are open |
| What is in a folder of a project in Miso Text, as rows | `apps/text/client/sidebar/folder_listing`, for the explorer and for the menus of the path |
| Made-up data for galleries and tests | `apps/code/simulation/scenarios` holds initial chats and scripted turns. `apps/pixelbook/sections/chat_examples` holds gallery examples. Both build messages with `apps/code/simulation/entries`. |
| The settings of Miso Code: what each of them does, every page and their window | `apps/code/client/settings` |
| The chats with agents, and everything about them that needs no program and no disk | `apps/code/server/chats` has all of them, and `apps/code/protocol/chats` the words for one |
| What a window sees of the files on the Mac of the agents | `apps/code/protocol/files`, answered in `apps/code/server/file_requests` |
| What a turn changed on the disk, and undoing it | `apps/code/server/changes`, with the only calls that write into a project in its `files.c`. `apps/code/server/turns/changes.blood` asks it around each turn, and `apps/code/server/file_requests/change_requests.blood` when a window does |
| The branches of a project, and the worktrees that new chats work in | `apps/code/server/branches` runs git, asked by `apps/code/server/chat_jobs/worker.blood`. `checkout.blood` in `apps/code/protocol/chats` has the words for it, and `apps/code/client/chat/new_chat` the bar where one chooses |
| Checking custom agents, preparing projects and cleaning up after deleted chats | [state/chat_jobs.blood](../apps/code/server/state/chat_jobs.blood) queues work. The [chat workers](../apps/code/server/chat_jobs/) run it outside the server lock so that a slow fetch or agent check leaves file reads and watches free. |
| What goes with a deleted chat | `apps/code/server/state/cleanups.blood` waits until its agent is gone and no other chat needs it. `apps/code/server/branches/remove_worktree.blood` deletes the worktree, and `apps/code/server/agent_sessions` what the harness keeps of the conversation |
| Forks of a chat, going back in it, and turns that run again | `apps/code/server/chats/forks.blood`, and `forks.blood` in `apps/code/protocol/chats` says where one can |
| What a harness is told and what its words mean, and how it is run | `apps/code/server/harness/claude`, `apps/code/server/harness/codex`, `apps/code/server/harness/opencode` and, for Antigravity, Grok and the Agent Client Protocol, `apps/code/server/harness/acp`, a package for each, with what they share in `apps/code/server/harness/io`. What Codex writes into its answers only for its own app is read in `apps/code/server/harness/codex/directives`. `apps/code/server/harness` chooses between them and is what the rest uses. A turn is in `apps/code/server/turns`: `run.blood` there begins and ends a turn, and `apps/code/server/turns/connection/agent_connection.blood` hears the program and answers it. What is installed is found in `apps/code/server/harness/discovery`, newer versions of it in `apps/code/server/harness/updater`, and what all of them know together is in `apps/code/server/state` |
| A control, a color, a font size | [Kit](../pkg/kit/README.md) links each control group with its tests and Pixelbook examples. |
| Markdown and blocks of code as they are drawn, selected and copied | [Markdown layout](../pkg/markdown/layout/), [drawing](../pkg/markdown/drawing/) and [selection](../pkg/markdown/selection/). [The parser](../pkg/markdown/parser/) reads the source without loading UI or syntax highlighting. |
| How a video is shown and controlled, and what plays it | `pkg/video` and its AVFoundation player in `pkg/video/avfoundation` |
| A chart, a sparkline, or the strip of bars in the frame HUD | `pkg/charts` |
| The code editor, and its Vim mode | [`editor.State`](../pkg/editor/state.blood), [editing](../pkg/editor/editing/), [search](../pkg/editor/search/), [layout](../pkg/editor/layout/) and [Vim](../pkg/editor/vim/) |
| The view of changes in files, and patches | [File updates](../pkg/diff/files/), [row layout](../pkg/diff/layout/) and [patches](../pkg/diff/patch/) belong to `pkg/diff`. [Comparison](../pkg/diff/compare/) also serves the editor. |
| Where the letters of code are, where its lines wrap and its line numbers, for the editor and the diff | `pkg/kit/cells`, which also has the colors of code, and `pkg/kit/gutter.blood` |
| The queue between a window and its worker | `pkg/worker`, and `pkg/core` for the number that ties an answer to its request |
| How an app starts: `--help`, why it refuses, with or without a window, the person’s home | `pkg/dev_tools/start.blood` |
| A worker in another process | `pkg/worker/ipc`: the connection to it, the handshake, and what happens when it is lost |
| Random tests, and how a failure gets short | `pkg/testing/random`, and “Random steps” below |
| File names, local links, parent folders and containment without reading the disk | `pkg/fs/paths`. When access depends on where a link points, resolve the real path on disk first. |
| What Miso Text does when it is asked to quit while it saves | `apps/text/client/window/quitting`, asked by `apps/text/client/window/ending.blood` |
| Files that only this user can read | `pkg/fs/private` |
| Symbols for agents, integrations and work in a chat | `apps/code/client/agent_symbols` |
| The tabs beside a conversation in Code | [The side panel](../apps/code/client/side_panel/tabs/) keeps the order and selection of file, changes, subagent and feature tabs for each chat. [features.blood](../apps/code/client/side_panel/features.blood) connects the browser and terminal pages. |
| File tree and previews in Code | [The files folder](../apps/code/client/side_panel/tabs/files/) contains the tree and viewers. `preview.blood` switches between source and preview. `page_preview.blood` handles HTML. |
| How a transcript looks, and how it is read, selected and scrolled | `apps/code/client/chat/transcript`. It knows no conversation: `apps/code/client/chat/conversation` makes its rows |
| What the inspector says of a chat | `apps/code/client/inspector/contents.blood`; `apps/code/client/window/inspector.blood` gives it the chat and does what it asks for |
| The window as it was left, from one start to the next | `apps/code/client/window/saved_window/saved_window.blood` says what and when, `SavedTabs` in `apps/code/client/side_panel/tabs/saved_tabs.blood` has the tabs, and `apps/code/client/window/saved_window/file` the file |
| Unsent drafts in Miso Code | `apps/code/client/chat/messages/drafts/save_state.blood` decides when to save. `apps/code/client/chat/messages/saved_drafts/writes.blood` tracks pending writes and `apps/code/client/chat/messages/saved_drafts/disk` stores them. |
| The messages that wait over the composer | `apps/code/client/chat/messages/queue`, and `apps/code/client/chat/send.blood` for what happens with them |
| How the composer looks, and its text, files and pickers | `apps/code/client/chat/messages/composer` |
| A page of the gallery | `apps/pixelbook/sections/kit`, in the folder of its group, for the kit, and `apps/pixelbook/sections` for the other packages. A list beside each folder, such as `apps/pixelbook/sections/kit/controls.blood`, and the one in `apps/pixelbook/sections/catalog.blood` say what a page is called and which package it is about, and the sidebar shows them in that order. What a chat of Miso Code can show is in `apps/pixelbook/sections/conversation`, with its examples in `apps/pixelbook/sections/chat_examples` |
| Layout, text, input, Metal, the Mac's window | `pkg/upstream/ui` |
| A page of the web in a window, and the native views that lie over the Metal layer | `pkg/web_view`, `pkg/web_view/webkit`, and `pkg/upstream/ui/window/surface_views.blood` for where the shell puts them. `web_view.Document` is an untrusted file as a page |

An app that works with files, programs or the network has two ends, and a folder for each:

| Folder | Holds |
|---|---|
| `apps/NAME` | How it starts: `main.blood`, `args.blood` and `package.blood`. It gives the client what it runs on |
| `apps/NAME/client` | What a person sees and touches, and what only the Mac in front of them has: the clipboard, drags, Quick Look. `client/connection` asks the server |
| `apps/NAME/server` | What reads and changes files and runs programs. It has no window |
| `apps/NAME/simulation` | Runs the app with made-up services. Text keeps this folder inside the app package. Code gives it a package because Pixelbook also uses its scenarios. Clients use `test_deps`. |
| `apps/NAME/protocol` | What both know: the questions and answers between them, the types in these, the services and their in-memory implementations. Keep it small |

The client and server share `protocol` and cannot import each other. The app starts its server and speaks to it over a connection. See [A worker in another process](SERVICES.md#a-worker-in-another-process). The server of Miso Text and `pkg/shell/server` both run shells through `pkg/shell/processes`. `./b style` checks the sides.

In `pkg`, `./b style` checks that a model uses only models, and that screens never use a live package. The compiler refuses packages that go in a circle.

**The name of a package is its path** without `apps` or `pkg`, with a dot for each `/` and `_` for `-`: `apps/pixelbook` is `pixelbook`, and `pkg/settings/files` is `settings.files`. Miso Code, Miso Text and Miso Blocks have `miso_` before it: `apps/text/client` is `miso_text.client`. So a name says where to look. `./b style` checks that too.

## Packages in an app

A folder is a package that does one thing. Its name says what, the first line of its `package.blood` says it in a sentence, and the compiler keeps others out. `./b tree` prints these lines for all apps, and `./b tree code` for one. Each begins with the kind of the package, as in `/// Part: what the turns of a chat changed.`

| Kind | What it is | May use, of its app |
|---|---|---|
| Words | The IDs, records and service contracts that the two ends share | words |
| Tool | Does one thing for whoever calls it, and knows nothing of who that is, such as `apps/code/client/agent_symbols`. It may have a service of its own with its layers | words, tools |
| Model | What is known and who may change it. A model can decide a chat transition or simulate a service in memory | words, tools, models |
| Part | What a person sees and would name, such as `apps/code/client/sidebar` | words, tools, models, parts |
| Subject | A server job that needs the system, such as watching files or waking a worker | words, tools, models, subjects |
| Adapter | The layer behind a service: a connection, the disk, the clipboard | words, tools, models |
| Composition | Puts the others together: a window, or a `main` | all, and only a composition uses a composition |

Packages in `pkg` are for all of them. Tests may use any package of their own app.

On the server, `./b style` keeps tools and models free of system access and dependencies on live packages. For example, [OpenCode](../apps/code/server/harness/opencode/) parses replies in a tool. Its [HTTP client](../apps/code/server/harness/opencode/http/) is a subject. Give the parser a reply in an ordinary test and exercise the transport separately in a live test.

1. **What must be kept is a package.** Only that seals `priv` fields, makes `deps` say what is used, and refuses circles. A folder inside a package only sorts files. It is for packages with more than 10 files, and for folders that callers name as a namespace, such as `kit.list`. The first line of its main file says what is in it.
2. **A part never names a composition.** It is given what it needs, asks services through `needs`, and says with `Out` what others should do. To change another part it has that one in `deps` and takes it as a `mut` argument.
3. **What is known has one owner.** The model has the answers, and nothing that a person chose. What is chosen belongs to the part with the list. Arguments are single fields of the composition, as in `s.changes.on(s.server_data, move m, mut c)`, never a method of the whole composition, which Blood refuses, and never copies. Or they are one struct such as `SidebarInput` in `apps/code/client/sidebar/state.blood`, made in the call, with a `view` of whatever is long.
4. **The folders are what a person sees.** In `apps/code/client` they are the window, its sidebar, the chat, the side panel and the settings. Whoever knows the app finds the code under the same name, and everything about one of them is in its folder, however many packages that takes.
5. **A composition has the same files everywhere:** `state`, `update` with an arm for each message and what each `Out` means, `window` or `draw`, `commands`, `menus`, `settings`, `layout` for where things are, and flows. A flow goes through several parts and has a file with its name, such as `send`. More than three flows go to `flows/` in Miso Text. In Miso Code they and these files lie with what they are about: what sends a message is in `client/chat`, and the menus are in `client/window`. What only a flow remembers is one struct in its file, and one field of the `State`.
6. **A file is named for what it holds.** What shows has a file for each thing on screen, with its drawing and its messages, such as `list` and `sheet`. A small package is one file with its own name.
7. **Room:** at most 10 files side by side and 400 lines in one, without tests. More than three files of tests go to `tests/`. Only the galleries in `apps/pixelbook/sections` may have more files, one for each page.
8. **One thing has one name on every side,** and no package in an app is called like one in `pkg`, which it would hide.
9. **Near names are short.** In `miso_code.client` it is `side_panel.changes.State`. This works for packages below, and not for those beside or above.
10. **Tests live with what they test.** Tests of a composition see a part by what shows, or through a `pub fn` whose comment says that it is for tests.
11. **In a server the model has the state and guards it.** A subject takes what it changes as `mut`. If the state is in a lock, it takes the `Mutex`, copies out, works without the lock, and puts back. Moving code changes no check of a sandbox.

**When not to cut.** A cut is right if one sentence says what the package is, its `on` takes at most three things from the composition or one struct, and the composition gets shorter by more than the glue is long. Otherwise it stays a file or a flow, and that is no fault. This beats the numbers.

`./b style` checks the kinds, who uses whom, that words are only words and an `on` takes little, the room, the files of compositions, that no composition writes into the state of a part, that `features.blood` of an app leaves out nothing of a feature, and near names. `tools/style/shape` has these rules.

## Features

A feature is something that a person would name and that the app could go without: take it out, and all the rest still works. Only Miso Text and Miso Code have features. What a person sees of it is a part in the folder of the place where they see it: Search in `apps/text/client/sidebar`, Definitions in `apps/text/client/editor`. In Miso Code they are the kinds of tabs in the side panel, Terminal and Browser, and so in `apps/code/client/side_panel/NAME` beside its other parts. The first lines of its `package.blood` say what it does.

**It stays in the window,** as a part in `apps/APP/client`, if one of these is true:

- The app isn’t right without it. Documents, tabs, saving, undo, chats, drafts, messages that wait, sessions and quitting belong to the app.
- Other parts need what it knows. Back and Forward in Miso Text do: the window adds places to them, and so does what Definitions asks for.
- The window would need a word that is only about this one thing, or several of its files would still name it.
- Nothing gets simpler by it.

The harnesses are no features either. They are several ways to do one thing, and `apps/code/server/harness` chooses between them.

| Folder | Holds, such as for Search |
|---|---|
| `client/PLACE/NAME` | What a person sees of it and what it decides: `State`, `Msg`, `on`, `draw` and its commands. Every feature has this one |
| `client/connection/NAME` | Its end of the channel to its own server, and what happens when that is lost |
| `protocol/NAME` | The service, requests and responses that the two ends share, with the in-memory implementation and shared contract |
| `server/NAME` | Its work with files and programs, without a window |

A feature has only those that it needs. If a package in `pkg` does the work, as `pkg/shell` does for terminals, the first is enough.

**Two places join it to the window:**

- `feature_api`, in `client` of both apps, has the words between them, as plain types: what a feature lists, such as a `Command`, what it hears, such as `CommandContext`, and what it asks of the window, a `HostRequest`. It names no feature. Each app has its own, because their windows differ. A new word there is for what a feature needs and the window can’t give yet. Name it for what the window does, not for the feature.
- `features.blood`, in `apps/text/client/window` and in `apps/code/client/side_panel`, is the list of its features, written by hand: their states, messages and commands, and who gets what. No other file of the window names one. Outside of the window, `main.blood`, [simulation/project.blood](../apps/text/simulation/project.blood) and the `main.blood` of the server give a feature its channel, its in-memory implementation and its process.

A feature uses `pkg`, and of its app only `protocol` and packages that are no part of the window, such as the tool `feature_api`. It never uses another feature or the window. Only a composition uses a feature. `./b style` checks both.

All features are built into their app. Nothing loads one from outside, and `feature_api` is no interface for plugins: it changes whenever a feature here needs it to.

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
| `Request` | What an app asks a worker or a server, with its `RequestId` | `miso_text.protocol.project.Request` |
| `RequestBody` | What it asks for, with the arguments, as an enum | `shell.sessions.RequestBody` |
| `RequestId`, `request_id` | The number that ties an answer to its request | `core.RequestId` |
| `ServerMessage` | All that a server sends: answers, and what it says by itself | `miso_code.protocol.chats.ServerMessage` |
| `Response` | What comes back when each request has an answer, and nothing else comes | `miso_text.protocol.definitions.Response` |
| `Event` | One thing that happened, often inside a message | `shell.Event` |
| `ClientEnd`, `WorkerEnd` | The two ends of the queue to a worker | `pkg/worker/channel.blood` |
| `open_channel` | Makes both ends for one worker | `settings.files.open_channel` |
| `run_worker` | The task that does the jobs of the queue | `settings.files.run_worker` |
| `run_proxy_worker` | The same task when another process does the jobs | `worker.ipc.run_proxy_worker` |
| `Client` | A window that is connected to a server, in that server | `Client` in `apps/code/server/state/state.blood` |
| `ServerState` | All that a server knows, behind a lock | `miso_code.server.state.ServerState` |
| `Daemon` | A server that goes on without the app that started it | `worker.daemon.Daemon` |
| `ReconnectState` | What an app remembers for the case that its server is lost | `worker.ipc.ReconnectState` |
| `State`, `Msg`, `Out` | What a part remembers, what can happen to it, and what its owner has to do | `miso_code.client.sidebar.State` |
| `on`, `draw` | Changes the state for a message, and builds the frame from it | `apps/code/client/sidebar` |
| `on_…` | Handles what its name says, such as `on_response` | `miso_text.client.editor.document.State.on_response` |
| `Command` | What a person can do in a window, from a menu, a key or the palette. `for_kit` gives its title and keys | `Command` in `apps/text/client/window/commands.blood` |
| `Inbox` | The service with what came in and nobody took yet | `miso_text.protocol.project.Inbox` |
| `take_…` | Hands over what waits, which is then gone from there | `take_messages` of `miso_text.protocol.project.Inbox` |
| `flush` | Waits until everything so far is done or saved, but not after a deadline | `worker.ClientEnd.flush` |
| `Options` | What the owner of a control or a view chooses for it | `editor.Options` |
| `Snapshot` | How something was at one moment | `miso_code.server.changes.Snapshot` |
| `…Error` | Why something failed. As a text it is `reason` | `fs.disk.MoveError` |
| `is_…`, `has_…`, `can_…` | A `bool` | `Setting.can_run_code` in `pkg/settings/catalog.blood` |
| `…_id`, `…_index` | What names a thing, and its place in a list | `client_id`, `item_index` |
| `MAX_…`, `MIN_…` | A limit | `worker.MAX_QUEUED_JOBS` |
| `…_MS`, `…_NS`, `…_BYTES`, `…_WIDTH` | The unit or the direction of a number, also in small letters, as in `deadline_ms` | `core.QUIT_TIMEOUT_MS` |
| `InMemory…` | Keeps state for one caller without external resources | `settings.InMemorySettingsFiles`, `fs.clipboard.InMemoryClipboard` |
| `Scripted…` | Records requests and lets the caller supply the replies | `shell.ScriptedShell` |
| `Fake…` | A test double that simulates a resource | `fs.disk.FakeDisk` |

## Add something

- **A control or a token** that two screens need: `pkg/kit`, with a section in Pixelbook.
- **An app:** see below.
- **Something new in Miso Text or Miso Code:** “Features” above says whether it is a feature. If so, see below.
- **Another part of a window or job of a server:** a package in `client`, `server` or `protocol` of its app, of one of the kinds above. A folder with packages in it needs a line in `workspace.blood`. [SERVICES.md](SERVICES.md) has the pattern.
- **A flag, a replay step or a number in the report:** `pkg/dev_tools`.
- **What every app needs** of layout, text, input or rendering: `pkg/upstream/ui`. It follows upstream, so keep changes there small.

### An app

A folder in `apps` with a `main.blood` that uses `pkg/dev_tools` is an app: `./b NAME`, `./b drive start NAME` and `./b help` find it by themselves. `apps/blocks` is the smallest one, and `apps/text` has a server.

1. `apps/NAME/package.blood`: the name, `entry`, `caps`, and what it uses, with `ui`, `kit` and `dev_tools` among it. Its first line is what `./b help` says of the app. Keep the empty `ffi` of `apps/blocks/package.blood`, which `./b drive` needs.
2. Put the window's [state](../apps/text/client/state.blood), [drawing](../apps/text/client/window/window.blood) and [message handling](../apps/text/client/update.blood) in `apps/NAME/client`. The app owns the developer tools and hosts the window. See [Text’s app state](../apps/text/state.blood) and [main](../apps/text/main.blood).
3. Its first part: what it knows and asks for in `apps/NAME/protocol/PART`, what it draws in `apps/NAME/client/PART`, and what does the work in `apps/NAME/server/PART`. `apps/NAME/client/connection` joins the last two. `workspace.blood` gets `"apps/NAME/*"`, and `"apps/NAME/client/*"` and the like for the folders in them.
4. On this page: a row in the first table.
5. `./b check` and `./b style` say what is still missing.

### Follow a command in both apps

Search for the label in the window's command list. **Toggle Sidebar** has the same identifier (`sidebar`) and shortcut (Command-B) in both apps. An agent can start with `rg 'Toggle Sidebar' apps/*/client/window/commands.blood`.

| Follow | Miso Code | Miso Text |
| --- | --- | --- |
| Register the label and keys, check availability | [WindowCommand](../apps/code/client/window/commands.blood) also offers Control-Command-S | [Command](../apps/text/client/window/commands.blood) requires an open project for this action |
| Put it in the menu | [Code menus](../apps/code/client/window/menus.blood) | [Text menus](../apps/text/client/window/menus.blood) |
| Follow the action from the toolbar or keyboard | [Toolbar](../apps/code/client/window/toolbar.blood) and the keys reach the window command, which toggles [pane layout](../apps/code/client/window/panes/panes.blood) | [Sidebar](../apps/text/client/sidebar/sidebar.blood) draws the button and owns the transition. [Update](../apps/text/client/update.blood) routes the command there |
| Try a focused test | [Saved window](../apps/code/client/window/tests/saved_window_tests.blood) | [Window](../apps/text/client/tests/window_tests.blood) |

Toggling a pane needs no service. To follow a command that writes a file, start at **Appearance** in either menu. Follow `SetAppearance` in [Code](../apps/code/client/update.blood) or [Text](../apps/text/client/update.blood) into the shared [settings services](../pkg/settings/service.blood). Each app chooses the disk worker or in-memory files at startup in [Code main](../apps/code/main.blood) and [Text main](../apps/text/main.blood). Start with the [Code settings tests](../apps/code/client/settings/tests/settings_tests.blood) or [Text settings tests](../apps/text/client/tests/settings_window_tests.blood).

### A feature

Follow Find in Project in Miso Text from the [panel](../apps/text/client/sidebar/search/) to the [service](../apps/text/protocol/search/service.blood), [connection](../apps/text/client/connection/search/) and [server](../apps/text/server/search/). A feature with a server of its own needs steps 1, 3 and 5. A feature that only draws existing state can start at step 2. Test it independently before connecting it to the window in step 4. `workspace.blood` discovers packages in these folders.

1. In **`protocol/NAME`**, describe what the caller can do in `service.blood` and what goes over the stream in `protocol.blood`. Write one contract test for the behavior that both implementations promise. Keep scripted scenarios in the app’s `simulation` folder. `protocol_tests.blood` fails at first and says which hash belongs in it.
2. **`client/PLACE/NAME`:** `State`, `Msg`, `on` and `draw` as in any part. `commands.blood` has the `Command`s with a `contribution()` for each, and what else it lists, such as a `pane()`. A feature also changes its state in `run`, for a command, and in `update`, where it sends its requests after each message. Test what it decides in `update_tests.blood`, without a window, with the in-memory implementation. `./b test apps/APP/client/PLACE/NAME apps/APP/protocol/NAME` runs these tests and those of step 1.
3. **`server/NAME` and `client/connection/NAME`:** the worker, and the layer that asks it. A live test runs the contract through both: `./b test apps/APP/server/NAME --live`.
4. **The window:** the package in `apps/APP/client/package.blood`, and in `features.blood` a field in `Features` and a case in `FeatureMsg`, `FeatureCommand` and whichever else of its enums fits. `./b check` then names each `match` that misses it. It doesn’t notice what is missing in a list or a row of calls, without which the feature compiles and does nothing. In Miso Text they are `feature_commands`, `Features.update` and `take_feature_message`. `./b style` names the commands that are missing there, and each function of the feature that asks a server or has to do with `feature_api`. Look yourself for whatever else it gives the window, such as something to keep for the next start.
5. **Connect the feature.** Add the services that send requests to `FeatureServices` in [features.blood](../apps/text/client/window/features.blood). If the loop polls for replies, add the reader to `FeatureInboxes`. Provide the layers in [main](../apps/text/main.blood) and window tests. Keep sample data in [simulation/files.blood](../apps/text/simulation/files.blood). Pair the server program with its first connection in [startup/servers.blood](../apps/text/startup/servers.blood). Start its proxy in `main.blood`, add its `Role` in [server/main.blood](../apps/text/server/main.blood) and declare dependencies in the two manifests.
6. **In the whole window:** a file of tests in a folder `tests` beside the place where a person sees it, such as `apps/code/client/side_panel/tests`, for the keyboard, the menus and what the window does for it. Then try it with `./b APP --samples`, and with its real server on a folder that you made for this, as “Without a window” in [TOOLS.md](TOOLS.md) shows. If it has a look of its own, add a `Picture` in `apps/text/simulation/pictures.blood`.
7. **The words:** its name under “Find it” on this page, its service and its process in [SERVICES.md](SERVICES.md), and an entry in the changelog of the app.
8. `./b check`, `./b style`, and the tests of steps 2, 3 and 6.

### A feature of Miso Code

The steps are the same, but the feature is one package, `apps/code/client/side_panel/NAME`. Here most of what a feature gives the window is a tab beside the conversation. `features.blood` asks by the kind of a tab or by its id who it belongs to, so the compiler names few of the places: go through all its functions, from `feature_tab_choices` to `take_feature_news`. What differs from Miso Text:

- **A feature has tabs, and no page in a sidebar.** It offers a `TabChoice` for the palette that opens a tab, makes what is in the tab in `open_tab`, and gives it an id. The window has all the rest: the order of the tabs, which one is selected, closing them, and which of their parts is to have the keyboard. That wish is only in `tabs.State`, as a `TabPart`, and ends when the tab is left. A feature asks with `FocusTab` and remembers nothing of it.
- **Each chat has its own `Features`,** beside its tabs, and they go together. So a message for a feature says for which chat it is, and comes to the right one when another chat shows by then. `HostRequest` works for that chat too, and the window itself moves only if the chat is the one that shows.
- **Closing goes through the feature.** When a person closes its tabs, `close_tabs` gets all of them at once and may ask first. What may go comes back as `CloseTab`. A tab that went in another way is forgotten in `keep_tabs`, after every message. What comes later for it finds nothing.
- **A feature hears which tab was selected or left** as a `TabEvent`: first of those that were left, then of the one that is selected, once the person sees it.
- **`TabContent` is what the next start gets** of a tab: a word for its kind, and a value. Saved windows have the word, so it never changes. A tab of a kind that no feature knows is left out.
- **A page of the settings is no feature.** It is in `apps/code/client/settings`, in a package of its own if it has a form or state. `SettingsPages` in `pages.blood` there joins these packages, and each gives its rows as a `SettingsContribution`.

`apps/code/client/side_panel/tests/feature_tabs_tests.blood` has these rules as tests without a window.

### A setting

In Miso Code: an entry in `entries()` in `apps/code/client/settings/settings.blood`, and the line that reads it. In Miso Text: the same in `apps/text/client/settings/settings.blood`, and the line reads it with `s.settings.is_on`, `number` or `choice`. The row in the Settings window, the settings file and its checks come from the entry. Miso Text also searches it, and `code --settings` prints all of them. A setting that could make something run gets `can_run_code: true`, so that a project can't choose it. A new command gets its row on the page with the keyboard shortcuts by itself.

### A service

Follow the [settings example in Services](SERVICES.md#choose-the-boundary-by-caller).

1. Write the decision as a function of state and input. Give it ordinary tests.
2. Define the operations that need outside help in the caller’s package. Group them by who can use them. Keep implementation dependencies out of `needs` on the caller.
3. Implement related services with one layer when they share state. Use a file for a small implementation or a package for a separate dependency. For example, `apps/code/client/chat/messages/saved_drafts/disk` owns the disk worker. A layer that talks to a separate server goes in `client/connection`.
4. Provide the layer where the app, worker, sample or test starts. Name the owner that takes replies and closes resources. Test shared behavior against each implementation.

### A transcript row

1. What an agent does is an `Event` in `apps/code/protocol/chats/events.blood`, and what is kept of it a `Block` in `conversation.blood` beside it. `apps/code/client/chat/conversation/row_tree.blood` decides where the block goes in its turn.
2. `row_of` in `apps/code/client/chat/conversation/rows.blood` turns it into a `Row` of `apps/code/client/chat/transcript`. Use one of the kinds there are, if one fits.
3. A new look is a case of `RowContent` with a constructor in `apps/code/client/chat/transcript/rows/rows.blood`. The compiler then asks for its `RowKind` in `Row.shape`, its text in `Row.parse_doc`, its height in `layout.blood` and its drawing in `view.blood`.

### A host function

1. Declare it in `WindowHost` in `pkg/upstream/ui/host/abi.blood`, with its C name, and write it in `pkg/upstream/ui/mac/shell_mac.m` or an `.inc` beside it.
2. Run `./b headers`, and add the C name to `all_blood_ui_syms` in `pkg/upstream/ui/window_host_tests.blood`, in the order of `WindowHost`.
3. What only one package needs is no host function: that package has a `.m` file and an `extern service` of its own. Each function in it has an `@autoreleasepool` around its body, because Blood's threads never empty one. `fs.disk.leaves_pool_empty` tests that.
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

Blood loads `*_tests.blood` only for the packages under test. To share a contract, put the reusable assertions in an ordinary file beside the interface or in its `contracts/` folder. Keep the tests that call them in `*_tests.blood`. Give larger fixtures such as [`kit.testing`](../pkg/kit/testing/package.blood) their own package and import them through `test_deps`. Run each consumer on its own to catch missing dependencies.

Tests sit beside the code as `*_tests.blood`. A few short ones stand at the end of the file they test instead. They are in the namespace of the code they test. In `kit` itself, whose folders share one namespace, a test file has its own, named after the file: `kit.forms_tests`. They run a real `ui.Scene` and find things by key or by accessible name. `kit.testing.TestWindow` opens a page in a window that nobody sees, and clicks, types and waits in it. Whatever scrolls has a test with its `points_without_wheel`, which tries the wheel all over an area and names the points where nothing moves.

### Live tests

An ordinary test uses only made-up layers, such as `std.sys.MemFs`, `std.sys.Clock.Test` and the in-memory implementations beside their services, so its result only depends on the code. A test that uses the real Mac has `@tag("live")` before its name: real files, processes, sockets, terminals, threads, clocks, or a window, letters or pasteboard of macOS, even off screen. `./b test` leaves it out, see [TOOLS.md](TOOLS.md).

Test decisions with values and use in-memory or scripted layers for interactions. Use a live test for locks, a crash during a save, file notifications or native code. Run the shared contract against the real implementation too.

`apps/code/server/turns/tests/real_harness_tests.blood` runs the real harnesses of this Mac against a made-up model, see “A made-up model” in [TOOLS.md](TOOLS.md). Each runs in a sandbox with an empty home: it reaches only this Mac, and neither your home nor your keychain. A harness that isn’t here is left out. `MISO_TEST_HARNESSES` names folders with more of them.

`./b style` asks the compiler which tests provide something live, also through a layer made of others, and refuses one without the tag and one that has it for nothing. A mock that keeps its data in a `Mutex` isn’t live, although Blood keeps no result of its tests. `tools/style/live_tags.blood` lists what counts.

### Tests that run again only after a change

`./b test` keeps the verdict of a test that passed, and runs it again once anything that it can reach has changed: Blood, C, a header, or how it is built. It does that only for a test that can't come out differently, and judges by all the code that the test could get to, also by a line that never runs. These keep a test from it, with Blood 0.0.30:

- What it is about: files, processes, time, C, allocations. Such a test has to run each time.
- `Mutex`, `Atomic` and `Cell`, and so every mock layer that keeps something. Most tests of the windows of Miso Code and Miso Text have one. Only Blood can change that. In Miso Code nothing else is in the way.
- `ui.Scene.new` and `ui.Scene.open`. A test takes `ui.Scene.headless`, as `kit.testing.TestWindow` does.
- `dbg`. Compare texts in the `assert`: it prints both.
- `clear` of a `str`, which goes through an atomic cell. Write `text = ""`. `clear` of a `Vec` is fine.
- `sort_by_key`, `std.path.join`, `std.enc.push_percent` and its `push_percent_decode_lossy`, `std.text.reserve` and `std.text.with_capacity`, which ask the allocator. `sort_by` does the same as the first. The others matter only where many tests reach them and nothing else is in the way. One such call in `fs.paths.path_of_link` kept all tests from it that draw Markdown, 159 of them.

`./b test PATH --json` says for each test its `tier`, and whether it was `cached`. `Pure` and `TargetPure` can be.

### Random steps

`pkg/testing/random` runs a test many times with random steps, from a fixed seed. When one goes wrong, it takes out steps and makes numbers smaller for as long as the same thing still goes wrong, and the test fails with what is left:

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

- `testing.random.check_trials` gives each trial a tape, and its body answers with what is wrong, or `""`. Say it with a return, because an `assert` or a stop in the middle ends everything before a shorter way is found. A test that stops that way names no steps.
- What comes before a colon is the name of the failure, as in `rows: line 3`. A shorter trial counts only if it fails by the same name, so what differs from time to time goes after the colon.
- Take the steps with `testing.random.run_steps`, and lists with `t.vec`: then one of them can be left out without a change to the others. A step draws all its numbers from the tape, and does nothing when it can’t be taken now.
- Say each step with `t.show`.
- `max_shrink_runs` limits how often a failure runs again. Set it lower where one trial takes long.

A test of one made-up text or value, without steps, can stay with `verify.property`. That shrinks it by itself, but its token goes into the test, as `replay:`.

## The packages

Run `./b tree pkg` for the inventory, `./b tree pkg --deps` for dependencies, and `./b tree pkg/kit --users` for direct callers of each package in a family. The lists come from the manifests and show test imports separately. The compiler checks imports and `./b style` checks which layers may use each other and which dependencies are unused.

A folder in a package uses only those after it in this table. `files` are those beside `package.blood`, and those in a folder that has no namespace of its own and no place in the table. `./b style` checks the order against the code.

| Package | Folders |
|---|---|
| `apps/pixelbook` | files, `window`, `page`, `sections`, `parts` |
| `pkg/charts` | files |
| `pkg/dev_tools` | files, `window_loop`, `drive`, `bench`, `capture` |
| `pkg/text` | files, `code` |
| `pkg/diff` | files |
| `pkg/editor` | `vim`, files |
| `pkg/markdown` | files |
| `pkg/terminal` | files |
| `pkg/kit` | `testing`, `dock`, `panes`, `navigation`, `tab_bar`, `bars`, `viewer`, `toolbar`, `pickers`, `commands`, `overlays`, `images`, `tree`, `list`, `display`, `controls`, `symbols`, `scroll`, `reorder`, files |

In `pkg/kit` a folder is a namespace too, such as `kit.list`. Only what is in `controls`, `display`, `overlays`, `pickers`, `symbols`, `toolbar` and beside `package.blood` is in `kit` itself.

Blood has packages for four things that we do ourselves:

- **Pictures.** Its `image` writes PNG files without a palette, which keeps the approved pictures small, and brings every other format along. `pkg/dev_tools` needs one format.
- **Watching folders.** Its `watch` refuses a folder that isn't there yet, and tells of single files. `fs.disk.Watch` waits for the folder, tells which folders to read again, and can be stopped from another thread.
- **Comparing texts.** Its `diff` is as fast, and also tells more than 1500 changes apart, where ours calls everything between them new. But for its interface to C it asks for `allow_ffi` and ten callbacks, which the kit would have to grant.
- **Searching in lists.** Its `fuzzy` takes letters in the order they were typed. `pkg/kit/overlays/matching.blood` takes words in any order, finds them in hints and keywords, ignores accents, and drops matches that are too scattered. `pkg/fs/names` knows paths: the name of a file counts more than its folders.
