# Changelog of Miso Text

## Unreleased

- See what changed in a file: “Open Changes” in the Go menu, in the menu of a changed file or its tab, and in the panel that finds commands shows the lines in a tab of its own, in one column or side by side. It compares the file with what is staged or, if all of it is staged, that with the last commit, and follows the file while it changes, without losing your place. A double-click or a click with Command on a line opens the file there.
- Find works in the changes of a file too: Command-F looks through old and new lines, and Command-G goes to the next place, also in lines that are folded.
- In the changes of a file, “Stage Hunk”, “Unstage Hunk” and “Discard Hunk” show on the change under the pointer. With lines selected they are about those, as “Stage Selected Lines” and so on, also in the context menu. A discard asks first, and the old file goes to the Trash. If the file changes while the menu is open, nothing happens.
- Two buttons over the changes of a file, and the commands “Next Change” (Option-F5) and “Previous Change” (Shift-Option-F5), go from one change to the next and select its first line.
- The changes of an image show both versions with their sizes in pixels and bytes, one over the other or side by side.
- New: “Source Control” in the sidebar shows what differs from the last commit: merge conflicts, staged changes and changes, each file with its letter. A click shows what changed in the file, and a double-click keeps that tab. Control-Shift-G goes there.
- All tabs over the sidebar show in a narrow one too: the selected tab has its name, and the others are symbols that say theirs when the pointer rests on them. Where not even that one name fits, all are symbols. The names open and close in one movement with the selection.
- See what changed in a file: “Open Changes” in the Go menu, in the menu of a changed file or its tab, and in the panel that finds commands shows the lines in a tab of its own, in one column or side by side. It compares the file with what is staged or, if all of it is staged, that with the last commit, and follows the file while it changes.
- See what changed in a file: “Open Changes” in the Go menu, in the menu of a changed file or its tab, and in the panel that finds commands shows the lines in a tab of its own, in one column or side by side. It compares the file with what is staged or, if all of it is staged, that with the last commit, and follows the file while it changes, without losing your place.
- New: under the changes, “Source Control” lists the commits of the branch, each with its author, its age and an arrow while it isn’t pushed (↑) or pulled (↓) yet. A click unfolds the files that a commit changed, and a click on one shows what it did to the file. Rest the pointer on a commit for its whole message and date. Its menu copies the message or the ID.
- New: “Show File History” in the menu of a file or its tab lists the commits that changed it, also from before it was renamed. A click on one shows what it did to the file, and the arrow or Escape leads back.
- Stage, unstage and discard changes in “Source Control”: with the buttons that show on a row under the pointer, those of “Changes” and “Staged Changes” for all files in them, the menu of a row, or the Space bar. It works for several selected files too. Discard asks first, and what was on the disk goes to the Trash. The panel that finds commands has them for the open file.
- Commit in “Source Control”: write the message at the top, and press Commit or ⌘↩. With nothing staged the button says “Commit All” and takes all changes. A merge has “Commit Merge”, also when it leaves no changed files. The menu beside it also pushes the commit or amends the last one. Each project keeps its message until it is committed, also when you quit. A folder without a repository gets one with “Initialize Repository”.
- A commit no longer leaves out edits that you haven’t saved without a word: “Commit” and “Stage” name such files first, and “Save and Commit” saves them and takes them along. If one can’t be saved, nothing is committed and the message stays.
- Fixed: if Miso Text ended unexpectedly while it began a commit with a very long message, the commit could have only the first part of it.
- A commit or push that takes long, such as one with a hook that runs tests, has the button “Stop” beside it. It ends git and its hooks, and the message stays.
- Push commits with the count “↑” in the status bar, and publish a branch that the remote doesn’t have yet. Once everything is committed, the button in “Source Control” does the same. “Push Commits” is also in the menu File.
- Push to a fork: if your Git settings push to another remote than the one you pull from (`remote.pushDefault` or `branch.NAME.pushRemote`), the button, the menu and the status bar say where it goes, such as “Push to fork/main”, and count what that branch doesn’t have yet.
- Switch branches: a click on the branch in the status bar, or “Switch Branch…” in the menu File, lists the branches with the newest commits first, then those of the remote. Type to find one, or a new name to create it. “Create Branch From…”, “Rename Branch…” and “Delete Branch…” are in the panel that finds commands. A switch that would overwrite your changes doesn’t happen and names the files, and a branch with commits that aren’t merged is only deleted after a question.
- Deleting a branch never takes along another one whose name differs only in capital letters, and “Fetch” in a mirror keeps the branches that only you have.
- “Fetch” in the menu beside Commit, and in the panel that finds commands, gets the commits of the remotes without changing your files. With the new setting “Fetch Automatically”, Miso Text also does that when you come back to its window, at most every five minutes. It is off at first, and skips repositories whose own settings run programs for it. A branch that is gone from the remote stays in the list until you choose “Fetch” yourself, as it can be all that is left of its commits.
- Stash changes: “Stash Changes…”, in the menu beside Commit and in the panel that finds commands, puts all changes and new files away, with a message if you like. “Source Control” then lists the “Stashes” under the commits. A click unfolds the files of one, and its menu has Apply, Pop and “Delete Stash…”, which asks first. Nothing is written over, also not edits in files that Git was told to take for unchanged, and a stash stays when it can’t be brought back whole.
- Switching branches never changes the files in a submodule. With the Git setting `submodule.recurse`, Git would write over your edits there. A stash with another commit of a submodule comes back too.
- In questions before something is discarded or deleted, Return now presses “Cancel”, which is the blue button. Before, it did nothing.
- The tab with the changes of a file in a commit or stash keeps the name of the file readable when it gets narrow. The commit goes first.
- Where the sidebar is too narrow for the name of a tab, the tabs over it are only symbols.
- Fixed: an image that is damaged after its first bytes stayed an empty page. Now it says “Damaged Image”.

