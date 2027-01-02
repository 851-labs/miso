# Tools for looking and measuring

`./b help` lists every command.

```sh
./b check                    # type-check everything, with the tests and as an app is built
./b tree pkg                   # shared packages, by family
./b tree pkg/editor --deps     # local dependencies, with test imports separate
./b tree pkg/kit --users       # direct callers in the workspace, including tests
./b tree code --why editor      # one shortest import path from Miso Code to the editor
./b tree pkg/editor --impact    # direct and indirect callers, with test-only callers listed separately
./b tree pkg/settings --effects Settings.set  # the services a function needs and where layers provide them
./b tree text --effects SettingsWriter        # Text functions that ask for the writer
./b test pkg/fs/disk            # the tests of a package, a folder or a file; without a path all of them. --live, --all: see below
./b crash-trials             # end the servers and the apps in the middle of their work, and look for losses
./b lint                     # what the compiler advises
./b map apps/text --deps     # what is in a package, and who uses whom
./b show miso_text.client.State --callers # one name: its code, and who calls it
./b pkg fetch                # fetch the packages in package.lock
./b rewrite --pass ffi-links # preview changes to foreign library declarations
./b build miso_text.main     # build an app and don't start it
./b pixelbook [section] [flags]  # build and open Pixelbook
./b pixelbook changes --bench  # replay an interaction and print a report as JSON
./b pictures [name ...]       # compare sections and Miso Text with the approved pictures
./b review [section ...]      # capture sections of Pixelbook in every look, into build/review/sheet.png
./b dev code                 # Miso Code of this worktree beside the installed one, and again after every saved change. Also text, blocks
./b blocks                   # Miso Blocks, a small window that says hello
./b code                     # Miso Code, with Claude Code, Codex, OpenCode, Antigravity and Grok. --samples for made-up chats
./b drive start text FOLDER   # run an app without a window and drive it from the command line, see below
./b hot [flags]              # open Pixelbook and load every saved change into it
./b speed [code|text]        # how fast and how large the apps are, against the baseline, about a minute each
sh scripts/tool.sh measure   # time clean and incremental builds of Pixelbook
sh scripts/tool.sh measure --warm 5  # median and p95 time for common development commands
./b headers                  # write the headers that C and Metal share with Blood
./b sanitize [asan|ubsan|tsan] [path ...]  # memory errors, undefined behavior and data races in our C
./b tree text                # what each package of an app is, or of all apps without a name
./b check-push apps/text/client/editor/breadcrumbs  # check types, style and these tests together, as before a push
./b ship "Title"             # check your commits, and bring them to main as one pull request
./b style                    # the rules for our code and these documents: `tools/style/main.blood` lists them
```

Pass a filename or a folder to `./b tree`. A source file shows the package that owns it. For example, `./b tree apps/code/client/settings/window.blood --deps` shows the dependencies of the client. A folder also lists any nested packages.

For one package, `./b tree pkg/editor --impact` lists all local callers. For indirect callers, `via` names the first import on a shortest path. Follow that path with `./b tree code --why pkg/editor`. Each line names the package and its manifest. The target can also be a package name or a source file. Both commands use the nearest owning package and leave nested packages separate.

A production path takes priority even if a test takes a shortcut. Try `./b tree pkg/editor --why kit.testing` for a path used only by the editor’s tests. An app that imports the editor does not inherit its test helpers. These commands trace manifest imports. Use `./b show` for callers of a particular function.

For agent use, append `--json` to any of these queries. Start with one file.

```sh
./b tree pkg/settings/edit.blood --deps --json
./b tree pkg/settings/edit.blood --users --json
./b tree pkg/settings/edit.blood --impact --json
./b tree pkg/editor --why kit.testing --json
```

Each package link includes its name and workspace-relative manifest path. A direct dependency with no local manifest has an empty path. For direct queries, each entry in `packages` has an `owner` and separate `production` and `tests` lists. Impact reports give the owner and the same two lists of callers, including `direct` and `first_import`. A shortest path has `source`, `target`, `tests_only` and an ordered `path`. An empty path means unreachable. Duplicate names fail with both manifest paths.

Use `./b tree pkg/settings --effects Settings.set` to trace a function. It shows the declared services, the workspace layers that implement them and the `provide` sites for each layer. Each result includes a path and line number. To find functions and layers that need a service, use its name, as in `./b tree text --effects SettingsWriter`.

To see the services a layer provides and the ones it needs itself, run `./b tree pkg/settings --effects NativeSettingsFiles`. You can also ask about a bundle with `./b tree text --effects WindowServices`.

