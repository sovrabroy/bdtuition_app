<?php
/*
|--------------------------------------------------------------------------
| STAFF ROUTES — ADD THESE LINES to panel.bdtuition.com/routes/api.php
|--------------------------------------------------------------------------
| Do NOT replace your existing api.php. Just paste the blocks below.
|
| 1) Copy staff_backend/config/staff.php -> panel config/staff.php
|    and set STAFF_TABLE in .env (see README_BANGLA.md — deploy check #1).
| 2) Copy the Model + 2 Controllers + 1 migration (paths in README).
| 3) Paste the `require` line below at the BOTTOM of routes/api.php.
|    (staff_api.php is a standalone include — no `use` lines needed.)
*/

// ---- add at the bottom of routes/api.php ----
require __DIR__.'/staff_api.php';
