# Terminals

Shells in tabs beside the conversation of Miso Code, in the folder of the chat. “Terminal” in the palette for a new tab opens one, and so does a button under a turn that failed when a command helps, such as “Sign In”.

| Folder | What is in it |
|---|---|
| `client` | All of it: `state.blood` has the terminals of a chat and makes tabs, `update.blood` what happens to them by the person, by their shells and by other windows, `sessions.blood` what the server is told, `tab.blood` one terminal with its name, `pending_close.blood` what closing asks, and `view.blood` draws it |

It has no server of its own: `pkg/shell/server` runs the shells of every app, `pkg/shell/sessions` has what both ends say, and `pkg/terminal` is the screen.

A shell goes on when the window closes, and the next start finds it by its number. It ends when its tab is closed or its chat deleted. A saved window never says what to run.

## Where it meets the app

- `apps/code/client/features.blood` lists it, one for each chat, with what it sends to the server and hears from it. No other file of the window names it.
- `apps/code/client/contributions` has the words for both sides: what Terminals lists (`TabChoice`), what it is told (`TabArea`, `TabPart`, `TabEvent`), what the next start gets of a tab (`TabContent`), and what it asks for (`HostRequest`).
- `apps/code/window_round.blood` takes what the server says and gives it back as `FeatureNews`.
- The window keeps the order of the tabs, which one is selected, and the keyboard. When a person closes tabs, Terminals hears of all of them at once, and asks first if a program runs in one.

## Work on it

```
./b code --samples                              # the app with made-up chats. Press ⌘T, then choose Terminal
./b test apps/code/features/terminals           # what a terminal does, without a window
./b test apps/code/client/tests/terminal_tests.blood apps/code/client/tests/feature_tabs_tests.blood   # in the window, and its tabs among the others
./b test pkg/shell --live                       # real shells
```

A rule of a terminal goes into `client/update_tests.blood` or `client/tab_tests.blood`, which need no window.