For a chain of layers, try `./b tree apps/text/server/project --effects MacFinder`. Under `Layer dependencies`, follow `MacFiles` through `NativeMacFiles` to `MacFilesCalls`. A named query follows the requirements of each possible implementation, showing each service once. Asking for a layer by name limits the first step to that implementation.

Each `provide` line marks the installation site. `[test]` means a test body, a file such as `settings_tests.blood`, a `tests` folder or a package under `pkg/testing`. `[source]` covers the rest, including simulations. The same layer can appear in both.

For source navigation, pass an absolute path inside the workspace or a path relative to `blood`. Add `--json` after `--effects` or its name, as in `./b tree pkg/settings --effects Settings.set --json`. Each entry in `nodes` has a kind, role, qualified name, path, one-based line, test flag, declared needs, provided services and installation sites. Paths are relative to `blood`. A service outside the index has an empty path and line zero. No match gives an empty list.

For example, `./b tree pkg/worker/ipc/connection.blood --effects std.os.Libc` finds `MacProcessStarter` and shows where it is installed. The path limits which functions and layers are searched for requirements. Providers and installation sites come from the whole workspace, including tests. Names match in full or by dotted suffix. This index reads source and expands local bundles, so it works during a rename. It cannot select the active layer for a running program or resolve providers from external libraries.

To see which candidate layers actually handled calls in a test, pass its full name from `./b test pkg/settings --list`.

```sh
./b tree pkg/settings --effects Settings.set --observe 'settings.settings in memory keep the file contract'
```

The example lists both settings implementations and observes four operations on `InMemorySettingsFiles`. The observation covers the entire test, including setup and other services on the same layers. It cannot tell which call came from `Settings.set`. Add `--json` for the test name in `target` and distinct calls in `observed`, each with a layer, operation, path and line.

This runs one ordinary test afresh on the native engine. It skips live and real-watch tests. The tool inserts literal markers in a temporary source copy and discards the copy and test output after reading the markers. No call arguments or return values are recorded. A missing marker is inconclusive, for instance if the test output was truncated. The extra compilation and markers make this unsuitable for timing tests.

For a running app, use `--observe-app code` or `--observe-app text`.

```sh
./b tree pkg/settings --effects Settings.set --observe-app code
./b tree pkg/settings --effects Settings.set --observe-app text --json
```

To send a message in Miso Code’s simulation, append `--scenario send`. It first runs a startup control, then opens a sample chat, types a fixed message, presses Return and quits. The same instrumented binary runs twice. The report requires a call to the simulated send method during the script and none in the control. Each run has a 30-second deadline.

```sh
./b tree apps/code/simulation --effects SimulatedChats --observe-app code --scenario send --json
```

The tool builds a temporary development copy of that app, starts it with `--samples --headless` in an isolated home, waits for the sample window to settle and quits. The fresh build can take a minute or more. The app gets no project, data folder or custom script. It traces the whole run and never attaches to an existing session.

In the JSON report, `installed` lists candidate layers whose `provide` bodies were entered in the app’s `main.blood`. The `observed` list records distinct operations that ran on candidate layers anywhere in the process. For a send, compare the `observed` operations with `startup_control`. An operation seen only during the script may still have another caller. The `not_observed` list gives instrumented operations with no marker. The `without_probes` list names layers where the tool found no operations to mark. An installed layer can receive no calls. For example, opening a sample can install the settings writer without writing any settings.

`./b test pkg/fs/disk --tag real-watch` runs the tests that get changes from macOS itself, and so does `apps/code/server/file_requests`. `./b test` leaves them out, because macOS loses changes for every program while many watches are opened. All other tests use `fs.disk.MacWatchCalls(.Polling)`, which looks by itself.

`./b test` leaves out the tests with `@tag("live")`, which use real files, processes, windows or clocks, see “Live tests” in [STRUCTURE.md](STRUCTURE.md). `./b test pkg/fs/disk --live` runs only those, and `--all` both. The check before a push runs live tests only for the folders in `scripts/live-before-push.txt`, whose code deletes, moves or overwrites a person’s files. All of them run before a stable release, and those of the app before a snapshot. So run the ones of what you changed by hand.

`./b test` runs all tests as groups side by side, see `tools/test_runner`. Each group has a store of its own, so its first run compiles everything. After a change, test what you touched and leave this for the end.

`./b test pkg/fs/disk` tests a package, a folder or a file by its path. A bare word such as `disk` would mean any function with that name, so `./b test` refuses one that is a package’s folder.

`./b test pkg/fs/disk` limits the selection by namespace. With `-k`, `--exact` or a function name, Blood selects the tests itself. `./b test pkg/fs/disk --callers` asks Blood for every reaching test, including callers it can omit in local scope. On a shared package this can take minutes.

