# Changelog of Miso Code

## Unreleased

- Fixed: a message that you gave with “Send Now” to the next turn went back into the queue if the turn before had been stopped with it. An answer that you give again with a file reaches the agent now.
- Fixed: when a new chat can’t begin, its files come back before those that you attached meanwhile, and each only once. If there are more than 20 files then, the message box says so, and the message can go once you take some away.
- Fixed: a damaged image stayed an empty gray box in older chats, in your own messages and when its file broke later. Now it says “Damaged Image” everywhere, and one whose file is gone shows the symbol of a missing image. When the file is back, the image shows once you open the chat again.
- Fixed: when you quit Miso Code while its server didn’t answer, a message that you had just sent could be lost. Now it is in the message box of its chat at the next start.
- Fixed: when the server was lost while you took a waiting message out to edit it, the message came back but the keyboard stayed in the list, where Delete removes messages. Now the keyboard is in the message box. When you take out several messages, the last one comes first again.
- Fixed: when the connection to the server broke right after you had dragged a waiting message, the arrow keys could go to another message than the one that shows there, and Delete removed the wrong one.
- In questions before something is deleted, removed or closed, Return now presses “Cancel”, which is the blue button. Before, it did nothing.

## 0.7.0 · 2026-12-31

- Google’s Antigravity and xAI’s Grok are harnesses now, beside Claude Code, Codex and OpenCode. Install the command line program, `agy` or `grok`, and sign in there with `agy login` or `grok login`: then it is in the model picker with its models and efforts. Chats can be stopped, rewound, forked and continued, and take messages while the agent works. Like the others, they work without asking whether they may run something.
- You can add any agent that speaks the Agent Client Protocol: “Agents” in the settings has “Add Agent…”, where you give it a name and its command, and “Test” says whether it works. It works without asking you, so only add one that you trust. Kimi Code and Gemini CLI are in the model picker by themselves if they are on your Mac. Both were only tried with a made-up agent so far, so please say what doesn’t work.
- An agent can ask you something, and the chat shows the question with its answers as buttons, or as checkboxes where you can pick several. Write in the message box to answer in your own words. Codex goes on meanwhile, and the others wait for you; then the sidebar has a sign beside the name of the chat.
- An agent can make a plan first when you ask it to. The chat shows the plan with “Go Ahead”; write what you want changed instead, and it works on the plan.
- The to-do list of an agent shows under the chat while it works, with what is done, what it is at and what comes next. Later you find it among the work of that turn. OpenCode has one only if you turned it on there.
- A small ring beside the send button shows how full the context of the model is. Point at it for the numbers, and click it for “Compact”, which sums up the chat and goes on with the summary. `/compact` does the same. When a chat is too long for the model, the chat offers “Compact” too, and then sends your message again.
- When a turn fails, the chat says why, with all of the reason, and offers what helps: “Sign In”, “Choose Model”, “Start New Session” or “Retry”, with the time when a usage limit resets if that is known. When a model needs a newer Claude Code or Codex than you have, there is an “Update” button. While a harness tries again or connects anew, the chat says so.
- Miso Code starts the way you left it, also after an update or a crash: with the chat that was open and where you were in it, the sidebar with its folded groups, and the inspector with its width and its tabs. Terminals that still run have their tabs again.
- The message box has one picker for who works and with which model, and beside it one for effort and speed. The menu lists the models of all harnesses, its search finds them all, and a model of another harness switches to that one. The box is lower too: at rest it has room for one line, and it grows with what you write.
- Images, films and other files that an agent shows you are in the conversation. A film plays right there or over the whole window, a click opens an image large, and any other file opens in a tab. Miso Code keeps a copy of an image with the chat. Images on the web still aren’t loaded.
- Videos play in Miso Code: one that an answer links to over the whole window, and one that you open from “Files” or the search in its tab.
- Links to files in an answer can be clicked: the file opens in the inspector, at its line if the link names one, such as `Sidebar.swift:12`. A folder or an app is selected in the Finder. Control-click a link for “Show in Finder” and “Copy Path”.
- A step with an integration says what it did, such as “Listed issues with Linear”, and opens to what the tool was given and what came back. Several in a row fold into one line.
- A step that failed says so and opens to the reason, and one that still runs isn’t in the past any more. The line of a group names what runs or failed, such as “2 commands failed”.
- Chats with Codex show what it thinks about, if it says so, and which web pages it opened and where it looked for something, with their addresses as links.
- When OpenCode works with a script of its own (“Code Mode”), the chat shows each command, file and search of that script, and the files that it changed.
- Everything that a subagent of Claude Code writes and does shows in its tab, also for skills that run as a subagent. Subagents that Codex starts with an older model have a tab too, and can be stopped.
- “Updates” in the settings names the chats that an update waits for, says who keeps a harness that Miso Code can’t update, and gives the reason when an update fails. After an update, Miso Code starts the harness once before your messages go to it. An update that you made in a terminal shows after a few seconds.
- OpenCode 1 shows “Needs OpenCode 2” in “Updates” and in its chats, with what to run for it.
- Many files in the message box keep their symbol and name, and you scroll sideways to the rest. One that was deleted or moved says “File is gone”. Files and pictures glide as they come and go.
- When you start a new chat, your message leaves the message box at once, and what you type while a branch or a worktree is made ready is for the new chat. If the chat can’t begin, your message comes back.
- An error over the message box is red and shows all of its words. While the send button is off, its tooltip says what it waits for.
- The sidebar and the inspector turn around smoothly when you open or close them again on the way. A terminal keeps its lines while the inspector grows to the whole window or shrinks again.
- Menus with a search, the command palette and the rows of the settings grow and shrink smoothly, menus and panels close faster, and symbols of buttons and switches in the find bar fade when they change.
- The glass of buttons, bars and panels has a brighter edge of light, as the glass of macOS does, and the plus for a new tab is a round button of it. In a window that isn’t active, glass is flat.
- Menus open exactly where macOS opens them, and those of the path over a file look exactly like the Mac’s own.
- The buttons in the title bar light up the moment the pointer is on them. “Match Case” and “Match Whole Word” in the find bar are larger and easier to hit.
- Under the message box of a new chat, thin lines part the folder, the branch and “Worktree”, and each can be pressed anywhere in its part.
- Numbers that change in their place, such as the seconds of a running step, don’t push the words beside them anymore.
- In a narrow window a wide table in a conversation moves sideways before its columns get only a few letters wide.
- VoiceOver says “Expand” and “Collapse” for the arrows of folders, “selected” for the choice that a list has now, and what a stop button in the background stops.
- Fixed: a message that couldn’t be sent, or that was on its way when Miso Code lost its server, was gone. Now it is in the message box again, with its files, and a line says why. Nothing is sent twice by itself.
- Fixed: when git was slow while you deleted a chat with a worktree, commits that the agent had made there without a branch could be lost. Now the worktree stays if git gives no answer.
- Fixed: when you deleted a chat while another one couldn’t be read or saved, images that only the other one still showed were deleted too.
- Fixed: a chat with Codex that you deleted here often stayed in Codex itself. Now it goes there too, with the earlier versions of a chat that you had rewound.
- Fixed: Miso Code could keep a core of your Mac fully busy without a pause after you went from a chat in one folder to a chat in another.
- Fixed: “Stop” in a chat with Claude Code also ended its agents in the background, and Claude Code ended a command there, such as a dev server, after half an hour. Now both go on, and each has its own button to stop it.
- Fixed: a message that a hook of Claude Code blocks left the chat working forever. Now the chat says what the hook said.
- Fixed: the effort that you set up for Claude Code could change with an update of Miso Code, a slow start could drop the effort or speed that you chose, and “Default” in a chat with Codex kept the last effort.
- Fixed: after an update of Codex or Miso Code, the next message in a Codex chat could fail for some minutes and say that the chat is open in another app.
- Fixed: when Codex or OpenCode lost its connection in the middle of an answer, the chat had the broken half and then the whole answer once more, or the turn of OpenCode failed.
- Fixed: after Stop, OpenCode could go on with the stopped work the next time you opened it, or end your next message at once. A turn of Codex that you had stopped could end your next message too.
- Fixed: a subagent in the background that asked for permission waited forever, and a command that a subagent of OpenCode left running could be ended with it.
- Fixed: OpenCode had no models in Miso Code if you have set `OPENCODE_PASSWORD` in your shell.
- Fixed: pictures that a tool gave back to Claude Code or Codex, such as a screenshot of a page, were missing in the chat, and answers of Codex had code such as `::git-push{…}` in them.
- Fixed: “Wrap Code” in the settings did nothing once you opened a chat, and the output of a command had codes such as `[32m` between its words.
- Fixed: a table, code or a file inside a list or a quote began at the left edge or lost its bullet, and letters such as g and p lost their lowest edge in many small labels.
- Fixed: images in a conversation turned empty again and again while you dragged the edge of the window, the sidebar or the inspector, and those edges couldn’t be dragged beside the title bar.
- Fixed: scroll bars stopped above the bottom or were cut off in a round corner of the window, and tabs and long lines of code didn’t scroll while the pointer was right beside them.
- Fixed: “Close” and “Close Others” in the menu of a tab could do nothing, or close all other tabs, when the tabs changed while the menu was open.
- Fixed: a double-click, or Option with an arrow or Delete, took words of Arabic, Hebrew, Hindi and other languages together with the punctuation between them. Now they end where the word does, as in other Mac apps.

