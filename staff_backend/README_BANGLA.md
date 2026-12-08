# Staff Backend — cPanel-এ বসানোর নিয়ম (বাংলা)

এই ফোল্ডারের সব ফাইল **`panel.bdtuition.com`** অ্যাপে যাবে — কারণ মোবাইল অ্যাপ
`https://panel.bdtuition.com/api` কে কল করে। `manage.bdtuition.com`-এ নয়।

⚠️ কোনো পুরনো ফাইল মুছবেন না বা বদলাবেন না। শুধু নিচের নতুন ফাইলগুলো কপি করবেন
আর routes/api.php-তে একটা লাইন যোগ করবেন।

---

## ⚠️ একটাই login — Call staff + Manage staff (দুই দলই)

Staff login **আগের দুই panel-এর staff account** দিয়েই হবে — এই প্যাকেজে
কোনো নতুন staff account বা staff টেবিল বানানো হয় না, কোনো password-ও
বসানো হয় না। Manage staff-ই **main staff**।

**CONFIRMED LIVE 8 Dec 2026 (Rupsha, SSH দিয়ে দেখা):**

| দল | টেবিল / database | সংখ্যা | password |
|---|---|---|---|
| **Manage Agent** | `agents`, panel DB (`mohaqtzn_wp37`) | ৮৩ জন (৮২ agent + ১ super_agent), সবাই Active | **plain text** — Manage website নিজেই plain মিলিয়ে login করে, তাই এটা কখনো bcrypt-এ বদলানো যাবে না |
| **Manage Admin** | `admin`, panel DB | ১ জন (`b-tuition`, ext 1111) | bcrypt (৬০ char) |
| **Call Staff** | `users`, call DB (`mohaqtzn_call`) — `STAFF_TABLE=users`, `STAFF_DB_CONNECTION=call` | ১১ জন active | bcrypt (৬০ char) |

- ৯টা username দুই জায়গাতেই আছে (যেমন arko / siam / maruf) — ওই
  username দিয়ে যেই password-টা টাইপ করবেন, সেই দলের login-ই হবে
  (Manage আগে চেক হয়, তারপর Call)। Response-এ `source` থাকে:
  `manage_agent` / `manage_admin` / `call`।
- Panel database-এর নিজের `users` টেবিলটা খালি (০ row) — ওটা staff নয়।

### Password-এর নিয়ম
- **Call staff:** bcrypt — কিছু করতে হবে না,
  `STAFF_ALLOW_LEGACY_MD5=false` (ডিফল্ট)।
- **Manage Agent:** plain text — **কখনো re-hash করবেন না**, করলে
  Manage website-এর login ভেঙে যাবে।
- **Manage Admin:** bcrypt।

---

## ধাপ ১ — ফাইলগুলো এই জায়গায় আপলোড করুন

| এই ফোল্ডারের ফাইল | panel.bdtuition.com-এ যেখানে যাবে |
|---|---|
| `config/staff.php` | `config/staff.php` |
| `app/Models/Staff.php` | `app/Models/Staff.php` |
| `app/Models/StaffToken.php` | `app/Models/StaffToken.php` |
| `app/Models/ManageAgent.php` | `app/Models/ManageAgent.php` |
| `app/Models/ManageAdmin.php` | `app/Models/ManageAdmin.php` |
| `app/Support/AppPermissions.php` | `app/Support/AppPermissions.php` (নতুন — App Permissions, 8 Dec 2026) |
| `app/Http/Middleware/EnsureAppPermission.php` | `app/Http/Middleware/EnsureAppPermission.php` (নতুন — App Permissions, 8 Dec 2026) |
| `app/Http/Controllers/Api/StaffAuthController.php` | `app/Http/Controllers/Api/StaffAuthController.php` |
| `app/Http/Controllers/Api/StaffController.php` | `app/Http/Controllers/Api/StaffController.php` |
| `database/migrations/2026_12_07_000001_create_staff_call_notes_table.php` | `database/migrations/` (একই নামে) |
| `database/migrations/2026_12_08_000001_add_staff_source_to_staff_call_notes_table.php` | `database/migrations/` (একই নামে) |
| `database/migrations/2026_12_08_000003_create_staff_assignment_comments_table.php` | `database/migrations/` (একই নামে) |
| `database/migrations/2026_12_08_000004_create_staff_notifications_table.php` | `database/migrations/` (একই নামে) |
| `routes/staff_api.php` | `routes/staff_api.php` |