Use `./b test tools/source --callers --list` to see the selection without running it. Blood shows each test’s depth and why it matched. A direct match has depth zero. `ForcedAll` marks a test included by requesting the full set of callers. Add `--json` for each test’s path and the count omitted.

A test that passed runs again only when something that it can reach has changed. “Tests that run again only after a change” in [STRUCTURE.md](STRUCTURE.md) says which tests can’t have that. Blood keeps the verdicts for the path of a checkout, so a new worktree has none. That is why tests run in test folders, see below. What does run in a worktree, such as live tests and builds of apps, is in Blood’s cache, `~/Library/Caches/miso-blood`: about 2 GB for each worktree, and at most 60 GB for all, then the oldest stores go. `BLOOD_CACHE_MAX_GB` sets another limit. Commands that start the compiler there delete the stores of worktrees that are gone.

A random test that fails prints `MISO_REPLAY=` and a token. Put that before `./b test` and the file of the test to repeat the same steps. Each replay runs in a private local copy of the current sources, including uncommitted changes. It leaves the worktree and other runs alone. Run `--update` separately to change snapshots in the worktree. See “Random steps” in [STRUCTURE.md](STRUCTURE.md).

`./b sanitize` runs the tests of each folder with C in it under each sanitizer, one after the other. Of the engine it runs the test files that build small Mac programs, and checks those programs. Run it with the folder or the test file after a change to its C, and as a whole before a release. A failure leaves its whole output in `build`. Tests on virtual time can’t run this way, and it says how many.

`./b style` checks the rules at the start of `tools/style/main.blood`: long lines, open names, who uses whom, whether what these documents name exists, and more. `--text` leaves out the few that need the compiler, and takes a second. It fails when a package breaks one more often than `scripts/style-allowance.json` lets it. After a cleanup, `./b style --shrink` lowers the allowance. Never raise it by hand. It keeps what the compiler said in `build/compiler-answers` until some code changes, so a second run takes a second or two. `./b test tools/style` checks the checker, on a small workspace with one offence for each rule. A new rule gets its example in `tools/style/bad_tests.blood`, and something close to it that is fine in `tools/style/good_tests.blood`. The engine in `pkg/upstream/ui` and `pkg/upstream/abi` follows upstream, so most rules leave it out.

## While you work on a part

`./b check PATH` uses a dedicated compiler slot for a single file or folder. Switch between packages freely. With explicit compiler options, the compiler chooses its usual slot unless you supply one. The full `./b check` still checks the workspace with and without tests.

For repeated edits in one checkout, use `MISO_IN_PLACE=1 ./b check pkg/settings` or `MISO_IN_PLACE=1 ./b test pkg/settings` to avoid the trip to a shared test folder. The first run may have to build dependencies. Leave the variable unset for the usual shared caches.

```sh
./b check                                          # after each change
./b test apps/text/client/sidebar/search           # a part, without a window
./b test apps/text/server/search --live            # its server, with real files
./b test apps/text/client/tests/search_tests.blood  # how it goes on in the whole window, once before you ship
```

The folders `tests` in `client` of an app have the tests in the whole window. One about a single place is beside that place, as in `apps/code/client/settings/tests`, and `client/tests` has the rest. They are apart because they cost more: before the first one runs, Blood builds the code of the whole window again, some seconds also for a single test, and nearly all of them run each time. So ask for a decision in a test without a window, beside the code, and keep one in the window for how it is wired. When such a test is slow, `--slowest 10` names it. It is mostly waiting: `TestWindow.skip_ms` lets time go by in large steps where no test looks at the motion.

## Test folders

In a checkout with several worktrees, `./b check`, `./b style`, `./b check-push` and ordinary tests don’t run in the worktree but in a few checkouts that all of them share, the test folders in `~/Library/Caches/miso-tests`. They stay where they are, so what one worktree has compiled and tested is there for the next, also for a new one. The check before a push uses them too. The program is `tools/test_folders`.

A run takes a snapshot of the worktree as it is, also with what isn’t committed but without what git ignores, and changes nothing in the worktree. Each invocation reserves its own Git reference on the runner. If the runner already has the exact snapshot and program, the reservation skips the transfer. Then it takes a free folder, the one that this worktree had last if it can, and gives it the files of the snapshot and no others. Output, paths and exit code are as if it ran in the worktree. The first line, on stderr, says where it runs. Control-C ends it there too.

Use `MISO_TEST_TIMING=1 ./b test PATH` to see where the time goes. The runner prints milliseconds on stderr for the snapshot, machine preparation, snapshot transfer, each wait for a folder, checkout, compiler setup and command. The command includes compilation and test execution. The total starts when `tools/test_folders` runs and includes connections and retries. The same setting works with `./b check` and `./b style`.

