# Shared packages

Start with the change you want to make. For a list of packages with their own descriptions, run `./b tree pkg` from the Blood workspace.

## Documents and files

| Change | Start here |
| --- | --- |
| Read Markdown or highlight source code | [markdown.parser](markdown/parser/) reads a document without a window. [text](text/) highlights its code. [markdown](markdown/view.blood) handles [layout](markdown/layout/), [drawing](markdown/drawing/), [selection](markdown/selection/) and [links](markdown/links/). |
| Edit a document | Start at [editor.State](editor/state.blood). Follow a command from [input](editor/input.blood) to [editing](editor/editing/) or [search](editor/search/). For a drawn row, see [layout](editor/layout/) and [view](editor/view.blood). [kit.cells](kit/cells/) measures the source lines the editor and diff share. |
| Mark a changed line | [diff.compare](diff/compare/) finds changes. [editor](editor/changes.blood) puts marks beside lines. [diff](diff/) shows a patch and lets the reader pick lines. |
| Format a label, count or date | [text.format](text/format/) formats values without loading the Markdown or syntax parsers. |
| Interpret a local file link or media type | [fs.paths](fs/paths/) resolves the spelling of a path or local link without opening files. [fs.names](fs/names/) handles ordering, ignored names and media extensions. |
| Find, copy or watch files | [fs.names](fs/names/) ranks names. [scan](fs/names/scan/) lists them. [fs.disk](fs/disk/) does the work on disk. [fs.clipboard](fs/clipboard/) describes a clipboard operation and [macos](fs/clipboard/macos/) uses the pasteboard. [fs.private](fs/private/) protects the app’s own files. |
| Read a repository | [git](git/) owns the rules for invoking Git. The app decides what to do with the result. |

## Windows and controls

| Change | Start here |
| --- | --- |
| Draw a control or choose its color | [Kit](kit/README.md) links controls to their tests and examples. For a glyph use [icons](icons/), for a plot use [charts](charts/). |
| Add a preference | Each app owns its catalog. The [settings](settings/) model stores choices, [appearance](settings/appearance/) defines the shared ones, [files](settings/files/) handles persistence and the [window](settings/window/) draws the pages, [rows](settings/window/rows.blood) and [icons](settings/window/page_icons.blood). |
| Embed a web page or play a video | [web_view](web_view/) and [video](video/) describe what a window shows. The window loop uses [WebKit](web_view/webkit/) and [AVFoundation](video/avfoundation/). |
| Tell the user about a new release | [updates](updates/) decides when to check. [macos](updates/macos/) downloads and verifies releases. [notice](updates/notice/) draws the prompt. |
| Inspect a running app | [dev_tools](dev_tools/) provides the frame display, pictures and scripted input. Repository commands live in [tools](../tools/). |
| Change the engine or a native type layout | [ui](upstream/ui/) and [abi](upstream/abi/) follow Blood. Read the [engine notes](../docs/ENGINE.md) before editing either. |

## Processes and tests

| Change | Start here |
| --- | --- |
| Read terminal escape sequences or draw a cursor | [terminal](terminal/) owns the parser and screen. [terminal.view](terminal/view/) handles drawing and input. |
| Run a terminal program | [shell](shell/) defines commands and events. [processes](shell/processes/) starts programs. Use [Text’s shell connection](../apps/text/client/connection/shells/) for shells owned by the app or [sessions](shell/sessions/) with [client](shell/client/) and [server](shell/server/) for sessions that outlive a window. The app chooses the lifetime. |
| Send work off the window thread | [worker](worker/) owns the queue, [worker.ipc](worker/ipc/) carries jobs and events between processes, and [worker.window_wake](worker/window_wake/) wakes the window. Use [worker.daemon](worker/daemon/) for servers that outlive their client. [core](core/) holds the request numbers shared by services. |
| Exercise a service | Find implementations with `./b tree pkg/settings --effects SettingsWriter`. See [Services](../docs/SERVICES.md) for in-memory layers, scripts and shared tests. Put [testing](testing/) helpers and [wire checks](testing/wire/) in `test_deps`. |

## Before adding a package

Keep a product decision in the app. When a second product needs the same rule, move that rule and its tests together. Use a folder to group related files. Give it a manifest when callers can use one part without taking on the dependencies of another.

These commands show what the diff uses, who uses its comparison code and how to test that code on its own.

```sh
./b tree pkg/diff --deps
./b tree pkg/diff/compare --users
./b test pkg/diff/compare
```

See [Structure](../docs/STRUCTURE.md#shared-packages) for the dependency rules and [Services](../docs/SERVICES.md) for wiring up real and made-up implementations.
