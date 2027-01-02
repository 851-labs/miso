# Miso on Metal

Mac apps that draw every pixel of their content with Metal. macOS draws only the frame of the window, menus, file dialogs and alerts. Glass and the materials are ours too. Written in [Blood](https://github.com/anomalyco/blood).

```sh
cd blood
./b code                            # Miso Code, with Claude Code, Codex, OpenCode, Antigravity and Grok
./b text [FOLDER]                   # Miso Text, on the files of a real folder
./b blocks                          # Miso Blocks, a small window that says hello
./b pixelbook                       # Pixelbook, every control of the kit, live, on one long page
./b hot                             # the same, loading every saved change
./b check                           # type-check everything, with the tests and as an app is built
```

It needs Apple silicon, macOS 15 or later and Xcode's command line tools with Apple Clang 17 or later. It has only been run on macOS 27.

## What exists

| App | What it is | What it works on today |
|---|---|---|
| Miso Code | Chats with Claude Code, Codex, OpenCode, Antigravity and Grok | Your real agents, which may do everything without asking. `--samples` for made-up chats |
| Miso Text | An editor for the files of one folder | Real files. It saves for real |
| Miso Blocks | A small window that says hello | Nothing |

Pixelbook, the gallery, shows every control of the kit with all its states, and how glass, rows and cards move.

## Find your way around

Start with what a person does. In a window, the feature owns what it shows and how it responds. The window routes messages between features. A service describes what the feature can ask for. The app chooses which layer answers.

| I want to | Start here |
|---|---|
| Follow a complete action | [Send a message in Miso Code](docs/STRUCTURE.md#follow-a-message-in-miso-code), from the draft to the server and back |
| Add a feature | [Find in Project in Miso Text](docs/STRUCTURE.md#a-feature), including the panel, service, connection and worker |
| Reuse code across apps | [Shared packages by task](pkg/README.md) and [when to add a package](docs/STRUCTURE.md#shared-packages) |
| Decide where a change belongs | [Why each package exists](docs/PACKAGES.md), and which callers or resources justify each boundary |
| Choose a service boundary | [Services and layers](docs/SERVICES.md), with settings on disk and in memory |
| Draw a control | [Kit controls and their Pixelbook examples](pkg/kit/README.md) and [design rules](docs/DESIGN.md) |
| Test an interaction | [Selecting tests](docs/TOOLS.md#while-you-work-on-a-part), [running without a window](docs/TOOLS.md#without-a-window) and [comparing pictures](docs/TOOLS.md#pictures) |
| Investigate a slowdown | [Frame reports](docs/TOOLS.md#report), [app benchmarks](docs/TOOLS.md#speed-and-size) and [build times](docs/TOOLS.md#build-times) |
| Upgrade Blood or release an app | [Engine changes](docs/ENGINE.md) and [releases](docs/RELEASES.md) |

## Start with one ordinary test

Use the words from the request to find the behavior. These commands run with made-up data from the `blood` folder. For actions such as Toggle Sidebar, [follow the command in both apps](docs/STRUCTURE.md#follow-a-command-in-both-apps).

| Request | Owner and test setup | Focused command |
|---|---|---|
| Flip a switch with Space | [Switch input](pkg/kit/controls/toggles.blood) in a [Kit test window](pkg/kit/testing/test_window.blood) | `./b test pkg/kit/controls/controls_tests.blood -k "a switch flips"` |
| Watch settings when switching projects | [Settings feed](pkg/settings/memory.blood) with `InMemorySettingsFiles` | `./b test pkg/settings/contract_tests.blood -k "switching projects"` |
| Restore a message after a failed send | [Message recovery](apps/code/client/chat/messages/recovery.blood) in a [simulated chat window](apps/code/client/tests/window_tests.blood) | `./b test apps/code/client/chat/messages/tests/returned_messages_tests.blood -k "with its files and the reason"` |
| Preserve line endings when saving a file | [Text document state](apps/text/client/editor/document/state.blood) with an in-memory document | `./b test apps/text/client/editor/document/document_tests.blood -k "same line endings"` |

## Before changing a shared API

From this folder, trace a dependency, find the callers that could be affected and see which tests a change selects.

```sh
./b tree code --why editor
./b tree pkg/editor --impact
./b tree pkg/settings --effects Settings.set
./b check-push --explain pkg/settings/edit.blood
./b test pkg/settings/edit_tests.blood
```

The compiler lives in `.toolchain` and its cache in `~/Library/Caches/miso-blood`. The [UI engine](pkg/upstream/ui/) and [ABI](pkg/upstream/abi/) follow Blood 0.0.30 under its MIT license.