`snapshot already present` means the transfer was unnecessary. Blood reports reuse separately in its test summary. `executed=0 passed=1 cached=1` means one result came from the verdict cache. For a single ordinary test file the timing report also prints a local command. It runs the whole file from the current worktree, leaving out any name filter. Save the file first.

A machine takes one run for every 5 cores and 12 GB of memory. The tests of everything, of `apps`, `pkg` or `tools` as a whole, with `--callers`, or of more than four apps and packages wait until they have it alone. When all folders are busy, a run waits: warm that is shorter than to begin with nothing in the worktree. The stores of the test folders take at most 80 GB.

`./b test pkg/settings --list --all` lists ordinary and live tests in one shared query. Use `--list --live` for live tests alone. Listings execute no tests and can wait for a free folder.

With a path or a filter, `--all` runs once in the worktree. The selection can contain only ordinary tests, only live tests or both. An empty selection still fails. A bare `./b test --all` runs the ordinary groups in a test folder and the live groups in the worktree.

Live tests, `--tag`, `--update`, `./b style --shrink` and unrecognized Blood options stay in the worktree. `MISO_IN_PLACE=1 ./b test pkg/fs/disk` keeps ordinary tests there too. Replays always have their own copy.

**On another Mac.** With this setting the test folders of another Mac are used, in `~/miso-tests` there. `ssh` has to reach it without a question, and it needs git, a network and nothing of Miso: it gets the snapshot and the program, and installs Blood by itself. The setting is only in your checkout, for all its worktrees.

```sh
git config --local miso.testHost NAME
```

Each run uses a private SSH connection for preparation, any upload and the command. The runner closes it when the command ends. If interrupted, the connection expires after ten idle seconds. When a private socket is unavailable the commands use separate connections.

When it doesn’t answer within a few seconds or breaks off, a line says so and the run is here. If the initial SSH connection fails, subsequent runs use this Mac for 30 seconds before trying that host again. Changing the host takes effect immediately. When all its folders are busy, the run takes a free one on this Mac, or waits for the first on either. A run that needs the machine alone waits for the other Mac. Whatever stays in the worktree also stays on this Mac.

## Bringing work to main

Main takes only pull requests. `./b ship` makes one of the commits of your worktree, merges it as one commit, and puts the worktree on the new main. Without a title it takes the one of your only commit. `--no-merge` leaves the pull request open for somebody to look at. Every push is refused in which files are again as main had them before, because then a merge has thrown away the work of others. `--reverts` is for whoever means that.

Before each push, `.githooks/pre-push` runs the checks locally. Any command of `./b` tells Git where the hook is. The hook runs `./b style --text`, `./b check`, then `./b style` alongside the selected tests. They share a test folder and stop at the first failure.

The hook picks ordinary tests beside each changed file and in the adjacent `tests` folder. In `apps` and `tools`, if neither has ordinary tests, it tries each parent until it finds some. Under `pkg` it includes all those parents. Both searches stop at the first `package.blood` after including its folder.

`./b check-push --explain pkg/kit/controls/fields/find_bar.blood pkg/fs/private/private.blood` shows what each change selects and why, including any live tests. It accepts paths of deleted files too. It runs no checks. The hook combines those selections and runs each test once.

The hook checks both the old and new paths of a moved Blood file. Both count toward the limit of 40 changed paths. Above that limit the hook asks you to run the affected ordinary tests yourself before shipping. The live tests in `scripts/live-before-push.txt` still run when those folders change.

Main can move on while you work. Don’t rebase and don’t test again for that: `./b ship` first merges main into your worktree, so that it checks what main will be. Only a change of the same lines stops it, and then it says at once what to do. When main moves on during the checks, `./b ship` checks the types of main again after the merge, because git can’t see everything, such as a call of a function that somebody renamed. Whoever sees that main is broken corrects it at once.

## Tools of the repository

A tool is a package in `tools/`, in Blood, with `main.blood`. `sh scripts/tool.sh NAME` builds it when this Mac has no program of the same code yet, and runs it. All checkouts with the same cache share the programs, so a test folder that gets the files of another worktree builds none again. `tools/common` provides access to files, processes and the environment. Use `tools/source` to read source text and report problems without any system capabilities.

### A made-up model

`sh scripts/tool.sh model_server` is a model on this Mac for the real harnesses, without an account and without cost. It prints its address, and then what it is asked. It speaks as Anthropic, as OpenAI (Responses and Chat Completions) and as Gemini. The message itself says what the model answers, one step for each request:

```text
Anything. MODEL: [{"call":"Bash","input":{"command":"ls"}},{"wait_ms":3000,"text":"Done"}]
```

- A step is a `text`, or a `call` of a tool with its `input`, or an `error` with an HTTP status. An error with `"times":2` comes twice, and then the next step counts. With `wait_ms` the model says half of a text, and the rest later.
- The prompt of a subagent can have a list of its own. A request without tools, such as one for a title, always gets the same few words.
- Live tests start it with `tools.model_server.serve_requests`. Give a harness an empty home and a made-up key, never yours.

## An app that follows the code

`./b dev code`, `./b dev text FOLDER` and `./b dev blocks` build the app of this worktree, start it, and after every saved change build it again and restart it with all its servers. Its terminals and agents end with that, and nobody is asked. Only Miso Text still asks about text that isn’t saved, and then the restart waits. When a build fails, the last version goes on and the error is in the terminal. Control-C ends the app and what it started, and so does quitting it.

The watcher scans the chosen app and `pkg`, plus `workspace.blood` and `package.lock`. It builds with `--dev` and follows production dependencies to decide which programs need a new build. A Kit edit rebuilds the window program alone. A protocol change can rebuild the window and its server. When program contents stay the same, the app keeps running.

Manifest changes, native files and unknown dependencies trigger a build of every program in the copy. Changes in other apps, tests and documentation leave the copy running.

Each worktree has a copy of its own: “Miso Code (NAME)” in the Dock and the menu bar, with a band on the icon in a color of the worktree. Copies run side by side with each other and with the installed app, and don’t see each other’s chats, settings, tabs and shells. Files, repositories, and what the agents keep in the home are the real ones. A copy looks for no new version of itself.

After a restart the window is where it was, with the open chat and its tabs, or the project with its files. It stays behind the app that you are in. Miso Code brings back what it does after every quit, and Miso Text also its open folders, carets and scroll positions. What ran in a terminal doesn’t come back.

- The data is in `~/.miso-dev`, in a folder for each worktree. `./b dev --list` names them, also those of worktrees that are gone. Nothing deletes them.
- `tools/dev` has the code. `scripts/bundle.sh APP --dev NAME` makes the bundle, `pkg/dev_tools/session.blood` keeps what was open in Miso Text.
- All copies of an app have the bundle id of the app with `.dev`, and the signature of `./b app`. Started from a terminal, a copy may open the folders that this terminal may.
- For a test by itself, `./b dev code --headless` shows no window. Miso Text keeps nothing of what was open then.

## Miso Code.app and Miso Blocks.app

```sh
./b signing                 # once for each Mac, before the first install
./b app                     # build/Miso Blocks.app, build/Miso Code.app and build/Miso Text.app
./b app code                # only Miso Code.app. The others are blocks and text
./b app --install           # and into Applications
```

Miso Code.app is `apps/code`, with its server beside it. The version of each app is in `apps/APP/VERSION`. Neither is ready to be given to others: that takes a Developer ID and Apple’s notarization, which nothing here does yet. One that is open keeps running as it was until it is opened again. What they keep is outside of them and stays, in `Library/Application Support`, such as the chats in `Miso Code`. Miso Blocks keeps nothing.

macOS remembers which folders an app may open by who signed it. The apps are signed with the certificate of our Apple developer team, `C4M7D4G7LG`, if this Mac has it, and macOS knows them by the team. On any other Mac `./b signing` makes a self-signed certificate, “Miso Local Development”, in the login keychain, so every later build counts as the same app there. It adds no trust, and only `codesign` may use the key. Run again, it changes nothing. Without the certificate `./b app` still builds, with a warning, and `./b app --install` refuses. Don’t delete it: a new one is a new app to macOS, which then asks for everything once more.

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
| `--pictures [name ...]`, `--approve` | compare with the approved pictures, or replace them; `./b pictures` runs Pixelbook and Miso Text |
| `--samples [NAME]` | Miso Text: a made-up project, shown as in the picture with this name. It touches no file |
| `--wide N` | Pixelbook: how wide the window opens, 820 at least and 1240 without it |

`--light` and `--dark` hold that look. Without them the gallery follows the Mac.

`--bench`, `--script` and `--shot` open the window behind the others and leave the keyboard and the front app alone (`MISO_BACKGROUND=1`). The window still looks active, Keyboard Navigation is on, and a double click has 0.5 s. Captures need the Screen Recording permission for the terminal. A window that nobody can see draws no frames, except with `MISO_BACKGROUND=1`. `MISO_BACKGROUND=rest` opens one behind the others that rests as usual.

## Without a window

