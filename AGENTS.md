# Working on Miso

- The project is public. Keep secrets, private data and local paths out of commits.
- Miso is in early development. Skip compatibility shims and database migrations, but never touch real user data.
- Push finished, tested work straight to `origin/main`. Never force-push.
- To show a change in an app of `blood-gpu`, start your version with `./b APP`. One of a plugin shows in `./b blocks`. See `blood-gpu/docs/TOOLS.md`.
- Add a line to `CHANGELOG.md` of each app where people notice a change. Use the name and the look that they see.
- Name things with the word a developer would search for: `AgentProcess`, not `Held`; `ServerState`, not `Hall`. No metaphors, a noun for a type, a verb with its object for a function, a unit in a constant (`EXIT_TIMEOUT_MS`), and one word for one idea in all apps.
- Write tools for the repository in Blood, never in Python. The old Python scripts are being moved over: don’t add to them.
- Other agents work here at the same time. Commit only your own files.
