# Changelog of Miso Blocks

It has no release yet.

## Unreleased

- The sidebar of the File Explorer turns around smoothly when you open or close it again on the way, and glides back to its width when you double-click its edge.
- Miso Blocks is now one small window that says “Hello, world”. The tabs and panes, the terminal, Git and the File Explorer are gone. What they kept on your Mac stays there, unused.
- In Git, the numbers at the end of a pane’s title don’t jitter while you go through its rows, because all digits are equally wide.
- In the table of the File Explorer, the digits of sizes stand exactly under each other.
- In context menus, a shortcut of several presses, such as ⌘K ⌘S, is gray at the right edge like all others, and no longer right behind the name.
- Fixed: while the previews and icons of the File Explorer changed their size, as when you make a pane wider, each new size began with the plain icon of the kind of file. Now the last picture stays, and gets sharp once the size rests.
- Fixed: in the File Explorer, the menu of a file sometimes opened far from the pointer, when it had to wait for the apps that can open the file.
- The menus of buttons in the File Explorer open exactly where macOS opens them, and over the button when there is no room under it.
- In the File Explorer, VoiceOver says “Expand” and “Collapse” for the arrows of folders and groups, and “selected” for the tags that a file has.
- In a window that isn’t active, glass is flat, as in macOS: the light along its edges and its shadow are gone.
- When a pane gets narrower, the columns of the File Explorer scroll along: the last one, or the preview, stays wholly in sight, as in the Finder.
- Fixed: in a narrow pane of the File Explorer, the choice between “This Mac” and the folder to search in went on under “Save”. Now it stays in its room, and a long name ends in “…”.
- The glass of buttons, bars and panels has a brighter edge of light, as the glass of macOS does, and large glass takes in the colors around it as far as its size says.
- Panes glide to their new places when you zoom one or show all again, move a divider with a key or make all panes the same size. Do it again on the way and they turn around from where they are.
- When the command log of Git hides, its lines stay in it until its room is gone. Before, an empty box got smaller.
- The arrow over a sorted list in the File Explorer turns when you reverse the order, and fades from one column to the next.
- The panel for tags in the File Explorer grows and shrinks smoothly with what you type, and it closes faster, as the other panels and menus that Miso draws do.
- Fixed: when something new came into a window that had been still, such as an answer or a changed file, what should have glided to its new place jumped there at once.
- Fixed: when several terminals opened at once for the very first time, some of them ended at once as “stopped unexpectedly”.
- Fixed: when you quit or closed a terminal that had been quiet for a second or more, it could ask whether to end “bash” or another shell, although nothing ran in it.
- Fixed: the first terminals after a start stayed empty for up to seven seconds, and who quit meanwhile was asked about programs that didn’t run. Now the shell is there at once.
- Fixed: letters that hang below the line, such as g, p and y, lost their lowest edge in many small labels and titles. Now they are whole.
- Folders in the list of the File Explorer, and its groups, slide open and closed with the files below them.
- Tabs glide when they come and go: a new one grows in its place and the others make room, and one that closes narrows while its neighbors close the gap. Whatever you do in the middle, also while you drag a tab or resize the window, they go on from where they are and never overlap.
- The name and the icon of a selected row are as bright as in a menu. What Git ignores stays fainter.
- Files fold and open by a glide in Git changes, and so do unchanged lines.
- Fixed: when you double-clicked the title bar or chose Zoom, the window grew with an empty edge. Now what is in it grows along, as in other Mac apps.
- Fixed: panes could lag behind the edge of the window while you resized it, which left an empty part beside them.
- Fixed: holding Option while you make a column of the File Explorer wider did nothing. All columns get the same width now.
- In a theme with square or very round corners, the panes and the small labels of Git have them too.
- Fixed: icons were up to a pixel off the middle of their buttons. All of them are in the exact middle now.
- Fixed: shortcuts in the command palette sat higher than the names beside them.
- Fixed: closing a folder near the end of a list that was scrolled to its end made everything jump when the folder had closed. Now the list comes down with it.
- The arrows and the close button of the find bar, and the close button of a tab, are a little heavier.
- In a narrow pane the find bar of the terminal leaves out the number of matches, so that there is room to type.
- Control-J and Control-K move down and up in the command palette, in lists with a search and in menus, like Control-N and Control-P.
- The terminal, Git and the File Explorer are inside, as plugins. They come and are updated with Miso Blocks and have no windows of their own, and nothing is installed from files any more. A pane that had Miso Code or Miso Text offers the plugins.
- The rows of a terminal go on under its tabs and are blurred there.
- The cross that closes a tab and the plus for a new one are bolder.
- Fixed: tabs that go on past an end of their row fade into whatever is behind them, instead of under a strip of one color.
- In the File Explorer, what is wrong with a name fades in and out while you type it.
- Fixed: a double-click, or Option with an arrow or Delete, took words of Arabic, Hebrew, Hindi and other languages together with the punctuation between them, and signs such as ™ and № with the word beside them. Now they end where the word does, as in other Mac apps.
