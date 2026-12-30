# Services

A screen asks for things in the words of the app: open this folder, copy these files, start an agent. A **service** lists what can be asked and what can come back. A **layer** does it. The compiler knows which services a function uses, because its `needs` row names them, and refuses a call that nobody provided a layer for.


A package’s name is its path, so `git.shared.repository.Queries` is in `apps/blocks/plugins/git/shared/repository`, its samples are in `samples` there, and its live layer is in `apps/blocks/plugins/git/client/connection`, which asks `apps/blocks/plugins/git/server/repository`.

## The shape

The loop of a part stays as [STRUCTURE.md](STRUCTURE.md) has it: `State`, `Msg`, `on`, `draw`, `Out`. There are no controllers. In the terms of MVVM, `State` with `on` is the view model, `draw` is the view, and the service is what the view model talks to.

1. `on` calls the service. The call returns a `core.RequestId` at once, and never waits.
2. The owner of the part calls the service's `take_messages()` when something may have come, and gives each answer to the part's `on_server_message`. A service whose answers are a `Response` or an `Event` has `take_responses()` or `take_events()`.
3. `on_server_message` drops an answer whose `RequestId` the state no longer waits for.
4. An owner that lets a part go calls its `close`, which ends what must not run on, and keeps calling `take_messages()`. Answers that nobody takes stay where they are.
5. `Out` is only for what the owner alone can do, such as closing the form.

`draw` has no `needs`, so it can't call a service. That is checked, not agreed.

To see one whole path, read `apps/blocks/plugins/git/shared/repository/service.blood` (the contract) and `apps/blocks/plugins/git/client/connection`.

## Three layers

| Layer | Where | What it does |
|---|---|---|
| Live | The app's `client/connection`, or the feature's `live` | Turns calls into jobs for a worker, and the answers into the app's events |
| Mock | `samples` in the feature | A small believable world, for the galleries |
| Test | `samples` in the feature, or a `_tests` file when only tests use it | Notes each call, and answers what the test says |

Each layer borrows its data from whoever provides it, inside a `Mutex`. So every example in Pixelbook has a world of its own, and Reset starts it again. A mock whose answers take time leaves the clock to its owner: `SampleWorld.advance_to` in `apps/code/samples` tells it the time, and `take_messages` gives what is due.

A layer can also own its data: it takes it by value, `pub layer SavedNotes(move start: Notes): NoteStore`, and its first line puts it in a lock of its own, `let notes: Mutex<Notes> = std.sync.Mutex.new(move start)`. One such layer can give several services over the same data. That fits an app that never needs the data back. Whoever takes it back or starts again, as galleries and tests do, lends it. The live layers of `miso_text.shared.project`, `settings`, `file_explorer.shared.browser` and `file_explorer.client.view_options` do it. What the app itself asks them, whether an answer is on its way and whether the last saves are done, is a small service of its own beside them, which no window has in its `needs` row: `PendingWork`, `SettingsFlush`, `ConnectionStatus` and `Shutdown`.

Services that share a connection or a world have one layer together, such as `git.client.connection.ServerServices` and `git.shared.repository.samples.MockServices`. So the place that provides it has one line. Each function still names only the services that it uses. No two services in such a layer can have a function of the same name.

Where a function needs everything that can be asked, a bundle names it: `git.shared.repository.RequestServices`. One that needs less names the services, since its `needs` row says what it can do.

Live and Mock run the same contract, such as `apps/blocks/plugins/file-explorer/shared/browser/samples/contract.blood`. A gallery can't show a flow that the live layer doesn't have.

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
- `file_explorer.server.browser` holds `recovery` while it writes down what is unfinished, as each version of that file has to have all of it.

- `miso_text.server.project` has `watch_lock`, for the two tasks that tell the watcher what the app shows. Without it the older list could come last.

No window waits for any of them. Only the workers' own tasks do.

## The services

A `needs` row says what a function can do, so what reads, what changes and what deletes for good are services of their own in `file_explorer.shared.browser` and `miso_text.shared.project`. The five layers of the browser over one world share their request ids, and two worlds can run beside each other. The project has one layer that gives all five of its services.

A service of a list gives the whole state once, and then typed changes. `miso_code.shared.conversation.ChatService` does it for each conversation that a window follows.

