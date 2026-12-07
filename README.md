# BDTuition App — Teacher · Guardian · Staff

Flutter app for BDTuition (Bangladesh). One app, three panels, one backend
host: `https://panel.bdtuition.com/api`. Green + gold premium theme.
Facebook login is disabled (placeholder FB keys — see
`lib/config/app_features.dart`).

## Panels

### Teacher panel (complete, live)
Login / register / OTP, dashboard, tuition list + detail + apply, demo
check-in with OTP verification, payments (bKash), profile, masked
guardian click-to-call (via Issabel — the guardian number never reaches
the app), favourites, nearby-tuition push notifications.

### Guardian panel (complete in app, backend LIVE)
- Login / signup with phone or email + password.
- Home: assigned teacher(s) — matched by the guardian's phone against
  `tuitions.gurdian_number` — with review button.
- **My Requests** tab: tutor requests (`GET /guardian/requests`) and
  **My Reviews** tab: reviews left (`GET /guardian/reviews`), both with
  honest empty states and refresh. Apply for a tutor + review flows
  show friendly API errors (no raw dumps).
- **Profile** tab: account details from the server + logout.
- Splash restores a guardian session straight to Guardian Home.

Backend: `guardian_backend/` — already deployed (verified 7 Dec 2026:
`POST /guardian/login` with wrong credentials returns 401
"Invalid phone/email or password", not 404). Deploy steps are in
`guardian_backend/README_BANGLA.md`.

### Staff panel — ONE unified panel: Call + Manage (complete in app, backend NOT deployed yet)
One staff login/session for **both** staff websites — no second login:
- **Call side (call.bdtuition.com):** Call Leads (status filter incl.
  Available/Pending + search), lead View Details with **copy buttons**
  (tuition code, guardian phone, address), **Call Guardian** (masked
  Issabel bridge — backend rings the staff member's own phone first),
  **Call Logs** (with Play Recording when a recording URL exists),
  **Demo Classes** (scheduled demos + OTP verification status),
  previous **call notes** shown in lead detail, guardian requirement +
  preferred-university field in lead detail.
- **Manage side (manage.bdtuition.com):** Manage Assignments (tap for
  detail — comment with **Cancellation Pending badge next to the
  comment** as well as in the status cell), Manage Tuitions (tap a
  tuition to open its View Details), **Approve Tuition** from lead
  detail (status becomes Available), **Assign Teacher** from lead
  detail (assignment is created and the lead becomes Booked
  automatically), Teachers list, Guardian Requests list.
- Home dashboard groups quick actions under **Call Panel** and
  **Manage Panel**; counts now include Cancelled leads.
- Lead detail: full lead info, status change **via the API only**
  (new / contacted / available / pending), and a call-note field.
  Booked is set automatically on teacher assignment and Cancelled only
  on admin approval — the backend refuses both by hand (422 + reason).
- Until the backend is deployed, staff login fails honestly with the
  API error (currently 404 "route could not be found"). **No fake
  login, no fake leads.**
- Deliberately NOT in the app: admin-only **Impersonate / Login-as-
  staff**, and the zone-fallback tuition-code rule (that is Manage's
  server-side import logic, not an app feature).

Backend: `staff_backend/` (Laravel, mirrors `guardian_backend/`).
Deploy steps + the 2 things Sourav must confirm first are in
`staff_backend/README_BANGLA.md`:
1. The real staff table name (`STAFF_TABLE` in `.env`, default `staff`
   is a guess) — and whether it lives in the panel DB or the call DB.
2. How staff passwords are hashed (bcrypt = nothing to do; MD5 =
   `STAFF_ALLOW_LEGACY_MD5=true`, auto re-hash on first login).

## Role flow

```
Splash → teacher session? → Teacher Home
       → guardian session? → Guardian Home
       → staff session? → Staff Home
       → none → Welcome (Hire a Tutor / Become a Tutor / Staff Login / Sign In)
```

Each role keeps its own token (`teacher_auth_token`,
`guardian_auth_token`, `staff_auth_token`), so sessions never clash.

## How to run

```bash
flutter pub get
flutter run
```

Release build (falls back to debug signing when `android/key.properties`
is absent — Play Store upload needs the real keystore):

```bash
flutter build apk --release
```

## Live vs needs-deploy (verified 7 Dec 2026, no credentials used)

| Endpoint | Result |
|---|---|
| `GET /tuitions/count` | live — `{"success":true,"count":102}` |
| `POST /guardian/login` (wrong creds) | live — 401 "Invalid phone/email or password" |
| `POST /staff/login` (test creds) | **404 — backend not deployed yet** |

## Repo layout

- `lib/` — Flutter app (config, providers, services, screens per role)
- `guardian_backend/` — Laravel guardian API (deployed)
- `staff_backend/` — Laravel staff API (to deploy)
- `backend_snippets/` — click-to-call / Issabel snippets for the panel
- `release/` — release notes / changelog
- `NOTIFICATIONS_SETUP.md` — push notification setup
