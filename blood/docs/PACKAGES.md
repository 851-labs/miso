# Package boundaries

Use this guide to decide where a change belongs. Each row links to the manifest and explains which callers, dependencies or resources justify the package. See [how to add a feature](STRUCTURE.md#a-feature) and [how to choose a service](SERVICES.md).

[Applications](#applications) · [Code client](#code-client) · [Code protocol and simulation](#code-protocol-and-simulation) · [Code server](#code-server) · [Text client](#text-client) · [Text protocol and server](#text-protocol-and-server) · [Shared packages](#shared-packages) · [Developer tools](#developer-tools)

## When a folder is enough

Keep a package when it separates callers with different needs, isolates an effect or gives a program a clear entry point. When adding a package, link its manifest here and explain which caller benefits. `./b style` checks that every manifest has one entry.

Start with the caller. Text's [status bar](../apps/text/client/window/status_bar.blood) used to be its own package. The window was its only caller and already handled its Kit actions. A file in the window is enough.

A single caller can also be a good reason to keep a boundary. Text's [document](../apps/text/client/editor/document/) owns its [changes tab](../apps/text/client/editor/file_changes/). The tab compares two versions without the editor, previews or WebKit. Compare the two paths from the Blood workspace.

```sh
./b tree apps/text/client/editor/file_changes --why editor
./b tree apps/text/client/editor/document --why editor
```

Check production and test callers separately with `./b tree pkg/markdown/parser --impact`. The Code server reads image references through the [Markdown parser](../pkg/markdown/parser/) without linking the Markdown view. Test dependencies belong to the suite that names them. A caller of that package does not inherit its test helpers.

## Applications

| Package | Why it stands alone |
|---|---|
| [apps/blocks](../apps/blocks/package.blood) | A runnable window that uses Kit and dev_tools directly and tests its own UI without a second app framework. |
| [apps/code](../apps/code/package.blood) | The executable installs live or simulated providers and starts and stops window workers. |
| [apps/pixelbook](../apps/pixelbook/package.blood) | The gallery owns its screen, catalog and sample state. Code examples use client views without pulling server execution into Kit. |
| [apps/text](../apps/text/package.blood) | Installs the live or simulated layers, connects worker processes and owns window lifetimes. |

## Code client

| Package | Why it stands alone |
|---|---|
| [apps/code/client](../apps/code/client/package.blood) | The window joins features and routes replies. The app installs the native providers. |
| [apps/code/client/agent_symbols](../apps/code/client/agent_symbols/package.blood) | Chat and settings views share a map from agents, tools and integrations to Kit symbols. The old drawing package held only this map. |
| [apps/code/client/chat/conversation](../apps/code/client/chat/conversation/package.blood) | Maps chat turns to transcript rows and overlays so the renderer needs no agent protocol. |
| [apps/code/client/chat/messages/composer](../apps/code/client/chat/messages/composer/package.blood) | Owns editor input, attachments and picker rendering for drafts, new chats and Pixelbook. |
| [apps/code/client/chat/messages/drafts](../apps/code/client/chat/messages/drafts/package.blood) | Connects per-chat editing to the composer and saved draft values without needing disk access. |
| [apps/code/client/chat/messages/pending_messages](../apps/code/client/chat/messages/pending_messages/package.blood) | Tracks acknowledgments, refusals and recovery using only request IDs and chat values. |
| [apps/code/client/chat/messages/queue](../apps/code/client/chat/messages/queue/package.blood) | Draws queued messages and returns actions without needing the window or connection. |
| [apps/code/client/chat/messages/saved_drafts](../apps/code/client/chat/messages/saved_drafts/package.blood) | Combines draft writes and limits encoded size for both the editor and disk worker without UI dependencies. |
| [apps/code/client/chat/messages/saved_drafts/disk](../apps/code/client/chat/messages/saved_drafts/disk/package.blood) | Owns locking and atomic replacement for concurrent draft saves outside the editor. |
| [apps/code/client/chat/new_chat](../apps/code/client/chat/new_chat/package.blood) | Chooses models and folders before a chat exists and exposes the same controls to Pixelbook. |
| [apps/code/client/chat/transcript](../apps/code/client/chat/transcript/package.blood) | Owns row layout, selection and scrolling independently of the chat wire format. |
| [apps/code/client/connection](../apps/code/client/connection/package.blood) | Handles IPC loss, retries and pending calls behind the chat and file services. |
| [apps/code/client/connection/server_data](../apps/code/client/connection/server_data/package.blood) | Shares chat and harness data between views without importing the IPC adapter. |
| [apps/code/client/feature_api](../apps/code/client/feature_api/package.blood) | Defines command, tab and settings contributions so features can be built independently of the window. |
| [apps/code/client/inspector](../apps/code/client/inspector/package.blood) | Draws the facts of a chat beside it for the window and Pixelbook, and returns what to open, stop or compact. |
| [apps/code/client/side_panel/browser](../apps/code/client/side_panel/browser/package.blood) | Exposes browser tab actions through web_view while WebKit stays at the app boundary. |
| [apps/code/client/side_panel/changes](../apps/code/client/side_panel/changes/package.blood) | Owns changes, diff previews and undo requests independently of file browsing. |
| [apps/code/client/side_panel/tab_picker](../apps/code/client/side_panel/tab_picker/package.blood) | Searches filenames and emits tab selections without importing the editor or terminal. |
| [apps/code/client/side_panel/tabs](../apps/code/client/side_panel/tabs/package.blood) | The side panel restores and routes file, browser, changes and subagent tabs. The file tree is only one part of its work. |
| [apps/code/client/side_panel/terminal](../apps/code/client/side_panel/terminal/package.blood) | Connects shell sessions and terminal views to side panel actions without process access. |
| [apps/code/client/settings/agents](../apps/code/client/settings/agents/package.blood) | Owns the added agent form and translates edits into server requests without running programs. |
| [apps/code/client/settings/harness_updates](../apps/code/client/settings/harness_updates/package.blood) | Renders version and update controls for the window and Pixelbook without installing software. |
| [apps/code/client/sidebar](../apps/code/client/sidebar/package.blood) | Owns chat ordering and navigation actions without depending on the conversation view. |
| [apps/code/client/update_card](../apps/code/client/update_card/package.blood) | Draws the steps of an update for the window and Pixelbook, and returns what was pressed without knowing the updater. |
| [apps/code/client/window/panes](../apps/code/client/window/panes/package.blood) | Defines resize and visibility decisions against UI and Kit alone. |
| [apps/code/client/window/saved_window/file](../apps/code/client/window/saved_window/file/package.blood) | Contains private file access and the save worker so the client can restore plain window values. |

## Code protocol and simulation

| Package | Why it stands alone |
|---|---|
| [apps/code/protocol/chats](../apps/code/protocol/chats/package.blood) | The shared chat vocabulary lets clients, adapters and simulation exchange events without importing each other. |
| [apps/code/protocol/files](../apps/code/protocol/files/package.blood) | Defines file requests and limits for the side panel, index and server without pulling in chat models. |
| [apps/code/simulation](../apps/code/simulation/package.blood) | Code owns the simulated server and reusable scenarios. Pixelbook owns the examples that only its gallery displays. |

## Code server

| Package | Why it stands alone |
|---|---|
| [apps/code/server](../apps/code/server/package.blood) | Owns the listener and launches workers that share state through explicit queues and signals. |
| [apps/code/server/agent_process](../apps/code/server/agent_process/package.blood) | Handles log files, subprocess supervision and reattachment independently of harness protocols. |
| [apps/code/server/agent_sessions](../apps/code/server/agent_sessions/package.blood) | Deletes session data across providers while honoring active process ownership. |
| [apps/code/server/branches](../apps/code/server/branches/package.blood) | Owns branch and worktree changes with safeguards for project folders. |
| [apps/code/server/changes](../apps/code/server/changes/package.blood) | Captures and restores turn snapshots independently of checkout and branch management. |
| [apps/code/server/chat_jobs](../apps/code/server/chat_jobs/package.blood) | One worker queue handles checkout, branch lookup, agent discovery, connection tests and deleted chat cleanup. Turn integration tests also start it. |
| [apps/code/server/chats](../apps/code/server/chats/package.blood) | The live server and simulation share chat decisions without requiring a disk or agent process. |
| [apps/code/server/file_index](../apps/code/server/file_index/package.blood) | Bounds per-folder filename caches and runs cancellable scans separately from file reads. |
| [apps/code/server/file_requests](../apps/code/server/file_requests/package.blood) | File reads and watches need file and image services. The chat job queue owns agent discovery and checkout. |
| [apps/code/server/harness](../apps/code/server/harness/package.blood) | Selects the provider adapter for turns without adding process access to protocol parsers. |
| [apps/code/server/harness/acp](../apps/code/server/harness/acp/package.blood) | Translates common ACP messages for multiple agents with provider-specific profiles. |
| [apps/code/server/harness/acp/queries](../apps/code/server/harness/acp/queries/package.blood) | Launches short-lived ACP probes separately from parsing and long-running turns. |
| [apps/code/server/harness/claude](../apps/code/server/harness/claude/package.blood) | Parses Claude stream events and builds provider input independently of process supervision. |
| [apps/code/server/harness/codex](../apps/code/server/harness/codex/package.blood) | Handles the Codex app-server protocol without owning process or network access. |
| [apps/code/server/harness/codex/directives](../apps/code/server/harness/codex/directives/package.blood) | Parses embedded directives with only path utilities and supports simulation checks. |
| [apps/code/server/harness/discovery](../apps/code/server/harness/discovery/package.blood) | Finds installed agents and queries available models outside active turns. |
| [apps/code/server/harness/io](../apps/code/server/harness/io/package.blood) | Shared turn input, output events, process policy and provider metadata have no native dependencies. The process supervisor owns pipes and files. |
| [apps/code/server/harness/opencode](../apps/code/server/harness/opencode/package.blood) | Interprets OpenCode sessions and events without a live HTTP connection. |
| [apps/code/server/harness/opencode/http](../apps/code/server/harness/opencode/http/package.blood) | Provides the network transport shared by discovery and active OpenCode turns. |
| [apps/code/server/harness/updater](../apps/code/server/harness/updater/package.blood) | Owns update checks and installation policy separately from protocol translation. |
| [apps/code/server/images](../apps/code/server/images/package.blood) | Owns chat image capture and storage shared by the file responder and running turns. |
| [apps/code/server/state](../apps/code/server/state/package.blood) | Coordinates worker queues, client slots and dispatch under the server lock without launching agents. |
| [apps/code/server/storage](../apps/code/server/storage/package.blood) | Loads and saves chat state independently of the scheduler and connected clients. |
| [apps/code/server/turns](../apps/code/server/turns/package.blood) | Coordinates persistent agents, storage and snapshot recovery while provider details stay in harness adapters. |

## Text client

| Package | Why it stands alone |
|---|---|
| [apps/text/client](../apps/text/client/package.blood) | The Text window routes status bar actions and coordinates features. |
| [apps/text/client/connection/definitions](../apps/text/client/connection/definitions/package.blood) | Restores the project and unsaved text after a restart before reissuing read-only symbol requests. |
| [apps/text/client/connection/project](../apps/text/client/connection/project/package.blood) | Project writes have uncertain outcomes on disconnect. This proxy lives alongside the other connections and tracks which requests are safe to retry. |
| [apps/text/client/connection/search](../apps/text/client/connection/search/package.blood) | Coalesces searches and marks finished results stale on disconnect without automatically rerunning the failing query. |
| [apps/text/client/connection/shells](../apps/text/client/connection/shells/package.blood) | Tracks shells tied to this server process and reports dropped input or lost sessions, unlike Code’s persistent shells. |
| [apps/text/client/connection/source_control](../apps/text/client/connection/source_control/package.blood) | Combines replaceable Git reads while protecting writes from replay after a disconnect. |
| [apps/text/client/editor/breadcrumbs](../apps/text/client/editor/breadcrumbs/package.blood) | Owns path menus and folder requests, sharing the listing rules with Explorer. |
| [apps/text/client/editor/change_popover](../apps/text/client/editor/change_popover/package.blood) | Shows an individual diff hunk and returns navigation or revert requests without mutating the document. |
| [apps/text/client/editor/definitions](../apps/text/client/editor/definitions/package.blood) | Coordinates symbol lookups and popovers through the definitions protocol independently of disk indexing. |
| [apps/text/client/editor/document](../apps/text/client/editor/document/package.blood) | Owns a single file’s edits, save state, disk updates and preview choices independently of tab ordering. |
| [apps/text/client/editor/file_changes](../apps/text/client/editor/file_changes/package.blood) | Compares staged, working and committed file versions and handles text and image differences in one tab. |
| [apps/text/client/editor/file_preview](../apps/text/client/editor/file_preview/package.blood) | Coordinates Markdown and HTML previews with editor text and image loading without opening native WebKit directly. |
| [apps/text/client/editor/navigation_history](../apps/text/client/editor/navigation_history/package.blood) | Owns bounded Back and Forward positions and updates them through the text buffer’s moving pins. |
| [apps/text/client/editor/tabs](../apps/text/client/editor/tabs/package.blood) | Coordinates document lifetimes, pending autosaves, reopen history and tab order across files. |
| [apps/text/client/feature_api](../apps/text/client/feature_api/package.blood) | Defines commands, view context and requests shared by independently compiled features and their host window. |
| [apps/text/client/sidebar/copy_queue](../apps/text/client/sidebar/copy_queue/package.blood) | A model with no UI dependencies orders paste groups and rejects completions for the wrong copy. |
| [apps/text/client/sidebar/explorer](../apps/text/client/sidebar/explorer/package.blood) | Owns folder expansion, ignored paths and selection while forwarding file mutations to the window. |
| [apps/text/client/sidebar/folder_listing](../apps/text/client/sidebar/folder_listing/package.blood) | Explorer and breadcrumbs use the same conversion of hidden entries and links into visible rows. |
| [apps/text/client/sidebar/list_keys](../apps/text/client/sidebar/list_keys/package.blood) | Parses Vim counts and movements for several list views using only UI key types. |
| [apps/text/client/sidebar/search](../apps/text/client/sidebar/search/package.blood) | Coordinates unsaved buffers, result batches and keyboard navigation without knowing the search worker. |
| [apps/text/client/sidebar/source_control](../apps/text/client/sidebar/source_control/package.blood) | Owns the Git pane and status commands, with separate folders for the branch, history and stash interactions. |
| [apps/text/client/terminal_panel](../apps/text/client/terminal_panel/package.blood) | Coordinates shell events, terminal rendering and focus without depending on process creation. |
| [apps/text/client/window/quick_open](../apps/text/client/window/quick_open/package.blood) | Combines async file names with commands and retires results when the project changes. |
| [apps/text/client/window/quitting](../apps/text/client/window/quitting/package.blood) | Isolates timeout and confirmation rules with attempt IDs to reject late answers. |
| [apps/text/client/window/welcome](../apps/text/client/window/welcome/package.blood) | Owns recent projects, open failures and keyboard focus before a project has loaded. |

## Text protocol and server

| Package | Why it stands alone |
|---|---|
| [apps/text/protocol/definitions](../apps/text/protocol/definitions/package.blood) | The editor and symbol worker share locations and query formats without depending on the scanner. |
| [apps/text/protocol/project](../apps/text/protocol/project/package.blood) | Shares file operations, request IDs and in-memory behavior between window, simulation and disk worker. |
| [apps/text/protocol/search](../apps/text/protocol/search/package.blood) | Defines the streamed search contract and in-memory implementation without filesystem capabilities. |
| [apps/text/protocol/source_control](../apps/text/protocol/source_control/package.blood) | Defines repository commands and versioned replies with a simulated repository for shared contract tests. |
| [apps/text/server](../apps/text/server/package.blood) | Selects worker roles, validates handshakes and installs platform layers before serving connections. |
| [apps/text/server/changes](../apps/text/server/changes/package.blood) | Provides lightweight Git reads for the file worker independently of the source control mutation queue. |
| [apps/text/server/definitions](../apps/text/server/definitions/package.blood) | Owns disk scans, watches and background symbol requests separately from parsing. |
| [apps/text/server/definitions/symbols](../apps/text/server/definitions/symbols/package.blood) | The Text simulation and symbol worker share a host-independent index. The client imports it for tests. |
| [apps/text/server/images](../apps/text/server/images/package.blood) | Shares native image dimensions and private snapshot handling between project files and Git previews. |
| [apps/text/server/project](../apps/text/server/project/package.blood) | Serializes file operations and watch updates while delegating Git reads and image handling. |
| [apps/text/server/search](../apps/text/server/search/package.blood) | Coordinates scanning, result collection and cancellation for a single active project query. |
| [apps/text/server/source_control](../apps/text/server/source_control/package.blood) | Serializes repository operations and owns Git process, index and working tree interactions. |

## Shared packages

| Package | Why it stands alone |
|---|---|
| [pkg/charts](../pkg/charts/package.blood) | Chart axes, thinning and animation build on Kit. Keeping them separate leaves general controls independent of the chart algorithms. |
| [pkg/core](../pkg/core/package.blood) | Protocol and UI models share request IDs and shutdown deadlines without importing a worker or a platform API. |
| [pkg/dev_tools](../pkg/dev_tools/package.blood) | Apps share one window loop for headless scripts, galleries and measurements. Capture and drive code belong in its existing subfolders. |
| [pkg/diff](../pkg/diff/package.blood) | Patch interaction and painting depend on Kit. The editor can compare lines without a diff view. |
| [pkg/diff/compare](../pkg/diff/compare/package.blood) | The editor, patch viewer and Text document model share pure line matching and change tracking. |
| [pkg/editor](../pkg/editor/package.blood) | Code tabs and Text documents need the same editing state. Vim commands reuse that state and belong in its folder. |
| [pkg/fs/clipboard](../pkg/fs/clipboard/package.blood) | Text uses the file clipboard contract and in-memory layer without linking the pasteboard. |
| [pkg/fs/clipboard/macos](../pkg/fs/clipboard/macos/package.blood) | The Text app installs the AppKit pasteboard adapter at startup, outside the client. |
| [pkg/fs/disk](../pkg/fs/disk/package.blood) | Code and Text share native copy, Trash and watch operations behind separate services. |
| [pkg/fs/names](../pkg/fs/names/package.blood) | Search, tabs and previews need ranking, ordering and media names without scanning disk. |
| [pkg/fs/names/scan](../pkg/fs/names/scan/package.blood) | Project indexing adds filesystem and Git access that name matching must stay free of. |
| [pkg/fs/paths](../pkg/fs/paths/package.blood) | Markdown links and project protocols can resolve paths without pulling in ranking or disk access. |
| [pkg/fs/private](../pkg/fs/private/package.blood) | Settings, agent storage and updates share private atomic writes without linking the full disk adapter. |
| [pkg/git](../pkg/git/package.blood) | Both servers use one policy for read-only Git calls, explicit changes and child lifetimes. |
| [pkg/icons/brands](../pkg/icons/brands/package.blood) | Brand artwork links its own generated shapes and can be used without either file icon theme. |
| [pkg/icons/files](../pkg/icons/files/package.blood) | The shared theme selector maps settings to tree providers and owns the Blood fallback. Neither theme needs to import the other. |
| [pkg/icons/git](../pkg/icons/git/package.blood) | The Git symbols that Pixelbook displays have their own generated shapes, independent of file themes and brand artwork. Remove the exception when two products use them. |
| [pkg/icons/material](../pkg/icons/material/package.blood) | The Material theme has separate generated shapes and folder animations, with its own checks against source data. |
| [pkg/icons/pierre](../pkg/icons/pierre/package.blood) | Pierre symbols and their generated shapes can be consumed directly, including by the Material fallback in icons.files. |
| [pkg/kit](../pkg/kit/package.blood) | Shared controls, theme and layout own one public API. Plain folders group controls while text parsing and test drivers stay outside this dependency. |
| [pkg/kit/cells](../pkg/kit/cells/package.blood) | Editor and diff share wrapping and highlighting here. This keeps text measurement and syntax highlighting out of other controls. |
| [pkg/kit/testing](../pkg/kit/testing/package.blood) | The headless driver depends on UI alone so Kit and app tests can share it without circular imports or shipping test machinery. |
| [pkg/markdown](../pkg/markdown/package.blood) | Chat replies and file previews share selection, layout, links and drawing. Image discovery needs only the parser. |
| [pkg/markdown/parser](../pkg/markdown/parser/package.blood) | The Code image reader needs Markdown image references without syntax highlighting or a window. |
| [pkg/settings](../pkg/settings/package.blood) | Clients share typed choices, edits and the in-memory service without UI or disk access. |
| [pkg/settings/appearance](../pkg/settings/appearance/package.blood) | Code and Text share theme and icon choices here so the core model stays independent of Kit. |
| [pkg/settings/files](../pkg/settings/files/package.blood) | App startup owns persistence and the watch worker while the model defines the file contract. |
| [pkg/settings/window](../pkg/settings/window/package.blood) | Both settings windows share rows, search and shortcuts without importing persistence. |
| [pkg/shell](../pkg/shell/package.blood) | The shell request and event contract and scripted mailbox have no PTY or socket dependency. |
| [pkg/shell/client](../pkg/shell/client/package.blood) | Reconnect and request delivery use worker IPC. Applications can attach to sessions without linking the PTY host. |
| [pkg/shell/processes](../pkg/shell/processes/package.blood) | The PTY owner starts, polls, hangs up and reaps local children for both the session daemon and Text. |
| [pkg/shell/server](../pkg/shell/server/package.blood) | A standalone entry point owns the listener and shutdown policy so terminal programs can outlive a window. |
| [pkg/shell/sessions](../pkg/shell/sessions/package.blood) | Window subscriptions, viewport ownership and terminal snapshots run against the shell contract without a process. |
| [pkg/terminal](../pkg/terminal/package.blood) | Parsing, screen storage and serialization can run in the shell daemon without a renderer. |
| [pkg/terminal/view](../pkg/terminal/view/package.blood) | Key handling, selection and painting depend on Kit and UI. The parser stays usable by headless consumers. |
| [pkg/testing/appkit](../pkg/testing/appkit/package.blood) | The Kit suite compares native colors and fonts without linking AppKit probes into shipped controls. |
| [pkg/testing/disks](../pkg/testing/disks/package.blood) | Live project and settings tests need temporary disks. Isolate the process capability from pure test helpers. |
| [pkg/testing/random](../pkg/testing/random/package.blood) | Editor, diff and terminal tests share replayable random trials without shipping test generators. |
| [pkg/testing/wire](../pkg/testing/wire/package.blood) | Chat, shell and project protocols share serialization checks without test-only file or process access. |
| [pkg/text](../pkg/text/package.blood) | Editor buffers, diff and search can share code analysis without depending on Markdown rendering or parsing. |
| [pkg/text/format](../pkg/text/format/package.blood) | Chat, update and source control labels need counts and relative dates without syntax highlighting. |
| [pkg/updates](../pkg/updates/package.blood) | Release ordering and schedules run without a window or process, including agent updater use. |
| [pkg/updates/macos](../pkg/updates/macos/package.blood) | Only app hosts need the download, verification and installation worker. |
| [pkg/updates/notice](../pkg/updates/notice/package.blood) | Clients share the update prompt and menu state without native installation access. |
| [pkg/upstream/abi](../pkg/upstream/abi/package.blood) | Upstream layout derivation shared by Kit and the renderer. Clang verification needs process access only in tests. |
| [pkg/upstream/ui](../pkg/upstream/ui/package.blood) | The pinned upstream renderer and native host provide one FFI boundary above pure document, routing and layout packages. |
| [pkg/upstream/ui/authority](../pkg/upstream/ui/authority/package.blood) | The upstream routing and lifetime rules have no host dependency and can be exercised independently of the renderer. |
| [pkg/upstream/ui/doc](../pkg/upstream/ui/doc/package.blood) | Text and the renderer import the UTF-8 document directly. Diff and Kit use it in tests. |
| [pkg/upstream/ui/handoff](../pkg/upstream/ui/handoff/package.blood) | The upstream versioned records and motion samples stay independent of host and graphics APIs. |
| [pkg/upstream/ui/render_plan](../pkg/upstream/ui/render_plan/package.blood) | The upstream texture lease and render ordering code alone depends on GPU types and stays free of native host bindings. |
| [pkg/upstream/ui/tokens](../pkg/upstream/ui/tokens/package.blood) | Keyboard constants, text wrapping and cell geometry serve terminal and UI clients without linking the native engine. |
| [pkg/video](../pkg/video/package.blood) | The player model and controls can be tested with media events independently of native playback. |
| [pkg/video/avfoundation](../pkg/video/avfoundation/package.blood) | Native decoding, poster extraction and the lifetime of external frame handles belong together. |
| [pkg/web_view](../pkg/web_view/package.blood) | Navigation requests, address interpretation and navigation state can be exercised without WebKit. |
| [pkg/web_view/webkit](../pkg/web_view/webkit/package.blood) | The window adapter owns native web views, surface placements and snapshot slots. |
| [pkg/worker](../pkg/worker/package.blood) | Generic job queues, cancellation and wake signals work without networking or AppKit. |
| [pkg/worker/daemon](../pkg/worker/daemon/package.blood) | Long-lived server discovery and file locking require filesystem and process access that ordinary IPC clients can omit. |
| [pkg/worker/ipc](../pkg/worker/ipc/package.blood) | Framing, reconnect and proxy tasks are shared by multiple worker protocols without importing daemon discovery. |
| [pkg/worker/window_wake](../pkg/worker/window_wake/package.blood) | A small adapter isolates the AppKit event bridge from worker code used by background servers. |

## Developer tools

| Package | Why it stands alone |
|---|---|
| [tools/build_inputs](../tools/build_inputs/package.blood) | Dev and the frame benchmark share source snapshots and production import traversal. Neither executable imports the other. |
| [tools/commands](../tools/commands/package.blood) | Help, drive and documentation checks share app discovery with filesystem access only. |
| [tools/common](../tools/common/package.blood) | File access, commands and process execution stay here. The source scanner and rule data have no use for those capabilities. |
| [tools/crash_trials](../tools/crash_trials/package.blood) | Owns crash injection and cleanup for Code and Text. It shares process inspection with dev while keeping its own ownership rules. |
| [tools/dev](../tools/dev/package.blood) | Rebuilds and restarts a private app copy. It owns the watch loop and chooses which child processes to stop. |
| [tools/drive](../tools/drive/package.blood) | The headless control client owns socket connections and session discovery. App command handlers live in pkg/dev_tools. |
| [tools/eject_test_disks](../tools/eject_test_disks/package.blood) | Owns the checks that protect mounted disks and active tests. Only test runs that can attach images need cleanup. |
| [tools/engine_files](../tools/engine_files/package.blood) | Style checks and upstream merges need the same engine file inventory and release tag. |
| [tools/help](../tools/help/package.blood) | Blood entry points cannot be imported. This small executable lets drive and style reuse the commands library. |
| [tools/icons](../tools/icons/package.blood) | The icon generator owns archive and XML parsing so checked-in outlines can be used without those dependencies. |
| [tools/manifests](../tools/manifests/package.blood) | Help, style and tree share a pure parser that distinguishes package dependencies from test dependencies. |
| [tools/measure](../tools/measure/package.blood) | Developer command and build timing needs controlled workspace edits and cache state, separate from app frame measurement. |
| [tools/merge_upstream](../tools/merge_upstream/package.blood) | Owns the write path for UI and ABI upgrades and shares the release inventory with style. |
| [tools/model_server](../tools/model_server/package.blood) | Scripted model responses exercise real harness clients without accounts. HTTP and scheduler dependencies stay in the test server. |
| [tools/processes](../tools/processes/package.blood) | Dev and crash trials share process snapshots and bounded waits. Each caller determines which processes it owns. |
| [tools/regex](../tools/regex/package.blood) | The manifest parser, style checks and sanitizer selection share matching code without importing host services. |
| [tools/sanitize](../tools/sanitize/package.blood) | Owns selection and execution of instrumented native tests. Ordinary test runs have no need for sanitizer setup. |
| [tools/source](../tools/source/package.blood) | Style, test selection and dependency queries can read source text and exchange diagnostics without process or file access. |
| [tools/speed](../tools/speed/package.blood) | Owns app interaction scripts, frame validation and hardware-specific baselines. Developer command latency belongs to measure. |
| [tools/style](../tools/style/package.blood) | Orchestrates repository checks and compiler queries. Rule groups consume evidence gathered here. |
| [tools/style/doc_claims](../tools/style/doc_claims/package.blood) | Checks documented paths, commands and flags against the workspace and the command catalog. Its source index serves one purpose. |
| [tools/style/reach](../tools/style/reach/package.blood) | Resolves declaration visibility from caller evidence. The compiler query is injected so the rule can stay pure. |
| [tools/style/shape](../tools/style/shape/package.blood) | Checks dependency direction, feature ownership and package layout against source and manifests. It needs no system access. |
| [tools/style/shared_numbers](../tools/style/shared_numbers/package.blood) | Compares Blood and C constants supplied by the style checker. The rule and its fixtures need no system capabilities. |
| [tools/test_folders](../tools/test_folders/package.blood) | Owns snapshot transfer, isolated replay and checkout leases across local and remote machines. Test selection stays separate. |
| [tools/test_runner](../tools/test_runner/package.blood) | The same runner selects push tests, explains affected paths, filters namespaces and runs test groups. The old test_all name covered only full runs. |
| [tools/tree](../tools/tree/package.blood) | Answers dependency and service questions from one package graph for the command line and agents. |
| [tools/without_tests](../tools/without_tests/package.blood) | Builds the test-free workspace for the app-side type check. It owns synchronization and cleanup of the shared copy. |