| Service | Asks | Gets back |
|---|---|---|
| `settings.SettingsFiles` | follow the files with settings and keys, change entries of one, replace its text | the text of a file, also when another program wrote it, or why a change failed |
| `miso_text.shared.project.ProjectReader` | open a project folder, list and read in it, the names of its files. It only reads | entries, texts, names, or why not |
| `miso_text.shared.project.ProjectWriter` | save, rename and make in it, put something back from the Trash | saved, moved, made, restored, or why not |
| `miso_text.shared.project.Trash` | delete in it, into the Trash | trashed, or why not |
| `miso_text.shared.project.Recents` | the projects opened last, and take one off the list | the list |
| `miso_text.shared.project.Inbox` | everything that the four above answer, and what other programs change, once a turn | |
| `miso_text.shared.definitions.Definitions` | read a project's code, what a name in it means, where it is used | the locations, and whether it can only be those |
| `file_explorer.shared.browser.Listings` | look at any folder, the Trash or a search, find out about a file, the sidebar. It only reads | items in pieces and in order, changes to them, sizes, details, the sidebar |
| `file_explorer.shared.browser.Jobs` | copy, move, rename, trash, put back, tag, and take a job back | how far a job is, its questions and its end |
| `file_explorer.shared.browser.PermanentDeletion` | empty the Trash, delete for good what an alert named | the same, without questions |
| `file_explorer.shared.browser.Opener` | open files, eject a disk, choose the favorites | opened, ejected, or why not |
| `file_explorer.shared.browser.Inbox` | everything that the four above answer, once a turn | |
| `git.shared.repository.Queries` | open a repository, its files, branches, commits, stashes and patches. It only reads | one answer each, and `RepositoryChanged` when something changes |
| `git.shared.repository.Staging`, `Committing`, `RefEditing`, `Stashing` | stage changes, commit them, create and check out branches and tags, stash. None of it loses work | `Done`, or `Failed` with the reason |
| `git.shared.repository.MergingAndRebasing` | merge a branch, edit the history, bisect, resolve a file in conflict, and continue what git stopped at | `Done`, which can mean stopped at a conflict, or `Failed` |
| `git.shared.repository.Discarding` | discard the changes, the stash, the branch or the tag that an alert named, and restore it | `Done`, with what restores it |
| `git.shared.repository.Syncing` | fetch, pull and push, push a tag, delete a branch at the remote | `Done`, which can mean stopped at a conflict, or `Failed` |
| `git.shared.repository.WorktreesAndSubmodules` | add and remove worktrees, update a submodule, open a file in the editor | `Done`, or `Failed` with the reason |
| `git.shared.repository.RepositoryPermissions` | allow or forbid changes of a repository, and whether it fetches by itself | `Opened`, with the new permissions |
| `git.shared.repository.Inbox` | the answers and events of all services of Git, once a turn, and each command that git ran | |
| `file_explorer.client.view_options.ViewOptionsStore` | how a place is shown, save other options for it, the defaults | the saved options were read, or can't be saved |
| `file_explorer.client.system.QuickLook` | show files, other files, close | an arrow pressed there, the file it went to, its end |
| `file_clipboard.Clipboard` | copy files, find out whether there are some to paste, and which | |
| `file_explorer.client.system.Drags` | lift files off a window | how each drag ended |
| `file_explorer.client.system.Sharing` | offer the ways to share files | whether one was chosen |
| `file_explorer.client.thumbnails.Thumbnails` | where pictures of files come from | the source, which every picture names when it is drawn |
| `miso_code.shared.conversation.ChatService` | start an agent, send it more, stop it, rename and delete chats, follow the conversations that windows show | the chats, the harnesses on this Mac, and each conversation once, then what is new in it |

## A worker in another process

An app with a `server` folder is two programs. The one with the windows starts the other, which has the workers and is the only one that touches the files, the repository or the shells. `pkg/remote` carries the requests and events between them over a connection, so no service and no screen knows about it. Made-up samples need no server, and the tests of a worker have it in their own process.

| App | Its server | Processes |
|---|---|---|
| File Explorer | `apps/blocks/plugins/file-explorer/server` | One for all windows, which the rest of this chapter calls the backend. It goes on until its last job has ended. And a small one for each app that leads there |
| Miso Text | `apps/text/server` | Four of the same program: `files`, `definitions`, `search` and `shells`. So a shell that writes without end holds up no save, and one that is lost takes nothing else with it |
| Git | `apps/blocks/plugins/git/server` | One, which alone runs git |
| The terminal | `pkg/shell/server` | One for all windows, which has the shells and goes on when they close, and a small one for each window that leads there |
| Miso Code | `apps/code/server` | One for all windows, which goes on when they close, and a small one for each window that leads there |

What is lost with each, and what comes back, is in a `remote.ReconnectState` in `client/connection`, and in `pkg/shell/remote` and `pkg/shell/client` for shells. For all of them:

- Nothing that changes something is asked twice. If the server ends in the middle of it, the answer is `OutcomeUnknown`, and the app says that it may be done or not. What only reads fails with `ServerLost`, or is asked again where nobody would notice.
- The server starts again by itself, a few times at most, and then when something is asked. It is told what the first one knew, such as the open project.
- A save that was asked for before the app quits is done before the server ends. The shells of Miso Text end with either program, those of the terminal and Miso Code only with their server.
- The tests beside each `PROTOCOL_VERSION` (`protocol_tests.blood` for Miso Text, `request_tests.blood` for the other apps) and beside the `PROTOCOL_VERSION` of shells (`requests_tests.blood`) fail until the number is raised with a change, with `remote.wire_tests`.
- `./b crash-trials` ends the servers and the apps while they work.