## 0.5.0 · 2026-12-31

- The tabs over the sidebar have names beside their symbols: “Files” and “Search”. When the sidebar is too narrow for both, they scroll and fade out where they go on. A sidebar at the left no longer gets narrower than it is at first.
- The sidebar turns around smoothly when you open or close it again on the way, and the line at its edge moves out of the window with it.
- In the sidebar, the row for the name of a new file or folder opens between the others and closes again if you give it up. Once you press Return, it glides to its place among the other files.
- The menus of the path over a file look exactly like the Mac’s own, open exactly where macOS opens the menu of a button, and close faster.
- The glass of buttons, bars and panels has a brighter edge of light, as the glass of macOS does. In a window that isn’t active it is flat, without that light and without a shadow.
- The round buttons “Match Case” and “Match Whole Word” in the find bar and in the search of the sidebar are larger and easier to hit. The number of matches keeps its place while you go from one to the next.
- The row to replace in the find bar opens and closes smoothly. The panel that finds files and commands grows and shrinks with what the search finds, and fades out when it closes.
- In the settings, rows make room and close up smoothly: when you add or remove a shortcut, when a file has a problem, and when the text under a setting changes its length. When you remove a project from the recent ones in an empty window, the others close the gap in the same way.
- The buttons in the title bar, and those for a shortcut in the settings, light up or show the moment the pointer comes to them, and no longer linger when it leaves.
- In context menus, a shortcut of several presses, such as ⌘K ⌘S, is gray at the right edge like all others.
- VoiceOver says “Expand” and “Collapse” for the arrows of folders in the sidebar.
- Fixed: Miso Text could quit unexpectedly when Git answered which files changed.
- Fixed: showing the branch of a project could contact its remote when commits were missing, with an SSH command that the repository itself names. Now only a pull does that.
- Fixed: when you opened a result of Find in Project while Go to Definition was still looking for a name, the definition could open over the result. Now you stay at the result.
- Fixed: when a search of the project ended with an error while files changed, it could start again by itself and end the same way. Now it waits until you press Return.
- Fixed: when you clicked a file in the sidebar while it still scrolled to the row for a new name, the file below it was selected and nothing opened.
- Fixed: a double-click, or Option with an arrow or Delete, took words of Arabic, Hebrew, Hindi and other languages together with the punctuation between them, and signs such as ™ and № with the word beside them. Now they end where the word does, as in other Mac apps.
- Fixed: when many files were open, a gap stayed between their tabs and the sidebar, and a darker rectangle lay over the tabs where they went on past an end. Now they reach up to the sidebar and fade out themselves.
- Fixed: the tabs in the title bar didn’t scroll while the pointer was between two of them or in the gap around them. Now everything scrolls wherever the pointer is over it, also right at the edge of the sidebar.
- Fixed: at the end of a file or of the files in the sidebar, the round corner of the window cut off the scroll bar. Now it stops just before it.
- Fixed: an image could turn empty for a moment when you zoomed in or made the window much larger. Now it stays there until it is sharper.
- Fixed: letters that hang below the line, such as g, p and y, lost their lowest edge in many small labels and titles.
- Fixed: when something new came into a window that had been still, such as a changed file, what should have glided to its new place jumped there at once.

## 0.4.0 · 2026-12-31

