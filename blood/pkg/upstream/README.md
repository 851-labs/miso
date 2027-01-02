# Packages from Blood

These packages follow the Blood release pinned in [the workspace](../../workspace.blood). We keep the source here so we can change the engine and merge later releases.

| Package | What it owns |
| --- | --- |
| [ui](ui/) | Layout, rendering, input and the native window |
| [abi](abi/) | Shared type layouts for Blood, C and Metal |

Keep the package names from Blood, including names like `ui.tokens`. Put Miso controls and design choices in [Kit](../kit/). Before changing the engine, read [the local changes and upgrade procedure](../../docs/ENGINE.md).
