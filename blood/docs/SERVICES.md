# Services

A page that changes a setting needs permission to write. If it could also take the replies, it could accidentally consume another page’s answer. Blood lets us give it just the write operations and check that choice at compile time.

- A **service** describes a capability in the caller’s words. `SettingsWriter` lets a caller change entries or replace a file’s text.
- A function’s **`needs`** lists the services it uses, including those required by functions it calls. Follow [`Settings.set`](../pkg/settings/settings.blood) into [`File.change`](../pkg/settings/file.blood). Both need only `SettingsWriter`.
- A **layer** implements one or more services. `NativeSettingsFiles` handles requests through a worker. `InMemorySettingsFiles` handles them in a test or gallery.
- **`provide`** chooses the implementation for a block of code. [Miso Text’s main](../apps/text/main.blood) provides a different layer for each way of running the same window. Blood checks that each caller has the services it needs.

## Start with the decision

Can you describe what should happen using just the current state and an input? Write that function first. Pass in a value such as `now_ms` when the decision depends on time. The [update schedule](../pkg/updates/schedule.blood) decides when to check again. The [macOS worker](../pkg/updates/macos/worker.blood) reads the clock, waits, checks for a release and reports the result. A test can cover hours of retries in a few calls.

Use a service when code needs to ask something outside the state it owns. Describe the result, how failures arrive and whether the caller can cancel or replace a request. Keep details such as the worker’s queue, the system clock and the file watcher in the implementation. A screen that asks to save a setting should compile without the disk package.

## Choose the boundary by caller

Split a service when one caller should be able to do something another caller cannot. Keep operations together when they have the same callers, authority and lifetime. For example, [Miso Text](../apps/text/protocol/project/service.blood) separates reading, writing and moving a file to the Trash. A file listing needs only `ProjectReader`.

| Who asks | Capability | Operations |
|---|---|---|
| A settings page or text editor | [`settings.SettingsWriter`](../pkg/settings/service.blood) | `change_values`, `replace_text` |
| The owner that follows a project and delivers updates | [`settings.SettingsFeed`](../pkg/settings/service.blood) | `watch_project`, `take_updates` |
| App shutdown | [`settings.files.SettingsFlush`](../pkg/settings/files/worker_client.blood) | `flush` up to a deadline |

**Share the implementation when callers share a resource.** The [native layer](../pkg/settings/files/worker_client.blood) implements all three services with one client, one queue and one sequence of request IDs. The layer itself needs `std.sys.Clock` to enforce the deadline. A page still needs only the writer. Methods of services implemented by one layer must have distinct names.

The [in-memory layer](../pkg/settings/memory.blood) implements the writer and feed. It has no background work to flush. A test lends the layer a `Mutex<SettingsWorld>` so it can inspect the saved text or simulate an external edit. Each example starts with its own world. When nobody needs the state back, move it into the layer and let the layer own the mutex, as `NativeSettingsFiles` does with its `SettingsClient`.

Read the [settings contract test](../pkg/settings/contract_tests.blood) alongside its [disk counterpart](../pkg/settings/files/live_tests.blood). Both call [`assert_files_contract`](../pkg/settings/contract.blood). The last argument tells the test how to wait for a reply. In memory the answer is already there.

## Place the implementation

