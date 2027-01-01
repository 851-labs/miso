# Changelog of Miso Code

## Unreleased

- Pages that ChatGPT’s own web tool opened in a chat with Codex have their address, as a link: “Read example.com/docs”. Before, they all were “Read a web page”. Several pages that it opens at once are a step each.
- A small ring beside the send button shows how full the context of the model is. Point at it for the numbers, such as “84K of 200K tokens”. Click it for “Compact”: the agent then sums up the chat and goes on with the summary. You can also write `/compact` yourself, with any of Claude Code, Codex, OpenCode, Antigravity and Grok. The ring shows once the harness has said how full it is, and with other ACP agents it has no “Compact”.
- When a chat is too long for the model, the chat offers “Compact”, which sums it up and then sends your message again.
- Chats with Grok and Antigravity say when the agent sums up the chat, as the others did already.
- Several steps with integrations in a row fold into a line that says what they did, such as “Opened the beta page and 3 more”, for every harness. Before, it only said “Used Cua Repl integration”. Beside other work they are counted: “Used the computer 2 times, ran 2 commands”. Names that only developers know, such as Cua Repl or Node Repl, don’t show any more.
- An image on your Mac that an agent shows in its answer is there between the words now, for every harness. A click opens it large, and Miso Code keeps a copy with the chat, so it stays when the file changes or goes. A sound shows as a file with its name and opens in your app for it, and so does a link to one. Before, there were only the words that describe them. An image that Miso Code has no copy of, also in older chats, shows as a file with its name. Images on the web still aren’t loaded.
- Fixed: “Retry” beside “Sign In” or “Choose Model” under a turn that failed did nothing. Now it sends the message again.
- The to-do list of an agent shows while it works: under the chat, with what is done, what it is at and what comes next. Once the turn is over, you find it among the work of that turn. It works with Claude Code, Codex, Antigravity, Grok and other ACP agents, for subagents too. Claude Code and Codex had theirs turned off for newer models, and Miso Code turns it on for its own chats. OpenCode has one only if you turned it on there.
- Chats with Codex show what it thinks about: while it thinks, the line under the chat says that in the place of “Thinking”, such as “Checking the layout”. Afterwards it is a quiet line among the steps and folds away with them, and it opens if Codex said more. Codex often says nothing, and then nothing shows.
- Links to files in an answer can be clicked now, where they were plain words: the file opens in the inspector, at its line if the link names one, such as `Sidebar.swift:12`. A folder or an app is selected in the Finder, and nothing is ever started. A file that is gone says so in its tab. Control-click a link for “Show in Finder” and “Copy Path”.
- Fixed: pictures that a tool gave back to Claude Code or Codex, such as a screenshot of a page, were missing in the chat. Now they show below the step, and stay with the chat.
- When Codex asks you something while it works, the chat shows the question with its answers as buttons. Click one, or write your own in the message box, and Codex gets it at once. Your message then shows the question above your answer, and the question shows which answer you chose. Codex goes on meanwhile, so you can also leave it. Before, a question was only text with a list, and Codex didn’t know which one you answered.
- Fixed: answers of Codex had code in them that is only meant for its own app, such as `::git-push{…}`. Now a source or a page that it made shows as the name of its file, a note such as “Looked at three pages” as its words, and what only tells that app to do something not at all, also while the answer comes in. Chats from before keep what they have.
- A step with an integration says what it did, such as “Listed issues with Linear”, where it only said “Used Linear integration”. Open it to see what the tool was given and what came back. Where an agent has a title of its own for the work, such as “Opened the beta page”, the step has that. This goes for Claude Code, Codex and Grok, and what ChatGPT’s own web tool searches for shows, too.
- Fixed: when an integration failed in a chat with Codex, the step didn’t say why. Now the reason is there when you open it.
- A chat with Codex says which web pages it opened (“Read example.com/docs”) and where it looked for something (“Searched example.com/docs for price”). Before, all of that was “Searched the web”, often without saying for what. When it searches for several things at once, the step says so and opens to all of them. The address in such a step is a link, also in chats with Claude Code and OpenCode.
- When a turn fails, the chat says why and offers what helps, for every harness that says so: “Sign In” if nobody is signed in, “Choose Model” if the model can’t be used or the chat is too long for it, “Start New Session” if the harness has lost the chat, and otherwise “Retry”, with the time when a usage limit resets if that is known. “Sign In” runs the harness’s own sign-in in a terminal beside the chat. For Claude Code the chat names the command, and you run it. Before, there was only “couldn’t finish” with the words of the harness. The reason is still there after you restart Miso Code.
- While Claude Code tries again because its service is too busy or there is no connection, the chat says so.
- Fixed: after you dragged a message that waits for the agent, the panel could show the messages in the wrong order: when you moved it back with the keyboard or its menu, in another chat with as many messages waiting, or when the agent took the message meanwhile.
- You can add any agent that speaks the Agent Client Protocol: “Agents” in the settings has “Add Agent…”, where you give it a name and its command. “Test” says whether it starts, whether it is signed in, and whether its chats can go on later. It is then in the model picker and has a page of its own in the settings. Such an agent works without asking you, so only add one that you trust.
- Kimi Code and Gemini CLI work in Miso Code now, over the Agent Client Protocol. If `kimi` or `gemini` is on your Mac, it is in the model picker. Sign in to it in a terminal first. Its models show after your first message, as only a chat with it says which there are. When you delete a chat, the agent deletes its conversation too, if it can. Both are new and were only tried with a made-up agent so far, so please say what doesn’t work.
- Fixed: when Miso Code had too much to do for a moment, or something was too long to send, the message box said “The agents can’t be reached” and kept saying so, although they could be. Now it says what was wrong, until you type.
- xAI’s Grok is a harness now, in version 1 and 2. Install its command line program `grok` and sign in there with `grok login`, and it is in the model picker with its models and efforts. Chats can be stopped, rewound, forked and continued, and take messages while Grok works. Its subagents have their tab in the inspector, and its commands in the background go on after Stop and can be stopped one by one. “Updates” in the settings covers it too, and never goes from version 1 to 2 by itself. Until you trust a folder in Grok, it leaves out the instructions, skills and hooks there, and the chat says so.
- Miso Code starts the way you left it, also after an update or a crash: with the chat that was open and where you were in it, or a new chat with the folder that you chose, the sidebar with its folded groups, and the inspector with its width and its tabs. Terminals that still run have their tabs again, and a page of the browser loads once you look at it. What is gone by then, such as a deleted chat or file, is left out.
- OpenCode’s chats say “Deleted notes.txt” for a file that it deleted with a patch, where they said “Edited”. A patch for one file shows its name from the start, also when it fails; before, that was only “Edit a file”.
- Fixed: when the model failed in the middle of an answer, a chat with OpenCode had the broken half and then the whole answer once more. Now the new one takes its place. While OpenCode tries again, the line at the end of the chat says so with the reason, where each try, up to ten, left a line of its own in the chat.
- Fixed: a message that couldn’t be sent, for example because it was too long or the server of Miso Code couldn’t be started, was gone. Now it is in the message box of its chat again, with its files, and a line there says why.
- Fixed: when you deleted a chat while another one couldn’t be read or saved, images that only the other one still showed, such as a fork, were deleted too. Now they stay.
- Fixed: when a subagent of OpenCode left a command running after its turn, the chat didn’t show it, and Miso Code could end OpenCode and the command with it. Now it stays above the message box until it is done, and the agent goes on with what came out.
- When OpenCode works with a script of its own (“Code Mode”), the chat shows each command, file and search of that script, and the files that it changed. Before, it only said that a script ran. Newer versions of OpenCode do most of their work that way.
- Fixed: the scroll bar of the sidebar stopped a little above the bottom when the chats were scrolled to their end. Now its thumb goes all the way down, also in the sidebar of the settings, and it stays under the pointer while you drag it. Where a list or code ends at a round corner of the window, the thumb stops just before it instead of being cut off.
- While the inspector is open, the scroll bar of the chat reaches the bottom too.
- Fixed: after Stop in an OpenCode chat, a tool that took long to end cut off OpenCode, and the stopped work could go on by itself the next time you opened OpenCode. A message that OpenCode hadn’t read yet when you stopped it isn’t read twice any more.
- Google’s Antigravity is a harness now, beside Claude Code, Codex and OpenCode. Install its command line program `agy` and sign in there with `agy login`, and it is in the model picker with all its models and efforts. Chats can be stopped, rewound, forked and continued, take messages while Antigravity works, and show its dev servers. Stopping Antigravity ends those too, and the stop button says so. “Updates” in the settings covers it as well. An API key is only used if you set Antigravity up for one yourself.
- Fixed: the tabs of the inspector didn’t scroll while the pointer was between them, and long lines of code in a chat didn’t move sideways while it was on the name of the file above them. Now everything scrolls wherever the pointer is over it, also right at the edge of a sidebar.
- Fixed: when Codex lost its connection in the middle of an answer, the chat had the broken half and then the whole answer once more. Now the new one takes its place, and the chat says “Reconnecting to the model” meanwhile, where it only said “Thinking”.
- Subagents that Codex starts with an older model, such as GPT-5.5, have their tab in the inspector and can be stopped, too. Before, there was only a line “Started a subagent”.
- A subagent of Codex that was stopped says so, where it said “Codex was interrupted.” before.
- Fixed: a turn of OpenCode failed when the connection to it broke off for a moment, although OpenCode went on. Miso Code connects again now, and shows what happened in between.
- Fixed: a chat with Codex that you deleted here often stayed in Codex itself, with all that was said in it. Now it goes there too, also while other chats use Codex, and the earlier versions of a chat that you had rewound go with it.
- Fixed: several things with Claude Code. A message that one of your hooks blocks no longer leaves the chat working forever, and the chat says what the hook said. After Stop, a message that Claude hadn't read simply waits again. An update of Miso Code no longer changes the effort that you set up for Claude Code yourself, and a slow start no longer drops the effort or speed that you chose.
- Skills of Claude Code that run as a subagent now show like one, with everything that they do.
- Fixed: when a subagent of Codex or OpenCode asked for permission while it worked in the background and no turn ran, it waited for an answer that never came. Now it gets it at once, as during a turn.
- Fixed: a message that you sent to OpenCode right after you stopped it could end at once as interrupted.
- Fixed: “Stop” in a chat with Claude Code also ended its agents that worked in the background. Now they go on, as the commands there do, and each has its own button to stop it.
- Fixed: Claude Code ended a command in the background, such as a dev server, after half an hour. Now it may run for a week, and if you set `BASH_DEFAULT_BACKGROUND_TIMEOUT_MS` or `BASH_MAX_TIMEOUT_MS` yourself, yours counts.
- What a subagent of Claude Code writes between its steps shows in its conversation, also while Claude Code waits for it. Before, only its steps and its last message did.
- Very long chats with Codex go on a little faster, as Codex no longer sends the whole conversation again for each of your messages.
- Fixed: in a chat with Codex, “Default” for the effort kept the last one that you had chosen, such as High. Now the next message goes back to what you set up in Codex, or to what the model takes by itself.
- Fixed: if you have set `OPENCODE_PASSWORD` in your shell, OpenCode had no models in Miso Code and every message to it failed.
- Fixed: in a chat with Codex, a command that an earlier turn had left running, such as a dev server, showed up as a step of the current turn when it ended.
- Fixed: when a turn of Codex that you had stopped ended late, it could also end your next message, and the answer to that was missing.
- Fixed: when OpenCode wanted to ask you something, its turn just ended, and you never saw the question. Now the chat has a line such as “Asked “Which database?””, which opens to the answers that OpenCode offers, and OpenCode asks in its answer, so that you can reply with your next message.
- When an agent ends without an answer, so that nothing at all came back for your message, the chat says so with the version of the harness, for example “Nothing came back from Codex 0.180.0”, and offers “Retry”. Before, it looked as if it had finished.
- A chat with OpenCode 1 says at once “Miso Code needs OpenCode 2” with what to run in a terminal, where it failed in some other way before. Once OpenCode 2 is there, your next message goes on.
- When a model needs a newer Claude Code or Codex than you have, the chat says so instead of showing the raw error, for example “This model needs Claude Code 2.1.354 or newer”, and has an “Update” button. The card shows how the update goes, and once it is done you can send your message again with “Retry”. If there is no version that is new enough where you installed yours from, or Miso Code can’t update it, the card says why.
- While an update of Claude Code, Codex or OpenCode waits, “Updates” in the settings names the chat that it waits for, or how many, and says when only work in the background is left, such as a dev server that you forgot.
- Fixed: after an update of Codex, a change of “ChatGPT Extras” or a new version of Miso Code, the next message in a Codex chat could fail for some minutes and say that the chat is open in another app. Now it goes on. If other chats still work in the replaced Codex, the chat says “Waiting for other chats to finish in the earlier Codex”, and you can stop that.
- Before Miso Code updates Claude Code, Codex or OpenCode, it ends their programs that only wait, so none is left without its files.
- “Updates” in the settings says who keeps a harness that Miso Code can’t update itself, such as mise, Volta, asdf or an app, and what to run in a terminal. If you turned the updates of Claude Code off, it says “Updates Are Off”. What npm, pnpm or bun installed is updated by the one that installed it.
- OpenCode 1 shows “Needs OpenCode 2” in “Updates”, with what to run for it, and another major version of OpenCode is no longer offered as an ordinary update.
- Fixed: an update after which a harness didn’t start anymore, or still had its old version, looked as if it had gone well. Now “Updates” says what went wrong, with “Try Again”, and messages to a harness that doesn’t start wait, say so in their chat, and go on once it starts again.
- After an update, Miso Code starts the harness once before your messages go to it. If it ends at once, “Updates” says so with the reason, such as “Codex 0.181.0 doesn’t start”, also when it still tells its version.
- When Homebrew in a terminal or Claude Code itself updates a harness, “Updates” shows the new version after a few seconds, and the list of models is read again. Before, that could take 4 hours, and the models stayed until Miso Code started anew.
- Fixed: when a look for updates failed, for example without a network, “Updates” forgot the newer version, an update that you had asked for and why the last one failed. Now it keeps them, and looks again after a minute.
- When an update fails, “Updates” gives the reason instead of the last line of the installer, and says so when it isn’t allowed to change a folder or took too long.
- The sidebar and the inspector turn around smoothly when you open or close them again on the way, also while the inspector grows to the whole window: they go on from where they are, as fast as they were. The line at their edge moves out of the window with them, where it stood a little before the side and then was gone.
- A terminal beside the conversation keeps its lines while the inspector grows to the whole window or shrinks again, and gets its new size once.
- Numbers that change in their place don’t push the words beside them anymore, because all digits are equally wide: the seconds of a running step, “Ran 5 commands”, the changed lines in “Changes”, the matches in the find bar and the zoom of a picture.
- Fixed: images in a conversation and the picture of a video that hasn’t played yet turned empty or black again and again while you dragged the edge of the window, the sidebar or the inspector. Now they stay there, and get sharp once the size rests.
- The menus of buttons, such as the plus of the message box and “More actions”, open a little further down and to the left, exactly where macOS opens them, and over the button when there is no room under it.
- The play button on a video is the round Liquid Glass button of the title bar, only larger: with the light along its rim, it lights up under the pointer, turns light or dark with the video, grows a little with a click and springs back before it fades.
- VoiceOver says “Expand” and “Collapse” for the arrows of folders, and “selected” for the choice that a list has now, such as the model or the branch.
- In a window that isn’t active, glass is flat, as in macOS: the light along its edges and its shadow are gone.
- In “Keyboard Shortcuts”, the rows below make way smoothly for a shortcut that you add, which shows once there is room for it, and one that you remove closes up. While you search, the panel around the rows follows what is found.
- In a narrow window a wide table in a conversation moves sideways before its columns get only a few letters wide, and its rows are no higher than their text.
- Fixed: when git was slow while you deleted a chat with a worktree, commits that the agent had made there without a branch could be lost. Now the worktree stays if git gives no answer.
- Under the message box of a new chat, thin lines part the folder, the branch and “Worktree”, with more space around each. The lines beside the one under the pointer or with an open menu go away, as between the tabs of Safari, and “Worktree” lights up as well and can be pressed anywhere.
- The message box is lower: at rest it has room for one line and grows with what you write. Its text begins right over the plus, all its controls are equally high, and its corners follow the round button.
- The menus of the path over a file look exactly like the Mac’s own: names, icons, check marks, arrows, lines and shortcuts are in the same places, in the same grays, and the shadow is as strong.
- The message box has one picker for who works and with which model, right after the plus: the logo of the harness in one quiet color and the name of the model. Its menu lists the models of Claude Code, Codex and OpenCode, each under its name, and a model of another harness switches to that one with its own effort and speed. The search finds them all. A chat that has begun offers the models of its harness. When you haven’t chosen a model, the picker says which one the harness takes, or for example “OpenCode Default”. Beside it is one quiet picker for effort and speed, such as “High · Fast”. In a narrow window that gets shorter first, and then the name of the model.
- Fixed: after you went from a chat in one folder to a chat in another, Miso Code could keep a core of your Mac fully busy without a pause, and an agent could take longer to begin. Now it rests when there is nothing to do.
- The glass of buttons, bars and panels has a brighter edge of light, as the glass of macOS does, and large glass takes in the colors around it as far as its size says.
- Fixed: when something new came into a window that had been still, such as an answer or a changed file, what should have glided to its new place jumped there at once.
- Fixed: letters that hang below the line, such as g, p and y, lost their lowest edge in many small labels and titles. Now they are whole.
- Films, pictures and other files that Claude Code sends you are in the conversation, with what it says about them underneath. A film shows its first frame with a play button and plays right there, no wider than the text; “Whole Window” makes it fill the window. A picture opens over the window like any other, and any other file opens in a tab. A film that isn’t there anymore says “Can’t Play”.
- A link in a conversation to a video on your Mac, an .mp4, .mov or .m4v file, from the folder of the chat or with its whole path, plays the video over the whole window, as a click on a picture shows the picture. Escape closes it. Its menu has “Show in Finder” and “Copy Path”. A video that you open in a tab, from “Files” or the search, plays there instead of saying that it isn’t text. One that is gone or can’t be played says “Can’t Play”, with “Try Again”.
- “Send With” and “Wrap Code” in the settings have no icons before them anymore.
- Fixed: the edges of the sidebar and the inspector couldn’t be dragged where they cross the title bar. Now you can take them at any height.
- In “Changes”, files and folded lines open and close as fast as everything else in the theme: faster in Grid, more slowly in Clay.
- The settings have a new tile for “Chats”: one plain round speech bubble, which stays clear when it is small.
- The models on the page of a harness begin at the edge of their panel, without an empty space before them.
- The plus for a new tab is a round button of glass, like the other buttons in the title bar.
- The symbol of a button fades into the next one when it changes, as from the two pages of “Copy” to the check, or between “Read aloud” and “Stop reading”.
- Fixed: where the tabs in the title bar went on past an end, a darker rectangle lay over them and stuck out of the round ends. Now the tabs themselves fade out there.
- “Wrap lines” over code fades the lines into the wrapped ones while the panel opens, instead of swapping them at once, and back again with “Scroll long lines”.
- “Match Case” and “Match Whole Word” in the find bar of a file fade in and out when you turn them on or off.
- The round buttons “Match Case” and “Match Whole Word” in the find bar of a file are larger, the same size as the arrows beside the field, and easier to hit.
- The command palette fades out when it closes, and its panel grows and shrinks smoothly with what the search finds.
- In the settings, the rows make room smoothly when a file has a problem and close up when it is solved, as they do when the text under a setting gets longer or shorter and when the models of a harness arrive.
- In “Files”, the spinner of a folder that takes long to read fades in and out.
- The box in the settings that says what is wrong with a file keeps its round corners and its edge while it opens and closes.
- Menus with a search, such as those for the model and the folder, grow and shrink smoothly with what you type. They, the other panels and the menus that Miso draws close faster.
- The buttons in the title bar light up the moment the pointer is on them, and go dark the moment it leaves.
- A small picture in a conversation, over the message box or in the row under a large one fades in when it takes a moment to load, instead of popping up. One that is loaded already is there at once.
- A file or a picture that you add to a message fades in at its place, and one that you take out fades away while the others glide together. The message box grows for the first and shrinks after the last, straight up and down.
- Fixed: a double-click, or Option with an arrow or Delete, took words of Arabic, Hebrew, Hindi and other languages together with the punctuation between them, and signs such as ™ and № with the word beside them. Now they end where the word does, as in other Mac apps.
- Fixed: when the remote of a project doesn’t answer in time, a new chat in a worktree says that it can’t be reached, instead of that Git can’t be started.
- In the settings, the plus and the round button that clears a shortcut are there the moment the pointer or the keyboard comes to the row, and gone the moment it leaves.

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
