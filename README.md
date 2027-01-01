# Miso

Miso is a set of Mac apps for working with coding agents and code, written in [Blood](https://github.com/anomalyco/blood).

- **Miso Code** is a window for Claude Code, Codex, OpenCode, Antigravity and Grok. The agents go on when it closes.
- **Miso Text** is a text editor for projects.
- **Miso Blocks** is a small window that says hello.

Miso is in early development, so what it stores can change between versions.

## Build it

You need a Mac with Apple silicon, macOS 15 or later and Xcode's command line tools.

```sh
git clone https://github.com/851-labs/miso.git
cd miso/blood
./b code     # or ./b text, ./b blocks
```

[docs/TOOLS.md](blood/docs/TOOLS.md) has the other commands. `./b pixelbook` shows the controls that the apps are made of.

## Find your way around

Start with [Blocks](blood/apps/blocks/) for a complete window in a few files. For a feature that runs across processes, follow Find in Project from the [search panel](blood/apps/text/client/sidebar/search/) through its [service](blood/apps/text/protocol/search/service.blood) and [connection](blood/apps/text/client/connection/search/) to the [search worker](blood/apps/text/server/search/).

- [Structure](blood/docs/STRUCTURE.md) explains where a change belongs in each app.
- [Shared packages](blood/pkg/README.md) lists controls, file operations and other building blocks by task.
- [Services](blood/docs/SERVICES.md) follows a setting from a window to disk and shows how to test it in memory.

From `blood/`, start with the file you have open or the behavior you want to change.

```sh
./b tree pkg/settings/settings.blood --deps
./b tree pkg/settings --effects Settings.set
./b test pkg/settings
```

## License

[MIT](LICENSE) © 2026 851 Labs
