# The agents of Miso Code, and how long they stay

This is the plan for the programs that Miso Code's server runs: Claude Code, Codex, OpenCode, Antigravity and Grok. Each part says
whether it is built. The code is in `apps/code/server`.

## Why

A program for every message is slow to start, and ends with the answer. So whatever the agent left running ends too, and
its connectors are often not there yet for the first request. A program that stays has none of this. With the server that
Miso had before, and answers played back from a file, the first words of a follow-up came after:

| Agent | A program for each message | One that stays |
| --- | ---: | ---: |
| Codex | 57 ms | 16 ms |
| Claude Code | 43 ms | 7 ms |
| OpenCode | 483 ms | 18 ms |

Four chats that shared a program took 237 MB instead of 794 with Codex, and 532 MB instead of 1,838 with OpenCode.

## Who has which program

| Agent | Programs | Why |
| --- | --- | --- |
| Claude Code | one for each chat | It has one conversation |
| Codex | one `codex app-server` for all chats | It has many threads |
| OpenCode | one `opencode serve` for all chats | It has many sessions |
| Antigravity | one `agy acp` for each chat | It only takes back everything that it started, of all its sessions |
| Grok | one `grok agent stdio` for each chat | One session can only be open in one program |

Antigravity is an agent of the Agent Client Protocol, which `harness/acp` speaks. It starts in a tenth of a second, so no
program is made ready for it before the person writes. Each turn sets the model and the effort again if they are
others, as a session that goes on in a new program forgets them. A turn that Antigravity begins by itself, such as after
a dev server crashed, has no end in the protocol: it counts as over after 4 seconds without a word and without a running
step. What comes later is another turn.

Antigravity ends all that it has running when it is told to stop, also dev servers of earlier turns. So the stop button
says “Stop and End Background Work” while there is some, and each of its background tasks has “Stop All”.

Grok speaks the same protocol, with methods of its own (`_x.ai/…`) in `apps/code/server/harness/acp/grok.blood`. Versions 1 and 2 are two
programs: version 2 has a background service, tells what became of each message, and begins a turn for one that came too
late, where version 1 drops it. A turn that Grok begins by itself ends with `turn_completed`. After each turn Grok is
asked for the number of its last prompt (`_x.ai/rewind/points`), as a fork goes by that. Version 1 counts the turns that
it began by itself too, without listing them. Miso Code never updates one version to the other.

A program is only used again if it would be started in the same way now: the same file (its device, inode, size and time
of change), arguments and environment. For Claude Code the folder and the session have to be the same as well; it takes
another model, effort or speed while it runs. Otherwise the next turn gets a new program. With work in the background
only the folder and the session count, so that an update of Claude Code doesn't end that work.

A program that failed, or that had to be killed, is never used again. A message is never sent twice because of that: if
nobody knows whether the agent has it, the turn fails and the person decides.

## Updates

`miso_code.server.harness.updater` looks every 4 hours, and when a person asks, whether a harness has a newer version. It
never installs one by itself. A check that failed takes nothing back: what was known, asked for or went wrong before stays.
The next one comes after 1, 4, 16 and 64 minutes, and then every 4 hours again.

The links and folders of a program say who installed it, and only that one updates it:

- Homebrew updates its own packages, and npm, pnpm and bun theirs. A harness with an installer of its own, or one whose
  package manager isn't found, updates itself with its own command.
- What mise, Volta, asdf or another package of Homebrew keeps, only the person updates. “Updates” in the settings names
  the owner and the command. A program inside an app comes with that app.
- `DISABLE_UPDATES` turns the updates of Claude Code off, in the environment, in its settings or in those of a company.
- OpenCode 1 has another database and another server than version 2, so another major version is never offered. The
  settings say what to run. A turn with version 1 fails with the same words before a program starts, and none is made
  ready. As the person may have updated it since the last check, the turn asks the program for its version first, and
  runs if that is another one or isn't known.

Checks and the question for models run with `MISE_OFFLINE=1`, or mise could install something that nobody asked for.
Updates and turns run without it.

An update begins once no turn and no work in the background of that harness is left. Until then the settings name the
chat that it waits for, or how many, and say whether that is only work in the background. Each window works that out from
its list of chats, so the server sends nothing more for it, and `awaited_work` has to follow `is_harness_in_use`.

From then on new turns of the harness wait, and its programs that only wait are ended. The installer starts when all of
them are gone. Homebrew deletes the old version, and a program whose file is gone can't start its helpers any more; it can
also cost the whole app its access to folders.

What counts afterwards is the version that the program says, not how the installer ended. The update failed if there is
none, if it is older than before, or if a newer one is still offered.

A harness can say its version and still not work. So before its turns go on, a new version is started once as for a turn,
and asked for its models. The update failed if it ends before its first answer, and the reason is in its last words. One
that only takes long, or that wants the person to sign in, counts as good. Nothing is sent to a model for this, so an
error that only shows in the middle of a turn isn't found.

If the program can't be started, ends with an error or ends before its first answer, the harness is broken: its turns
stay in `waiting_turns`, their chats say why (`Event.WaitingFor`), and none of its programs is made ready. They go on as
soon as a check reads a version and the program answers. One that only takes too long doesn't count as broken. A new
server doesn't know of a broken harness, and its turns fail then with what the program says.