## ধাপ ২ — routes যোগ করুন

`routes/api.php`-এর একদম নিচে এই এক লাইন:

```php
require __DIR__.'/staff_api.php';
```

## ধাপ ৩ — migration + cache clear

SSH/cPanel Terminal-এ:

```bash
cd ~/panel.bdtuition.com
php artisan migrate
php artisan config:clear
php artisan route:clear
php artisan cache:clear
```

`php artisan migrate` শুধু **একটা** নতুন টেবিল বানাবে: `staff_call_notes`
(call note-গুলো রাখার জন্য), আর পরে আরেকটা migration ওই টেবিলে
`staff_source` কলাম যোগ করবে (Call না Manage — note কার, সেটা চেনার
জন্য)। Staff টেবিলে হাত পড়বে না। ⚠️ সাদা `php artisan migrate`
চালাবেন না — panel-এর একটা পুরনো migration আগে থেকেই fail করে;
`deploy.sh` শুধু staff migration দুটোই চালায়।

## ধাপ ৪ — কাজ করছে কিনা পরীক্ষা করুন

```bash
php artisan route:list | grep staff
```

৬৪টা staff route দেখা উচিত (login, logout, profile, dashboard, leads,
lead detail, status, call-note, **call, approve**, assignments list +
**create + detail**, tuitions, teachers, **call-logs, demos,
guardian-requests**, check-ins, আর **My Tuition-এর ১৩টা**, আর ৮ Dec
2026-এর নতুন ২০টা: My Calls stats, assignment edit/delete +
comments, teacher create/edit/delete/detail/export/CV, requests
queue, notifications inbox, transactions) — তার ওপর assignments-এর
আরও ৪টা: `GET /staff/assignments/cancellations` (pending list),
`GET /staff/assignments/{id}/recordings` (PBX recording URL সহ),
`POST /staff/assignments/{id}/call-teacher` আর `.../call-guardian`
(masked Issabel bridge)। Assignments-এর `?view=mine` (নিজের booked
করা) আর reports-এর `report` key-ও যোগ হয়েছে। নতুন migration লাগে
না — recordings/call `teacher_call_logs` টেবিলই ব্যবহার করে, comments
`staff_assignment_comments` টেবিলের migration আগেই আছে।

## নতুন ফিচার (Call + Manage — একটাই Staff panel, একটাই login)

অ্যাপের Staff panel এখন দুই সাইটের কাজ এক জায়গায় করে:

**Call (call.bdtuition.com)**
- **Call Guardian** — lead detail থেকে masked click-to-call: backend
  staff-এর নিজের ফোনে ring করে guardian-এর সঙ্গে bridge করে (Issabel)।
  এজন্য `.env`-এ বসাতে হবে:
  ```
  PBX_CALL_URL=https://pbx.bdtuition.com/call.php
  PBX_CALL_SECRET=<PBX call.php-র shared secret>
  ```
  Secret না থাকলে call 503 দেবে — অ্যাপ ভুয়া call দেখাবে না।
- **Call Logs** — staff-এর নিজের call history, recording URL থাকলে
  Play Recording বোতাম। Recording call server-এ থাকে; panel-এ call_logs
  টেবিল না থাকলে list খালি দেখাবে।
- **Demo Classes** — scheduled demo/OTP verification list (demos টেবিল
  থাকলে; না থাকলে খালি)।
- **Call Notes history** — lead detail-এ আগের সব note দেখা যায়।

