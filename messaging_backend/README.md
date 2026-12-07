# messaging_backend — in-app notifications inbox + per-tuition chat

Teacher-side backend for audit items **13** (notifications inbox) and **14**
(chat). Same deploy pattern as `teacher_checkin_backend/` and
`staff_backend/`: copy the files into the Laravel app at
`panel.bdtuition.com`, require the routes file from `routes/api.php`, run the
two migrations by path. **NOT deployed by this change** — nothing here runs
until the deploy steps below are done, and the app surfaces the API error
honestly until then (no fake notifications, no fake messages).

## What it adds

| Table | Purpose |
|---|---|
| `teacher_notifications` | One row per push sent to a teacher — the durable inbox behind `GET /notifications`. Named `teacher_notifications`, **not** `notifications` (that is Laravel's default Notifiable table). |
| `tuition_messages` | One thread per `tuition_id`: `tuition_id`, `sender_type` (`teacher` \| `guardian` \| `staff`), `sender_id`, `sender_name`, `body`, timestamps. |

## Endpoints (base `https://panel.bdtuition.com/api`, all `auth:sanctum`)

### Notifications (teacher token)

| Method & path | Purpose |
|---|---|
| `GET /notifications` | Own inbox, unread first then newest first, paginated (20/page). Response: `{success, data: [...], meta: {current_page, last_page, total}}`. Each item: `{id, type, title, body, tuition_id, demo_id, is_read, read_at, created_at}`. |
| `GET /notifications/unread-count` | `{success, data: {unread_count}}` — the home-screen badge. |
| `POST /notifications/{id}/read` | Marks one **own** row read. 404 if the row isn't the caller's. |
| `POST /notifications` | Creates a row: `{teacher_id, type, title, body, tuition_id?, demo_id?}`. Staff/admin/server-side use; a teacher token gets 403 when creating for another teacher. The app never calls this — safe to delete the route and use `createForTeacher()` from server code only. |

**Deep-linking (`type` field):** `tuition` → tuition detail (`tuition_id`),
`demo` → demo dashboard (`demo_id`), `payment` / `message` / `general` →
no destination, the body is the message.

**Wiring the inbox to FCM (one line, no new push provider):** the existing
FCM v1 flow (`guardian_backend/FcmV1.php` + `send_tuition_push.php`) is
unchanged. At the moment the push is sent, also store the inbox row:

```php
\App\Http\Controllers\Api\NotificationController::createForTeacher(
    $teacherId, 'tuition', 'New tuition near you',
    "$code — $area, ৳$salary/month", $tuition->id
);
```

If that line is never added, pushes still arrive in the tray but the inbox
stays empty — by design, never faked. The FCM data payload should also
carry `tuition_id` / `demo_id` / `type` so a tray tap can deep-link the
same way the inbox does.

### Chat (teacher / guardian / staff tokens — same routes for all three)

| Method & path | Purpose |
|---|---|
| `GET /tuitions/{tuitionId}/messages?after_id=…&limit=…` | Thread oldest-first. `after_id` returns only newer messages (polling; the teacher app polls every 15 s while the thread is open). `limit` default 50, max 100. |
| `POST /tuitions/{tuitionId}/messages` | Send one message: `{body}` (required, max 2000 chars). Returns the created row (201). |

**Sender types — derived server-side from the Sanctum token, never from
the client:**

| Token's model class | `sender_type` |
|---|---|
| `App\Models\Teacher` | `teacher` |
| `App\Models\Guardian` | `guardian` |
| anything else (`Staff`, `ManageAgent`, `ManageAdmin`, …) | `staff` |

Clients never send `sender_type` / `sender_id`, so nobody can pose as
another party. To add a new sender type, extend
`TuitionMessageController::senderTypeFor()`.

**Teacher access control:** when an `assignments` table with
`teacher_id` + `tuition_id` columns exists, a teacher must be assigned to
the tuition (403 otherwise). When no such table exists the check is
skipped — the live table/column names were not available in this repo, so
**the deployer must confirm them in
`TuitionMessageController::teacherCanAccessTuition()`** before relying on
the check. Guardians/staff are not ownership-checked here.

## For the guardian / staff agents wiring their sides

- Use the exact routes above — no separate chat endpoints exist.
- Authenticate with your own Sanctum token (guardian token / staff token);
  the server sets your `sender_type` from it automatically.
- The teacher app's shared UI is `lib/screens/chat/chat_screen.dart`
  (`ChatScreen(tuitionId:, title:)`); reuse the same screen or build your
  own against these endpoints.
- Poll with `?after_id=<last seen id>`; there is no websocket and no FCM
  data channel for chat.
- The teacher's entry point is the **Message** button on each card in
  `lib/screens/guardians/guardian_list_screen.dart`. It resolves the
  `tuition_id` from the guardian-details endpoint; if the server never
  returns a `tuition_id` for an assignment, chat honestly reports
  unavailable instead of opening a thread on a guessed id — if you own
  that endpoint, make sure it returns `tuition_id`.

## Deploy

1. Copy `app/Models/TeacherNotification.php`,
   `app/Models/TuitionMessage.php`,
   `app/Http/Controllers/Api/NotificationController.php`,
   `app/Http/Controllers/Api/TuitionMessageController.php` into the panel
   app (same relative paths).
2. Copy the two migrations into `database/migrations/` and run **only**
   them by path (plain `php artisan migrate` fails on a pre-existing 2024
   tuitions migration — see `staff_backend/deploy.sh`):
   `php artisan migrate --path=database/migrations/2026_12_08_000003_create_teacher_notifications_table.php --force`
   `php artisan migrate --path=database/migrations/2026_12_08_000004_create_tuition_messages_table.php --force`
3. Copy `routes/messaging_api.php` to `routes/` and add
   `require __DIR__.'/messaging_api.php';` at the bottom of
   `routes/api.php`.
4. Add the `createForTeacher()` call next to the FCM send (see above) so
   the inbox is populated.

## App side (this repo, teacher app)

- `lib/models/app_notification.dart`, `lib/models/tuition_message.dart`
- `lib/screens/notifications/notifications_screen.dart` — inbox list +
  unread dot + deep-link (tuition → `TuitionDetailScreen`, demo →
  `DemoDashboardScreen`).
- `lib/screens/chat/chat_screen.dart` — shared chat UI (15 s polling).
- Bell with unread badge in `lib/screens/dashboard/home_screen.dart`
  AppBar; count via `TeacherProvider.loadUnreadCount()`.
- `TeacherProvider`: `loadNotifications()`, `loadUnreadCount()`,
  `markNotificationRead()`, `loadTuitionMessages()`,
  `sendTuitionMessage()`, `clearChat()`.
- `ApiService`: `getNotifications()`, `getNotificationsUnreadCount()`,
  `markNotificationRead()`, `getTuitionMessages()`,
  `sendTuitionMessage()`. `ApiConfig`: `notifications`,
  `notificationsUnreadCount`, `notificationRead(id)`,
  `tuitionMessages(tuitionId)`.

## Not verified (needs a deploy + live test)

- No backend in this repo could be run: `~/panel.bdtuition.com` does not
  exist locally, so the migrations/controllers were not executed and the
  endpoints were not hit. The app code compiles against the same
  `ApiService`/`TeacherProvider` patterns as the existing screens, but
  `flutter analyze` was intentionally not run here (coordinator runs it
  after integration).
- Push → inbox agreement depends on step 4 above being done on the server.
- The `assignments`-table ownership check is best-effort until the
  deployer confirms the live table/column names.
