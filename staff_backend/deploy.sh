#!/bin/bash
# Staff backend deploy check — run INSIDE ~/panel.bdtuition.com on the
# Rupsha server (cPanel Terminal / SSH), AFTER copying the staff_backend/
# files to the paths in staff_backend/README_BANGLA.md and adding the
# require line to routes/api.php. No secrets in this file.
set -e
cd ~/panel.bdtuition.com

echo "== 1. Files present? =="
for f in config/staff.php app/Models/Staff.php app/Models/StaffToken.php app/Models/ManageAgent.php app/Models/ManageAdmin.php app/Http/Controllers/Api/StaffAuthController.php app/Http/Controllers/Api/StaffController.php routes/staff_api.php database/migrations/2026_12_07_000001_create_staff_call_notes_table.php database/migrations/2026_12_08_000001_add_staff_source_to_staff_call_notes_table.php; do
  [ -f "$f" ] && echo "  OK   $f" || echo "  MISSING $f"
done

echo "== 2. routes/api.php includes staff_api.php? =="
grep -n "staff_api" routes/api.php || echo "  MISSING — add: require __DIR__.'/staff_api.php';"

echo "== 3. .env staff settings (values hidden, keys only) =="
grep -E "^STAFF_TABLE=|^STAFF_DB_CONNECTION=|^STAFF_PASSWORD_COLUMN=|^STAFF_ALLOW_LEGACY_MD5=|^CALL_DB_HOST=|^CALL_DB_DATABASE=|^CALL_DB_USERNAME=|^CALL_DB_PASSWORD=|^PBX_CALL_URL=|^PBX_CALL_SECRET=" .env | sed 's/=.*/=<set>/' || echo "  (none set — see README Check 1/2 + PBX section)"

echo "== 4. Migrate (staff tables only) =="
# NOTE: plain `php artisan migrate` fails on this server on a PRE-EXISTING
# migration (2024_01_01_000001_create_tuitions_table — the tuitions table
# already exists but was never recorded as migrated). Run ONLY the staff
# migrations so the pre-existing failure does not block the deploy.
php artisan migrate --path=database/migrations/2026_12_07_000001_create_staff_call_notes_table.php --force
php artisan migrate --path=database/migrations/2026_12_08_000001_add_staff_source_to_staff_call_notes_table.php --force

echo "== 5. Clear caches =="
php artisan config:clear
php artisan route:clear
php artisan cache:clear

echo "== 6. Staff routes (expect 18) =="
php artisan route:list | grep staff
echo "== done =="