**Manage (manage.bdtuition.com)**
- **Approve Tuition** — lead detail থেকে approve করলে lead status
  আপনা-আপনি **Available** হয়।
- **Assign Teacher** — lead detail / assignments থেকে teacher বাছলে
  assignment তৈরি হয় আর lead status আপনা-আপনি **Booked** হয়।
- **Manage All Assignments** — assignment detail-এ comment-এর পাশেও
  **Cancellation Pending** badge দেখায় (শুধু status cell-এ নয়)।
  Views: All / Mine (নিজের booked করা) / Complete / Canceled /
  Reports। Standalone create screen থেকে tuition + teacher বেছে
  assignment বানানো যায় (lead আপনা-আপনি Booked হয়)। Assignment
  detail থেকে Call Teacher / Call Guardian (masked Issabel bridge,
  নম্বর কখনো অ্যাপে আসে না), call recordings (PBX, signed URL-এ Play)
  আর comments add/delete করা যায়। **Cancellation Requests** list-এ
  pending cancellation গুলো দেখায় — approve/reject শুধু admin-ই
  করতে পারে (অন্যরা 403 পায়)।
- **Manage Tuitions** — tuition list থেকে tap করলে সেই tuition-এর
  View Details খোলে (call / approve / assign সব ওখানেই)।
- **Guardian Requirement** — lead detail-এ guardian requirement আর
  preferred-university field দেখায় (tuition-এ থাকলে)।
- **Copy buttons** — lead detail-এ tuition code, guardian phone আর
  address-এর পাশে copy বোতাম।

**Zone / tuition code:** tuition code বানানোর zone-fallback (address-এর
প্রথম শব্দ) Manage-এর import logic — এটা অ্যাপের কাজ নয়, panel-এর
সার্ভার-সাইড code-এই থাকে, তাই এর জন্য কোনো নতুন API লাগে না।

**Impersonate / Login-as-staff:** এটা admin-only ফিচার (admin অন্য
staff হয়ে ঢোকে) — staff অ্যাপে এটা ইচ্ছা করে দেওয়া হয়নি।

## My Tuition (নতুন — 8 Dec 2026)

অ্যাপের **My Tuition** ট্যাব = Call panel-এর `mohaqtzn_call.leads`
টেবিলে যেই lead-গুলোর `assigned_to` = লগইন করা **Call staff**-এর id।
ওয়েবসাইটের (call.bdtuition.com/staff/index.php, lead_meta.php,
lead_approve.php, api/save_note.php) একই টেবিল/কলাম — কোনো আলাদা
মডেল বানানো হয়নি।

**কে ঢুকতে পারবে:** Call staff সরাসরি (নিজের id)। Manage agent/admin
login-ও চলবে, যদি তার username দিয়ে `mohaqtzn_call.users`-এ মিলে যায়
(৯টা username দুই জায়গাতেই আছে, যেমন arko)। মিল না থাকলে প্রতিটা
My Tuition endpoint 403 দেবে: *"No Call staff account is linked to
this login — My Tuition is for Call staff."* অন্য staff-এর lead খুললে
404 আসবে (403 নয় — lead আছে কিনা বোঝা যাবে না)।

**দেখানোর নিয়ম:** medium/subject/days/time/duration/gender/
requirement/salary — `t_*` কলামে কিছু থাকলে সেটা, না থাকলে base
কলাম। Guardian-এর ফোন সব response-এ masked (`01XXX-XXXXXX`)।

