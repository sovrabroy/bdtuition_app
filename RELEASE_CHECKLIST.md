# Release Checklist — BDTuition App v1.1.0+2

Version: **1.1.0+2** (`pubspec.yaml`). Previous build was 1.0.0+1 (APK from
GitHub Actions run 47888187529, 7 Dec 2026) — that APK predates 8 local
commits: unified Call + Manage staff panel, staff backend deploy, unified
staff login, geofence fixes, demo-table fixes.

**Do NOT build, sign, push or submit anything until every item below is
done.** This checklist is preparation only.

## 1. Push the code (needs a fresh GitHub PAT)

There are 8 local commits on top of the last pushed build, and the old
GitHub PAT that was pasted in chat on 7 Dec 2026 was never confirmed
revoked. Sourav must:

1. Revoke/delete the old PAT (if not already done).
2. Create a NEW fine-grained PAT with **Contents: write** and
   **Actions: write** on the `sovrabroy/bdtuition_app` repository.
3. Give it to Flint through the secure credential flow (never paste it in
   chat again).
4. Only then: `git push` (Flint does this after the PAT is supplied).

## 2. Upload keystore (needed for a Play-uploadable build)

The last APK was **debug-signed only**; Play rejects debug-signed uploads.
The CI workflow (`.github/workflows/build-apk.yml`) already recreates the
keystore from repository secrets — the secrets do not exist yet, and no
keystore exists in this repo (`android/key.properties` does not exist).
Sourav must create them; Flint must NOT create a keystore or put any
secret in the repo.

Steps for Sourav (on his own machine, once):

```bash
# 1. Create the upload keystore (answer the prompts; keep the passwords safe)
keytool -genkeypair -v -keystore upload-keystore.jks -alias upload \
  -keyalg RSA -keysize 2048 -validity 10000

# 2. Base64-encode it for GitHub Actions (single line)
base64 -w0 upload-keystore.jks
```

Then, in GitHub → repository → Settings → Secrets and variables →
Actions, add these four secrets (values from step 1–2 above):

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | output of the `base64 -w0` command |
| `ANDROID_KEYSTORE_PASSWORD` | the keystore password chosen in step 1 |
| `ANDROID_KEY_PASSWORD` | the key password chosen in step 1 |
| `ANDROID_KEY_ALIAS` | `upload` (or the alias chosen in step 1) |

Keep the original `upload-keystore.jks` file and all four values backed up
somewhere safe and offline. **If the upload key is lost, the app can never
be updated on Play under the same listing — a new app listing would be
needed.**

## 3. Order of operations

1. Fresh PAT supplied → `git push` (8 commits).
2. GitHub Actions runs `build-apk.yml` on `main` — verify it goes green
   and the AAB artifact is named `app-release-aab-signed` (NOT
   `DEBUG-SIGNED-do-not-upload`).
3. Download the release APK from the Actions artifacts; install on a real
   Android phone and test: teacher login + tuition apply, demo check-in,
   guardian login + requests, staff login (Call + Manage), masked call,
   bKash payment screen.
4. Fix anything the test finds, bump the build number again if code
   changes, and re-run steps 1–3.
5. Only then: create the Play Store listing from
   `docs/play-store-listing.md` (Sourav approves the text first), upload
   the **signed AAB** (Play accepts AAB, not APK), complete the content
   rating questionnaire and data-safety section, and submit for review.

## 4. iOS — untested, not in scope

- CI is Android-only (`.github/workflows/build-apk.yml`).
- The iOS target in this repo has never been built or tested; there is no
  Apple Developer account step, no iOS signing, and no TestFlight plan.
- Do not promise an iOS release date. If iOS is wanted later, it is a
  separate task (macOS runner, Apple certificates, App Store Connect).

## 5. Still outstanding before Play submission

- [ ] Privacy policy written and hosted on a BDTuition-controlled domain
      (see `docs/play-store-listing.md` — no URL exists yet; do not invent
      one).
- [ ] Play listing text approved by Sourav
      (`docs/play-store-listing.md`).
- [ ] Screenshots captured in the order listed there (14 screens) +
      feature graphic (1024 × 500) + 512 × 512 icon.
- [ ] Account/data deletion route decided and stated in the listing.
- [ ] Fresh GitHub PAT (Contents + Actions write) — see §1.
- [ ] Four keystore secrets in GitHub Actions — see §2.
- [ ] Release APK tested on a real device — see §3 step 3.
- [ ] `release/CHANGELOG.md` "Unreleased" section filled in with the
      1.1.0 notes when the release ships (left empty by this prep task).

## 6. What was NOT done in this prep task

- No commit, no push, no deploy, no APK build, no keystore created.
- No Dart code, backend code, or `build.gradle.kts` changed (the
  debug-signing fallback is untouched).
- No secrets stored anywhere in the repo.