- The settings have Back and Forward beside the name of the page, as in the Finder, also with Command-[ and Command-]. Back comes to the page as it was scrolled, and during a search it skips the pages without a match. Pages that the arrow keys only pass on the way aren't remembered, and closing the window forgets where it was.
- The page “Appearance” of the settings has a new tile: a circle that is half filled, on violet, in the look of the tiles of the other pages.
- The tabs of your files in the title bar are in Liquid Glass: one capsule after Back and Forward, as tall as the buttons there, with the file you see in glass and its icon and name in the middle. Its close button is before the name, as on the Mac. A tab has a greatest width and the capsule is only as wide as its tabs, so one file no longer stretches over the whole title bar, and the empty rest of it moves the window and zooms it with a double click. Once the files fill the title bar they share it, without files there is none, and many files scroll, with the one you see always in sight.
- Tabs glide when they come and go: a new one grows in its place and the others make room, and one that closes narrows while its neighbors close the gap. Whatever you do in the middle, also while you drag a tab or resize the window, they go on from where they are and never overlap. The capsule grows and shrinks along with them.
- The name and the icon of a selected row are as bright as in a menu. What Git ignores stays fainter.
- Fixed: when you double-clicked the title bar or chose Zoom, the window grew with an empty edge. Now what is in it grows along, as in other Mac apps.
- Fixed: with the sidebar closed, the text didn’t follow the edge of the window while you resized it, and a wider window stayed empty beside it.
- Back and forward buttons at the left of the title bar go through the files and places where you were, with the caret where you left it. Control-Minus and Control-Shift-Minus still do the same.
- Back and forward also remember jumps within a file: a click more than ten lines away, a match, a change or a definition far away, and the start or the end of the text. The caret and the view come back as they were. Moving with the arrows, by pages or by typing adds nothing.
- “Check for Updates” is a button on the page “Updates” of the settings too, beside the version. The answer shows there, and once a new version is ready, the button restarts Miso Text.
- Fixed: the results of the search in the sidebar flickered whenever you turned “Match Case” or “Match Whole Word” on or off, or typed on. The old results stay now until the new ones are there, and change once. The chosen match, the scroll position and closed files stay as they are. A slow search shows what it has found after a moment, as before.
- The cross that closes a tab is bolder.
- The bars over a file turn solid while the pointer is on them, as in other Mac apps, also before the text scrolled under them. They stay so while you go over the tabs and the path.
- Fixed: the previous match could end up behind the find bar. In a narrow window the bar leaves out the number of matches, so that there is room to type.
- “Record Shortcut” in the keys of the settings is a little larger and easier to read.
- Fixed: going from “Keyboard Shortcuts” to another page of the settings left the keys of its fields, such as “⌘N” and “Record Shortcut”, fading over the new page. A page that another one replaces is gone at once, all of it.
- In the settings, “Font Size” and “Auto Save Delay” show their unit right after the number, “12 pt” and “1 s”, and the unit moves along as you type or step. It is not part of the text: a click on it puts the caret after the number, and a copy has the number alone.

## 0.3.0 · 2026-12-29

- Settings, Updates, has an “Update Channel”: “Stable” brings finished versions, as before, and “Snapshot” the newest work, up to once an hour. Whoever goes back to Stable keeps the snapshot until a newer stable version is out.
- Fixed: a second click on a folder soon after the first did nothing. Every click on a folder opens or closes it now, however quick.
- Miso Text opens again as you left it, after an update and after every quit: the project, the tabs, where you were in each file, the open folders, the sidebar and the terminal.
- Find words in all files of a project: “Find in Project…” in the Edit menu, or Shift-Command-F. Results come while you type, grouped by file, and an arrow key, Return or a click shows one in its file. What you haven’t saved yet counts too.
- The sidebar has tabs for its files and for the search. Shift-Command-E goes back to the files.
- Lines that differ from the last commit have a mark beside their numbers: green for new ones, blue for changed ones, and red where lines are gone. The marks follow while you type.
- A click on such a mark shows the lines of the last commit, and “Revert” puts them back. Undo works for that too. Option-F5 goes to the next change, and Shift-Option-F5 to the one before. Both are in the Go menu.
- The sidebar shows what differs from the last commit: new files are green with a U, changed ones orange with an M, renamed ones have an R, and those in conflict are red. A folder has a dot when something in it changed.
- Fixed: icons were up to a pixel off the middle of their buttons. All of them are in the exact middle now.
- Fixed: shortcuts in the command palette sat higher than the names beside them.
- The menu of a file or a folder in the sidebar has much more: Cut, Copy, Paste and Duplicate, Open in Default App, Open in Terminal, Find in Folder, Copy Name, and Expand and Collapse. The commands are also in the command palette and in the menu bar.
- Copy and paste files within a project, and from and to the Finder. Command-X, C, V and D work while the sidebar has the keyboard. A copy never replaces anything: it gets a free name, such as “name copy”.
- A large folder is copied while you go on working. The status bar says so, and a click there stops it and leaves nothing half copied.
- “Undo in Explorer” also takes back what was pasted, duplicated or moved.
- Control-J and Control-K move down and up in the command palette, in lists with a search and in menus, like Control-N and Control-P.
- A click on the counts beside the branch pulls the new commits. “Pull Changes” is also in the File menu and in the command palette.
- Fixed: what tells about a name or where it is used opened too far above that name.
- Files in the sidebar go on under the project’s name and the folders that stay in view, and are blurred there.
- Fixed: closing a folder near the end of a list that was scrolled to its end made everything jump when the folder had closed. Now the list comes down with it.
- The arrows and the close button of the find bar, and the close button of a tab, are a little heavier.
- The text of a file, and a picture, goes on under the tabs and the path and is blurred there, as in Miso Code.

## 0.2.1 · 2026-12-29

- Updates arrive also where many people share one internet connection.

## 0.2.0 · 2026-12-29

The first release. Miso Text is a small and fast code editor for the Mac.

- Open a folder, and find any file or command from the keyboard.
- Tabs, folding, sticky headers, go to definition and a terminal.
- The keys of Vim, if you turn them on.
- Miso Text brings itself up to date. You can turn that off in the settings.
