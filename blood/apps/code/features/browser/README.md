# Browser

Pages of the web in tabs beside the conversation of Miso Code, each under a row with its address. “Browser” in the palette for a new tab opens one, and so does a click on a link to this Mac, such as `http://localhost:3000`.

| Folder | What is in it |
|---|---|
| `client` | `state.blood` has the pages and makes tabs, `update.blood` what happens to them by the person and by what WebKit says, `commands.blood` what the menus, the palette and links get, and `view.blood` draws the row and what lies under a page |

It has no server of its own: `pkg/web_view` knows what a page is, and `pkg/web_view/live` is WebKit.

## Where it meets the app

- `apps/code/client/features.blood` lists it, one for each chat. No other file of the window names it.
- `apps/code/client/contributions` has the words for both sides: what it lists (`Command`, `TabChoice`), what it hears (`CommandContext`, `TabArea`, `TabPart`), what the next start gets of a tab (`TabContent`), and what it asks for (`HostRequest`, such as `OpenTab`, `FocusTab` and `ReleaseKeyboard`).
- `apps/code/live.blood` takes what WebKit is to do out of the window after each round of its loop, and gives back what WebKit says, as `FeatureNews`.
- The window keeps the order of the tabs, which one is selected, closing them, and the keyboard. “Open in Browser Tab” in the menu of a link belongs to the conversation, which only says that a tab is wanted.

## Work on it

```sh
./b code --samples                              # the app with made-up chats. Press ⌘T, then choose Browser
./b test apps/code/features/browser             # without a window
./b test apps/code/client/tests/browser_tests.blood apps/code/client/tests/feature_tabs_tests.blood   # in the whole window, and its tabs among the others
./b test pkg/web_view --live                    # WebKit itself
```

What a page does goes into `client/update_tests.blood`, which needs no window. Without WebKit, as in tests and pictures, what is drawn in the place of a page shows instead.
