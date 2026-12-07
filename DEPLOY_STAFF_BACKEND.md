# Deploy the Staff backend — what is live, what is not, and the exact steps

## Live status (verified 8 Dec 2026, no credentials used)

| API group | Live? | Evidence |
|---|---|---|
| Teacher auth (`/auth/login`) | ✅ live | Wrong creds → `{"success":false,"message":"Invalid email/phone number or password."}` |
| Tuitions (`/tuitions`, `/tuitions/count`) | ✅ live | `GET /tuitions/count` → `{"success":true,"count":102}` |
| Teacher protected endpoints (`/dashboard`, `/demo`, `/payments`, `/reports`, `/refunds`, `/profile`, `/guardians`) | ✅ live | Invalid Bearer token → `{"message":"Unauthenticated."}` (Sanctum working) |
| Guardian (`/guardian/login` etc.) | ✅ live | Wrong creds → `{"success":false,"message":"Invalid phone/email or password"}` (exact message from `guardian_backend/`) |
| Staff (`/staff/login` etc.) | ❌ **NOT deployed** | `POST /staff/login` → `{"message":"The route api/staff/login could not be found."}` (404) |

The Flutter app already calls all of the above correctly — `lib/config/api_config.dart`,
`lib/services/*_api_service.dart` and `lib/providers/*` match the live controllers'
request/response shapes (`{login, password}` → `{success, token, guardian|staff}`).
`flutter analyze` is clean (0 errors). No app code change was needed for the connection.

## Why the staff backend is not deployed yet

The Rupsha cPanel login supplied by Sourav (`https://rupsha.itnut.net:2083`,
user `mohaqtzn`) was tried 3 times from this VM — cPanel login form and
Basic Auth both returned **401**, and SSH port 22 is unreachable from this
sandbox (egress proxy only allows HTTPS; direct TCP is reset). So no files
could be copied to the server from here, and the live staff table name and
password-hash scheme could **not** be confirmed. Nothing was deployed, and
no password was saved anywhere.

## Deploy it (Sourav / device browser — it can reach :2083)

1. **Log into cPanel** at `https://rupsha.itnut.net:2083` from your device
   browser. If the supplied password still gives 401 there, reset it from
   the hosting panel (WHM / provider) — it may be an expired initial password.
2. **Check the staff table first** (phpMyAdmin → panel database, or Terminal):
   ```sql
   SHOW TABLES LIKE '%staff%';
   ```
   Note the exact table name, and check the password column: a 60-char
   `$2y$...` value = bcrypt; a 32-hex-char value = MD5.
3. **Copy the files** (cPanel File Manager, or `scp`) per
   `staff_backend/README_BANGLA.md` §1, and add
   `require __DIR__.'/staff_api.php';` to `panel.bdtuition.com/routes/api.php`.
4. **Set `.env` in `~/panel.bdtuition.com`** (values, not in the repo):
   ```
   STAFF_TABLE=<real table name from step 2>
   STAFF_ALLOW_LEGACY_MD5=true        # only if passwords are MD5
   STAFF_DB_CONNECTION=<name>         # only if staff live in the call DB
   PBX_CALL_URL=https://144.79.218.25/call.php
   PBX_CALL_SECRET=<shared secret from the PBX call.php>
   ```
5. **Run the deploy check** in cPanel Terminal:
   ```bash
   cd ~/panel.bdtuition.com
   bash staff_backend/deploy.sh   # (copy deploy.sh there too, or run the commands in it)
   ```
   Expect 18 staff routes from `php artisan route:list | grep staff`.
6. **Verify live** (no real password in the command history — type it when prompted):
   ```bash
   curl -X POST https://panel.bdtuition.com/api/staff/login \
     -H "Accept: application/json" -H "Content-Type: application/json" \
     -d '{"login":"<staff-username>","password":"<staff-password>"}'
   ```
   `"success":true` + a `token` = staff backend is live; the app's Staff
   Login will then work, including Call Logs / recordings, demos, approve
   and assign.

## After deploy

- Push + GitHub Actions build for a new APK (needs a fresh GitHub token —
  the one pasted in chat must be revoked; do not reuse it).
- Test staff login in the app with a real staff account; call bridging
  needs `PBX_CALL_SECRET` set, otherwise calls return 503 honestly.