## 0.6.0 · 2026-12-31

- A new tab can be a “Browser”: a page of the web in the inspector, with Back, Forward, Reload and the address above it, and a button for your default browser. Type an address such as localhost:3000 or example.com, or words to search for. Command-L goes to the address, Command-R loads the page again, and Command-[ and Command-] go back and forward. A click on a link to localhost in a conversation opens it there; other links go to your browser as before, and their menu has “Open in Browser Tab”. A page that can’t load says why, with “Try Again”. Pages keep their place while another tab or chat shows, and come back with the chat’s other tabs.
- The settings have Back and Forward beside the name of the page, as in the Finder, also with Command-[ and Command-]. Back comes to the page as it was scrolled, and during a search it skips the pages without a match. Pages that the arrow keys only pass on the way aren't remembered, and closing the window forgets where it was.
- The settings of each harness show its version under “Program”, and have a section “Models” with a switch for each model it offers. One that is off is no longer in the model picker of a new chat or in “Model” under “Defaults”. The last one that is on stays on. When the model that a harness takes by itself is off, “Default” stands for the first one that is on and says which, as “Default (Quick)”. A chat that has such a model keeps it. OpenCode has a section for each provider, as “Models: Anthropic”, and the search finds a model by its name.
- The settings of each harness and the page “Chats” have a section “Defaults” with “Model”, “Effort” and “Speed”, or “Harness” and “Folder”, instead of a “Default” before each title. Every setting has a symbol before its title. Your settings stay as they were.
- The settings have new tiles for “Appearance”, a circle that is half filled on violet, and for “Chats”, two speech bubbles on a softer green, in the look of “Files”, “Updates” and “Keyboard Shortcuts”.
- The tabs of the inspector in the title bar and the plus beside them are as tall as the buttons there, and line up with them at the top and the bottom, in every theme.
- The light under the pointer on the inspector’s buttons grows with them as they close into one round button, and shrinks again as they open, instead of filling the circle at the very end.
- Tabs glide when they come and go: a new one grows in its place and the others make room, and one that closes narrows while its neighbors close the gap. Whatever you do in the middle, also while you drag a tab or resize the window, they go on from where they are and never overlap.
- Terminals and files open in tabs in the inspector on the right, beside the conversation, which always stays in sight. Their tabs are in the title bar, in Liquid Glass, with a plus for a new one. Drag one to another place in the row. The page “Info” is gone.
- The plus drops down a search: type a part of a name to open any file of the chat’s folder, or choose a terminal, “File” with the list of files, the changes or a new chat (Command-T). Without any tabs the inspector shows that search itself.
- “Changes” is a tab there: the lines of every file that the chat changed, one file under the other, for all turns or for one. Each file folds and opens from its header, and the lines can show side by side (Shift-Command-D). The changes of a turn open there too, no longer in a sheet over the window. Files fold and open by a glide.
- A subagent opens in a tab there too, beside its chat: click its name in the work of a turn, or its line over the message box. You read along while you go on writing to the chat, and several can be open at once, each with the logo of its harness. “Back to Chat” is gone.
- “Files” is a tab to browse the folder of the chat (Shift-Command-E). A file that you choose shows with the list beside it, and a button over the file hides the list or brings it back.
- Two buttons at the top right are for the inspector: one opens and closes it, and the other gives it all of the room of the conversation, or gives that back (Shift-Option-Command-B). It slides over the conversation and its title, which stay as they are under it. The second one shows only while the inspector is open. The keyboard goes to the inspector as it opens, so you can type in its search or go through the changes with the arrow keys, and back to the message as it closes.
- The inspector opens at more than half of the window, where the conversation keeps enough room to read. Drag its edge for another width.
- Buttons that share a capsule in the title bar are as far apart as in other Mac apps, and the light under the pointer of one no longer touches the next.
- The name and the icon of a selected row are as bright as in a menu. What Git ignores stays fainter.
- Fixed: when you double-clicked the title bar or chose Zoom, the window grew with an empty edge. Now what is in it grows along, as in other Mac apps.
- Fixed: when you made the window so narrow that the sidebar went away, the content stopped following the edge, and a wider window stayed empty beside it.
- The page “Updates” of the settings shows which version of Claude Code, Codex and OpenCode you have, and updates each with a click, in the way that you installed it. A number beside “Updates” says how many are waiting. An update begins once no chat of that harness works, and what you send meanwhile waits for it.
- “Check for Updates” is a button on the page “Updates” of the settings too, beside the version. The answer shows there, and once a new version is ready, the button restarts Miso Code.
- The cross that closes a tab and the plus for a new one are bolder.
- Code with long lines, wide tables and rows of images in a conversation stretch when you scroll them past an end, and spring back, as in other Mac apps. A gesture that began up or down no longer moves them sideways.
- The title bar turns solid while the pointer is on it, as in other Mac apps, also before anything scrolled under it. It stays so while you go over its buttons and tabs. The conversation and the inspector each have their own part.
- A command in a conversation says what it was for, in the words of the agent: “Built and opened the app” instead of its first words. Without such words a short command shows as before, but without the folder it changes to, and a long one is “Ran a command”. Open the line to read the whole command above its output. What the agent only does for itself, such as updates of its plan, no longer counts in the summary of a group.
- Find in a file (Command-F) looks and works as in Miso Text: a rounded bar of glass floats over the end of the first lines, and the text no longer moves down for it. A match that you go to never stays behind the bar if the text can scroll.
- “Record Shortcut” in the keys of the settings is a little larger and easier to read.
- Fixed: going from “Keyboard Shortcuts” to another page of the settings left the keys of its fields, such as “⌘N” and “Record Shortcut”, fading over the new page. A page that another one replaces is gone at once, all of it.
- Fixed: when a page changed by a key while the pointer rested on the title bar, the bar stayed solid after the pointer went down onto the page, until it reached a button.
- In the settings, “Font Size” shows its unit right after the number, “12 pt”, and the unit moves along as you type or step. It is not part of the text: a click on it puts the caret after the number, and a copy has the number alone.
- Fixed: the scroll bar of a chat ended above the message box. It now runs from under the toolbar to the bottom of the window, and its thumb reaches the end when you are at the end of the chat.

