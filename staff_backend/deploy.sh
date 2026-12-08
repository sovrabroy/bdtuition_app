#!/bin/bash
# Staff backend deploy check — run INSIDE ~/panel.bdtuition.com on the
# Rupsha server (cPanel Terminal / SSH), AFTER copying the staff_backend/
# files to the paths in staff_backend/README_BANGLA.md and adding the
# require line to routes/api.php. No secrets in this file.
#
# Geofence fixes (8 Dec 2026) add: teacher check-in sync
# (teacher_checkin_backend/) + staff /staff/check-ins + staff /staff/demos
# rewired to the real demo_schedules table. Copy those files first (see
# teacher_checkin_backend/DEPLOY_GEOFENCE_FIXES.md), then run this script.
set -e
cd ~/panel.bdtuition.com

echo "== 0. PHP syntax check (new/changed files) =="
for f in app/Http/Controllers/Api/StaffController.php app/Http/Controllers/Api/StaffAuthController.php app/Http/Controllers/Api/GuardianController.php app/Http/Controllers/Api/TeacherCheckInController.php app/Models/TeacherCheckIn.php app/Support/AppPermissions.php app/Http/Middleware/EnsureAppPermission.php routes/staff_api.php routes/teacher_checkin_api.php database/migrations/2026_12_08_000002_create_teacher_check_ins_table.php database/migrations/2026_12_08_000003_create_staff_assignment_comments_table.php database/migrations/2026_12_08_000004_create_staff_notifications_table.php; do
  [ -f "$f" ] && php -l "$f" || echo "  MISSING $f"
done

echo "== 1. Files present? =="
for f in config/staff.php app/Models/Staff.php app/Models/StaffToken.php app/Models/ManageAgent.php app/Models/ManageAdmin.php app/Support/AppPermissions.php app/Http/Middleware/EnsureAppPermission.php app/Http/Controllers/Api/StaffAuthController.php app/Http/Controllers/Api/StaffController.php routes/staff_api.php database/migrations/2026_12_07_000001_create_staff_call_notes_table.php database/migrations/2026_12_08_000001_add_staff_source_to_staff_call_notes_table.php database/migrations/2026_12_08_000003_create_staff_assignment_comments_table.php database/migrations/2026_12_08_000004_create_staff_notifications_table.php app/Http/Controllers/Api/TeacherCheckInController.php app/Models/TeacherCheckIn.php routes/teacher_checkin_api.php database/migrations/2026_12_08_000002_create_teacher_check_ins_table.php; do
  [ -f "$f" ] && echo "  OK   $f" || echo "  MISSING $f"
done

echo "== 2. routes/api.php includes staff_api.php + teacher_checkin_api.php? =="
grep -n "staff_api" routes/api.php || echo "  MISSING — add: require __DIR__.'/staff_api.php';"
grep -n "teacher_checkin_api" routes/api.php || echo "  MISSING — add: require __DIR__.'/teacher_checkin_api.php';"

echo "== 3. .env staff settings (values hidden, keys only) =="
grep -E "^STAFF_TABLE=|^STAFF_DB_CONNECTION=|^STAFF_PASSWORD_COLUMN=|^STAFF_ALLOW_LEGACY_MD5=|^CALL_DB_HOST=|^CALL_DB_DATABASE=|^CALL_DB_USERNAME=|^CALL_DB_PASSWORD=|^PBX_CALL_URL=|^PBX_CALL_SECRET=" .env | sed 's/=.*/=<set>/' || echo "  (none set — see README Check 1/2 + PBX section)"

echo "== 4. Migrate (staff + check-in tables only) =="
# NOTE: plain `php artisan migrate` fails on this server on a PRE-EXISTING
# migration (2024_01_01_000001_create_tuitions_table — the tuitions table
# already exists but was never recorded as migrated). Run ONLY the staff
# migrations so the pre-existing failure does not block the deploy.
php artisan migrate --path=database/migrations/2026_12_07_000001_create_staff_call_notes_table.php --force
php artisan migrate --path=database/migrations/2026_12_08_000001_add_staff_source_to_staff_call_notes_table.php --force
php artisan migrate --path=database/migrations/2026_12_08_000002_create_teacher_check_ins_table.php --force
php artisan migrate --path=database/migrations/2026_12_08_000003_create_staff_assignment_comments_table.php --force
php artisan migrate --path=database/migrations/2026_12_08_000004_create_staff_notifications_table.php --force

