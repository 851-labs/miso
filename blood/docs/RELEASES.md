# Releases

Miso Code and Miso Text come from [GitHub Releases](https://github.com/851-labs/miso/releases). Both look there for a new version, so publishing one is all it takes to bring it to everybody.

## Check a release plan locally

Run these from `blood` in a checkout with the release tags. They check both apps' version numbers and print the planned asset names. Snapshot numbering uses the commit count, so use the full history.

```sh
for app in code text; do
    sh scripts/release/plan.sh "$app" stable --dry-run
    sh scripts/release/plan.sh "$app" snapshot --dry-run
done
```

These local checks leave the working tree alone. They allow an existing release tag and pending changelog entries. A snapshot dry run always reports that a build is needed. To inspect which files would trigger a snapshot, run `sh scripts/release/changed.sh code COMMIT` or the same command for Text. The license notices count because each app includes them.

The **Release** workflow on GitHub still signs the app and submits it to Apple even with publishing off. Use the local commands above for a rehearsal without signing.

## Make one

1. Raise the number in `apps/APP/VERSION`, and `VERSION` in the code, which `scripts/release/plan.sh` names.
2. Run `scripts/release/changelog.sh APP`. It makes the entries in `apps/APP/changelog/unreleased` into one page for the version, such as `apps/code/changelog/0.7.0.md`, and deletes them. Read the page and put its lines in a good order: the release says what is there.
3. On a Mac that does nothing else, run `./b speed APP --record`. It adds a line to `apps/APP/speed/history.tsv`, and fails when the app got clearly slower or larger since the baseline. Then mend that, or accept it with `--save-baseline` and say why in the commit.
4. Bring it to `main`, and run the workflow **Release** for the app and the channel `stable`. It runs the tests of the app first, the ordinary ones and then the live ones. Without `publish` it is a dry run: the same files, which stay with the run for a day. That also works before steps 1 and 2.

```sh
gh workflow run release.yml -f app=code -f channel=stable -f publish=true
```

The tag is `code-v0.4.0` and the files are `Miso-Code-0.4.0.zip`, for the app itself, and `Miso-Code-0.4.0.dmg`, for people. A third file, which `scripts/release/list.sh` writes, lists the newest version of each app. Every release carries it on from the one before. The apps read it from the release that is marked as the latest, so leave that mark to the workflow. GitHub's API would know all this too, but answers only 60 questions an hour from one place.

GitHub refuses with “Resource not accessible by integration” when a file in `.github/workflows` changed on `main` during the run, because the tag would be on a commit with the older one. Then run it again. The next hourly snapshot does that by itself.

A release can't be changed after that. When something is wrong with it, make another one.

## Snapshots

Whoever chooses “Snapshot” as the Update Channel in the settings gets the newest work on `main`, without waiting for a release. The same workflow makes one for each app once an hour at most:

1. `plan.sh` looks whether a file that goes into the app differs from its last snapshot and its last release. `changed.sh` finds those files by the packages of the app. If none does, the run ends there.
2. The tests of the app have to pass, the ordinary ones and then the live ones. It is built, and signed like a release, but only the app goes to Apple and there is no disk image. Apple asks for no more than 75 of these a day, for all apps together.
3. `publish-snapshot.sh` makes a release with the mark “Pre-release”, so it is never the latest, and writes the list of snapshots on the branch `snapshots`, which has nothing else. A release can’t be changed, so the list can’t be in one.
4. `delete-old-snapshots.sh` keeps the last 20 of the app.

The version is `0.4.1-snapshot.2728`: it leads to 0.4.1, the one after the last release, and is the commit with that number. It is newer than 0.4.0, and 0.4.1 is newer than it. An app on this channel looks every hour, and takes a finished version too when that is newer. On the way back to Stable the snapshot stays until a newer finished version is out, because an older app may not understand its data.

There are none between midnight and 8 in the morning, in the time of California. What changed then is in the first one of the day. The hourly runs do nothing until the variable `SNAPSHOTS` of the repository is `on`:

```sh
gh variable set SNAPSHOTS --body on
```

Without it, one can be made by hand, or as a dry run without `publish`:

```sh
gh workflow run release.yml -f app=code -f channel=snapshot -f publish=true
```

## Who signs it

The job “Sign and notarize” uses the Developer ID of our team from the environment `mac-preview-signing`, which only `main` can use. It needs the secrets `APPLE_CERTIFICATE_BASE64`, `APPLE_CERTIFICATE_PASSWORD`, `APPLE_API_KEY_BASE64`, `APPLE_API_KEY_ID` and `APPLE_API_ISSUER_ID`, and the variable `APPLE_TEAM_ID`. Nothing that we build runs in that job.

## How an app brings itself up to date

`pkg/updates` is for any app. A little after the start and every four hours it reads that list, unless Automatic Updates is off. On the channel for snapshots it reads theirs too, and every hour. It downloads a newer version of itself into the app's own folder. There it checks:

- the size and the SHA-256 in the list,
- that it is this app, with that version,
- that our team signed it with its Developer ID, and that Apple has looked at it.

Miso Text announces the update with a button, and Miso Code with a card at the end of the sidebar, which also follows a check that a person asked for. When the app quits it installs the new version. The staging folder must be on the same volume as the app. macOS exchanges the two bundles in one operation. If that fails, the old one stays. If the app stops before cleanup, the next launch clears the old bundle from staging. The agents and terminals go on meanwhile.

A build from this repository never does any of this, because it isn't signed for others. Neither does a window with `--data`.
