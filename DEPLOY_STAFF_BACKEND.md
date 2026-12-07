# Deploy the Staff backend — what is live, what is not, and the exact steps

## Live status (verified 8 Dec 2026, no credentials used)

| API group | Live? | Evidence |
|---|---|---|
| Teacher auth (`/auth/login`) | ✅ live | Wrong creds → `{"success":false,"message":"Invalid email/phone number or password."}` |
| Tuitions (`/tuitions`, `/tuitions/count`) | ✅ live | `GET /tuitions/count` → `{"success":true,"count":102}` |
| Teacher protected endpoints (`/dashboard`, `/demo`, `/payments`, `/reports`, `/refunds`, `/profile`, `/guardians`) | ✅ live | Invalid Bearer token → `{"message":"Unauthenticated."}` (Sanctum working) |
| Guardian (`/guardian/login` etc.) | ✅ live | Wrong creds → `{"success":false,"message":"Invalid phone/email or password"}` (exact message from `guardian_backend/`) |
| Staff (`/staff/login` etc.) | ✅ **DEPLOYED 8 Dec 2026** | `POST /staff/login` wrong creds → 401 `Invalid username/email/phone or password` (was 404). Full auth round-trip verified server-side: fresh token → `GET /staff/profile` 200 (staff id 2, role staff, ext. 1112); dashboard/leads/call-logs(30)/assignments/tuitions/teachers/guardian-requests all 200. Test tokens deleted. |

The Flutter app already calls all of the above correctly — `lib/config/api_config.dart`,
`lib/services/*_api_service.dart` and `lib/providers/*` match the live controllers'
request/response shapes (`{login, password}` → `{success, token, guardian|staff}`).
`flutter analyze` is clean (0 errors). No app code change was needed for the connection.

## Confirmed live 8 Dec 2026 (SSH port 1157, Rupsha)

### UNIFIED staff login — Call staff + Manage staff, one login
Manage staff are the MAIN staff. One `/staff/login` now accepts both
groups (resolution order: Manage Agent → Manage Admin → Call Staff;
first password that verifies wins; if the same password verifies in
more than one source, Manage wins). Response tags `staff.source`
(`manage_agent` / `manage_admin` / `call`).

| Group | Table / database | Count | Password |
|---|---|---|---|
| Manage Agent | `agents`, panel DB (`mohaqtzn_wp37`) | 83 (82 agent + 1 super_agent), all Active | **PLAINTEXT** — Manage web compares plainly; NEVER re-hash |
| Manage Admin | `admin`, panel DB | 1 (`b-tuition`, ext 1111) | bcrypt, 60-char |
| Call Staff | `users`, call DB (`mohaqtzn_call`) | 11 active (ext 1111–1127) | bcrypt, 60-char |

- Agents columns: `id, name, phone_number, username, chatwoot_user_id,
  password, status, role, date, extension`. Admin columns: `id,
  username, password, extension`. Panel DB's own `users` table is
  empty (0 rows) — not staff.
- 9 usernames exist in BOTH Call users and Agents (arko, siam, enayet,
  shahidul, ifran, maruf, jiyad, raisul, mehedi) — such a person logs
  in with whichever of their passwords they type.
- Call logs are per-group and never leak: Call staff read call-DB
  `call_logs` by `staff_id`; Manage agents read panel-DB
  `teacher_call_logs` by `caller_type='agent'` + `caller_id` (41 rows);
  Manage admin reads all `teacher_call_logs` (2,352 rows). Extensions
  are shared between people, so extension is NEVER used as the filter.
- Assignments now record `booked_by` / `assignment_by` (the column is
  NOT NULL — the app previously omitted it). Call notes record
  `staff_source` so a Call id and an Agent id can never be confused.