In the terminal:

- `pkg/shell/server` runs shells and knows nothing of what they are for, so it rarely changes. Each window has a group, and every shell is in one. A new window moves the shells of groups that no window watches into its own (`RequestBody.Adopt`), and gets the screen of each with its history (`ServerMessage.Screen`).
- Its lock and socket are in `~/Library/Application Support/Miso Shells`, which only the person can open. It ends ten seconds after the last shell and the last window. `shell.server --end` ends it with all that it runs, whichever version it is.
- Quit and closing the window leave the shells. Closing a tab ends its shell, and so does Quit and End Shells. In a pane of Miso Blocks they end with the pane, since it can’t tell yet whether the person closes it or quits.

In Miso Code:

- `pkg/remote/daemon` has what a server needs that goes on without an app: its folder with a lock and a socket, and how an app connects to it. `miso_code.server --attach` is what `pkg/remote` starts. It looks for `miso_code.server --serve` at the socket `server.sock` in `~/Library/Application Support/Miso Code`, starts it if there is none, and passes on the bytes of both. So the app knows nothing of it, and the same way can lead to another Mac later.
- `apps/code/server/agent_process` has what lets an agent of Miso Code go on without that server. Each program of a turn has a supervisor, which is `miso_code.server --hold`, a process that does nothing else. It and the server meet only in a folder of the turn, in `turns` beside the chats: what the server says to the program, with a name for each thing so that nothing is said twice, and everything that the program says. A server that starts finds the turns in the chats, hears what each program said from the start, and goes on where the last one had written down. So the server may crash or be replaced at any moment. OpenCode is the exception: it speaks through a server of its own, and nobody can hear later what that said.
- Folders and files are read by four tasks of the server, without its lock, so a slow disk holds up no message to an agent. The service is `miso_code.shared.files.FileService`, and it only reads.
- The server ends ten seconds after the last window closed and the last agent stopped. The next window starts the one of its own version. An older one that is still at work is not disturbed: the new window says so.
- Each turn is a new run of the harness, which goes on with its own session. `apps/code/server/harness` turns its lines into `Event`s, and needs no program for its tests. `apps/code/server/turns` starts the programs, with the environment of the person’s login shell, which `apps/code/server/harness_discovery` asks for.
- A chat that forks, or goes back to before a message, has no session of its own until its next turn. `StoredChat.session_position` is the place in the other session where that one begins, which each turn leaves in its `SessionPoint`. Claude Code and Codex fork after a message or a turn, OpenCode before the message that follows.
- Before and after each turn, `apps/code/server/changes` keeps how the folder is, in a git store of its own in `changes` in the data folder. It never writes to the project’s `.git`, and it leaves out what the project ignores. The first time it reads everything, up to 200,000 files, 2 GB and one minute, which one task does ahead with a low priority, one folder at a time, once a window shows a chat there or a message begins (`RequestBody.PrepareFolder`). A turn stops that work, keeps what it got, and reads the rest itself before the agent begins, so nothing is older than the turn. What was read ahead is of no turn yet, but the index of the store names it, so it is still there after a new start. At most 16 folders wait to be read ahead, and one more drops the oldest. The store goes when no chat has the folder any more.
- An undo writes down in a journal what it is about to do, and each file changes only if it still has the bytes that the turn left. When a server starts, it clears up after one that ended in the middle, before any window can ask.
- Messages sent while an agent works wait in the chat, in `apps/code/shared/conversation/queue.blood`. A chat is on the disk before its message goes to a harness, so none goes out twice by itself: after a crash, one that was on its way says that it may have been sent. After a stop, a failure or a new server nothing goes on until the person resumes it.
- All three harnesses take a message while they work: Claude Code on its input, Codex with `turn/steer`, and OpenCode with `"delivery":"steer"`. Each says when it reads it, and the message stands in the conversation at that place.
- Claude Code and Codex talk over their input and output. OpenCode has a server on this Mac instead, one for each turn, with a password that only the server knows. It ends with the turn.
- Images that an agent looks at are copied into `pictures` in that folder, one folder for each chat, since the next screenshot often goes over the last one. They go with the chat.
- The agents may do everything without asking. So whoever can write to the socket can too, and it is in a folder that only the person can open.
- When the server is lost, its turns fail with Retry. The chats are written twice a second at most, a file for each.
- `./b code --data FOLDER` has chats and a server of its own, with real agents.

In the File Explorer:

