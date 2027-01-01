# Harness Updates

What a person sees of the versions of Claude Code, Codex and the others, and the buttons that update them: the rows on the page Updates of the settings, and the card under a turn that was refused because its harness is too old for the model.

| Folder | What is in it |
|---|---|
| `client` | All of it: `settings_rows.blood` has the rows, `version_card.blood` the card, `actions.blood` the ids of the buttons and what each asks the server for, and `texts.blood` the words that both share |

It has no server of its own. Looking for versions and installing them must be right without it, as no turn may start meanwhile: `apps/code/server/harness/updater` does that, and `apps/code/server/state/harness_updates.blood` says when. `apps/code/shared/conversation/harness_updates.blood` has the words for both ends.

## Where it meets the app

- `apps/code/client/features.blood` lists it. No other file of the window names it.
- `apps/code/client/contributions` has the words for both: `SettingsContribution`, and `FailureCard` with its `FailureButton`. The window draws them.
- `apps/code/client/server_data` has the versions and the chats, which the window gives to it. It remembers nothing.
- The window itself shows the installed version on the page of each harness.

## Work on it

```sh
./b pixelbook                                   # “Outdated Harness” has each state of the card
./b test apps/code/features/harness_updates     # the rows, the card, their words and the actions, without a window
./b test apps/code/client/tests/version_card_tests.blood apps/code/client/tests/harness_updates_tests.blood   # in the window
```
