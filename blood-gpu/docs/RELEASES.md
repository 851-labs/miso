# Releases

Miso Code and Miso Text come from [GitHub Releases](https://github.com/851-labs/miso/releases). Both look there for a new version, so publishing one is all it takes to bring it to everybody.

## Make one

1. Raise the number in `apps/APP/VERSION`, and `VERSION` in the code, which `scripts/release/plan.sh` names.
2. In `apps/APP/CHANGELOG.md`, give “Unreleased” the version and the date, as in `## 0.4.0 · 2027-01-15`. The release says what is there.
3. On a Mac that does nothing else, run `./b speed APP --record`. It adds a line to `apps/APP/speed/history.tsv`, and fails when the app got clearly slower or larger since the baseline. Then mend that, or accept it with `--save-baseline` and say why in the commit.
4. Push to `main`, and run the workflow **Release** for the app. Without `publish` it is a trial: the same files, which stay with the run for a day.

```sh
gh workflow run release.yml -f app=code -f publish=true
```

The tag is `code-v0.4.0` and the files are `Miso-Code-0.4.0.zip`, for the app itself, and `Miso-Code-0.4.0.dmg`, for people. A third file, which `scripts/release/list.sh` writes, lists the newest version of each app. Every release carries it on from the one before. The apps read it from the release that is marked as the latest, so leave that mark to the workflow. GitHub's API would know all this too, but answers only 60 questions an hour from one place.

A release can't be changed after that. When something is wrong with it, make another one.

## Who signs it

The job `sign` uses the Developer ID of our team from the environment `mac-preview-signing`, which only `main` can use. It needs the secrets `APPLE_CERTIFICATE_BASE64`, `APPLE_CERTIFICATE_PASSWORD`, `APPLE_API_KEY_BASE64`, `APPLE_API_KEY_ID` and `APPLE_API_ISSUER_ID`, and the variable `APPLE_TEAM_ID`. Nothing that we build runs in that job.

## How an app brings itself up to date

`pkg/updates` is for any app. A little after the start and every four hours it reads that list, unless Automatic Updates is off. It downloads a newer version of itself into the app's own folder. There it checks:

- the size and the SHA-256 in the list,
- that it is this app, with that version,
- that our team signed it with its Developer ID, and that Apple has looked at it.

Then it says so with a button. The new app takes the place of the old one when that ends, and not before. If this fails, the old one stays. The agents and terminals go on meanwhile.

A build from this repository never does any of this, because it isn't signed for others. Neither does a window with `--data`.