| Endpoint | কাজ |
|---|---|
| `GET /staff/my-tuitions?search=&status=&folder=&page=` | নিজের lead list, 24/page, নতুন আগে। search: serial_no/name/class/area (ফোন দিয়ে নয়)। status: ১০টার যেকোনো একটা। folder: `all` / `0` (folder ছাড়া) / `{id}`। Response-এ `my_tuitions`, `folders`, `total`, `total_all`, `no_folder`, `page`, `total_pages`, `linked_call_staff`, `call_staff_id`। প্রতিটা lead-এ last 5 note, `has_called`, `approved`। |
| `GET /staff/my-tuitions/{id}` | একটা lead-এর detail + `manage_tuition_id` / `manage_status` + last 5 note + linked tuition-এর last 5 assignment (masked)। |
| `POST /staff/my-tuitions/{id}/call` | Masked click-to-call (আগের callCallLead-এর মতো PBX bridge) + `call_logs`-এ audit row। Response: `log_id`। |
| `POST /staff/my-tuitions/{id}/status` `{status, note?}` | Status বদল। শুধু এই ৭টা: New, Called, Interested, Follow Up, Not Interested, Converted, Transferred। **Booked / Cancelled হাতে বসানো যাবে না (422)।** note থাকলে (max 1000) `notes`-এ যায়, colour `#fff3cd`। Converted হলে Manage-এ auto-import হয় (নিচে দেখুন)। |
| `POST /staff/my-tuitions/{id}/approve` | Approve। শর্ত: lead sold নয়, আর **আগে guardian-কে call করা থাকতে হবে** (call_logs-এ row না থাকলে 422: "Call the guardian first…")। Linked Manage tuition Unapproved/Rejected থাকলে Available হয় (`status_changed_by='Call Panel'`) আর lead-এর status হয় `Available for Tutor`, `manage_hold=0`। `assigned_to` মোছা হয় না। |
| `POST /staff/my-tuitions/{id}/assign-teacher` `{teacher_id}` | Linked Manage tuition-এ teacher assign। শর্ত: Manage tuition থাকতে হবে আর Available হতে হবে (বা lead `Available for Tutor`)। Assignment তৈরি হয়, tuition `booked` হয়। **Call lead-এর status এখানে বদলানো হয় না** — ১ মিনিটের Manage sync সেটা Booked করে (response message-এও লেখা থাকে)। Response: `assignment_id`। |
| `POST /staff/my-tuitions/{id}/note` `{note, color?}` | Web note যোগ (max 1000)। colour ৭টা palette-র একটা হতে হবে, না হলে `#ffffff`। |
| `POST /staff/my-tuitions/{id}/cancel-request` `{reason}` | Cancel request (reason max 500)। আগেই pending থাকলে বা lead Cancelled হলে 422। `cancel_status='pending'`, `cancel_reason`, `cancel_requested_by/at`, `cancel_pushed=0` বসে, আর গোলাপি note যায়: "Cancel request: \<reason\>" (`#ffd6e7`)। |
| `PUT /staff/my-tuitions/{id}` | Lead edit: class, medium, subject, days, time, duration, gender, requirement, salary, area। প্রতিটা field-এ `t_*` আর base — দুই কলামেই লেখা হয় (ওয়েবসাইটের মতো)। |
| `GET /staff/my-tuitions/folders` | নিজের folder list (count সহ) + `total_all` / `no_folder`। |
| `POST /staff/my-tuitions/folders` `{name}` | Folder বানানো (name max 60, সর্বোচ্চ ৩০টা)। |
| `DELETE /staff/my-tuitions/folders/{id}` | Folder মোছা (আগে তার lead-link গুলো মোছে)। |
| `POST /staff/my-tuitions/{id}/move` `{folder_id}` | Folder-এ সরানো। `folder_id=0` মানে folder থেকে সরানো। অন্য staff-এর folder হলে 404। |

**Converted → Manage auto-import:** status Converted হলে ওয়েবসাইটের
auto-import-এর মতো `mohaqtzn_wp37.tuitions`-এ row বসে — শুধু তখনই,
যদি `gurdian_serial = serial_no` দিয়ে আগে থেকে কোনো row না থাকে।
status `Unapproved`, `status_changed_by='Call Panel'`। শুধু যেই
কলাম আসলেই আছে, সেটাই লেখা হয়।

