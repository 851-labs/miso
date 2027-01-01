# Services

A screen asks for things in the words of the app: open this folder, copy these files, start an agent. A **service** lists what can be asked and what can come back. A **layer** does it. The compiler knows which services a function uses, because its `needs` row names them, and refuses a call that nobody provided a layer for.

A package’s name is its path, so `miso_text.protocol.project.ProjectReader` is in `apps/text/protocol/project`, its samples are in `samples` there, and its live layer is in `apps/text/client/connection`, which asks `apps/text/server/project`.

## The shape

The loop of a part stays as [STRUCTURE.md](STRUCTURE.md) has it: `State`, `Msg`, `on`, `draw`, `Out`. There are no controllers. In the terms of MVVM, `State` with `on` is the view model, `draw` is the view, and the service is what the view model talks to.

1. `on` calls the service. The call returns a `core.RequestId` at once, and never waits.
2. The owner of the part calls the service's `take_messages()` when something may have come, and gives each answer to the part that asked, such as to its `on_response`. A service whose answers are a `Response` or an `Event` has `take_responses()` or `take_events()`.
3. That part drops an answer whose `RequestId` the state no longer waits for.
4. An owner that lets a part go calls its `close`, which ends what must not run on, and keeps calling `take_messages()`. Answers that nobody takes stay where they are.
5. `Out` is only for what the owner alone can do, such as closing the form.

`draw` has no `needs`, so it can't call a service. That is checked, not agreed.

To see one whole path, read `apps/text/protocol/project/service.blood` (the contract) and `apps/text/client/connection`.

## Three layers

| Layer | Where | What it does |
|---|---|---|
| Live | `client/connection` of the app or of a feature, or a `live` beside the service | Turns calls into jobs for a worker, and the answers into the app's events |
| Mock | `samples` beside the service | A small believable world, for the galleries |
| Test | `samples` beside the service, or a `_tests` file when only tests use it | Notes each call, and answers what the test says |

Each layer borrows its data from whoever provides it, inside a `Mutex`. So every example in Pixelbook has a world of its own, and Reset starts it again. A mock whose answers take time leaves the clock to its owner: `SampleWorld.advance_to` in `apps/code/samples` tells it the time, and `take_messages` gives what is due.

A layer can also own its data: it takes it by value, `pub layer SavedNotes(move start: Notes): NoteStore`, and its first line puts it in a lock of its own, `let notes: Mutex<Notes> = std.sync.Mutex.new(move start)`. One such layer can give several services over the same data. That fits an app that never needs the data back. Whoever takes it back or starts again, as galleries and tests do, lends it. The live layers of `miso_text.protocol.project` and `settings` do it. What the app itself asks them, whether an answer is on its way and whether the last saves are done, is a small service of its own beside them, which no window has in its `needs` row: `PendingWork` and `SettingsFlush`.

Services that share a connection or a world have one layer together, such as `miso_text.client.connection.Project` and `miso_text.protocol.project.samples.ProjectMock`. So the place that provides it has one line. Each function still names only the services that it uses. No two services in such a layer can have a function of the same name.

Live and Mock run the same contract, such as `apps/text/protocol/project/samples/contract.blood`. A gallery can't show a flow that the live layer doesn't have.

## What waits between threads

One rule for every channel and every list that one thread fills and another empties:

1. It has a bound, and a line beside it says what happens when it is full. Where a list can't have one, that line says why it stays short.
2. A channel that hands something over, such as a `worker.WorkerEnd`, has room for just that.
3. Of a state, only the newest waits: it replaces or joins what nobody took yet. The channel then only wakes the other side and has room for one, and the state is in a lock.
4. Work that needs an answer is never dropped without a word. A background task waits for room. The thread that draws never waits: a job that finds no room is told at once that there is too much to do already, so that it never began. It is not told as "offline", "failed" or "couldn’t confirm", since then the person looks in the wrong place.
5. Whoever makes a channel closes it, and cancelling a task ends its wait for room.

What a task tells the app is posted under the lock that it was made under: `worker.WorkerEnd.split` gives a worker's tasks a `SharedState`, which has their state and is their only way to speak. Otherwise another task can get in between, and the app ends with the older state. Answers that only one task gives, or that the app compares by their `RequestId`, need no state in it.

A lock is never held while a file is read, a program runs or a server answers. Copy out what that needs, do it, and take the lock again. `apps/text/server/definitions/state.blood` is an example of both.

These are the exception, because taking turns with the files or a server is what they are for:

- `miso_text.server.project` and `settings.files` hold the lock of their `SharedState` while they read, save or use the Trash. The task that hears about changes would otherwise see a save half done, and tell the app about its own change as if it were another program's.
- `miso_text.server.project` has `watch_lock`, for the two tasks that tell the watcher what the app shows. Without it the older list could come last.

No window waits for any of them. Only the workers' own tasks do.

## The services

