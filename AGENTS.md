# Working on Miso

- The project is public. Keep secrets, private data and local paths out of commits.
- Miso is in early development. Skip compatibility shims and database migrations, but never touch real user data.
- Push finished, tested work straight to `origin/main`. Never force-push.
- To show a change in an app of `blood-gpu`, run `./b preview APP --says "what to look at"` there. It opens in a tab of the Miso Blocks that is open. See `blood-gpu/docs/TOOLS.md`.
- Write tools for the repository in Blood, never in Python. The old Python scripts are being moved over: don’t add to them.
- Other agents work here at the same time. Commit only your own files.
