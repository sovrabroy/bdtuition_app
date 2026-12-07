# Staff Backend — cPanel-এ বসানোর নিয়ম (বাংলা)

এই ফোল্ডারের সব ফাইল **`panel.bdtuition.com`** অ্যাপে যাবে — কারণ মোবাইল অ্যাপ
`https://panel.bdtuition.com/api` কে কল করে। `manage.bdtuition.com`-এ নয়।

⚠️ কোনো পুরনো ফাইল মুছবেন না বা বদলাবেন না। শুধু নিচের নতুন ফাইলগুলো কপি করবেন
আর routes/api.php-তে একটা লাইন যোগ করবেন।

---

## ⚠️ Deploy-এর আগে ২টা জিনিস Sourav-কে confirm করতেই হবে

### Check 1 — Staff টেবিলের আসল নাম কী?
Staff login **আগের call panel-এর staff account** দিয়েই হবে — এই প্যাকেজে
কোনো নতুন staff account বা staff টেবিল বানানো হয় না, কোনো password-ও
বসানো হয় না।

Panel-এর database-এ গিয়ে একবার চালান:

```sql
SHOW TABLES LIKE '%staff%';
```

যে নাম পাবেন (ধরুন `staff`), সেটা panel-এর `.env`-এ বসান:

```
STAFF_TABLE=staff
```

- টেবিলটা যদি **call database-এ** থাকে (panel database-এ নয়), তাহলে
  `config/database.php`-এ ওই database-এর একটা দ্বিতীয় connection বানিয়ে
  `.env`-এ `STAFF_DB_CONNECTION=call` বসাতে হবে।
- Password কোন কলামে আছে, সেটা `STAFF_PASSWORD_COLUMN` (ডিফল্ট `password`)।
- Login-এ username / email / phone — যেটা টেবিলে আছে, সেটাই মিলিয়ে দেখা হবে।

**এই নামটা না মিললে staff login 503 দেবে** ("Staff accounts are not set up
on this server yet") — অ্যাপ কখনো ভুয়া login দেখাবে না।

### Check 2 — Staff password কীভাবে hash করা?
- **bcrypt হলে কিছু করতে হবে না** — Laravel `Hash::check` দিয়েই মিলবে।
- **MD5 হলে** `.env`-এ `STAFF_ALLOW_LEGACY_MD5=true` বসান। প্রথম MD5 login
  সফল হলে password আপনা-আপনি bcrypt-এ বদলে যাবে, পরের বার থেকে bcrypt।
- অন্য কোনো scheme হলে (যেমন plain text) Flint-কে জানান — আন্দাজে বসাবেন না।

---

## ধাপ ১ — ফাইলগুলো এই জায়গায় আপলোড করুন

| এই ফোল্ডারের ফাইল | panel.bdtuition.com-এ যেখানে যাবে |
|---|---|
| `config/staff.php` | `config/staff.php` |
| `app/Models/Staff.php` | `app/Models/Staff.php` |
| `app/Http/Controllers/Api/StaffAuthController.php` | `app/Http/Controllers/Api/StaffAuthController.php` |
| `app/Http/Controllers/Api/StaffController.php` | `app/Http/Controllers/Api/StaffController.php` |
| `database/migrations/2026_12_07_000001_create_staff_call_notes_table.php` | `database/migrations/` (একই নামে) |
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
(call note-গুলো রাখার জন্য)। Staff টেবিলে হাত পড়বে না।

## ধাপ ৪ — কাজ করছে কিনা পরীক্ষা করুন

```bash
php artisan route:list | grep staff
```

১০টা staff route দেখা উচিত (login, logout, profile, dashboard, leads,
lead detail, status, call-note, assignments, tuitions, teachers)।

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