A `needs` row says what a function can do, so what reads, what changes and what deletes are services of their own in `miso_text.protocol.project`. One layer gives all five.

A service of a list gives the whole state once, and then typed changes. `miso_code.protocol.chats.ChatService` does it for each conversation that a window follows.

| Service | Asks | Gets back |
|---|---|---|
| `settings.SettingsFiles` | follow the files with settings and keys, change entries of one, replace its text | the text of a file, also when another program wrote it, or why a change failed |
| `miso_text.protocol.project.ProjectReader` | open a project folder, list and read in it, the names of its files. It only reads | entries, texts, names, or why not |
| `miso_text.protocol.project.ProjectWriter` | save, rename and make in it, put something back from the Trash | saved, moved, made, restored, or why not |
| `miso_text.protocol.project.Trash` | delete in it, into the Trash | trashed, or why not |
| `miso_text.protocol.project.Recents` | the projects opened last, and take one off the list | the list |
| `miso_text.protocol.project.Inbox` | everything that the four above answer, and what other programs change, once a turn | |
| `miso_text.protocol.definitions.Definitions` | read a project's code, what a name in it means, where it is used | the locations, and whether it can only be those |
| `miso_text.protocol.search.ProjectSearch` | find words in all files of a project, stop | the matches, file by file, what was left out, and that files have changed since |
| `miso_text.protocol.source_control.RepositoryReader` | what differs between the last commit, the index and the disk, the commits, the files of one, and both versions of a file. It only reads, and runs nothing that the repository names | the branch and the changed files, commits, two contents, or why not. `RepositoryInbox` has them |
| `miso_text.protocol.source_control.RepositoryWriter` | stage, unstage, discard into the Trash, commit, push, make a repository. Nothing ends or replaces a write, and they go in their order | done, or why not |
| `shell.Shell` | start a program in a terminal, type into it, close it, for shells that end with their app | what it writes, and its end |
| `shell.sessions.Sessions` | the same for shells that go on without a window, by groups | the messages of their server, with the screen of each |
| `fs.clipboard.Clipboard` | copy files, find out whether there are some to paste, and which | |
| `miso_code.protocol.chats.ChatService` | start an agent, send it more, stop it, rename and delete chats, follow the conversations that windows show | the chats, the harnesses on this Mac, and each conversation once, then what is new in it |

## A worker in another process

An app with a `server` folder is two programs. The one with the windows starts the other, which has the workers and is the only one that touches the files or the shells. `pkg/worker/ipc` carries the requests and events between them over a connection, so no service and no screen knows about it. Made-up samples need no server, and the tests of a worker have it in their own process.

| App | Its server | Processes |
|---|---|---|
| Miso Text | `apps/text/server` | Five of the same program: `files`, `definitions`, `search`, `source-control` and `shells`. So a shell that writes without end holds up no save, and one that is lost takes nothing else with it |
| The terminals of Miso Code | `pkg/shell/server` | One for all windows, which has the shells and goes on when they close, and a small one for each window that leads there |
| Miso Code | `apps/code/server` | One for all windows, which goes on when they close, and a small one for each window that leads there |

What is lost with each, and what comes back, is in a `worker.ipc.ReconnectState` in `client/connection`, and in `apps/text/client/connection/shells` and `pkg/shell/client` for shells. For all of them:

- Nothing that changes something is asked twice. If the server ends in the middle of it, the answer is `OutcomeUnknown`, and the app says that it may be done or not. What only reads fails with `ServerLost`, or is asked again where nobody would notice.
- The server starts again by itself, a few times at most, and then when something is asked. It is told what the first one knew, such as the open project.
- A save, or a change with git, that was asked for before the app quits is done before the server ends. The shells of Miso Text end with either program, those of Miso Code only with their server.
- The tests beside each `PROTOCOL_VERSION` (`protocol_tests.blood` for Miso Text, `request_tests.blood` for the other apps) and beside the `PROTOCOL_VERSION` of shells (`requests_tests.blood`) fail until the number is raised with a change, with `testing.wire`.
- `./b crash-trials` ends the servers and the apps while they work.

In the terminals of Miso Code:

- `pkg/shell/server` runs shells and knows nothing of what they are for, so it rarely changes. Each window has a group, and every shell is in one. A window can move the shells of groups that no window watches into its own (`RequestBody.Adopt`), and gets the screen of each with its history (`ServerMessage.Screen`).
- Its lock and socket are in `~/Library/Application Support/Miso Shells`, which only the person can open. It ends ten seconds after the last shell and the last window. `shell.server --end` ends it with all that it runs, whichever version it is.
- Quit and closing the window leave the shells. Closing a tab ends its shell, and so does deleting the chat.

In Miso Code:

