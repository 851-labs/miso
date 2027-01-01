# Git

The branch of the project in the status bar, with how many commits it is behind and ahead of the one that it follows. A press on the counts, or Pull Changes in the File menu, pulls.

| Folder | What is in it |
|---|---|
| `client` | `state.blood` has what it remembers, `update.blood` asks for the branch and for a pull and decides what a response does, and `commands.blood` has what the menus and the status bar get |

It has no server of its own: the one of the project runs git, in `apps/text/server/project/git_requests.blood` and `apps/text/server/project/pull.blood`, and it is asked with `ProjectReader` and `ProjectWriter`.

## Where it meets the app

- `apps/text/client/features.blood` lists it. No other file of the window names it.
- `apps/text/client/contributions` has the words for both sides: what it lists (`Command`), and what it asks for (`HostRequest`: `ReportFailure` and `RefreshRepository`).
- The window calls `Features.refresh` when files of the project or of git may be others, and gives the responses of the project to `Features.on_project_response`.

The other parts of git belong to what they are shown in. The marks beside changed lines and their popover are of the editor: `apps/text/client/document/head_text.blood` and `apps/text/client/change_popover`. The marks of files are of the explorer: `apps/text/client/explorer/changed_files.blood`.

## Work on it

```
./b text --samples                 # the app with a made-up project, two commits behind
./b test apps/text/features/git    # without a window
./b test apps/text/client/tests/git_tests.blood   # in the whole window
```

What a response does goes into `client/update_tests.blood`, which needs no window.