Somebody can also update a harness in a terminal while its agents work. Those go on, and the next turn that needs a
program gets one of the new version. “Several chats in one program” says what that means for Codex.

`program_files.blood` notices that too, also when no turn begins. Every 5 seconds the updater compares the file behind the
program's link with the one whose version it read last, by its path, number, size and date. Once another file stays the
same for two looks, all versions are read again and that harness is asked for its models. This happens once for each
change, whatever comes of it, and never marks a harness as broken. A link that stays the same for all versions, as mise
and Volta make them, says nothing of a change: that waits for the next check.

A model can need a newer harness than the one that is there. Only the servers of Anthropic and OpenAI know that, and
their refusal comes as the error of the turn. The `version_refusal.blood` of Claude Code and of Codex recognize its words
and say where they are recorded. Any other error stays as it is. The chat then offers the same update as the settings,
if a newer version is there, and never sends the message again by itself. Miso Code has no list of models and versions.

## Access to folders

macOS asks before a program reads Documents, Desktop or Downloads, and keeps the answer for the app that is responsible
for the program. A program gets the responsible app from the one that starts it. The server, the supervisors and the
agents are all started in the plain way, without a LaunchAgent, and none of them gives that up. So Miso Code is
responsible for all of them, and the settings of macOS list “Miso Code” and not the agents.

That stays so when the window closes and the server goes on: macOS remembers the path of the app. It also stays so when
a supervisor starts a new server, or when a new version of Miso Code is in the same place, as its signature names the
same app and team. An update of an agent changes only the path of the agent, which doesn't count here.

The access can be missing in these cases:

- Something else started the server, such as `./b code` in a terminal. Then the terminal is responsible, also for a
  Miso Code that is opened later and finds this server. It is over once that server has ended.
- The app was moved or deleted while its server works, or the new one has another signature.
- The file of a running agent was deleted, see “Updates”.
- Claude Code runs what it calls a background session. Such a session is responsible for itself.

## How long it stays

1. While a turn runs in it.
2. While it has work in the background, however long that takes. The chat shows that work, and each has a button that
   ends it. So a dev server is never cut off by a limit that nobody sees.
3. For 5 minutes after that. Of the programs that only wait, the 4 that were used last stay.

Deleting a chat, or going back to an earlier message, ends its work in the background and its program. In a shared
program only the work of that chat ends.

What a harness keeps of a deleted chat goes too. Only the Codex that has a thread open can delete it, so ours is asked
over its input with `thread/delete`, and if none has it, one is started for that. Codex also refuses while a fork still
needs the thread. Then it stays noted in `deleted-sessions`, and goes after the fork or when the next server begins.

When the last window closes, the server stays as long as there is work in the background. Programs that only wait end
with it.

## Several chats in one program

A supervisor writes all that a program says to the file `out`, and gives it what the server adds to the file `in`. So no
router is needed: every turn reads `out` for itself, from where the file ended when the turn began, and leaves out what
is about other threads. What it asks has numbers that no other turn of this program uses.

The supervisor holds the `keeper` lock from before it opens `in` until the program ends. After a startup timeout or
during recovery, the server can cancel a launch only while it holds this same lock and finds neither `out` nor `end`.
It renames `in` to `cancelled` under the lock. Even if another chat recreates `in` for appending, a late supervisor sees
`cancelled` and leaves. A program that already wrote output keeps its files so each chat can finish reading.

A newer server goes on with a turn in the same way, from the same place. That is how it works today for a turn with a
program of its own, and it has to stay so.

The first turn that needs the program starts it, and others that come at the same time wait for that. The last chat to
leave stays with it, and ends it when its time is over.

There can be an old program beside the current one: its file was replaced, ChatGPT Extras were changed, or an earlier
server started it. It ends as soon as no chat has a turn or work in the background there. New chats don't get it.

Codex locks a thread that it has open until it ends, and `thread/unsubscribe` doesn't free it sooner. Another Codex can
fork such a thread, but not go on with it. So Miso Code knows which threads each program has, and also writes them down
in its folder as files called `session ID`, for the next server. A turn for such a thread does one of these:

1. It goes on in the old program, if others still use that and its file is the same as now.
2. If nobody uses the old one, that is ended at once. The turn waits until it is gone, and then gets the current one.
3. If others still use it but its file was replaced, or it is broken, the turn waits for them. The chat says "Waiting for
   other chats to finish in the earlier Codex", and Stop ends the waiting.

A server that begins ends the programs without work that the last one left. A turn with a thread waits for that too.

For the same reason a chat that Miso Code had a turn in can't get a message in the ChatGPT app until our Codex has
ended, which is 5 minutes after the last turn of any chat. The other way round, the turn fails and says that the chat is
open in another app.

The file only grows. A program whose `out` is larger than 256 MB takes no new turns.

OpenCode is different: its events come from its server, those of all sessions in all folders, and each turn listens for
itself. Its password is only in memory, and it says each event once. So a turn of it doesn't survive the end of Miso
Code's server, and neither does its work in the background. While there is any of that, the server doesn't make room for
a newer one.