- Both ends greet with a protocol number, the app and its version, and work only if all of it is the same. The other apps leave the version out. `PROTOCOL_VERSION` in `apps/blocks/plugins/file-explorer/shared/browser/request.blood` goes up with every change of a request or an answer, and `request_tests.blood` fails until it does. The types derive `bind.Pack`, so a new variant is written without more work.
- The backend believes nothing about folders. It checks `--own`, `--home`, `--data` and `--disk` with `pkg/sandbox` itself. With `--own` they are the files of the person, and it deletes nothing: the jobs refuse it, and so does the C in `server/browser/mac`, which looks for itself.
- When the backend is lost, a job that ran ends with the error `OutcomeUnknown` and is never begun again by itself. Requests fail with `ServerLost`. The open listings and the sidebar are asked for again, with the same request ids. What Undo could take back is forgotten.
- `file_explorer.server --attach` is what the app starts, and `--serve` goes on without it, as in Miso Code. The place of its lock and its socket is a small folder `s-…` in the data folder, another one for each build and each set of folders. If the path is too long for a socket, it is in the temporary folder. Two backends on the same files leave each other's work alone.
- A job belongs to the window that began it, in `apps/blocks/plugins/file-explorer/server/browser/clients/server_state.blood`. When that goes, closed or killed, the job goes on, and the last window that came hears `JobReassigned` and everything after it: progress, questions, the end, with its Undo. Without a window that is the next one, and a question waits for it. The app calls `flush` on its `ClientEnd` before it quits, so a job that began just then, or was stopped, is known.
- What went wrong without a window is in `Untold-….json` in the data folder until one has heard it, also after the backend has ended. One that was killed left the names of its jobs there, and the next window hears `OutcomeUnknown` for them. A job that ended well without a window says nothing after the backend has ended, and can't be undone then.
- The backend ends ten seconds after the last window and the last job. While the disk is too full to write that file, it stays.
- After an update a new window finds the place of the new program, and has a new backend at once. The old one sees that its program is another one, ends its jobs for the windows that it has, and then itself. Nobody can come to it any more, so without a window it answers its questions with Skip, and that is reported like other errors.

**What still takes both for the same Mac.** A backend on another one needs an answer for each of these:

| What | Where it runs | What it needs |
|---|---|---|
| Quick Look | `client/panels` in the app | Reads the file by its path |
| Pictures of files, thumbnails and icons | `client/thumbnails` in the app | Read the file and its app by their paths |
| Drags to other apps, and the clipboard | `client/drags` in the app, and `pkg/file_clipboard/live` | Give out paths |
| Drops and pasted files from other apps | The app, which asks for a copy | The backend takes their paths for its own |
| The share sheet | `client/panels` in the app | Gives out paths |
| Opening files and the apps for them | `apps/blocks/plugins/file-explorer/server/browser/mac/user.blood`, in the backend | Would open them on the other Mac, with its apps |
| Ejecting, the disks and the home in the sidebar, Recents, tags | The backend | Are those of the Mac with the files. That is right, but the sidebar doesn't say so |
| How each folder is shown, and the settings | `client/view_options/live` and `pkg/settings/files` in the app, in `--data` | The app and the backend use one folder for what they keep. They need one each |
| The clock and the calendar for the headings of dates | Both | Rows are sorted under headings where the files are, by the time zone there |
| Starting the backend | `remote.Program` in the app | Starts a program of this Mac. `remote.Connection.handshake` takes any descriptor, but nothing encrypts it or asks who is there, and only a closed connection counts as lost, not a silent one |

## What the language doesn't allow

- A bundle takes no arguments. So it can group layers that need nothing, and services in a `needs` row, but not layers that are given a connection. Those are one layer for several services.
- A trait method can't have `needs`. So `ui.App` can't carry a service: a window uses `Runner.next` or the `_with` forms, whose closures can, or its `on` provides a layer itself, as the tests of the form do.
- A stored closure can't use a service. So a command can't hold work to do later, and answers come back as messages.
- A function can't provide a layer to a closure it is given. So where a layer borrows, the lines that lend the data and take it back stand at each place that provides one.

## The real Trash

`disk.MacTrash` moves files to the Trash of whoever runs the program, and `--home` doesn't change that. **A window of Miso Text uses it**: Delete there moves real files to the real Trash. The File Explorer doesn't use it: on the person's own files it has no Trash, and refuses whatever needs one.

It has no test, and nobody may try it, not even with files on a disk image: if macOS refuses the image's own Trash, the files could land in the person's. Tests and apps without a window use `disk.FolderTrash`, a folder of their own.

A test would need one of these, and which one is for the owner to decide:

- a macOS user of its own, whose Trash is empty
- a virtual machine
- an image with a Trash of its own, once it is certain that a refusal can't end in the person's Trash

It would check that the path that comes back is on the volume where the file was, that nothing is overwritten there, and that Put Back finds the file again.
