# Miso on Metal

Mac apps that draw every pixel of their content with Metal. macOS draws only the frame of the window, menus, file dialogs and alerts. Glass and the materials are ours too. Written in [Blood](https://github.com/anomalyco/blood).

```sh
cd blood-gpu
./b code                            # Miso Code, with Claude Code, Codex and OpenCode
./b text [FOLDER]                   # Miso Text, on the files of a real folder
./b blocks                          # Miso Blocks, with your own shell, repositories and files
./b pixelbook                       # Pixelbook, every control of the kit, live, on one long page
./b hot                             # the same, loading every saved change
./b check                           # type-check everything, with the tests and as an app is built
```

It needs Apple silicon, macOS 15 or later and Xcode's command line tools. It has only been run on macOS 27.

## What exists

| App | What it is | What it works on today |
|---|---|---|
| Miso Code | Chats with Claude Code, Codex and OpenCode | Your real agents, which may do everything without asking. `--samples` for made-up chats |
| Miso Text | An editor for the files of one folder | Real files. It saves for real |
| Miso Blocks | Tabs and panes with a terminal, git and a file explorer, which are its plugins | Your shell, repositories and files |

Pixelbook, the gallery, shows every control of the kit with all its states, and how glass, rows and cards move.

[docs/STRUCTURE.md](docs/STRUCTURE.md) lists the packages, how the code is laid out and where new code goes. [docs/SERVICES.md](docs/SERVICES.md) explains how a screen gets its data, [docs/DESIGN.md](docs/DESIGN.md) how everything is drawn, the rules of the design and the known limits, [docs/THEMES.md](docs/THEMES.md) how to write a theme, and [docs/TOOLS.md](docs/TOOLS.md) tests, captures, replays, the frame HUD and benchmarks. [docs/RELEASES.md](docs/RELEASES.md) is about giving the apps to others. The compiler is in `.toolchain`, and its cache in `~/Library/Caches/miso-blood`, because Blood wants that outside the checkout. `pkg/ui` and `pkg/abi` are changed copies of Blood 0.0.26's packages, under its MIT license.