echo "== 5. Clear caches =="
php artisan config:clear
php artisan route:clear
php artisan cache:clear

echo "== 6. Staff routes (expect 64: 44 old + 20 new 8 Dec 2026 — My Calls stats, assignment manage + comments, teacher manage + export/CV, requests queue, notifications, transactions) =="
php artisan route:list | grep staff
echo "== 6d. Manage Money + Misc routes (expect 15: tuitions delete/bulk x2/upload/manual-sms/cancellation x2, transactions POST, areas x3, teachers notify, settings x2, profile PUT) =="
php artisan route:list | grep -E "staff/tuitions/(bulk|upload)|manual-sms|cancellation/(approve|reset)|staff/transactions|staff/areas|teachers/[0-9]+/notify|staff/settings|staff/profile"
echo "== 6b. My Tuition routes (expect 13) =="
php artisan route:list | grep my-tuitions
echo "== 6c. Teacher check-in route (expect POST /demo/{id}/check-in) =="
php artisan route:list | grep -E "demo.*check-in|check-in"
echo "== 7. Guessed tables — VERIFY on this server (8 Dec 2026) =="
# The new requests/transactions endpoints PROBE these names and return
# honest empty lists when they do not exist, so a wrong guess never
# breaks the app — but check what the panel REALLY has and tell the
# developer, so the probe lists can be corrected:
#   - guardian-number requests: guardian_number_requests / number_requests / guardian_requests
#   - transactions: transactions / payments / teacher_payments / receipts / office_costs / expenses / office_expenses
#   - teacher CV column: teachers.cv / cv_path / cv_file / resume
#   - call-log statuses seen live: call_logs.status / teacher_call_logs.status
#   - NEW 8 Dec 2026 (Manage Money + Misc): areas table (website proves
#     only the `area` column; `city` is probed), settings table
#     (key/value columns probed: key|setting_key|name x value|setting_value),
#     teacher_notifications (inbox rows for Notify Teacher — migrate
#     messaging_backend 2026_12_08_000003 first), staff_notifications
#     (inbox rows for request-arrived / assigned / cancellation-filed —
#     migrate staff 2026_12_08_000004 first).
#   - Manual SMS needs an SMS gateway in .env or POST
#     /staff/tuitions/{id}/manual-sms answers 503 (honest, never faked):
#     SMS_GATEWAY_URL, SMS_GATEWAY_KEY (optional), SMS_GATEWAY_FROM (optional).
echo "  SHOW TABLES LIKE '%number_request%'; SHOW TABLES LIKE '%transaction%';"
echo "  SHOW TABLES LIKE '%payment%'; SHOW TABLES LIKE '%receipt%'; SHOW TABLES LIKE '%expense%'; SHOW TABLES LIKE '%office%';"
echo "  Run in mysql (panel DB mohaqtzn_wp37 + call DB mohaqtzn_call), or via phpMyAdmin."
echo "  Also: SHOW COLUMNS FROM teachers LIKE '%cv%'; SELECT DISTINCT status FROM call_logs; SELECT DISTINCT status FROM teacher_call_logs;"
echo "== 8. App Permissions (8 Dec 2026) — agent_permissions table + a live check =="
# No migration: the Manage side owns agent_permissions (panel DB
# mohaqtzn_wp37). If the table is missing, agents get NO app
# permissions (fail closed — gated routes answer 403). Verify the
# table exists and has app.* rows, then confirm the login response
# carries app_permissions and a route without the ability is 403:
#   mysql -e "SELECT COUNT(*) FROM agent_permissions WHERE permission LIKE 'app.%';"
#   curl -s -X POST https://panel.bdtuition.com/api/staff/login -H 'Content-Type: application/json' \
#     -d '{"login":"<agent-username>","password":"<password>"}' | grep -o 'app_permissions[^]]*]'
#   curl -s https://panel.bdtuition.com/api/staff/dashboard -H "Authorization: Bearer <token>"
#     # expect 200 with the ability, or 403 "You do not have access to this feature. Ask the admin." without it
# Also verify the FQCN middleware resolves (no alias registration needed):
#   php artisan route:list | grep staff | grep -c EnsureAppPermission   # expect 80
echo "== done =="
