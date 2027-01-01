# Settings

Everything about the settings of Miso Code: which there are, what each does, and their window.

| You look for | It is in |
|---|---|
| The settings, page by page, and what each does | `settings.blood` |
| The models that are on, and the one a new chat takes | `models.blood` |
| The window, and what a person does in it | `window.blood`. `pkg/settings/window` draws it |
| The pages that have a package here | `pages.blood` joins them |
| Agents: a person adds any agent that speaks the Agent Client Protocol by its command, tests it, changes it and removes it | `agents` |
| Updates: the versions of Claude Code, Codex and the others, and the buttons that update them. Also the card in a chat whose harness is too old for the model, which has the same buttons | `harness_updates` |

Neither package keeps anything that the app needs without it. The server saves the agents, finds their programs and tests them, and `apps/code/server/harness/updater` looks for versions and installs them. A package here gives its rows as a `SettingsContribution` from `apps/code/client/window/contributions`, and the ids of its buttons and fields come back to it.

## Work on it

```sh
./b code --samples                              # the app with made-up chats. Press ⌘, for the settings
./b pixelbook                                   # “Outdated Harness” has each state of the card
./b test apps/code/client/settings              # the packages, without a window
./b test apps/code/client/tests/agents_tests.blood apps/code/client/tests/version_card_tests.blood apps/code/client/tests/harness_updates_tests.blood   # in the window
```
