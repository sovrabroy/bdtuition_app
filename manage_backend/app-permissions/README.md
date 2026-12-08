# App Permissions — Manage admin side (copies of live files)

These are copies of the files that implement the **App Permissions** feature
on the Manage website (`manage.bdtuition.com`). The live files are the source
of truth; these copies exist so the feature is versioned with the app repo.
To re-deploy, copy each file back to its live path (see table) and run the
seed command below if new agents were added.

## What it is

Sourav (admin) opens **Settings → App Permissions** in the Manage sidebar,
picks a staff member, and ticks which app features they get. The staff member
then only sees those features in the app; anything unchecked is hidden in the
app and blocked (403) by the staff API.

Permissions live in the existing `agent_permissions` table (panel DB
`mohaqtzn_wp37`) — no new table. The ability names are `app.*` (33 of them,
groups "App (Call)" and "App (Manage)") and MUST stay byte-identical to
`staff_backend/app/Support/AppPermissions.php`.

## Files → live paths

| File here | Live path on Rupsha (`~/manage.bdtuition.com/`) |
|---|---|
| `PanelPermission.php` | `app/Support/PanelPermission.php` (added `app.*` definitions + `WEBSITE_TO_APP_MAP` + `seedAppPermissions*`) |
| `AppPermissionController.php` | `app/Http/Controllers/Admin/AppPermissionController.php` (new: index / edit / update) |
| `UpdateAppPermissionRequest.php` | `app/Http/Requests/Admin/UpdateAppPermissionRequest.php` (new: validates `app.*` only) |
| `AgentPermissionController.php` | `app/Http/Controllers/Admin/AgentPermissionController.php` (website-permission save now preserves `app.*` rows and seeds derived app permissions for agents that have none) |
| `index.blade.php` | `resources/views/admin/settings/app-permissions/index.blade.php` (new: staff list) |
| `edit.blade.php` | `resources/views/admin/settings/app-permissions/edit.blade.php` (new: tick boxes) |

Edits NOT copied here (small, documented so they can be re-applied):
- `routes/web.php` — inside the `settings` group, after the
  `agents/{agent}/permissions` routes, three routes were added
  (`settings/app-permissions` index/edit/update, all gated
  `settings.agents.manage`), plus
  `use App\Http\Controllers\Admin\AppPermissionController;`.
- `resources/views/admin/layouts/header.blade.php` — one menu item under
  Settings, after "Agents Accounts", gated
  `@permission('settings.agents.manage')`, linking to
  `manage.settings.app-permissions.index`.

Backups on the server (8 Dec 2026): `*.bak_appperm_20261209` next to each
edited live file.

## Seed (one-time, already run 8 Dec 2026)

Every existing agent got app permissions derived from the website
permissions they already held (see `WEBSITE_TO_APP_MAP` in
`PanelPermission.php`; every agent with any app permission also got
`app.notifications` + `app.change_password`). Result at seed time: 77
agents, 1,456 app permission rows, 0 agents with zero. Re-run for new
agents from the Manage app directory:

```
php artisan tinker --execute="foreach (App\Models\Agent::all() as \$a) { App\Support\PanelPermission::seedAppPermissionsIfEmpty(\$a); }"
```

(Or save website permissions for the agent once — the controller seeds
automatically when the agent has no `app.*` rows yet.)

## Effective-permission rules (staff API side)

- Manage admin → all 33 app abilities.
- Manage agent → explicit `app.*` rows; if the agent has zero, the API
  derives from website permissions using the same map (legacy fallback).
- Call staff → the linked Manage agent's set (same username); if no linked
  agent exists, the 12-ability Call core set: `app.dashboard`,
  `app.my_tuition`, `app.call_leads`, `app.call_logs`, `app.recordings`,
  `app.demos`, `app.call_guardian`, `app.approve`, `app.assign_teacher`,
  `app.chat`, `app.notifications`, `app.change_password`.
- Login/profile responses carry `app_permissions`; 80 of 84 staff routes
  are gated by `EnsureAppPermission` middleware (login/logout/profile and
  the signed recording URL are ungated by design).
