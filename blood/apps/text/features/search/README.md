# Search

Finds words in all files of a project, as a page in the sidebar of Miso Text. ⇧⌘F shows it.

| Folder | What is in it |
|---|---|
| `client` | The page: `state.blood` has what it remembers, `update.blood` what each message does, `view.blood` draws it, `results.blood` has the tree of matches, and `commands.blood` what the menus and the sidebar get |
| `client/connection` | The app’s end of the channel to the server, and what happens when the server is lost |
| `shared` | What can be asked and what comes back: `service.blood` and `protocol.blood`. `samples` has the mock, and the contract that the mock and the server keep |
| `server` | Goes through the files that git doesn’t ignore, in as many tasks as the Mac has cores, and waits for changes |

## Where it meets the app

- `apps/text/client/features.blood` lists it. No other file of the window names it.
- `apps/text/client/contributions` has the words for both sides: what it lists (`Command`, `Pane`), what it hears (`WindowInfo`, `CommandContext`, `EditorText`), and what it asks for (`HostRequest`: `ShowPane`, `ShowLocation` and `FocusEditor`).
- `apps/text/main.blood` opens the channel and provides the layer, and `apps/text/server/main.blood` starts the server when it is called with `search`.

## Work on it

```sh
./b text --samples find-in-project              # the app with a made-up project, and a search in it
./b test apps/text/features/search              # without a window
./b test apps/text/features/search --live       # the server with real files
./b test apps/text/client/tests/search_tests.blood apps/text/client/tests/search_results_tests.blood   # in the whole window
./b pictures find-in-project                    # how it looks, light and dark
```

What the page does goes into `client/update_tests.blood`, which needs no window. What the server finds goes into `shared/samples/contract.blood`, which the mock and the server both have to pass.
