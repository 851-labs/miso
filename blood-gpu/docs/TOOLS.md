# Tools for looking and measuring

`./b help` lists every command.

```sh
./b check                    # type-check everything, with the tests and as an app is built
./b test pkg/disk            # the tests of a package, a folder or a file; without a path all of them
./b crash-trials             # end the servers of the apps, and file jobs of the File Explorer, in the middle, and look for losses
./b lint                     # what the compiler advises
./b map apps/git --deps      # what is in a package, and who uses whom
./b show git.State --callers # one name: its code, and who calls it
./b build git.main           # build an app and don't start it
./b pixelbook [section] [flags]  # build and open Pixelbook
./b pixelbook changes --bench  # replay an interaction and print a report as JSON
./b pictures [name ...]       # compare sections and Miso Code with the approved pictures
./b review [section ...]      # capture sections of Pixelbook in every look, into build/review/sheet.png
./b file-explorer [FOLDER]    # the File Explorer, on your own files, where nothing is deleted. --samples for made-up ones
./b build-app                # Miso, with Claude Code, Codex and OpenCode. --samples for made-up chats
./b git                      # Miso Git. For now its repository is made up
./b pack file-explorer        # build an app into build/file-explorer.miso-app, a file that Miso Multiplexer installs
./b drive start code FOLDER   # run an app without a window and drive it from the command line, see below
./b hot [flags]              # open Pixelbook and load every saved change into it
python3 scripts/measure.py   # time clean and incremental builds, about a minute
./b headers                  # write the headers that the engine's C and Metal share with its Blood
./b sanitize [asan|ubsan|tsan] [path ...]  # memory errors, undefined behavior and data races in our C
./b style                    # the rules for our code and these documents: `scripts/style.py` lists them
```

`./b test pkg/disk --tag real-watch` runs the tests that hear of changes from macOS itself, and so does `apps/file-explorer/server/browser`. `./b test` leaves them out, because macOS loses changes for every program while many watches are opened. All other tests use `disk.Watching(.Looks)`, which looks by itself.

`./b test` runs all tests as groups side by side, see `scripts/test_all.py`. Each group has a store of its own, so its first run compiles everything. After a change, test what you touched and leave this for the end.

`./b test pkg/disk` tests a package, a folder or a file by its path. A bare word such as `disk` would mean any function with that name, so `./b test` refuses one that is a package’s folder.

`./b sanitize` runs the tests of each folder with C in it under each sanitizer, one after the other. Of the engine it runs the test files that build small Mac programs, and checks those programs. Run it with the folder or the test file after a change to its C, and as a whole before a release. A failure leaves its whole output in `build`. Tests on virtual time can’t run this way, and it says how many.

`./b style` checks the rules at the start of `scripts/style.py`: long lines, open names, who uses whom, whether what these documents name exists, and more. It fails when a package breaks one more often than `scripts/style-allowance.json` lets it. After a cleanup, `./b style --shrink` lowers the allowance. Never raise it by hand. Before that, `scripts/style_tests.py` checks the checker, on a small workspace with one offence for each rule. A new rule gets its example there. The engine in `pkg/ui` and `pkg/abi` follows upstream, so most rules leave it out.

## Apps for Miso Multiplexer

Miso Multiplexer is a window whose tabs and panes are other apps: `./b multiplexer`. An app for it is one file, `NAME.miso-app`. `apps/NAME/miso.json` describes it: its id, name and version, the SF Symbol that stands for it, what it says of itself and needs, and the files for each kind of machine. `./b pack NAME` builds the app and packs it. `apps/multiplexer/installed/format.blood` has the format and its limits.

```sh
./b pack file-explorer
build/multiplexer install --apps /tmp/apps build/file-explorer.miso-app
build/multiplexer list --apps /tmp/apps
build/multiplexer remove --apps /tmp/apps file-explorer
```

`install` checks the whole file and prints what it says of itself with its SHA-256. Nobody signs these files yet. `--apps` names a folder for a trial: without it the apps go to `Library/Application Support/Miso Apps` in the home of whoever runs it. A command ends with 1 when something didn’t work and with 2 when it wasn’t understood. `build/multiplexer pack DESCRIPTION.json OUT` packs any other program.