For agents, and for everybody who wants to try an app without giving up the screen. The app has its normal state and its real files, but no window, no Dock icon and no menu bar. It needs no permission. Give Miso Text a folder that you made for this: it saves for real.

```sh
./b drive start text /Projects/lamp --light   # builds, starts, waits until it rests, prints the name: text-1
./b drive tree                                # what a screen reader finds
./b drive do 'press README.md' 'key cmd+down' 'type Hello ' 'key cmd+s'
./b drive shot lamp.png
./b drive stop
```

`start` takes `code`, `text`, `blocks` or `pixelbook`, the app's own flags and `--name NAME`. The other commands mean the only app of this checkout, or the one after `--name`. `list` shows all, and `logs` prints what an app wrote to the terminal, also after its end. `stop --all` ends those that `start` started from this checkout. An app that nobody asks for anything ends after 30 minutes. Miso Text keeps its recent projects in a folder of its own that goes with `stop`, unless `--data` names one.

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

What it can't show or do: the title bar, the menu bar and its shortcuts that macOS handles itself, input methods, dragging files in, and VoiceOver. The clipboard is the app's own and starts empty. Pictures don't have what macOS draws. Links and Reveal in Finder do nothing, and Pixelbook's Benchmarks page needs a window. What Miso Text deletes goes to `trash` in its `--data` folder and not to the person's Trash. Undo brings it back while the app runs. After that the folder is gone, unless `--data` named it.

The app listens on a socket in `miso-drive` in the person's folder for temporary files, which nobody else can open. `pkg/dev_tools/drive/requests.blood` has the requests. A bench without a window doesn’t wait for pictures, unless its script has a `shot`: like in a window, they come some frames later. Everything else without a window waits, so captures are complete. In the report of `--headless --bench` a timer makes the gaps, and nothing was shown. Compare its CPU times only with those of other headless runs.

## Pictures

`./b pictures` draws every section of Pixelbook and a few windows of Miso Text, light and dark, and compares them with the approved ones in `apps/pixelbook/pictures` and `apps/text/pictures`. It needs no window and no permission, and takes seconds. The clock moves by the same step in every frame, so the same code gives the same pixels. For what changed it writes the approved picture, the new one and the changed pixels in red side by side to `build/pictures/NAME.diff.png`, and fails. What has no approved picture yet is only listed, with its picture in `build/pictures`. Look at them, then run it with `--approve`. Names limit both to those sections and stories. `build/pixelbook --headless --pictures --size 580x4600` draws the sections as wide as a window of 820 shows them, to look at and not to approve. A story outside the main ones, like `markdown`, is drawn when it is named.

The accent color is always blue. What macOS draws isn't in them: menus and the title bar. For those, use `./b review`.

## HUD

Each bar is the time since the last frame, up to 120 of them. The lines are one and two refreshes. Orange missed one refresh, red missed more. Green is the CPU time of the frame itself.

The table is the time from frame to frame, our CPU work and the GPU's. A frame is late when it comes more than a refresh after the last one while something moves or while events stream in, as in a scroll or a drag. After a pause, it's late when it answers its event later than a refresh. A pause of the hand isn't a gap.

When the HUD is off, the hooks in the engine are one branch each. `./b pixelbook hud` shows the panel with made-up frames, and has a switch for the real one.

## Replays

One line is a time in seconds and an action. The start of `pkg/dev_tools/drive/script.blood` lists them. `press Send` clicks what VoiceOver calls "Send", so a replay survives a new layout. `side press Accounts` does it in the window beside the main one, and `side shot NAME` captures that window. `shot NAME` stops the app's clock while it captures, which gives sharp pictures from the middle of an animation. It captures twice and keeps the second picture, because macOS brings a covered window up to date only when somebody looks at it. `scripts/shot.sh` does the same.

`--bench` plays the script of its section in the `bench` folder of the app. Pixelbook scrolls through its whole page when no section is named. The script stops after 14 s, also when it still waits for a page to settle. The report then says `cut_short`. With the rest around it, a bench window is gone after about 20 s.

## Report

Everything is in milliseconds. `with_a_gap` in `frames` says how many frames had one to follow. If it's 0, nothing moved and nothing was measured. `frames_with_too_much_work` counts frames whose CPU work alone took longer than a refresh. If gaps come without those, look at the GPU time or at what else the Mac is doing. `idle.frames` must be 0, also where a caret blinks: that sends the last frame again and isn't counted. Gaps count as over 8.3 or 16.7 ms when they are over by more than 1 ms. `gaps_timed_by` says how gaps were timed. `display` is when a frame was shown. macOS doesn't tell for a window that others cover, so `submission` is when the frame was handed over. That includes the app's own delays but not the window server's. A busy Mac causes gaps of its own: repeat a run before believing one.