### Call staff (as before)
Staff accounts are the call panel's **`users` table in database
`mohaqtzn_call`** — NOT a `staff` table, and NOT in the panel database
(`mohaqtzn_wp37`, which has its own Laravel `users` table). Columns:
`id, name, username (unique), password, role (admin/staff), extension,
status (active/inactive), phone`. All password hashes are **60-char
bcrypt (`$2y$`)** — MD5 is not used (`STAFF_ALLOW_LEGACY_MD5=false`).
11 active staff users (extensions 1111–1127). Call data lives in the
same database: `leads` (8,055 rows), `call_logs` (1,210 rows, columns
`lead_id, staff_id, extension, phone, call_time, status, response` —
**no recording column**; recordings live on the PBX), `notes`
(561 rows). Panel database has `tuitions` (12,158), `assignments`
(11,272), `teachers` (22,766), `demo_schedules`, `guardian_tutor_requests`.

Two code fixes were needed before deploy (committed in the repo):
- `StaffAuthController` now scopes every staff-table check to
  `STAFF_DB_CONNECTION` (an unscoped check would have read the panel
  database's own `users` table by mistake).
- `StaffToken` model: Sanctum tokens are created on the **panel**
  database (the Guard looks tokens up there), while the Staff model
  reads credentials from the call database — without this, login
  would create its token in the call DB and every later staff
  request would 401.
- `StaffController::callLogs` now reads the real `call_logs` from the
  call database first.

## Why the staff backend was not deployed before

The Rupsha cPanel login supplied by Sourav was tried from this VM —
cPanel login form and Basic Auth both returned **401**, and SSH port
22 is unreachable from this sandbox (egress proxy only allows HTTPS).
**SSH port 1157 works** — that is how this deploy was done.

## Deploy it (Sourav / device browser — it can reach :2083)

1. **Log into cPanel** at `https://rupsha.itnut.net:2083` from your device
   browser. If the supplied password still gives 401 there, reset it from
   the hosting panel (WHM / provider) — it may be an expired initial password.
2. **Staff table — CONFIRMED, no need to check again:** table `users`
   in database `mohaqtzn_call`, bcrypt passwords. `.env` needs:
   ```
   STAFF_TABLE=users
   STAFF_DB_CONNECTION=call
   STAFF_ALLOW_LEGACY_MD5=false
   ```
   Plus a `call` connection in `config/database.php` (same shape as
   `mysql`, reading `CALL_DB_*`):
   ```
   CALL_DB_HOST=127.0.0.1
   CALL_DB_DATABASE=mohaqtzn_call
   CALL_DB_USERNAME=mohaqtzn_call
   CALL_DB_PASSWORD=<from the call panel's config/config.php DB_PASS>
   ```
3. **Copy the files** (cPanel File Manager, or `scp -P 1157`) per
   `staff_backend/README_BANGLA.md` §1 — now also
   `app/Models/StaffToken.php` — and add
   `require __DIR__.'/staff_api.php';` to `panel.bdtuition.com/routes/api.php`
   (back up `routes/api.php` first).
4. **Set `.env` in `~/panel.bdtuition.com`** (values, not in the repo):
   ```
   STAFF_TABLE=users
   STAFF_DB_CONNECTION=call
   STAFF_ALLOW_LEGACY_MD5=false
   CALL_DB_HOST=127.0.0.1
   CALL_DB_DATABASE=mohaqtzn_call
   CALL_DB_USERNAME=mohaqtzn_call
   CALL_DB_PASSWORD=<from the call panel's config/config.php DB_PASS>
   PBX_CALL_URL=https://pbx.bdtuition.com/call.php
   PBX_CALL_SECRET=<from the call panel's config/config.php PBX_SECRET>
   ```
5. **Run the deploy check** in cPanel Terminal:
   ```bash
   cd ~/panel.bdtuition.com
   bash staff_backend/deploy.sh   # (copy deploy.sh there too, or run the commands in it)
   ```
   Expect 18 staff routes from `php artisan route:list | grep staff`.
   NOTE (8 Dec 2026): plain `php artisan migrate` fails on a pre-existing
   migration (`2024_01_01_000001_create_tuitions_table` — table exists
   but was never recorded as migrated); `deploy.sh` runs only the staff
   migration, so this does not block the deploy.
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
