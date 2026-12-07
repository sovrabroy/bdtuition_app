<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Staff tables — UNIFIED login (DEPLOY-TIME CHECK #1 — read this first)
    |--------------------------------------------------------------------------
    |
    | ONE login accepts BOTH staff groups; this package creates NO staff
    | account and NO staff table. Resolution order (first password that
    | verifies wins; Manage is the main staff, so it is tried first):
    |
    |   1. MANAGE Agent — `agents` table, PANEL database (mohaqtzn_wp37).
    |      83 rows, role agent / super_agent, status Active.
    |      Passwords are PLAINTEXT (Manage web compares them plainly) —
    |      they are checked plainly here and NEVER re-hashed.
    |   2. MANAGE Admin — `admin` table, panel database. 1 row
    |      (username b-tuition), bcrypt password.
    |   3. CALL Staff — `users` table, CALL database (mohaqtzn_call),
    |      set below via STAFF_TABLE / STAFF_DB_CONNECTION. 11 active
    |      staff, bcrypt passwords. Columns: id, name, username
    |      (unique), password, role admin/staff, extension, status
    |      active/inactive, phone.
    |
    | 9 usernames exist in BOTH Call users and Agents — such a person
    | logs in with whichever of their passwords they type, and the
    | response tags the winning source (`source` =
    | manage_agent / manage_admin / call). If the same password
    | verifies in more than one source, Manage wins.
    |
    | The panel database ALSO has a `users` table (Laravel default,
    | 0 rows) — that is NOT a staff table, which is why the Call
    | checks scope every staff-table query to STAFF_DB_CONNECTION.
    |
    | If the table uses different column names, set them below too.
    | The controllers only read the columns that actually exist (they
    | intersect with the real column list), so extra/renamed columns do
    | not break login — but the password column MUST be right.
    */
    'table' => env('STAFF_TABLE', 'staff'),

    // Second DB connection name, or '' for the panel's default connection.
    'connection' => env('STAFF_DB_CONNECTION', ''),

    // Login may match any of these columns (first existing one wins).
    'login_columns' => ['username', 'email', 'phone'],

    // Column holding the (bcrypt) password hash.
    'password_column' => env('STAFF_PASSWORD_COLUMN', 'password'),

    /*
    |--------------------------------------------------------------------------
    | Legacy password hashes (DEPLOY-TIME CHECK #2)
    |--------------------------------------------------------------------------
    |
    | Staff passwords are checked with Laravel Hash::check (bcrypt) first.
    | CONFIRMED LIVE 8 Dec 2026: all staff password hashes are 60-char
    | bcrypt ($2y$ prefix) — MD5 is NOT used, leave
    | STAFF_ALLOW_LEGACY_MD5=false (the default).
    | If the call panel stored passwords as plain MD5 (32 hex chars),
    | set STAFF_ALLOW_LEGACY_MD5=true and a successful MD5 login will be
    | re-hashed to bcrypt automatically, so staff keep their old password
    | and the next login is bcrypt. Default false = bcrypt only.
    | If your call panel uses another scheme, tell the developer which one
    | — do NOT guess, and do NOT store a new password here.
    */
    'allow_legacy_md5' => env('STAFF_ALLOW_LEGACY_MD5', false),

    /*
    |--------------------------------------------------------------------------
    | Issabel click-to-call (staff "Call Guardian")
    |--------------------------------------------------------------------------
    |
    | The staff call endpoint bridges the staff member's own phone to the
    | guardian via the PBX call.php (bridge mode, same as the teacher call
    | in backend_snippets/SETUP_click_to_call.md). Set these in .env:
    |
    |     PBX_CALL_URL=https://pbx.bdtuition.com/call.php
    |     PBX_CALL_SECRET=<the shared secret from the call panel's
    |       config/config.php PBX_SECRET — the same secret the call
    |       panel itself uses>
    |
    | No secret is stored here — if PBX_CALL_SECRET is empty the call
    | endpoint refuses with a clear 503 and the app shows that message.
    */
    'pbx_url' => env('PBX_CALL_URL', ''),
    'pbx_secret' => env('PBX_CALL_SECRET', ''),

    /*
    |--------------------------------------------------------------------------
    | Call recordings (staff call logs)
    |--------------------------------------------------------------------------
    |
    | Recordings live on the PBX (pbx.bdtuition.com) — NO table has a
    | recording column. The staff backend finds them the same way the
    | call panel's calls.php / call_recording.php do, with the SAME
    | secret above (PBX_CALL_SECRET == the call panel's PBX_SECRET):
    |
    |   - GET /staff/call-logs asks the PBX get_call_status.php
    |     (POST {secret, calls: [{id, guardian_number, call_time}]})
    |     which calls have a recording, and returns a 30-minute
    |     Laravel-signed URL for each one:
    |     GET /staff/call-logs/{id}/recording?src=call|manage
    |   - That signed endpoint proxies the PBX get_recording.php
    |     (POST secret + guardian_number + call_time) and streams the
    |     .wav back. The PBX answers 404 when there is no recording,
    |     and the endpoint passes that through honestly — the app
    |     shows "No recording".
    |
    | The PBX base URL is derived from PBX_CALL_URL above (the
    | /call.php tail is stripped), so no extra env var is needed.
    | If PBX_CALL_URL / PBX_CALL_SECRET are empty, recording_url is
    | null for every call log instead of a dead link.
    */
];