Start with a file beside the contract. Add a package when a caller can then avoid a dependency, such as native code, or when a program runs separately. See [Shared packages](STRUCTURE.md#shared-packages).

| What to look for | Example |
|---|---|
| Operations and their answers | [`pkg/settings/service.blood`](../pkg/settings/service.blood) |
| An implementation that remembers changes | [`pkg/settings/memory.blood`](../pkg/settings/memory.blood) |
| A caller that supplies the answers itself | [`shell.ScriptedShell`](../pkg/shell/scripted_shell.blood) records requests and lets the caller push events |
| A platform or process dependency | [`shell/processes`](../pkg/shell/processes/) starts local programs, [`web_view/webkit`](../pkg/web_view/webkit/) hosts web views |
| A connection to another program | [Text’s project connection](../apps/text/client/connection/project/) talks to [the file server](../apps/text/server/project/) |
| Examples that need a believable world | [`apps/code/simulation`](../apps/code/simulation/) lets a gallery advance time and play out a chat |

Name implementations for what they do. Add a second one when a caller needs it. A fake used by one test belongs in the same file as that test. Keep scripted scenarios in the app’s `simulation` folder. Install native layers where an app or worker starts and substitutes where a test or sample starts. Keep the choice out of the feature.

## In-memory services

For one implementation use a file such as [search/memory.blood](../apps/text/protocol/search/memory.blood). When the implementation grows, group its files in [memory/](../apps/text/protocol/project/memory/) and keep the service in its existing namespace. Name the state after the data it owns. For example, `InMemoryProject` borrows a `Mutex<ProjectState>` for one test or demo.

Keep shared assertions in `contract.blood` or [contracts/](../apps/text/protocol/source_control/contracts/). Put the tests that call them beside the in-memory and live implementations. [Text’s gallery](../apps/text/simulation/pictures.blood) owns the scenarios shown by the app.

## Simulate an app

Use `InMemory` for a service that remembers changes, `Scripted` when the caller supplies the replies, and `Simulated` when a clock or several services drive a scenario together. Keep static input data in fixtures beside the tests that need it.

In Code, [startup](../apps/code/startup/demo.blood) owns one [simulation.Server](../apps/code/simulation/server.blood). [SimulatedChats](../apps/code/simulation/chat_service.blood), [SimulatedFiles](../apps/code/simulation/files.blood), [SimulatedAgentSettings](../apps/code/simulation/agent_settings.blood) and [SimulatedShells](../apps/code/simulation/shells.blood) borrow the same state. A test provides only the layers it uses. The file service sends replies through the chat inbox, just as it does over a connection.

Use `@sealed` when callers need to inspect a value but construction must establish an invariant. For example, even an empty simulated server registers a client. Leave a service open when another package supplies its implementation.

## Deliver replies once

The [window loop](STRUCTURE.md) still uses `State`, `Msg`, `on`, `draw` and `Out`. A service call belongs in `on`. A `draw` function has no `needs`. Use `Out` for actions only the owner can take, such as closing a form.

1. For an asynchronous write, return a `core.RequestId` immediately. The caller remembers the ID. Even refusal needs an answer with that ID.
2. Give one owner responsibility for taking messages and routing each to the interested parts. A worker may wake the loop later. An in-memory implementation can have a reply ready in the same turn. `Settings.select_project` records the selection without calling a service. `Settings.take_updates` starts the latest watch before draining replies. In [Code](../apps/code/client/settings/settings.blood), `take_settings_updates` reads the feed. `on_settings_updates` applies the same batch at startup, on wake or during a window event without needing any services. [Text](../apps/text/client/settings/files.blood) uses `take_settings_message` for both delivery paths.
3. Keep one [`core.RequestIds`](../pkg/core/core.blood) per connection or simulated world. Use `next()` when sending a numbered request. Zero is reserved for control messages. Check the destination and the request ID before applying a reply. [`File.on_update`](../pkg/settings/file.blood) keeps confirmed disk text for rollback while the newest save owns the error. A change observed on disk can arrive without a request ID.
4. When a part closes, stop its watches and cancel work that belongs only to it. Keep draining the shared queue so other parts still receive their replies.

A menu choice can arrive late too. Capture the owner when building the menu. In [Code’s queue](../apps/code/client/chat/messages/queue/line_menu.blood), two chats can both have a message numbered 1. Check the chat before acting on the number. [Pending messages](../apps/code/client/chat/messages/pending_messages/pending_messages.blood) track two replies for the same text. A save confirms the original send. An edit returns the queued copy to the composer. If the send loses its connection while the edit is still in flight, wait for the edit. A refusal then restores the local copy. A successful edit uses the server copy. Either way, consume the request once so a late reply leaves the new draft alone. [Recovery](../apps/code/client/chat/messages/recovery.blood) chooses the destination draft, focus and notice for every return.

[Code’s client](../apps/code/client/server_requests.blood) forgets what it told the chat server when it receives a disconnect. Waiting until the end of a batch can miss a disconnect followed immediately by a reconnect. The new server needs the current settings and preparation requests. The connection itself replays watches. A draft stays local until the person sends it.

## Wake the owner of the work

[Request routing](../apps/code/server/state/clients.blood) chooses who needs a wakeup. A flush wakes the requesting window. A file read wakes a disk worker. A subscription can change read status for other windows, so it goes through [dispatch](../apps/code/server/state/dispatch.blood).

Schedule work under the lock and signal after releasing it. Count the jobs added to the queues. A turn passed directly to an open agent needs no extra worker. The [channel layer](../apps/code/server/state/signals.blood) provides both `Signals` for sending and `SignalInbox` for waiting. A request handler needs only the first. [Tests](../apps/code/server/state/tests/signals_tests.blood) can record the destination slots without starting workers.

## Test the promises

- Test decisions directly with values. Include boundaries such as a deadline, a second edit before the first answer, and a project switch.
- Run the same contract against implementations that promise the same behavior. Compare typed results, request IDs and state after failure. For example, replacing settings with stale expected text must produce `ChangedOnDisk` and leave the newer file intact. See the [settings contract](../pkg/settings/contract.blood) and [project contract](../apps/text/protocol/project/contract.blood).
- Reuse the production request type when a test delays replies. The [delayed project](../apps/text/client/tests/delayed_project_tests.blood) holds the actual requests and lets a test choose when to deliver the next one.
- Keep implementation details in separate tests. A scripted shell can test how a window handles an exit. A test of process termination needs a real process and `@tag("live")`. The tag follows the resources a test uses, regardless of its folder. Run `./b test pkg/settings` for ordinary tests and `./b test pkg/settings --live` for the disk tests.

## Own the lifetime

Give each worker, watcher and child process an owner that knows when it should end. Choose the smallest lifetime that covers its work. A project switch replaces a watch. A terminal in Miso Code can outlive its window, so its server owns the process.

In [Miso Text](../apps/text/main.blood), startup opens the channels, starts each worker with `fork` inside a `scope`, and registers cancellation with `defer`. On quit, it flushes accepted writes while the workers can still answer and reports a missed deadline. It leaves the scope before closing the client handles. A clone of [`worker.ClientEnd`](../pkg/worker/channel.blood) refers to the same handle. Use it only on the creating thread and only until close.

## What waits between threads

1. Bound each channel and each list passed between tasks. Document what happens at capacity. If a list has no explicit limit, explain what keeps it short.
2. Give a channel that hands over one value, such as a `worker.WorkerEnd`, capacity one.
3. Coalesce replaceable state. For example, a new project watch supersedes a queued watch. When the state lives under a lock, one wake signal suffices.
4. Preserve each request that needs an answer. A background task can wait for room. The drawing thread must return immediately. When a write cannot even start, report the full queue so the person knows it is safe to retry. An uncertain outcome needs a different error.
5. The owner closes the channel. Cancellation must also wake a task waiting for room.

When several tasks publish changes to the same state, post each change while still holding the lock that protects it. Otherwise an older event can arrive last. `worker.WorkerEnd.split` gives the tasks a `SharedState` for that purpose. A single producer or a caller matching answers by request ID can use a simpler arrangement.

Keep slow work outside the lock. Copy out what a file read, process or server call needs, do the work, then take the lock again. See [definitions](../apps/text/server/definitions/state.blood).

Two exceptions serialize operations on the worker side. No window waits on these locks.

- `miso_text.server.project` and `settings.files` hold the lock of their `SharedState` during file operations. Otherwise the watcher could observe half a save and report it as an external edit.
- `miso_text.server.project` uses `watch_lock` to order requests from two tasks that tell the watcher what the app shows. Otherwise an older list could replace a newer one.

## The services

For a list, publish the whole state once and then typed changes. In Code, `ChatService.subscribe` chooses conversations. The window reads their updates through `ChatInbox` on wakeup and again after dispatch so replies produced in the same turn reach the next frame. Both reads drain the same connection.

| Service | Asks | Gets back |
|---|---|---|
| `settings.SettingsWriter` | change entries or replace the text of a settings file | a request ID for the result delivered through `SettingsFeed` |
| `settings.SettingsFeed` | watch a project and take updates | file texts, changes made by other programs and answers to writes |
| `miso_text.protocol.project.ProjectReader` | open a project folder, list and read in it, the names of its files. It only reads | entries, texts, names, or why not |
| `miso_text.protocol.project.ProjectWriter` | save, rename and make in it, put something back from the Trash | saved, moved, made, restored, or why not |
| `miso_text.protocol.project.Trash` | delete in it, into the Trash | trashed, or why not |
| `miso_text.protocol.project.Recents` | the projects opened last, and take one off the list | the list |
| `miso_text.protocol.project.Inbox` | everything that the four above answer, and what other programs change, once a turn | |
| `miso_text.protocol.definitions.Definitions` | read a project's code, what a name in it means, where it is used | `DefinitionInbox` has locations and whether they are certain |
| `miso_text.protocol.search.ProjectSearch` | find words in all files of a project, stop | `SearchInbox` has matches by file, omissions and changes since the search |
| `miso_text.protocol.source_control.RepositoryReader` | what differs between the last commit, the index and the disk, the commits, the files of one, and both versions of a file. It only reads, and runs nothing that the repository names | the branch and the changed files, commits, two contents, or why not. `RepositoryInbox` has them |
| `miso_text.protocol.source_control.RepositoryWriter` | stage, unstage, discard into the Trash, commit, push, make a repository. Nothing ends or replaces a write, and they go in their order | done, or why not |
| `shell.Shell` | start a program in a terminal, type into it, close it, for shells that end with their app | what it writes, and its end |
| `shell.sessions.Sessions` | send commands to shells that can outlive the window and subscribe to groups | `shell.sessions.SessionEvents` lets the window loop drain all groups and route their screens and events |
| `fs.clipboard.Clipboard` | copy files or inspect the clipboard | whether files are available, their paths and a change count |
| `miso_code.protocol.chats.ChatService` | send and edit messages, manage chats and follow conversations | `ChatInbox` delivers snapshots, changes and request outcomes |
| `miso_code.protocol.chats.AgentSettings` | configure agent programs and check for updates | The same inbox delivers program status and test results |

## A worker in another process

An app with a `server` folder runs some workers in a separate program. The app starts or connects to a server, which owns the resources for those workers. `pkg/worker/ipc` carries requests and events across the connection. Screens use the same services in a gallery without a server. Tests can run the worker in their own process.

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
