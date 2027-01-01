# Changelog of Miso Text

## Unreleased

- Fixed: when you opened a result of Find in Project while Go to Definition was still looking for a name, the definition could open over the result, or that of another name. Now you stay at the result.
- The tabs over the sidebar have names beside their symbols: “Files” and “Search”. When the sidebar is too narrow for both, they scroll, and fade out into what is behind them with an arrow where they go on. A sidebar at the left no longer gets narrower than it is at first, so that a whole name fits beside the buttons of the window.
- Fixed: when many files were open, a gap stayed between their tabs in the title bar and the sidebar. Now the tabs reach as close to the sidebar, or to its button while it is closed, as to Back and Forward at the other end. Over and under them the title bar still moves the window.
- Fixed: at the end of a file or of the files in the sidebar, the scroll bar went into the round corner of the window, which cut it off. Now it stops just before it, as in other Mac apps. In the sidebar of the settings its thumb goes all the way down at the end.
- Fixed: the tabs in the title bar didn’t scroll while the pointer was on the line between two tabs or in the gap around it. Now they scroll wherever the pointer is over them, and so does the sidebar right at its edge, and the text over its scrollers in both directions.
- The sidebar turns around smoothly when you open or close it again on the way. The line at its edge moves out of the window with it.
- The number of matches in the find bar keeps its place while you go from one to the next, because all digits are equally wide.
- In context menus, a shortcut of several presses, such as ⌘K ⌘S, is gray at the right edge like all others, and no longer right behind the name.
- Fixed: an image could turn empty for a moment when you zoomed in or made the window much larger. Now it stays there until it is sharper.
- The menu of the first folder in the path over a file opens exactly where macOS opens the menu of a button, and over it when there is no room below.
- VoiceOver says “Expand” and “Collapse” for the arrows of folders in the sidebar.
- In a window that isn’t active, glass is flat, as in macOS: the light along its edges and its shadow are gone.
- When you remove a project from the recent ones in an empty window, it fades while the others close the gap, and what is around the list glides along. The note about a folder that couldn’t be opened makes room for itself smoothly too.
- In “Keyboard Shortcuts”, the rows below make way smoothly for a shortcut that you add, which shows once there is room for it, and one that you remove closes up. While you search, the panel around the rows follows what is found.
- The menus of the path over a file look exactly like the Mac’s own: names, icons, check marks, arrows, lines and shortcuts are in the same places, in the same grays, and the shadow is as strong.
- The glass of buttons, bars and panels has a brighter edge of light, as the glass of macOS does, and large glass takes in the colors around it as far as its size says.
- When you scroll the tabs over the sidebar, the fade and the arrow at an end come and go with the scrolling, and not in one step.
- Fixed: when something new came into a window that had been still, such as an answer or a changed file, what should have glided to its new place jumped there at once.
- Fixed: letters that hang below the line, such as g, p and y, lost their lowest edge in many small labels and titles. Now they are whole.
- The row to replace in the find bar opens and closes smoothly, with its arrow turning along.
- Fixed: where the tabs in the title bar went on past an end, a darker rectangle lay over them and stuck out of the round ends. Now the tabs themselves fade out there.
- “Match Case” and “Match Whole Word” fade in and out when you turn them on or off, in the find bar and in the search of the sidebar.
- The round buttons “Match Case” and “Match Whole Word” in the find bar and in the search of the sidebar are larger, the same size as the arrows of the find bar, and easier to hit.
- In the sidebar, the row for the name of a new file or folder opens between the others and closes again if you give it up. Once you press Return, it glides to its place among the other files. What is wrong with a name fades in and out, and so does the spinner of a folder that takes long to read.
- The red edge around a name that a file can’t have fades in and out while you rename it.
- The panel that finds files and commands fades out when it closes, and grows and shrinks smoothly with what the search finds.
- In the settings, the rows make room smoothly when a file has a problem and close up when it is solved, as they do when the text under a setting gets longer or shorter.
- The box in the settings that says what is wrong with a file keeps its round corners and its edge while it opens and closes.
- Fixed: Miso Text could quit unexpectedly when Git answered which files changed.
- The menus of the path over a file close faster, and so do the panels with a change or with several definitions.
- The buttons in the title bar light up the moment the pointer is on them, and go dark the moment it leaves.
- Fixed: when you clicked a file in the sidebar while it still scrolled to the row for a new name, the file below it was selected and nothing opened.
- Fixed: a double-click, or Option with an arrow or Delete, took words of Arabic, Hebrew, Hindi and other languages together with the punctuation between them, and signs such as ™ and № with the word beside them. Now they end where the word does, as in other Mac apps.
- Fixed: showing the branch of a project could contact its remote when commits were missing, with an SSH command that the repository itself names. Now only a pull does that.
- In the settings, the plus and the round button that clears a shortcut are there the moment the pointer or the keyboard comes to the row, and gone the moment it leaves.
- Fixed: when a search of the project ended with an error while files changed, it could start again by itself and end the same way. Now it waits until you press Return.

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