- `pkg/worker/daemon` has what a server needs that goes on without an app: its folder with a lock and a socket, and how an app connects to it. `miso_code.server --attach` is what `pkg/worker/ipc` starts. It looks for `miso_code.server --serve` at the socket `server.sock` in `~/Library/Application Support/Miso Code`, starts it if there is none, and passes on the bytes of both. So the app knows nothing of it, and the same way can lead to another Mac later.
- `apps/code/server/agent_process` has what lets an agent of Miso Code go on without that server. Each program of a turn has a supervisor, which is `miso_code.server --hold`, a process that does nothing else. It and the server meet only in a folder of the turn, in `turns` beside the chats: what the server says to the program, with a name for each thing so that nothing is said twice, and everything that the program says. A server that starts finds the turns in the chats, hears what each program said from the start, and goes on where the last one had written down. So the server may crash or be replaced at any moment. OpenCode is the exception: it speaks through a server of its own, and nobody can hear later what that said.
- Folders and files are read by four tasks of the server, without its lock, so a slow disk holds up no message to an agent. The service is `miso_code.protocol.files.FileService`, and it only reads.
- The server ends ten seconds after the last window closed and the last agent stopped. The next window starts the one of its own version. An older one that is still at work is not disturbed: the new window says so.
- Each turn is a new run of the harness, which goes on with its own session. `apps/code/server/harness` turns its lines into `Event`s, and needs no program for its tests. `apps/code/server/turns` starts the programs, with the environment of the person’s login shell, which `apps/code/server/harness/discovery` asks for.
- A chat that forks, or goes back to before a message, has no session of its own until its next turn. `StoredChat.session_position` is the place in the other session where that one begins, which each turn leaves in its `SessionPoint`. Claude Code and Codex fork after a message or a turn, OpenCode before the message that follows.
- Before and after each turn, `apps/code/server/changes` keeps how the folder is, in a git store of its own in `changes` in the data folder. It never writes to the project’s `.git`, and it leaves out what the project ignores. The first time it reads everything, up to 200,000 files, 2 GB and one minute, which one task does ahead with a low priority, one folder at a time, once a window shows a chat there or a message begins (`RequestBody.PrepareFolder`). A turn stops that work, keeps what it got, and reads the rest itself before the agent begins, so nothing is older than the turn. What was read ahead is of no turn yet, but the index of the store names it, so it is still there after a new start. At most 16 folders wait to be read ahead, and one more drops the oldest. The store goes when no chat has the folder any more.
- An undo writes down in a journal what it is about to do, and each file changes only if it still has the bytes that the turn left. When a server starts, it clears up after one that ended in the middle, before any window can ask.
- Messages sent while an agent works wait in the chat, in `apps/code/protocol/chats/queue.blood`. A chat is on the disk before its message goes to a harness, so none goes out twice by itself: after a crash, one that was on its way says that it may have been sent. After a stop, a failure or a new server nothing goes on until the person resumes it.
- All harnesses take a message while they work: Claude Code on its input, Codex with `turn/steer`, OpenCode with `"delivery":"steer"`, Antigravity as a second prompt, and Grok with `_x.ai/interject`. Each says when it reads it, or shows it by its next answer, and the message stands in the conversation at that place.
- Claude Code and Codex talk over their input and output. OpenCode has a server on this Mac instead, one for each turn, with a password that only the server knows. It ends with the turn.
- Images that an agent looks at are copied into `pictures` in that folder, one folder for each chat, since the next screenshot often goes over the last one. They go with the chat.
- The agents may do everything without asking. So whoever can write to the socket can too, and it is in a folder that only the person can open.
- When the server is lost, its turns fail with Retry. The chats are written twice a second at most, a file for each.
- `./b code --data FOLDER` has chats and a server of its own, with real agents.

## What the language doesn't allow

- A bundle takes no arguments. So it can group layers that need nothing, and services in a `needs` row, but not layers that are given a connection. Those are one layer for several services.
- A trait method can't have `needs`. So `ui.App` can't carry a service: a window uses `Runner.next` or the `_with` forms, whose closures can, or its `on` provides a layer itself, as the tests of the form do.
- A stored closure can't use a service. So a command can't hold work to do later, and answers come back as messages.
- A function can't provide a layer to a closure it is given. So where a layer borrows, the lines that lend the data and take it back stand at each place that provides one.

## The real Trash

`fs.disk.MacTrash` moves files to the Trash of whoever runs the program. **A window of Miso Text uses it**: Delete there moves real files to the real Trash.

It has no test, and nobody may try it, not even with files on a disk image: if macOS refuses the image's own Trash, the files could land in the person's. Tests and apps without a window use `fs.disk.FolderTrash`, a folder of their own.

A test would need one of these, and which one is for the owner to decide:

- a macOS user of its own, whose Trash is empty
- a virtual machine
- an image with a Trash of its own, once it is certain that a refusal can't end in the person's Trash

It would check that the path that comes back is on the volume where the file was, that nothing is overwritten there, and that Put Back finds the file again.
