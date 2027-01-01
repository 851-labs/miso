# Definitions

Goes to where a name in the code comes from, and from there to where it is used. F12, a click with ⌘ and `gd` with the keys of Vim ask for it.

| Folder | What is in it |
|---|---|
| `client` | Asks about the name at the caret: `state.blood` has what it remembers, `update.blood` sends the requests and decides what a response does, `view.blood` draws the popover under the name, and `commands.blood` has what the menus get |
| `client/connection` | The app’s end of the channel to the server, and what a new server is told when one is lost: the project, the texts that aren’t saved, and the requests without a response |
| `shared` | What can be asked and what comes back: `service.blood`, `locations.blood` and `protocol.blood` |
| `shared/symbols` | Reads code and finds where a name in it is defined and used: `blood` for Blood, `other` for the other languages. `samples` has the mock, and the contract that the mock and the server keep |
| `server` | Reads the code of the project in the background, and follows the changes in it |

## Where it meets the app

- `apps/text/client/features.blood` lists it. No other file of the window names it.
- `apps/text/client/contributions` has the words for both sides: what it lists (`Command`), what it hears (`WindowInfo`, `CaretName`, `EditorText`, `TextPlace`), and what it asks for (`HostRequest`: `JumpTo` and `Focus`).
- Back and Forward belong to the app, in `apps/text/client/navigation_history`. A `JumpTo` adds the place where the person was.
- `apps/text/main.blood` opens the channel and provides the layer, and `apps/text/server/main.blood` starts the server when it is called with `definitions`.

## Work on it

```
./b text --samples                              # the app with a made-up project
./b test apps/text/features/definitions         # all but the live tests
./b test apps/text/features/definitions --live  # the server with real files
./b test apps/text/client/tests/definitions_tests.blood   # in the whole window
```

What a response does goes into `client/update_tests.blood`, which needs no window. What the server finds goes into `shared/symbols/samples/contract.blood`, which the mock and the server both have to pass.
