# Breadcrumbs

The path over a file. Each of its steps has a menu of what is in the folder, and a file from there opens in a tab that only looks.

| Folder | What is in it |
|---|---|
| `client` | `state.blood` has the steps, reads the folders for the menus, and draws both |

It has no server of its own: it lists folders with `ProjectReader`, as the explorer does. The bar and its menus are `PathMenus` of `pkg/kit/bars`.

## Where it meets the app

- `apps/text/client/features.blood` lists it. No other file of the window names it.
- `apps/text/client/contributions` has the words for both sides: what it hears (`ShownFile`), and what it asks for (`HostRequest`: `ShowFile` and `RevealPath`).
- `apps/text/client/folder_listing` turns the listing of a folder into rows, for it and for the explorer.

## Work on it

```sh
./b text --samples                         # the app with a made-up project
./b test apps/text/features/breadcrumbs    # without a window
./b test apps/text/client/tests/breadcrumbs_tests.blood   # in the whole window
```

What the steps and a click on one do goes into `client/state_tests.blood`, which needs no window.