`first_frame_at_ns` is when the first frame was there, in nanoseconds since 1970. A script can say `mark scroll`: what follows is then a part called `scroll` in `parts`, up to the next mark. `ms` is how long the part took until nothing moved, and `cpu_sum` the CPU time of its frames together. `million_instructions` is what all threads of the app ran in it, which stays the same on a busy Mac.

## Speed and size

`./b speed` builds Miso Code and Miso Text, plays `apps/APP/speed/script.txt` in each without a window, and compares the numbers with `apps/APP/speed/baseline.json`. It ends with 1 and a line for everything that got clearly slower or larger. It only sees data that it makes: a project with a large file, and the made-up chats with a very long one (`--long`).

| Number | What it is |
| --- | --- |
| `first_frame_ms` | from the start of the program to its first frame |
| `frame_p50_ms`, `frame_p95_ms` | CPU time of a frame over the whole script |
| `draw_p95_ms`, `layout_p95_ms`, `present_p95_ms` | 95th percentile of CPU time in each frame phase |
| `idle_frames` | median number of frames drawn in the 1.5 seconds after the script settles |
| `open_ms`, `open_cpu_ms` | opening the large file or the long chat: until nothing moves, and the CPU time of its frames |
| `type_`, `scroll_`, `stream_` | the same for the frames of these parts of the script |
| `open_minstr`, `scroll_frame_minstr` | millions of instructions that the app ran for a part, or for each frame of it. They hardly change on a busy Mac |
| `memory_mb`, `memory_open_mb` | the app with its servers, at rest after its start, and with that open |
| `size_mb` | the programs that `scripts/bundle.sh` packs, before they are signed |

Each measured run must reach every mark in order, draw at least one frame for each interaction and settle. An incomplete run fails before it can become a baseline. Idle frames catch repeated redraws after the interaction. The comparison allows up to three extra frames or a 50% increase, whichever is larger.

It refuses to measure while other programs keep the Mac busy. `--busy` goes on anyway, and then compares only instructions, memory and size. While it measures, it keeps three cores busy itself, because the cores of an idle Mac run slowly. It only compares numbers from Macs with the same chip. `tools/speed/metrics.blood` has the limits and how they were found.

`./b speed --save-baseline` makes what it measures the new baseline. Do that when a change is worth what it costs, or when a script changed, and say why in the commit. `--record` adds a line to `apps/APP/speed/history.tsv` of each app, which each release does. It is no part of `./b check`, and nothing runs it by itself.

## Review

A section that crashes or never opens doesn't stop the others. The sheet and the last lines name what is missing, and the command fails.

## Hot reload

A change takes about 2.5 s to show on a busy M-series Mac. Pixelbook keeps the window, the selected section and the choices in `WindowSession`. Each build recreates the catalog, drawing functions and measurements. If `WindowSession` changes shape, the window reopens the same section with the same appearance. Changes to C code, to the fields of `Handover` in `pkg/dev_tools/hot.blood` or to packages' settings need a restart. A change that doesn't compile prints the error and leaves the window as it was.

## Build times

`sh scripts/tool.sh measure --warm 5` times the actual `./b` commands in this checkout for package dependencies, service providers, a package check, one test and a small package of tests. Each command runs once to warm the caches before the five timed runs. This includes any wait for shared test folders. Compare against `MISO_IN_PLACE=1 sh scripts/tool.sh measure --warm 5` to measure with local caches only. The 95th percentile is the slowest run for fewer than 20 samples.

To check a change to the development loop, save a baseline before editing and compare it afterwards in the same worktree.

```sh
sh scripts/tool.sh measure --warm 5 --save-baseline
sh scripts/tool.sh measure --warm 5 --compare
```

Use `--check-push` in place of `--warm` to time `./b check-push tools/measure/main.blood`. This runs the type and style checks and tests one file. It leaves out the hook’s checks for reverted files, test selection and live tests.

Each suite keeps separate baselines in `build/measure` for default and in-place runs. Compare the same commands and run count under similar load. An increase in a command’s median of more than **both 30% and 25 ms** makes `--compare` exit with status 1. Check the p95 as well if occasional long waits are the problem. Only `--save-baseline` replaces the saved times, after every command succeeds.

`sh scripts/tool.sh measure 5` times two clean builds of Pixelbook and five runs of each incremental command in a private copy. Use `--incremental` to skip the two clean builds. It first measures a build with no changes. Then it changes the gap in Pixelbook’s springs example or the press duration in `kit`, one value at a time. It reports the median and range for each command.

