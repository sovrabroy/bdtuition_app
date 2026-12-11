# Release Checklist — BDTuition App v1.1.0+3

Version: **1.1.0+3** (`pubspec.yaml`, versionCode 3). Updated 11 Dec 2026.

**Status: code is pushed and the release build is GREEN on CI — but the
AAB is still DEBUG-signed. Do NOT upload the current AAB to Play.**
One step remains before a Play-uploadable build: add the 4 GitHub secrets
for the upload keystore (see section 2).

## 1. Push — DONE 11 Dec 2026

All local commits are on `origin/main` (head `3260c76`):

- `c189001` Staff backend: `caller=staff` on PBX bridge calls
- `7233f57` Teacher app: guardian web call in browser (not Issabel bridge)
- `38badd8` Staff app: Web Call Guardian button on assignment detail
- `ddf7ff3` Tasks 6+10: WhatsApp from official number — CV + tutor messages
- `7fb5278` Release: bump version to 1.1.0+3
- `3260c76` Play Store prep: privacy policy + Bangla listing text

Push method: GitHub git-data API replay (plain `git push` fails — password
auth unsupported). Verified: remote main tree == local HEAD tree.
`flutter analyze`: **0 errors, 0 warnings** (137 infos, all harmless —
mostly `withOpacity` deprecations). `flutter test`: 1/1 passed (app boots).

## 2. Upload keystore — GENERATED, secrets NOT yet added

The upload keystore already exists (generated 11 Dec 2026, RSA 2048,
alias `upload`, valid until 28 Apr 2054). It lives OUTSIDE the repo at
`~/workspace/play-store-release/`:

- `upload-keystore.jks` + `upload-keystore.jks.b64` (base64, single line)
- `.store_pw` — the password (mode 600). PKCS12 uses one password, so the
  key password is the SAME value.
- `README.md` — full instructions.
- Fingerprints: SHA-1 `8B:41:D0:5A:E3:4B:70:1F:75:5E:7E:87:4F:30:57:BD:86:BF:39:35`,
  SHA-256 `CD:A7:CA:BE:E1:9C:72:B9:34:A6:16:2A:EE:28:6D:96:9D:01:D2:B6:BD:FC:DB:C5:A8:37:B4:E8:AD:F8:F3:6A`.

**Why the secrets are not set yet:** the GitHub token available to the
agent returns 403 on the Actions-secrets API ("Resource not accessible by
personal access token"). Sourav (or someone with repo admin access) must
add them by hand in GitHub → repository → Settings → Secrets and
variables → Actions:

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | contents of `upload-keystore.jks.b64` |
| `ANDROID_KEYSTORE_PASSWORD` | contents of `.store_pw` |
| `ANDROID_KEY_PASSWORD` | contents of `.store_pw` (same value) |
| `ANDROID_KEY_ALIAS` | `upload` |

Keep the original `upload-keystore.jks` file and the password backed up
somewhere safe and offline. **If the upload key is lost, the app can never
be updated on Play under the same listing — a new app listing would be
needed.**

## 3. Release build — GREEN, but DEBUG-signed

GitHub Actions run **48790428133** (head `3260c76`, 11 Dec 2026):
**success**. Artifacts (downloaded to `~/workspace/play-store-release/`):

- AAB: `aab/app-release.aab` — 52,663,833 bytes,
  SHA-256 `c5548e0883c29fd97cff3224d527141498ba993aae5e3bee9038e047d23ac742`
- APK: `apk/app-release.apk` — 63,947,146 bytes,
  SHA-256 `0d7e2d9aa280864c5dddb6dbadc93ac85fb746f43db6efe8e2e8200134f35b01`
- Verified: package `com.bdtuition.teacher`, versionCode 3,
  versionName 1.1.0, label BDTuition. APK signer is the **Android Debug**
  key — this AAB/APK must NOT be uploaded to Play.

Note: the first run on this code (48789323785) failed with Maven Central
HTTP 429 (rate limit on the shared runner) — transient, not a code
problem; the re-run succeeded.

After the 4 secrets are added, re-run the workflow (Actions → Build
Flutter Android → Run workflow) and confirm the artifact is named
`app-release-aab-signed` (NOT `DEBUG-SIGNED-do-not-upload`). Download
that signed AAB and use it for Play.

## 4. Privacy policy — WRITTEN, content swap still needed

- File: `docs/privacy-policy.html` (English + Bangla summary).
- URL for Play Console: `https://bdtuition.com/privacy-policy/`
- That URL loads today but shows only a short website lead-form notice.
  Before submission, replace the WordPress page content with
  `docs/privacy-policy.html` and delete the stray "Phone: 123-456-7890"
  line. Confirm the full policy loads in a browser.
- Two placeholders Sourav must fill: (1) registered legal business name
  if different from "BDTuition"; (2) exact call-recording retention
  period.
- Account deletion: no in-app button; route is email
  `support@bdtuition.com` or hotline 09617-262626 (9 AM–9 PM daily).

## 5. Order of operations from here

1. Add the 4 GitHub secrets (section 2).
2. Re-run CI; verify artifact name is `app-release-aab-signed`.
3. Download the signed AAB + release APK; install the APK on a real
   Android phone and test: teacher login + tuition apply, demo check-in,
   guardian login + requests, staff login (Call + Manage), masked call,
   bKash payment screen.
4. Fix anything the test finds (bump the build number again if code
   changes, re-run steps 1–3).
5. Swap the privacy-policy page content (section 4) and fill the two
   placeholders.
6. Capture screenshots + feature graphic from the signed release build
   (see `docs/play-store-listing.md`).
7. Create the Play Store listing from `docs/play-store-listing.md`
   (Sourav approves the text first), upload the **signed AAB** (Play
   accepts AAB, not APK), complete the content rating questionnaire and
   data-safety section, and submit for review.
8. After approval: add the upload-keystore SHA-1 (section 2) to Google
   sign-in / Firebase so Google login keeps working on the Play build.

## 6. iOS — untested, not in scope

- CI is Android-only (`.github/workflows/build-apk.yml`).
- The iOS target in this repo has never been built or tested; there is no
  Apple Developer account step, no iOS signing, and no TestFlight plan.