### Show a change to the person who asked for it

```sh
./b preview code --says "The headers of functions stay in sight"   # your version, beside the installed one
./b install code                                                   # once it is approved and on main
```

`./b preview` builds the app from your checkout and brings it into the Miso Multiplexer that is open. It comes in a tab behind the one that shows, with a dot, so it takes neither the keyboard nor the window. The installed app stays as it is. `--says` is one line on what to look at: the list of apps shows it, and VoiceOver reads it with the tab. Without it that is the last commit. Run it again after a change, and the pane asks whether to reload.

- Each branch has its own preview of an app. `--name` gives it another name, for two at once. `build/multiplexer list` shows them, and `build/multiplexer remove preview/NAME` takes one away. After a week the next preview does.
- It is the real app, with the person’s own settings and files. When a change could damage those, or needs an example, name a trial after `--`, as in `./b preview code -- --data /tmp/trial /tmp/project`. A pane takes only words without a `|`.
- A change of the kit shows in `./b preview pixelbook`. One of the multiplexer itself can’t be in a pane: `./b preview multiplexer` opens a second window with tabs of its own, which does come to the front.
- `./b install` puts an app into the multiplexer for good. Raise the version in its `miso.json` first, or a pane that is open doesn’t notice.

## Miso.app and Miso Multiplexer.app

```sh
./b signing                 # once for each Mac, before the first install
./b app                     # build/Miso Multiplexer.app and build/Miso.app
./b app build-app           # only Miso.app. The other one is multiplexer
./b app --install           # and into Applications
```

Miso.app is `apps/build-app`, with its server beside it. As a pane of the multiplexer it has the same chats and the same server. The version comes from its `miso.json`, and that of the multiplexer from `apps/multiplexer/VERSION`. Neither is ready to be given to others: that takes a Developer ID and Apple’s notarization, which nothing here does yet. One that is open keeps running as it was until it is opened again. What they keep is outside of them and stays, in `Library/Application Support`: the layout of the multiplexer in `Miso`, its apps and previews in `Miso Apps`, and the chats in `Miso Build`. The first name is older than that of the app.

An older Miso.app, with another bundle identifier, had its chats in `Miso Agents`. Nothing here reads or replaces either, so `--install` refuses while that app is in Applications.

macOS remembers which folders an app may open by who signed it. The apps are signed with the certificate of our Apple developer team, `C4M7D4G7LG`, if this Mac has it, and macOS knows them by the team. On any other Mac `./b signing` makes a self-signed certificate, “Miso Local Development”, in the login keychain, so every later build counts as the same app there. It adds no trust, and only `codesign` may use the key. Run again, it changes nothing. Without the certificate `./b app` still builds, with a warning, and `./b app --install` refuses. Don’t delete it: a new one is a new app to macOS, which then asks for everything once more.

The apps in the panes need no such signature. The multiplexer starts them, so macOS holds it responsible for what they open. One that is started from a terminal counts as the terminal.

## Miso on Linux

`sh apps/build-app/linux/install.sh`, run on Linux, builds Miso, puts it into `/opt/miso` and makes launchers for it and for its made-up chats. Run it again after a change. It says what is missing, and `pkg/ui/README.md` names the packages. Only this app is there on Linux so far, and `./b` itself still expects a Mac. What the host does differently is under “Linux” in `docs/ENGINE.md`.

## Flags

A section can follow without `--page`.