**Status-এর নিয়ম (Call lead):** হাতে বসানো যায় — New, Called,
Interested, Follow Up, Not Interested, Converted, Transferred।
Booked (teacher assign হলে আপনা-আপনি) আর Cancelled (শুধু admin
approve করলে) — হাতে বসাতে গেলে 422।

তারপর আসল staff account দিয়ে login টেস্ট:

```bash
curl -X POST https://panel.bdtuition.com/api/staff/login \
  -H "Accept: application/json" \
  -H "Content-Type: application/json" \
  -d '{"login":"<staff-username>","password":"<staff-password>"}'
```

`"success":true` আর একটা `token` ফেরত এলে backend তৈরি — তারপর অ্যাপে
Staff Login দিয়ে ঢুকুন।

---

## App Permissions (নতুন — 8 Dec 2026)

অ্যাপের কোন staff কোন ফিচার দেখতে/ব্যবহার করতে পারবে, সেটা এখন
**Manage website-এর `agent_permissions` টেবিল** (`mohaqtzn_wp37`,
`agent_id` + `permission`) থেকে আসে — ওয়েবসাইটে admin যেই `app.*`
permission দেবে, অ্যাপে সেই ফিচারই খুলবে। নতুন ফাইল দুটো:

- `app/Support/AppPermissions.php` — ৩৩টা `app.*` ability-র তালিকা
  (App (Call) ৯টা + App (Manage) ২৪টা, Manage side-এর তালিকার সঙ্গে
  হুবহু একই string), website permission থেকে app permission-এ
  বানানোর map (পুরনো agent-দের জন্য legacy fallback), আর
  `effectiveForUser()` / `has()` helper।
- `app/Http/Middleware/EnsureAppPermission.php` — প্রতিটা staff
  route-এ একটা ability বসানো আছে (`routes/staff_api.php` দেখুন);
  ability না থাকলে 403 JSON আসে: *"You do not have access to this
  feature. Ask the admin."* Login, logout, GET profile আর signed
  recording URL-এ gate নেই।

**কার কী permission (effective rules):**
- Manage **admin** — সব ৩৩টা।
- Manage **agent** — তার explicit `app.*` row-গুলো। একটাও `app.*`
  row না থাকলে website permission থেকে map দিয়ে বানানো হয় (legacy
  fallback)। যেকোনো app permission পেলেই `app.notifications` আর
  `app.change_password`-ও পায়।
- **Call staff** — একই username-এর Manage agent থাকলে তার
  permission; না থাকলে Call core set (dashboard, my-tuition,
  call-leads, call-logs, recordings, demos, call-guardian, approve,
  assign-teacher, chat, notifications, change-password)।
- Login আর profile response-এ `staff.app_permissions` (sorted array)
  থাকে — অ্যাপ সেই array দেখে menu লুকায়/দেখায়; API-ও একই তালিকা
  দিয়ে route gate করে।

**Deploy-এ যাচাই:** `agent_permissions` টেবিল না থাকলে বা DB error
হলে agent কোনো permission পায় না (fail closed — 403 আসবে, ভুল করে
খুলে যাবে না)। `deploy.sh`-এর নতুন step 8 দেখুন।

## Status-এর নিয়ম (অফিসের আসল নিয়ম)

অ্যাপ থেকে staff শুধু এই status-গুলো বসাতে পারবে: **new / contacted /
available / pending**।

- **Booked** — teacher assign হলে আপনা-আপনি হবে, হাতে বসানো যাবে না।
- **Cancelled** — শুধু admin cancel approve করলে হবে, হাতে বসানো যাবে না।

এই দুটো বসাতে গেলে backend 422 দিয়ে পরিষ্কার কারণ জানিয়ে দেবে।

## Lead মানে কী?

Lead = `tuitions` টেবিলের একটা row। Guardian tuition post করলেই সেটা lead।
Guardian-এর নাম/ফোন tuition-এ `gurdian_name` / `gurdian_number` কলামে
থাকে (বানান "gurdian" — আসল কলাম যেমন, তেমনই)।
