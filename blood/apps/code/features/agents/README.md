# Agents

The page “Agents” in the settings of Miso Code. A person adds any agent that speaks the Agent Client Protocol there by its command, tests it, changes it and removes it.

| Folder | What is in it |
|---|---|
| `client` | All of it: `state.blood` has the form and what is wrong with it, `update.blood` what the buttons and fields do, `view.blood` the rows and the form as data, and `command_words.blood` takes a command apart and puts it together |

It has no server of its own, and it doesn’t keep the agents. They belong to the app, as chats, the model picker and the settings of each harness need them without this page: `apps/code/server` saves them, finds their programs and tests them, and `AcpAgent` in `apps/code/shared/conversation` is what both sides say.

## Where it meets the app

- `apps/code/client/features.blood` lists it, once for the window with the settings. No other file of the window names it.
- `apps/code/client/contributions` has the word for what it shows: `SettingsContribution`. The window with the settings draws that, and gives back the id of each button and field. They begin with `agents.`.
- It asks `ChatService.change_acp_agents`. The list that comes back is that of all harnesses, and the window gives it to the page.
- Each agent has a page of its own by its name, so the window says which names its own pages have.

## Work on it

```sh
./b code --samples                              # the app with made-up chats. Press ⌘, then choose Agents
./b test apps/code/features/agents              # what the page does, without a window
./b test apps/code/client/tests/agents_tests.blood   # in the window
```

A rule of the form goes into `client/update_tests.blood`, which needs no window.