To catch changes to build time, run the first command before editing and the second afterwards under similar load.

```sh
sh scripts/tool.sh measure --incremental 3 --save-baseline
sh scripts/tool.sh measure --incremental 3 --compare
```

The incremental suite always builds in a temporary copy. It uses one local baseline in `build/measure/incremental.json` and the same slowdown thresholds as the warm commands. It rejects comparisons if the path, edited field, compiler arguments or run count changed.

### Profile an edit

Use one of these suites to see where Blood spends time after a change. Each warms the compiler in a temporary copy, changes one value per run and restores the source before the next example. It builds the programs without starting them. Allow several minutes for the first builds and run one suite at a time on an idle Mac.

```sh
sh scripts/tool.sh measure --kit 1
sh scripts/tool.sh measure --code 1
sh scripts/tool.sh measure --text 1
sh scripts/tool.sh measure --code --list
sh scripts/tool.sh measure --code --case "signal capacity" --target "server dev" 3 --json
```

| Suite | What changes | What runs |
| --- | --- | --- |
| `--kit` | Press duration, control fill, body font size, spacing, row radius, Grid window color and the mini button height | Check, regular and development builds of Pixelbook, then its hot reload library |
| `--code` | Gap before a prompt, capacity of a server notification channel and the first user-defined agent ID in the protocol | Regular and development builds of the client for the gap, the server for the channel, and both for the protocol |
| `--text` | Document banner height, search delay and project protocol version | Regular and development builds of the client for the first two, and both client and server for the protocol |

One run helps identify expensive edits. Use three or more runs with `--save-baseline` before a change and `--compare` afterwards to compare medians. These suites use `build/measure/kit.json`, `build/measure/code.json` and `build/measure/text.json` separately. Profiling adds overhead. Compare only within a suite.

Below each time are medians from Blood's `--self-profile-json` output. Peak RSS measures the compiler process. The compiler reports how many items it rechecked and, for builds, how it prepared the program for linking. A `delta` reuses the previous plan with changes. A `full` pass considers the entire selection and gives a reason when available. Dirty units count work in that pass. Close reads count logical queries during a full pass. Neither count tells you how many object files were compiled. The tool omits unavailable counters and prints each distinct route it saw. Compiled objects come from the emit stage when available.

Use the exact case and target names from `--list`. Omit `--target` for every command in the case. Each selection gets a separate baseline. `--json` writes a single report to standard output. The times and compiler profiles are in run order, so `times_ns[i]` belongs to `profiles[i]`. A missing counter differs from a measured zero. Comparisons require the same suite, target, edit, arguments, run count, architecture and Blood version. Only elapsed times enter the slowdown check. Source restoration and checks for changed binary output run outside the timer.

### Measure a save through the changed frame

```sh
sh scripts/tool.sh measure --frame 3 --json
```

This runs the Text sample in a temporary copy with a private home, socket and compiler cache. The warm-up types into the editor and checks the draft before and after a deliberately broken build. Each timed run then saves a new marker in the source of the sample, waits one full development poll and settle interval, checks the selected programs, rebuilds the client and restarts the headless app. The app reports when the marker appears in the accessibility tree of a frame. Missing, stale and out-of-order marks fail the run.

The report separates detection, compilation, restart and total elapsed time. Restart includes retiring the previous sample process and presenting the new scene. This fixture measures a client-only restart without bundling, signing or server startup. Keep its numbers separate from compiler profiles, display scanout and hot reload.

### Why a constant can cost a full pass

Blood 0.0.30 [checks the compiled values that the previous plan used](https://github.com/anomalyco/blood/blob/v0.0.30/compiler/query/session/delta.blood#L235-L249). When one changes, the profile can say `full (bake_changed)`. The [close read count](https://github.com/anomalyco/blood/blob/v0.0.30/compiler/query/session/close.blood#L764-L766) can then grow even if only one function needs new machine code.

Compare the press duration in [Kit motion](../pkg/kit/motion.blood) with the body font size in [Kit tokens](../pkg/kit/tokens.blood) using the Kit suite. The former changes a function body. The latter changes a constant. The [profile reader](../tools/measure/profile.blood) extracts the close route, reason and counters from the compiler's JSON.

To isolate visibility, build a two-package example. Have the app return the result of a public function in the second package. Have that function return a private constant with value 12. Build with `--dev --self-profile-json`, change 12 to 13 and repeat the command in the same checkout. Check the program's exit code and the profile on standard error. Then put 12 directly in the function body and remove the constant. Warm that version once before repeating the edit. On 0.0.30 the private constant caused a full pass and the literal gave a delta. The public signature stayed the same. Repeat after a compiler upgrade before generalizing from this result.
