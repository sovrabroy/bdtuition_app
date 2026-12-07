# Geofence fixes — deploy guide (8 Dec 2026)

Three gaps, all in this repo now. Deploy needs SSH to Rupsha
(`mohaqtzn@144.79.124.6 -p 1157`, `~/panel.bdtuition.com`). No secrets in
this file — type the SSH password when prompted, never paste it into a
command or a file.

## What changed

### Fix 1 — check-ins sync to the server
- **App:** `CheckIn` gains `synced` + `serverId`; `DemoProvider.addCheckIn`
  POSTs to `POST /demo/{id}/check-in` (best-effort, local copy kept as the
  offline fallback, marked synced on success) and retries unsynced rows on
  `load()`; `ApiService.postDemoCheckIn` sends lat/lng/accuracy/distance +
  mock/root/dev/emulator flags, multipart selfie when a photo exists.
- **Backend (new):** `teacher_checkin_backend/` — `TeacherCheckInController`
  (`POST /demo/{id}/check-in`, teacher Sanctum token), `TeacherCheckIn`
  model, migration `2026_12_08_000002_create_teacher_check_ins_table.php`
  (`teacher_check_ins`), route file `routes/teacher_checkin_api.php`.
  The server recomputes distance (haversine from the guardian's pinned
  coordinates on `demo_schedules`) and the genuine verdict itself.
- **Staff side:** `GET /staff/check-ins` (`StaffController::checkIns`,
  `?demo_id=` / `?tuition_id=`), genuine recomputed server-side;
  app: `StaffApiService.getCheckIns` + `StaffProvider.loadCheckIns`.

### Fix 2 — teacher-location fallback killed
- `lib/screens/demo/add_demo_screen.dart`: guardian lat/lng are now
  `_guardianLat` / `_guardianLng` only — no `?? _teacherLat` fallback.
  Unpinned demos show a "location not pinned — geofence cannot verify"
  banner; the teacher pin is labelled route-origin only.
- `lib/models/demo_class.dart`: `isGenuineVisit` returns **false** when no
  guardian location is pinned (was: auto-pass on device integrity).
  New `verificationNote` getter.
- UI now says unverified, not genuine: `check_in_screen.dart`,
  `visit_proof_screen.dart`, `demo_dashboard_screen.dart`,
  `checkin_history_screen.dart` (GENUINE / UNVERIFIED / FLAGGED + sync state).

### Fix 3 — staff demos wired to the real tables
- `StaffController::demos()` now reads `demo_schedules` first (defensive
  column selection — only columns that exist are selected), joins the
  latest OTP status from `demo_otps` when present, and attaches per-demo
  `check_ins` / `genuine_visits` counts from `teacher_check_ins`. The old
  `demos` / `demo_classes` / `demo_verifications` probe is kept only as a
  last-resort fallback. `scheduleOnServer` / `verifyOtp` are untouched and
  keep working against the same tables.

## Inspect first (on the server — the live demo controller source is NOT in this repo)

```bash
cd ~/panel.bdtuition.com
# Confirm the real schema before trusting the defensive column picks:
php artisan tinker --execute="print_r(Schema::getColumnListing('demo_schedules'));"
php artisan tinker --execute="print_r(Schema::getColumnListing('demo_otps'));"
php artisan tinker --execute="echo DB::table('demo_schedules')->count(), PHP_EOL;"
grep -rn "demo" routes/api.php | head -20   # where the existing /demo routes live
```

## Deploy

```bash
# 1. Back up every file you overwrite (in ~/panel.bdtuition.com):
cp routes/staff_api.php routes/staff_api.php.bak.20261208
cp app/Http/Controllers/Api/StaffController.php app/Http/Controllers/Api/StaffController.php.bak.20261208

# 2. Copy (from ~/workspace/bdtuition_app on this VM — scp -P 1157):
#    staff_backend/routes/staff_api.php                     -> routes/staff_api.php
#    staff_backend/app/Http/Controllers/Api/StaffController.php
#                                                            -> app/Http/Controllers/Api/StaffController.php
#    teacher_checkin_backend/routes/teacher_checkin_api.php -> routes/teacher_checkin_api.php
#    teacher_checkin_backend/app/Http/Controllers/Api/TeacherCheckInController.php
#                                                            -> app/Http/Controllers/Api/TeacherCheckInController.php
#    teacher_checkin_backend/app/Models/TeacherCheckIn.php  -> app/Models/TeacherCheckIn.php
#    teacher_checkin_backend/database/migrations/2026_12_08_000002_create_teacher_check_ins_table.php
#                                                            -> database/migrations/2026_12_08_000002_create_teacher_check_ins_table.php

# 3. Add the require line at the BOTTOM of routes/api.php (next to staff_api):
#    require __DIR__.'/teacher_checkin_api.php';

# 4. Run the deploy check (syntax + files + migration + caches + routes):
bash staff_backend/deploy.sh
#    (deploy.sh is copied to the server for this run; it lives in the repo at
#     staff_backend/deploy.sh. Expect: 19 staff routes, POST /demo/{id}/check-in.)
```

## Live verify (token methods only — never use a real staff/teacher password)

```bash
BASE=https://panel.bdtuition.com/api
# a. Wrong creds still 401:
curl -s -X POST $BASE/staff/login -H 'Content-Type: application/json' \
  -d '{"login":"nobody","password":"wrong"}' -w '\nHTTP %{http_code}\n'
# b. Tuitions count unchanged:
curl -s $BASE/tuitions/count
# c. With a fresh staff token ($TOK from a real staff login):
curl -s $BASE/staff/demos -H "Authorization: Bearer $TOK" | head -c 600; echo
curl -s "$BASE/staff/check-ins" -H "Authorization: Bearer $TOK"
#    -> demos must be REAL rows (not []), check-ins [] with table present
#       (or the test row below, then delete it).
# d. With a fresh teacher token ($TTOK), post a test check-in against a real
#    demo id (replace 1 with a real demo_schedules.id):
curl -s -X POST $BASE/demo/1/check-in -H "Authorization: Bearer $TTOK" \
  -H 'Content-Type: application/json' \
  -d '{"lat":23.5,"lng":90.0,"accuracy":5,"is_mock":false,"is_rooted":false}' \
  -w '\nHTTP %{http_code}\n'
#    -> success:true, check_in_id set, verification shows the server verdict.
#    Then: GET /staff/check-ins?demo_id=1 with $TOK must return that row.
# e. Clean up: delete the test row + revoke both test tokens:
#    php artisan tinker --execute="DB::table('teacher_check_ins')->where('id', <id>)->delete();"
```

## Still needs Sourav
- Real teacher check-in test in the app (schedule a demo, check in on site,
  confirm staff sees it in `/staff/check-ins`).
- Push + GitHub Actions build for a new APK (6 commits unpushed before this
  work; this change adds 1 more local commit).