| Flag | What it does |
| --- | --- |
| `--page NAME`, `--light`, `--dark` | where to start |
| `--theme NAME` | the theme to start with: `mac`, `grid` or `clay` |
| `--hud` | show the frame HUD; ⌃⌘P toggles it |
| `--script FILE` | replay events, then quit |
| `--shot NAME` | capture the page at rest, then quit |
| `--out FOLDER` | where captures go; `build/shots` without it |
| `--list` | print the sections |
| `--slow`, `--calm` | slow motion, and Reduce Motion for this window |
| `--bench` | replay a script, print a report, then quit |
| `--headless` | no window: see [Without a window](#without-a-window). It goes with `--script`, `--shot` and `--bench` |
| `--size WxH`, `--scale 1` or `2` | the window of `--headless`, in points, and how many pixels a point has |
| `--listen NAME` | take requests from `./b drive` under this name, only with `--headless` |
| `--pictures [name ...]`, `--approve` | compare with the approved pictures, or replace them; `./b pictures` runs Pixelbook and Miso Code |
| `--wide N` | Pixelbook: how wide the window opens, 820 at least and 1240 without it |

`--light` and `--dark` hold that look. Without them the gallery follows the Mac.

`--bench`, `--script` and `--shot` open the window behind the others and leave the keyboard and the front app alone (`MISO_BACKGROUND=1`). The window still looks active, Keyboard Navigation is on, and a double click has 0.5 s. Captures need the Screen Recording permission for the terminal. A window that nobody can see draws no frames, except with `MISO_BACKGROUND=1`. `MISO_BACKGROUND=rest` opens one behind the others that rests as usual.

## Without a window

For agents, and for everybody who wants to try an app without giving up the screen. The app has its normal state and its real files, but no window, no Dock icon and no menu bar. It needs no permission. Give Miso Code a folder that you made for this: it saves for real.

```sh
./b drive start code /Projects/lamp --light   # builds, starts, waits until it rests, prints the name: code-1
./b drive tree                                # what a screen reader finds
./b drive do 'press README.md' 'key cmd+down' 'type Hello ' 'key cmd+s'
./b drive shot lamp.png
./b drive stop
```

`start` takes `agents`, `code`, `file-explorer`, `git`, or `pixelbook`, the app's own flags and `--name NAME`. The other commands mean the only app of this checkout, or the one after `--name`. `list` shows all, and `logs` prints what an app wrote to the terminal, also after its end. `stop --all` ends those that `start` started from this checkout. An app that nobody asks for anything ends after 30 minutes. Miso Code keeps its recent projects in a folder of its own that goes with `stop`, unless `--data` names one. The File Explorer has made-up files here, unless you give it real ones with `--home FOLDER --data FOLDER`, or with `--own --home FOLDER` to try a home as if it were your own: `./b drive box FOLDER` makes them, and the app refuses every folder that isn’t from there, is outside the temporary folders, or has to do with a real home. Miso Git shows a real repository with `--repo FOLDER`, which has to be in such a home: git uses the `.gitconfig` there.

The tree has a line for each control. Groups that say nothing are left out, and long texts are cut without `--full`.

```
window main 1240x820
#7 group "Explorer" 992,0 248x820
  #10 list "Files" 992,78 248x742
    #11 list item "src" = "level 1" (collapsed) 992,82 248x24
#17 splitter "Resize sidebar" = "248" 988,0 8x820
```

That is the number, the role, the name, `=` the value, `hint` and the help, the states, the place from the top left and the size in points. `press #11` or `press src` clicks its middle. A number stays with its control while that is there and isn't given to another one, so ask for the tree again after the view changed. What is typed into a password field is only `hidden`. `tree --json` has the same with whole texts.

`do` takes the actions of [replays](#replays) without a time. It answers once everything rests, and stops at the first line that fails: no control has that name (it gives the nearest ones), it is disabled or scrolled away, nothing has the keyboard, or a dialog is in the way. If something never stops moving, it says so after 3 s. `wait` waits for up to 10 s, also for files that are still being read.

Menus, alerts and file dialogs of macOS don't open. The tree shows what they would, at the top. `do 'pick 2'` takes an item or button by its number, or fills a submenu that says `(opens)`, `pick 0` closes it, and `do 'choose /Projects/lamp'` answers a file dialog, or the photo picker with an image. `side press Accounts` works in the window that the tree calls `beside`.

What it can't show or do: the title bar, the menu bar and its shortcuts that macOS handles itself, input methods, dragging files in, and VoiceOver. The clipboard is the app's own and starts empty. Pictures don't have what macOS draws. Links and Reveal in Finder do nothing, and Pixelbook's Benchmarks page needs a window. What Miso Code deletes goes to `trash` in its `--data` folder and not to the person's Trash. Undo brings it back while the app runs. After that the folder is gone, unless `--data` named it.

The app listens on a socket in `miso-drive` in the person's folder for temporary files, which nobody else can open. `pkg/replay/drive.blood` has the requests. A bench without a window doesn’t wait for pictures, unless its script has a `shot`: like in a window, they come some frames later. Everything else without a window waits, so captures are complete. In the report of `--headless --bench`, `present` includes the wait for the GPU, a timer makes the gaps, and nothing was shown. Compare its CPU times only with those of other headless runs.

## Pictures

`./b pictures` draws every section of Pixelbook and a few windows of Miso Code, light and dark, and compares them with `pictures/`. It needs no window and no permission, and takes seconds. The clock moves by the same step in every frame, so the same code gives the same pixels. For what changed it writes the approved picture, the new one and the changed pixels in red side by side to `build/pictures/NAME.diff.png`, and fails. What has no approved picture yet is only listed, with its picture in `build/pictures`. Look at them, then run it with `--approve`. Names limit both to those sections and stories. `build/pixelbook --headless --pictures --size 580x4600` draws the sections as wide as a window of 820 shows them, to look at and not to approve. A story outside the main ones, like `markdown`, is drawn when it is named.

The accent color is always blue. What macOS draws isn't in them: menus and the title bar. For those, use `./b review`.

## HUD

Each bar is the time since the last frame, up to 120 of them. The lines are one and two refreshes. Orange missed one refresh, red missed more. Green is the CPU time of the frame itself.

The table is the time from frame to frame, our CPU work and the GPU's. A frame is late when it comes more than a refresh after the last one while something moves or while events stream in, as in a scroll or a drag. After a pause, it's late when it answers its event later than a refresh. A pause of the hand isn't a gap.

When the HUD is off, the hooks in the engine are one branch each.

## Replays

One line is a time in seconds and an action. The start of `pkg/replay/script.blood` lists them. `press Send` clicks what VoiceOver calls "Send", so a replay survives a new layout. `side press Accounts` does it in the window beside the main one, and `side shot NAME` captures that window. `shot NAME` stops the app's clock while it captures, which gives sharp pictures from the middle of an animation. It captures twice and keeps the second picture, because macOS brings a covered window up to date only when somebody looks at it. `scripts/shot.sh` does the same.

`--bench` plays the script of its section in the `bench` folder of the app. Pixelbook scrolls through its whole page when no section is named. The script stops after 14 s, also when it still waits for a page to settle. The report then says `cut_short`. With the rest around it, a bench window is gone after about 20 s.

## Report

Everything is in milliseconds. `with_a_gap` in `frames` says how many frames had one to follow. If it's 0, nothing moved and nothing was measured. `frames_with_too_much_work` counts frames whose CPU work alone took longer than a refresh. If gaps come without those, look at the GPU time or at what else the Mac is doing. `idle.frames` must be 0, also where a caret blinks: that sends the last frame again and isn't counted. Gaps count as over 8.3 or 16.7 ms when they are over by more than 1 ms. `gaps_timed_by` says how gaps were timed. `display` is when a frame was shown. macOS doesn't tell for a window that others cover, so `submission` is when the frame was handed over. That includes the app's own delays but not the window server's. A busy Mac causes gaps of its own: repeat a run before believing one.

## Review

A section that crashes or never opens doesn't stop the others. The sheet and the last lines name what is missing, and the command fails.

## Hot reload

A change takes about 2.5 s to show on a busy M-series Mac. The window, the page and its state stay. When `State` changes shape, only the page and theme stay. Changes to C code, to the fields of `Kept` in `pkg/replay/hot.blood` or to packages' settings need a restart. A change that doesn't compile prints the error and leaves the window as it was.

## Build times

`scripts/measure.py` times clean builds and builds after an edit. A busy Mac doubles them, so compare runs with a similar load.
