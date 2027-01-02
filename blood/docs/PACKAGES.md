# Package boundaries

Use this guide to decide where a change belongs. Each row links to the manifest and explains which callers, dependencies or resources justify the package. See [how to add a feature](STRUCTURE.md#a-feature) and [how to choose a service](SERVICES.md).

[Applications](#applications) · [Code client](#code-client) · [Code protocol and simulation](#code-protocol-and-simulation) · [Code server](#code-server) · [Text client](#text-client) · [Text protocol and server](#text-protocol-and-server) · [Shared packages](#shared-packages) · [Developer tools](#developer-tools)

## How to read the decisions

Keep a package when it separates callers with different needs, isolates an effect or gives a program a clear entry point. A folder is enough when files change together and have the same callers. The decision column records the review that began with 175 packages. When adding a package, link its manifest here and explain which caller benefits. `./b style` checks the links against the workspace.

For example, Text keeps its [status bar](../apps/text/client/window/status_bar.blood) in the window that handles its actions. The [Markdown parser](../pkg/markdown/parser/) has a package of its own because a server can extract image links without the view.

To check the current graph, run `./b tree pkg/markdown/parser --impact` from the Blood workspace. For one dependency path, try `./b tree code --why editor`.

## Applications

| Package | Decision | Why |
|---|---|---|
| [apps/blocks](../apps/blocks/package.blood) | Keep | A runnable window that uses Kit and dev_tools directly and tests its own UI without a second app framework. |
| [apps/code](../apps/code/package.blood) | Keep | The executable installs live or simulated providers and starts and stops window workers. |
| [apps/pixelbook](../apps/pixelbook/package.blood) | Keep | The gallery owns its screen, catalog and sample state. Code examples use client views without pulling server execution into Kit. |
| [apps/text](../apps/text/package.blood) | Keep | Installs the live or simulated layers, connects worker processes and owns window lifetimes. |

## Code client

| Package | Decision | Why |
|---|---|---|
| [apps/code/client](../apps/code/client/package.blood) | Keep | The window joins features and routes replies while the manifest keeps native access out. |
| [apps/code/client/agent_symbols](../apps/code/client/agent_symbols/package.blood) | Rename | Chat and settings views share the mapping from agents, tools and integrations to Kit symbols. |
| [apps/code/client/chat/conversation](../apps/code/client/chat/conversation/package.blood) | Keep | Maps chat turns to transcript rows and overlays so the renderer needs no agent protocol. |
| [apps/code/client/chat/messages/composer](../apps/code/client/chat/messages/composer/package.blood) | Keep | Owns editor input, attachments and picker rendering for drafts, new chats and Pixelbook. |
| [apps/code/client/chat/messages/drafts](../apps/code/client/chat/messages/drafts/package.blood) | Keep | Connects per-chat editing to the composer and saved draft values without needing disk access. |
| [apps/code/client/chat/messages/pending_messages](../apps/code/client/chat/messages/pending_messages/package.blood) | Keep | Tracks acknowledgments, refusals and recovery using only request IDs and chat values. |
| [apps/code/client/chat/messages/queue](../apps/code/client/chat/messages/queue/package.blood) | Keep | Draws queued messages and returns actions without needing the window or connection. |
| [apps/code/client/chat/messages/saved_drafts](../apps/code/client/chat/messages/saved_drafts/package.blood) | Keep | Combines draft writes and limits encoded size for both the editor and disk worker without UI dependencies. |
| [apps/code/client/chat/messages/saved_drafts/disk](../apps/code/client/chat/messages/saved_drafts/disk/package.blood) | Keep | Owns locking and atomic replacement for concurrent draft saves outside the editor. |
| [apps/code/client/chat/new_chat](../apps/code/client/chat/new_chat/package.blood) | Keep | Chooses models and folders before a chat exists and exposes the same controls to Pixelbook. |
| [apps/code/client/chat/transcript](../apps/code/client/chat/transcript/package.blood) | Keep | Owns row layout, selection and scrolling independently of the chat wire format. |
| [apps/code/client/connection](../apps/code/client/connection/package.blood) | Keep | Handles IPC loss, retries and pending calls behind the chat and file services. |
| [apps/code/client/connection/server_data](../apps/code/client/connection/server_data/package.blood) | Keep | Shares chat and harness data between views without importing the IPC adapter. |
| [apps/code/client/feature_api](../apps/code/client/feature_api/package.blood) | Keep | Defines command, tab and settings contributions so features can be built independently of the window. |
| [apps/code/client/inspector](../apps/code/client/inspector/package.blood) | Keep | Draws the facts of a chat beside it for the window and Pixelbook, and returns what to open, stop or compact. |
| [apps/code/client/side_panel/browser](../apps/code/client/side_panel/browser/package.blood) | Keep | Exposes browser tab actions through web_view while WebKit stays at the app boundary. |
| [apps/code/client/side_panel/changes](../apps/code/client/side_panel/changes/package.blood) | Keep | Owns changes, diff previews and undo requests independently of file browsing. |
| [apps/code/client/side_panel/tab_picker](../apps/code/client/side_panel/tab_picker/package.blood) | Keep | Searches filenames and emits tab selections without importing the editor or terminal. |
| [apps/code/client/side_panel/tabs](../apps/code/client/side_panel/tabs/package.blood) | Keep | The side panel restores and routes file, browser, changes and subagent tabs. The file tree is only one part of its work. |
| [apps/code/client/side_panel/terminal](../apps/code/client/side_panel/terminal/package.blood) | Keep | Connects shell sessions and terminal views to side panel actions without process access. |
| [apps/code/client/settings/agents](../apps/code/client/settings/agents/package.blood) | Keep | Owns the added agent form and translates edits into server requests without running programs. |
| [apps/code/client/settings/harness_updates](../apps/code/client/settings/harness_updates/package.blood) | Keep | Renders version and update controls for the window and Pixelbook without installing software. |
| [apps/code/client/sidebar](../apps/code/client/sidebar/package.blood) | Keep | Owns chat ordering and navigation actions without depending on the conversation view. |
| [apps/code/client/update_card](../apps/code/client/update_card/package.blood) | Keep | Draws the steps of an update for the window and Pixelbook, and returns what was pressed without knowing the updater. |
| [apps/code/client/window/panes](../apps/code/client/window/panes/package.blood) | Keep | Defines resize and visibility decisions against UI and Kit alone. |
| [apps/code/client/window/saved_window/file](../apps/code/client/window/saved_window/file/package.blood) | Keep | Contains private file access and the save worker so the client can restore plain window values. |

## Code protocol and simulation

| Package | Decision | Why |
|---|---|---|
| [apps/code/protocol/chats](../apps/code/protocol/chats/package.blood) | Keep | The shared chat vocabulary lets clients, adapters and simulation exchange events without importing each other. |
| [apps/code/protocol/files](../apps/code/protocol/files/package.blood) | Keep | Defines file requests and limits for the side panel, index and server without pulling in chat models. |
| [apps/code/simulation](../apps/code/simulation/package.blood) | Move examples | Code owns the simulated server and reusable scenarios. Pixelbook owns the examples that only its gallery displays. |

## Code server

| Package | Decision | Why |
|---|---|---|
| [apps/code/server](../apps/code/server/package.blood) | Keep | Owns the listener and launches workers that share state through explicit queues and signals. |
| [apps/code/server/agent_process](../apps/code/server/agent_process/package.blood) | Keep | Handles log files, subprocess supervision and reattachment independently of harness protocols. |
| [apps/code/server/agent_sessions](../apps/code/server/agent_sessions/package.blood) | Keep | Deletes session data across providers while honoring active process ownership. |
| [apps/code/server/branches](../apps/code/server/branches/package.blood) | Keep | Owns branch and worktree changes with safeguards for project folders. |
| [apps/code/server/changes](../apps/code/server/changes/package.blood) | Keep | Captures and restores turn snapshots independently of checkout and branch management. |
| [apps/code/server/chat_jobs](../apps/code/server/chat_jobs/package.blood) | Split | One worker queue handles checkout, branch lookup, agent discovery, connection tests and deleted chat cleanup. Turn integration tests also start it. |
| [apps/code/server/chats](../apps/code/server/chats/package.blood) | Keep | The live server and simulation share chat decisions without requiring a disk or agent process. |
| [apps/code/server/file_index](../apps/code/server/file_index/package.blood) | Keep | Bounds per-folder filename caches and runs cancellable scans separately from file reads. |
| [apps/code/server/file_requests](../apps/code/server/file_requests/package.blood) | Split | File reads and watches need file and image services. The chat job queue owns agent discovery and checkout. |
| [apps/code/server/harness](../apps/code/server/harness/package.blood) | Keep | Selects the provider adapter for turns without adding process access to protocol parsers. |
| [apps/code/server/harness/acp](../apps/code/server/harness/acp/package.blood) | Keep | Translates common ACP messages for multiple agents with provider-specific profiles. |
| [apps/code/server/harness/acp/queries](../apps/code/server/harness/acp/queries/package.blood) | Keep | Launches short-lived ACP probes separately from parsing and long-running turns. |
| [apps/code/server/harness/claude](../apps/code/server/harness/claude/package.blood) | Keep | Parses Claude stream events and builds provider input independently of process supervision. |
| [apps/code/server/harness/codex](../apps/code/server/harness/codex/package.blood) | Keep | Handles the Codex app-server protocol without owning process or network access. |
| [apps/code/server/harness/codex/directives](../apps/code/server/harness/codex/directives/package.blood) | Keep | Parses embedded directives with only path utilities and supports simulation checks. |
| [apps/code/server/harness/discovery](../apps/code/server/harness/discovery/package.blood) | Keep | Finds installed agents and queries available models outside active turns. |
| [apps/code/server/harness/io](../apps/code/server/harness/io/package.blood) | Keep | Shared turn input, output events, process policy and provider metadata have no native dependencies. The process supervisor owns pipes and files. |
| [apps/code/server/harness/opencode](../apps/code/server/harness/opencode/package.blood) | Keep | Interprets OpenCode sessions and events without a live HTTP connection. |
| [apps/code/server/harness/opencode/http](../apps/code/server/harness/opencode/http/package.blood) | Keep | Provides the network transport shared by discovery and active OpenCode turns. |
| [apps/code/server/harness/updater](../apps/code/server/harness/updater/package.blood) | Keep | Owns update checks and installation policy separately from protocol translation. |
| [apps/code/server/images](../apps/code/server/images/package.blood) | Keep | Owns chat image capture and storage shared by the file responder and running turns. |
| [apps/code/server/state](../apps/code/server/state/package.blood) | Keep | Coordinates worker queues, client slots and dispatch under the server lock without launching agents. |
| [apps/code/server/storage](../apps/code/server/storage/package.blood) | Keep | Loads and saves chat state independently of the scheduler and connected clients. |
| [apps/code/server/turns](../apps/code/server/turns/package.blood) | Keep | Coordinates persistent agents, storage and snapshot recovery while provider details stay in harness adapters. |

## Text client

| Package | Decision | Why |
|---|---|---|
| [apps/text/client](../apps/text/client/package.blood) | Merge status bar | The Text window owns its status items and routes Kit actions directly. The former status bar package translated messages for this single caller. |
| [apps/text/client/connection/definitions](../apps/text/client/connection/definitions/package.blood) | Keep | Restores the project and unsaved text after a restart before reissuing read-only symbol requests. |
| [apps/text/client/connection/project](../apps/text/client/connection/project/package.blood) | Move | Project writes have uncertain outcomes on disconnect. This proxy lives alongside the other connections and tracks which requests are safe to retry. |
| [apps/text/client/connection/search](../apps/text/client/connection/search/package.blood) | Keep | Coalesces searches and marks finished results stale on disconnect without automatically rerunning the failing query. |
| [apps/text/client/connection/shells](../apps/text/client/connection/shells/package.blood) | Keep | Tracks shells tied to this server process and reports dropped input or lost sessions, unlike Code’s persistent shells. |
| [apps/text/client/connection/source_control](../apps/text/client/connection/source_control/package.blood) | Keep | Combines replaceable Git reads while protecting writes from replay after a disconnect. |
| [apps/text/client/editor/breadcrumbs](../apps/text/client/editor/breadcrumbs/package.blood) | Keep | Owns path menus and folder requests, sharing the listing rules with Explorer. |
| [apps/text/client/editor/change_popover](../apps/text/client/editor/change_popover/package.blood) | Keep | Shows an individual diff hunk and returns navigation or revert requests without mutating the document. |
| [apps/text/client/editor/definitions](../apps/text/client/editor/definitions/package.blood) | Keep | Coordinates symbol lookups and popovers through the definitions protocol independently of disk indexing. |
| [apps/text/client/editor/document](../apps/text/client/editor/document/package.blood) | Keep | Owns a single file’s edits, save state, disk updates and preview choices independently of tab ordering. |
| [apps/text/client/editor/file_changes](../apps/text/client/editor/file_changes/package.blood) | Keep | Compares staged, working and committed file versions and handles text and image differences in one tab. |
| [apps/text/client/editor/file_preview](../apps/text/client/editor/file_preview/package.blood) | Keep | Coordinates Markdown and HTML previews with editor text and image loading without opening native WebKit directly. |
| [apps/text/client/editor/navigation_history](../apps/text/client/editor/navigation_history/package.blood) | Keep | Owns bounded Back and Forward positions and updates them through the text buffer’s moving pins. |
| [apps/text/client/editor/tabs](../apps/text/client/editor/tabs/package.blood) | Keep | Coordinates document lifetimes, pending autosaves, reopen history and tab order across files. |
| [apps/text/client/feature_api](../apps/text/client/feature_api/package.blood) | Keep | Defines commands, view context and requests shared by independently compiled features and their host window. |
| [apps/text/client/sidebar/copy_queue](../apps/text/client/sidebar/copy_queue/package.blood) | Keep | A model with no UI dependencies orders paste groups and rejects completions for the wrong copy. |
| [apps/text/client/sidebar/explorer](../apps/text/client/sidebar/explorer/package.blood) | Keep | Owns folder expansion, ignored paths and selection while forwarding file mutations to the window. |
| [apps/text/client/sidebar/folder_listing](../apps/text/client/sidebar/folder_listing/package.blood) | Keep | Explorer and breadcrumbs use the same conversion of hidden entries and links into visible rows. |
| [apps/text/client/sidebar/list_keys](../apps/text/client/sidebar/list_keys/package.blood) | Keep | Parses Vim counts and movements for several list views using only UI key types. |
| [apps/text/client/sidebar/search](../apps/text/client/sidebar/search/package.blood) | Keep | Coordinates unsaved buffers, result batches and keyboard navigation without knowing the search worker. |
| [apps/text/client/sidebar/source_control](../apps/text/client/sidebar/source_control/package.blood) | Keep | Owns the Git pane and status commands, with separate folders for the branch, history and stash interactions. |
| [apps/text/client/terminal_panel](../apps/text/client/terminal_panel/package.blood) | Keep | Coordinates shell events, terminal rendering and focus without depending on process creation. |
| [apps/text/client/window/quick_open](../apps/text/client/window/quick_open/package.blood) | Keep | Combines async file names with commands and retires results when the project changes. |
| [apps/text/client/window/quitting](../apps/text/client/window/quitting/package.blood) | Keep | Isolates timeout and confirmation rules with attempt IDs to reject late answers. |
| [apps/text/client/window/welcome](../apps/text/client/window/welcome/package.blood) | Keep | Owns recent projects, open failures and keyboard focus before a project has loaded. |

## Text protocol and server

| Package | Decision | Why |
|---|---|---|
| [apps/text/protocol/definitions](../apps/text/protocol/definitions/package.blood) | Keep | The editor and symbol worker share locations and query formats without depending on the scanner. |
| [apps/text/protocol/project](../apps/text/protocol/project/package.blood) | Keep | Shares file operations, request IDs and in-memory behavior between window, simulation and disk worker. |
| [apps/text/protocol/search](../apps/text/protocol/search/package.blood) | Keep | Defines the streamed search contract and in-memory implementation without filesystem capabilities. |
| [apps/text/protocol/source_control](../apps/text/protocol/source_control/package.blood) | Keep | Defines repository commands and versioned replies with a simulated repository for shared contract tests. |
| [apps/text/server](../apps/text/server/package.blood) | Keep | Selects worker roles, validates handshakes and installs platform layers before serving connections. |
| [apps/text/server/changes](../apps/text/server/changes/package.blood) | Keep | Provides lightweight Git reads for the file worker independently of the source control mutation queue. |
| [apps/text/server/definitions](../apps/text/server/definitions/package.blood) | Keep | Owns disk scans, watches and background symbol requests separately from parsing. |
| [apps/text/server/definitions/symbols](../apps/text/server/definitions/symbols/package.blood) | Keep | The index needs no host capabilities and also powers in-memory lookups in window tests and the gallery. |
| [apps/text/server/images](../apps/text/server/images/package.blood) | Keep | Shares native image dimensions and private snapshot handling between project files and Git previews. |
| [apps/text/server/project](../apps/text/server/project/package.blood) | Keep | Serializes file operations and watch updates while delegating Git reads and image handling. |
| [apps/text/server/search](../apps/text/server/search/package.blood) | Keep | Coordinates scanning, result collection and cancellation for a single active project query. |
| [apps/text/server/source_control](../apps/text/server/source_control/package.blood) | Keep | Serializes repository operations and owns Git process, index and working tree interactions. |

## Shared packages

| Package | Decision | Why |
|---|---|---|
| [pkg/abi](../pkg/abi/package.blood) | Keep | Upstream layout derivation shared by Kit and the renderer. Clang verification needs process access only in tests. |
| [pkg/charts](../pkg/charts/package.blood) | Keep | Chart axes, thinning and animation build on Kit. Keeping them separate leaves general controls independent of the chart algorithms. |
| [pkg/core](../pkg/core/package.blood) | Keep | Protocol and UI models share request IDs and shutdown deadlines without importing a worker or a platform API. |
| [pkg/dev_tools](../pkg/dev_tools/package.blood) | Keep | Apps share one window loop for headless scripts, galleries and measurements. Capture and drive code belong in its existing subfolders. |
| [pkg/diff](../pkg/diff/package.blood) | Keep | Patch interaction and painting depend on Kit. The editor can compare lines without a diff view. |
| [pkg/diff/compare](../pkg/diff/compare/package.blood) | Keep | The editor, patch viewer and Text document model share pure line matching and change tracking. |
| [pkg/editor](../pkg/editor/package.blood) | Keep | Code tabs and Text documents need the same editing state. Vim commands reuse that state and belong in its folder. |
| [pkg/fs/clipboard](../pkg/fs/clipboard/package.blood) | Keep | Text uses the file clipboard contract and in-memory layer without linking the pasteboard. |
| [pkg/fs/clipboard/macos](../pkg/fs/clipboard/macos/package.blood) | Keep | The Text app installs the AppKit pasteboard adapter at startup, outside the client. |
| [pkg/fs/disk](../pkg/fs/disk/package.blood) | Keep | Code and Text share native copy, Trash and watch operations behind separate services. |
| [pkg/fs/names](../pkg/fs/names/package.blood) | Keep | Search, tabs and previews need ranking, ordering and media names without scanning disk. |
| [pkg/fs/names/scan](../pkg/fs/names/scan/package.blood) | Keep | Project indexing adds filesystem and Git access that name matching must stay free of. |
| [pkg/fs/paths](../pkg/fs/paths/package.blood) | Keep | Markdown links and project protocols can resolve paths without pulling in ranking or disk access. |
| [pkg/fs/private](../pkg/fs/private/package.blood) | Keep | Settings, agent storage and updates share private atomic writes without linking the full disk adapter. |
| [pkg/git](../pkg/git/package.blood) | Keep | Both servers use one policy for read-only Git calls, explicit changes and child lifetimes. |
| [pkg/icons/brands](../pkg/icons/brands/package.blood) | Keep | Brand artwork links its own generated shapes and can be used without either file icon theme. |
| [pkg/icons/files](../pkg/icons/files/package.blood) | Keep | The shared theme selector maps settings to tree providers and owns the Blood fallback. Neither theme needs to import the other. |
| [pkg/icons/git](../pkg/icons/git/package.blood) | Keep | Code and Text can show the same Git icons without linking a theme for files or the brand artwork. |
| [pkg/icons/material](../pkg/icons/material/package.blood) | Keep | The Material theme has separate generated shapes and folder animations, with its own checks against source data. |
| [pkg/icons/pierre](../pkg/icons/pierre/package.blood) | Keep | Pierre symbols and their generated shapes can be consumed directly, including by the Material fallback in icons.files. |
| [pkg/kit](../pkg/kit/package.blood) | Keep | Shared controls, theme and layout own one public API. Plain folders group controls while text parsing and test drivers stay outside this dependency. |
| [pkg/kit/cells](../pkg/kit/cells/package.blood) | Keep | Editor and diff share wrapping and highlighting here. This keeps text measurement and syntax highlighting out of other controls. |
| [pkg/kit/testing](../pkg/kit/testing/package.blood) | Keep | The headless driver depends on UI alone so Kit and app tests can share it without circular imports or shipping test machinery. |
| [pkg/markdown](../pkg/markdown/package.blood) | Keep | Chat replies and file previews share selection, layout, links and drawing. Image discovery needs only the parser. |
| [pkg/markdown/parser](../pkg/markdown/parser/package.blood) | Split | The Code image reader needs Markdown image references without syntax highlighting or a window. |
| [pkg/settings](../pkg/settings/package.blood) | Keep | Clients share typed choices, edits and the in-memory service without UI or disk access. |
| [pkg/settings/appearance](../pkg/settings/appearance/package.blood) | Keep | Code and Text share theme and icon choices here so the core model stays independent of Kit. |
| [pkg/settings/files](../pkg/settings/files/package.blood) | Keep | App startup owns persistence and the watch worker while the model defines the file contract. |
| [pkg/settings/window](../pkg/settings/window/package.blood) | Keep | Both settings windows share rows, search and shortcuts without importing persistence. |
| [pkg/shell](../pkg/shell/package.blood) | Keep | The shell request and event contract and scripted mailbox have no PTY or socket dependency. |
| [pkg/shell/client](../pkg/shell/client/package.blood) | Keep | Reconnect and request delivery use worker IPC. Applications can attach to sessions without linking the PTY host. |
| [pkg/shell/processes](../pkg/shell/processes/package.blood) | Keep | The PTY owner starts, polls, hangs up and reaps local children for both the session daemon and Text. |
| [pkg/shell/server](../pkg/shell/server/package.blood) | Keep | A standalone entry point owns the listener and shutdown policy so terminal programs can outlive a window. |
| [pkg/shell/sessions](../pkg/shell/sessions/package.blood) | Keep | Window subscriptions, viewport ownership and terminal snapshots run against the shell contract without a process. |
| [pkg/terminal](../pkg/terminal/package.blood) | Keep | Parsing, screen storage and serialization can run in the shell daemon without a renderer. |
| [pkg/terminal/view](../pkg/terminal/view/package.blood) | Keep | Key handling, selection and painting depend on Kit and UI. The parser stays usable by headless consumers. |
| [pkg/testing/appkit](../pkg/testing/appkit/package.blood) | Keep | The Kit suite compares native colors and fonts without linking AppKit probes into shipped controls. |
| [pkg/testing/disks](../pkg/testing/disks/package.blood) | Keep | Live project and settings tests need temporary disks. Isolate the process capability from pure test helpers. |
| [pkg/testing/random](../pkg/testing/random/package.blood) | Keep | Editor, diff and terminal tests share replayable random trials without shipping test generators. |
| [pkg/testing/wire](../pkg/testing/wire/package.blood) | Keep | Chat, shell and project protocols share serialization checks without test-only file or process access. |
| [pkg/text](../pkg/text/package.blood) | Split | Editor buffers, diff and search can share code analysis without depending on Markdown rendering or parsing. |
| [pkg/text/format](../pkg/text/format/package.blood) | Keep | Chat, update and source control labels need counts and relative dates without syntax highlighting. |
| [pkg/ui](../pkg/ui/package.blood) | Keep | The pinned upstream renderer and native host provide one FFI boundary above pure document, routing and layout packages. |
| [pkg/ui/authority](../pkg/ui/authority/package.blood) | Keep | The upstream routing and lifetime rules have no host dependency and can be exercised independently of the renderer. |
| [pkg/ui/doc](../pkg/ui/doc/package.blood) | Keep | Editor sessions and Kit tests share the upstream UTF-8 document implementation without importing window operations. |
| [pkg/ui/handoff](../pkg/ui/handoff/package.blood) | Keep | The upstream versioned records and motion samples stay independent of host and graphics APIs. |
| [pkg/ui/render_plan](../pkg/ui/render_plan/package.blood) | Keep | The upstream texture lease and render ordering code alone depends on GPU types and stays free of native host bindings. |
| [pkg/ui/tokens](../pkg/ui/tokens/package.blood) | Keep | Keyboard constants, text wrapping and cell geometry serve terminal and UI clients without linking the native engine. |
| [pkg/updates](../pkg/updates/package.blood) | Keep | Release ordering and schedules run without a window or process, including agent updater use. |
| [pkg/updates/macos](../pkg/updates/macos/package.blood) | Keep | Only app hosts need the download, verification and installation worker. |
| [pkg/updates/notice](../pkg/updates/notice/package.blood) | Keep | Clients share the update prompt and menu state without native installation access. |
| [pkg/video](../pkg/video/package.blood) | Keep | The player model and controls can be tested with media events independently of native playback. |
| [pkg/video/avfoundation](../pkg/video/avfoundation/package.blood) | Keep | Native decoding, poster extraction and the lifetime of external frame handles belong together. |
| [pkg/web_view](../pkg/web_view/package.blood) | Keep | Navigation requests, address interpretation and navigation state can be exercised without WebKit. |
| [pkg/web_view/webkit](../pkg/web_view/webkit/package.blood) | Keep | The window adapter owns native web views, surface placements and snapshot slots. |
| [pkg/worker](../pkg/worker/package.blood) | Keep | Generic job queues, cancellation and wake signals work without networking or AppKit. |
| [pkg/worker/daemon](../pkg/worker/daemon/package.blood) | Keep | Long-lived server discovery and file locking require filesystem and process access that ordinary IPC clients can omit. |
| [pkg/worker/ipc](../pkg/worker/ipc/package.blood) | Keep | Framing, reconnect and proxy tasks are shared by multiple worker protocols without importing daemon discovery. |
| [pkg/worker/window_wake](../pkg/worker/window_wake/package.blood) | Keep | A small adapter isolates the AppKit event bridge from worker code used by background servers. |

## Developer tools

| Package | Decision | Why |
|---|---|---|
| [tools/commands](../tools/commands/package.blood) | Keep | Help, drive and documentation checks share app discovery with filesystem access only. |
| [tools/common](../tools/common/package.blood) | Split | File access, commands and process execution stay here. The source scanner and rule data have no use for those capabilities. |
| [tools/crash_trials](../tools/crash_trials/package.blood) | Keep | Owns crash injection and cleanup for Code and Text. It shares process inspection with dev while keeping its own ownership rules. |
| [tools/dev](../tools/dev/package.blood) | Keep | Rebuilds and restarts a private app copy. It owns the watch loop and chooses which child processes to stop. |
| [tools/drive](../tools/drive/package.blood) | Keep | The headless control client owns socket connections and session discovery. App command handlers live in pkg/dev_tools. |
| [tools/eject_test_disks](../tools/eject_test_disks/package.blood) | Keep | Owns the checks that protect mounted disks and active tests. Only test runs that can attach images need cleanup. |
| [tools/engine_files](../tools/engine_files/package.blood) | Keep | Style checks and upstream merges need the same engine file inventory and release tag. |
| [tools/help](../tools/help/package.blood) | Keep | Blood entry points cannot be imported. This small executable lets drive and style reuse the commands library. |
| [tools/icons](../tools/icons/package.blood) | Keep | The icon generator owns archive and XML parsing so checked-in outlines can be used without those dependencies. |
| [tools/manifests](../tools/manifests/package.blood) | Keep | Help, style and tree share a pure parser that distinguishes package dependencies from test dependencies. |
| [tools/measure](../tools/measure/package.blood) | Keep | Developer command and build timing needs controlled workspace edits and cache state, separate from app frame measurement. |
| [tools/merge_upstream](../tools/merge_upstream/package.blood) | Keep | Owns the write path for UI and ABI upgrades and shares the release inventory with style. |
| [tools/model_server](../tools/model_server/package.blood) | Keep | Scripted model responses exercise real harness clients without accounts. HTTP and scheduler dependencies stay in the test server. |
| [tools/processes](../tools/processes/package.blood) | Keep | Dev and crash trials share process snapshots and bounded waits. Each caller determines which processes it owns. |
| [tools/regex](../tools/regex/package.blood) | Keep | The manifest parser, style checks and sanitizer selection share matching code without importing host services. |
| [tools/sanitize](../tools/sanitize/package.blood) | Keep | Owns selection and execution of instrumented native tests. Ordinary test runs have no need for sanitizer setup. |
| [tools/source](../tools/source/package.blood) | Split | Style, test selection and dependency queries can read source text and exchange diagnostics without process or file access. |
| [tools/speed](../tools/speed/package.blood) | Keep | Owns app interaction scripts, frame validation and hardware-specific baselines. Developer command latency belongs to measure. |
| [tools/style](../tools/style/package.blood) | Keep | Orchestrates repository checks and compiler queries. Rule groups consume evidence gathered here. |
| [tools/style/doc_claims](../tools/style/doc_claims/package.blood) | Keep | Checks documented paths, commands and flags against the workspace and the command catalog. Its source index serves one purpose. |
| [tools/style/reach](../tools/style/reach/package.blood) | Keep | Resolves declaration visibility from caller evidence. The compiler query is injected so the rule can stay pure. |
| [tools/style/shape](../tools/style/shape/package.blood) | Keep | Checks dependency direction, feature ownership and package layout against source and manifests. It needs no system access. |
| [tools/style/shared_numbers](../tools/style/shared_numbers/package.blood) | Keep | Compares Blood and C constants supplied by the style checker. The rule and its fixtures need no system capabilities. |
| [tools/test_folders](../tools/test_folders/package.blood) | Keep | Owns snapshot transfer, isolated replay and checkout leases across local and remote machines. Test selection stays separate. |
| [tools/test_runner](../tools/test_runner/package.blood) | Rename | The same runner selects push tests, explains affected paths, filters namespaces and runs test groups. Its name covers focused and full runs. |
| [tools/tree](../tools/tree/package.blood) | Keep | Reports import paths and layer requirements from one package graph. Reuse its query output for editor navigation. |
| [tools/without_tests](../tools/without_tests/package.blood) | Keep | Builds the test-free workspace for the app-side type check. It owns synchronization and cleanup of the shared copy. |