Its events can break off while it works, for example when somebody listens too slowly. Then `event_stream.blood` connects
again every 250 ms, and reads what came in between from the messages of the session. Only when the program has ended, or
says nothing for 30 seconds, the turn fails.

## Stop

The supervisor checks for a pending kill before launching the agent. It records the exit even if no child ran.
That lets a replacement server distinguish an explicit stop from a launch that it can safely retry.

Stop ends the turn, and not the program: Claude Code gets `interrupt`, Codex `turn/interrupt`, OpenCode its own. One that
doesn't answer in time is killed if no other chat is in it. If there is another, the turn is left, and the program takes
no new ones. Work in the background goes on, and has its own button.

OpenCode isn't killed once it has confirmed the stop. Its tools can take 5 seconds to end, and a session that is cut off
before that goes on by itself when the person starts OpenCode. So after 1.5 seconds only our turn is over. The chat can
have its next message, and OpenCode reads that when the tools have ended. It is the same when its input closes: OpenCode
ends at once and the session goes on later, so that only happens when nothing runs.

## Work in the background

Claude Code gets an `initialize` with `perTaskStopAffordance` before anything else, also when it starts while the person
writes. Without it, `interrupt` ends its agents in the background too. A second one does no harm. By itself `claude -p`
ends a command in the background after 30 minutes. `BASH_DEFAULT_BACKGROUND_TIMEOUT_MS` raises that to two hours at most,
and further only together with `BASH_MAX_TIMEOUT_MS`, so it gets both with a week.

Claude Code says what runs with `background_tasks_changed`. When some of it ends, it begins a turn by itself and says
what came of it. In the chat that is a turn without a message of the person. It begins with a line such as "Background
work finished". What the person sends meanwhile waits, as in any turn.

What runs shows in the inspector. The button of each sends `stop_task`.

If the server is replaced while only such work goes on, the next one finds the program by a note in the chat.

If the person stops a turn before Claude Code has read a message that was meant for it, `interrupt` also has
`cancel_queued`. Claude Code then says which messages it never read, and those wait again. Without such a message
`cancel_queued` is left out: it would also drop the notice that some work has ended. An older Claude Code doesn't know it
and is killed, with its work.

A session that somebody goes on with in a terminal meanwhile isn't noticed.

Codex doesn't begin by itself. Its subagents can go on after the turn, each in a thread of its own; the button of one sends
`turn/interrupt` to that thread. A command that hasn't ended when its turn does goes on, shows in the same panel, and the
next turn can ask for what it said. Its button sends `thread/backgroundTerminals/terminate`.

OpenCode begins by itself like Claude Code. Its subagents always work in the background, so before this it could be ended
in the middle of their work. What runs comes with `experimental.job.updated`, and the button asks for
`/api/experimental/job/ID/cancel`. A version without these shows no work in the background, and ends when it is idle.

## Connectors

Claude Code connects to them when it starts, which takes a few seconds. So the program of a chat starts when the
person begins to write, not when they send. That needs no model and costs nothing. After that it is there between the
messages. Codex and OpenCode start then too, if they don’t run for another chat yet. A program of Claude Code for a new chat goes to the first one that begins in its folder, and takes another model or effort
with the message. One that nobody uses ends like any other that only waits. A new chat in a worktree or on another
branch starts it with the message, as its folder isn't ready before.

Measured with four connectors: a program that started with the message had 26 tools and no connector for its first
answer. One that had started 5 seconds before had 887.

A turn doesn't wait for a connector: one that is slow or gone would hold up every chat. The settings of Claude Code will
say which connectors need a sign-in.

## Subagents of an agent

The call that starts a subagent can be opened. A tab of the side panel shows what the subagent does as a conversation that
can only be read: its messages, calls and end. It is kept with the chat and goes with it.

| Agent | Where it comes from |
| --- | --- |
| Claude Code | lines with `parent_tool_use_id` |
| Codex | events of the thread that the subagent has |
| OpenCode | events of the session whose parent is the chat's |

`SubagentReader` reads these beside the chat's own lines, also between turns, and gives each subagent an adapter of its
own. The server follows its conversation under the name "CHAT/SUBAGENT", so a window subscribes to it like to a chat. A
fork takes along what its turns asked for, and a rewind leaves the rest behind. If the program goes, what was at work
says that it was interrupted. Codex doesn't say what it asked its subagent, so that begins with "Started by the agent".

## Extras of ChatGPT

Codex starts without the skills, apps and plugins that come with ChatGPT. "ChatGPT Extras" in its settings brings them
back. The MCP servers that the person set up stay either way.

## Steps

Each is a pull request that works by itself.

1. Extras of ChatGPT are off. Built.
2. One Claude Code for each chat, which stays between messages and while work goes on in the background. Built.
3. What that work comes to shows in the chat, with a button that ends it. Built.
4. Claude Code starts when the person begins to write. Built.
5. One Codex for all chats. Built.
6. One OpenCode for all chats. Built.
7. Subagents can be opened. Built.

A tool of our own with which one agent gives work to another comes later.
