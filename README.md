# Miso

Miso is a set of Mac apps for working with coding agents and code, written in [Blood](https://github.com/anomalyco/blood).

- **Miso Code** is a window for Claude Code, Codex and OpenCode. The agents go on when it closes.
- **Miso Text** is a text editor for projects.
- **Miso Blocks** has terminals, files, Git and more side by side.

Miso is in early development, so what it stores can change between versions.

## Build it

You need a Mac with Apple silicon, macOS 15 or later and Xcode's command line tools.

```sh
git clone https://github.com/851-labs/miso.git
cd miso/blood-gpu
./b code     # or ./b text, ./b blocks
```

[docs/TOOLS.md](blood-gpu/docs/TOOLS.md) has the other commands. `./b pixelbook` shows the controls that the apps are made of.

[site](site/) is the documentation of an earlier Miso with a server in Rust, which isn't here any more.

## License

[MIT](LICENSE) © 2026 851 Labs
