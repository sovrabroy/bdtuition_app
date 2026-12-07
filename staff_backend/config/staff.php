<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Staff table (DEPLOY-TIME CHECK #1 — read this first)
    |--------------------------------------------------------------------------
    |
    | The staff panel reuses the EXISTING staff credentials from the call
    | panel — this package creates NO staff account and NO staff table.
    |
    | Set STAFF_TABLE in panel.bdtuition.com/.env to the real table name.
    | Default 'staff' is a guess: confirm it with ONE query before deploy:
    |
    |     SHOW TABLES LIKE '%staff%';
    |
    | If the staff live in the CALL database (mohaqtzn_call) instead of the
    | panel database, also set STAFF_DB_CONNECTION to a second connection
    | defined in config/database.php pointing at that database, e.g.
    | 'call'. Leave it empty ('') to use the panel's default connection.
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
    |     PBX_CALL_URL=https://144.79.218.25/call.php
    |     PBX_CALL_SECRET=<the shared secret from the PBX call.php>
    |
    | No secret is stored here — if PBX_CALL_SECRET is empty the call
    | endpoint refuses with a clear 503 and the app shows that message.
    */
    'pbx_url' => env('PBX_CALL_URL', ''),
    'pbx_secret' => env('PBX_CALL_SECRET', ''),
];
