# Terminal

One shell in the folder of the project, in a panel under the files. It goes on while the panel is hidden, and ends with its project. Control-` and ⌘J show and hide it, and Open in Terminal in the menu of a folder takes it there.

| Folder | What is in it |
|---|---|
| `client` | `state.blood` has what it remembers, `update.blood` decides what the shell and the person do and sends the requests to the shell, `view.blood` draws the panel, and `commands.blood` has what the menus get |

It has no server of its own: `pkg/shell` runs programs, and `pkg/terminal` reads and draws what they write.

## Where it meets the app

- `apps/text/client/features.blood` lists it, keeps the command of the person's shell, and puts what it remembers into the session. No other file of the window names it.
- `apps/text/client/contributions` has the words for both sides: what it lists (`Command`), what it hears (`CommandContext`), and what it asks for (`HostRequest`: `FocusPanel`, `FocusEditor` and `RefreshRepository`).
- `apps/text/client/flows/session.blood` has its two saved fields, `has_terminal` and `terminal_height`.
- `apps/text/main.blood` opens the channel and provides `shell.Shell`, and `apps/text/server/main.blood` starts the server of `pkg/shell` when it is called with `shells`.

## Work on it

```sh
./b text --samples                      # the app with a made-up shell
./b test apps/text/features/terminal    # without a window
./b test apps/text/client/tests/terminal_tests.blood   # in the whole window
./b test pkg/shell --live               # real shells
```

What it does with an event of the shell goes into `client/update_tests.blood`, which needs no window.
