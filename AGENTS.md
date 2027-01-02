# Working on Miso

- The project is public. Keep secrets, private data and local paths out of commits.
- Miso is in early development. Skip compatibility shims and database migrations, but never touch real user data.
- Bring finished work to main with `./b ship "Title"`: it checks your commits, opens a pull request and merges it. Don't rebase or test again because main moved on. Never push to main itself, never force-push, never skip the hook. When a check fails because of an earlier commit, correct that in your own pull request.
- An ordinary test uses only made-up layers. One that uses real files, processes, sockets, windows or clocks gets `@tag("live")`, and `./b style` refuses it without. `./b test` leaves live tests out; `--live` runs them, and `--all` both. After a change to a live part, run its live tests by hand.
- `./b check`, `./b style` and ordinary tests take a snapshot of your worktree and run it in a test folder that all worktrees share: see “Test folders” in `blood/docs/TOOLS.md`. So a new worktree is fast at once, and needs no cache or runner of its own.
- Before a release of an app and before `./b app APP --install`, run the tests of that app, `./b test apps/APP` and then the same with `--live`. Run all tests, `./b test` or `./b test --all`, only when the person asks.
- To show a change in an app of `blood`, start your version with `./b APP`. See `blood/docs/TOOLS.md`.
- When people notice a change in an app, add a file to `apps/APP/changelog/unreleased`, such as `damaged-images.md`, with one line that begins with `- `. Use the name and the look that they see. If the change belongs to an entry that is there, correct that one.
- Name things with the word a developer would search for: `AgentProcess`, not `Held`; `ServerState`, not `Hall`. No metaphors, a noun for a type, a verb with its object for a function, a unit in a constant (`EXIT_TIMEOUT_MS`), and one word for one idea in all apps.
- Write tools for the repository in Blood, never in Python.
- Other agents work here at the same time. Commit only your own files.
- Whoever starts a subagent in a worktree removes that worktree once its work is on main: `git worktree remove PATH`, without `--force`. Leave the worktrees of others alone.

## Writing Blood

Follow the [Blood style guide](https://github.com/anomalyco/blood/blob/HEAD/docs/style.md). Review the diff of `./b lint --fix` before you keep it, and don't run `./b rewrite --pass flip-visibility`. Paths here are in `blood`.

- **Literals:** let integers infer their type. Compare bytes with `'a'`, not `97`, use the `KEY_*` constants of `ui.tokens` for keys, and write SWAR masks as named hex (`0x7f7f_7f7f_7f7f_7f7f`).
- **Standard library first:** `std.num.min/max/clamp`, `std.Vec.insert_top_k`, `std.Vec.sort_by`, `std.enc.*`, `std.text.is_ascii_*`, `std.text.find_sub_in`.
- **Variants and options:** `let x = opt ?? return .None`, `.Some(x)` where the type is known, and explicit error types in `catch` arms. Give optional parameters an options struct with defaults: `f(a, field1: v1)`.
- **Ownership:** parameters borrow by default. Use `move` to pass ownership, `@derive(Copy)` for small scalar types and `.clone()` for a second owner.
- **Services:** compose with `pub layer Name: Service { ... }`, and name in `needs` only what the function uses. Provide live layers where a program or a worker starts. Keep in-memory layers beside their services and scripted app scenarios in `simulation`. See `docs/SERVICES.md`.
- **Platform calls:** only the `main.blood` of an app, the loop of its window, `pkg/dev_tools` and packages that wrap a part of macOS may need `ui.WindowHost`. Views and models never do.
- **Time:** use `std.sys.Clock.now()` for monotonic time, not `std.perf.now_ns()`, outside tests and measurements.
- **Layout:** use the `Rect` helpers (`inset`, `offset`, `split_left` and so on). Hit-testing reads the same rect that draws.
- **Design:** colors, spacing, radii, type and shared controls come from `pkg/kit`. See `docs/DESIGN.md`.
- **ABI:** `@repr(C, nopad)` with `@derive(abi.C, abi.Metal)`, never manual byte packing.
- **Hot paths:** put `@budget(max_heap_allocs: 0)` on code for colors, quads and layout that runs in every frame.
- **Upstream code:** `pkg/upstream/ui` and `pkg/upstream/abi` follow Blood. Keep changes there small, and list them in `docs/ENGINE.md`. `pkg/upstream/ui` has its own [AGENTS.md](blood/pkg/upstream/ui/AGENTS.md).

`./b style` checks some of this, and more: see `tools/style/main.blood`.