## 0.5.0 · 2026-12-30

- In a theme of your own, the titles of dialogs have its font, and dialogs and cards its corners.
- Claude Code stays open between the messages of a chat, so it answers a follow-up sooner. What it runs in the background, such as a dev server or a subagent, goes on after its answer, also when you close the window.
- Over the message box you see what Claude Code has running in the background, each with a button that stops it. When some of it is done, Claude Code says in the chat what came of it.
- Claude Code starts when you begin to write, not when you send. So your connectors are ready for the first answer, which used to come without them. Codex and OpenCode start then too, which makes the first answer quicker.
- All chats with Codex share one Codex that stays open between messages, so follow-ups are answered sooner and many chats need less memory. A subagent of Codex, or a command that it leaves running, such as a dev server, goes on after its answer, and you see and stop it over the message box too. A chat that you used here can be continued in the ChatGPT app once Codex has been idle for five minutes.
- All chats with OpenCode share one OpenCode too. Its subagents and the commands it leaves running show over the message box, each with a button that stops it, and OpenCode says in the chat what came of them.
- You can open a subagent: click its name in the work of a turn, or its line over the message box while it works. You see what it was asked, what it does and what it answered, live and later too. Escape, Command-[ or “Back to Chat” goes back.
- Fixed: OpenCode could be ended while one of its subagents was still working.
- Codex no longer gets the skills, apps and plugins that come with ChatGPT, such as its wallet, slides and pets. The MCP servers that you set up in Codex stay. To bring the rest back, turn on “ChatGPT Extras” in the settings of Codex.
- Fixed: if Miso Code’s server crashed, an agent could stay open for as long as nobody opened the app. Now another server starts by itself after a moment: work that goes on is finished and kept, and the rest ends.

## 0.4.0 · 2026-12-29

- Deleting a chat deletes the conversation in Claude Code, Codex or OpenCode too, so it can’t be resumed in a terminal either. What you did there without Miso Code stays.
- Deleting a chat deletes its worktree too, with everything in it that isn’t committed; the question before it says so. Commits stay in the project, on their branch, and a branch without any goes. A chat’s images went with it already.
- Settings, Updates, has an “Update Channel”: “Stable” brings finished versions, as before, and “Snapshot” the newest work, up to once an hour. Whoever goes back to Stable keeps the snapshot until a newer stable version is out.
- Fixed: a second click on a folder soon after the first did nothing. Every click on a folder opens or closes it now, however quick.
- Beside the model you choose how fast it answers too: “Reasoning” and “Speed” are in one menu, for models of Codex and Claude Code that have a fast mode. The settings have a default speed for new chats.
- Fixed: icons were up to a pixel off the middle of their buttons, such as the plus of the message box. All of them are in the exact middle now.
- Fixed: shortcuts in the command palette and the times in the sidebar sat higher than the names beside them.
- Under the message box of a new chat you choose the branch too. The project switches to it when you send the message, and never if that would lose changes.
- With “Worktree” on, a new chat works in a copy of the project with a branch of its own, so it doesn’t get in the way of your work or of other chats. It starts from the latest version on the remote, from your branch with or without your local changes, or from any other branch. Miso Code remembers the choice for each project.
- The project under the message box of a new chat is on glass, like the message box itself.
- Control-J and Control-K move down and up in the command palette, in lists with a search and in menus, like Control-N and Control-P.
- Beside the buttons under an answer you see when it was finished, such as “2 minutes ago” or “Yesterday at 14:05”.
- While an agent works, the line at the end says what goes on, such as “Running a command · 12s”. It also comes back when the agent goes on after a short update, where the chat used to look stuck.
- The buttons under an answer and over a block of code get a background under the pointer, as other buttons do.
- If a chat with Codex is also open in the ChatGPT app, Miso Code says so when you send a message, and what to do.
- Fixed: closing a folder near the end of a list that was scrolled to its end made everything jump when the folder had closed. Now the list comes down with it.
- The arrows and the close button of the find bar, and the close button of a tab, are a little heavier.
- Fixed: when Claude Code had left a command running at the end of its answer, the answer to your next message was missing.
- Fixed: a tooltip could stay on the screen after what it was about had gone.
- Fixed: stopping Codex could start the same message again.
- Fixed: when Miso Code quit or updated just as an agent finished, the chat could say that nothing had changed, so you couldn’t see or undo what the agent did.

## 0.3.1 · 2026-12-29

- Updates arrive also where many people share one internet connection.

## 0.3.0 · 2026-12-29

The first release. Miso Code is a Mac app for Claude Code, Codex and OpenCode.

- Each chat works in a folder, with the agent, the model and the effort that you choose. It uses the agents that are installed on your Mac, with your own sign-in.
- Agents go on when you close the window.
- See what an agent changed, open the files beside the chat, and run terminals in tabs.
- Agents run without asking for permission first, so use folders where you are fine with that.
- Miso Code brings itself up to date. You can turn that off in the settings.
