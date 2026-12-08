<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ManageAdmin;
use App\Models\ManageAgent;
use App\Models\Staff;
use App\Support\AppPermissions;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Validator;

/**
 * UNIFIED staff authentication for the mobile app (login / logout /
 * profile). ONE login accepts BOTH staff groups, because Sourav's
 * staff panel is two websites in one place in the app:
 *
 *   1. MANAGE staff (the MAIN staff) — manage.bdtuition.com
 *      a. Agents: `agents` table in the PANEL database
 *         (mohaqtzn_wp37), 83 rows, role agent / super_agent.
 *         Passwords are PLAINTEXT in that table (the Manage website
 *         itself compares them plainly), so they are checked with a
 *         constant-time plain comparison here and NEVER re-hashed —
 *         re-hashing would break the Manage website login.
 *      b. Admin: `admin` table in the panel database, 1 row
 *         (username b-tuition), bcrypt password.
 *   2. CALL staff — call.bdtuition.com
 *      `users` table in the CALL database (mohaqtzn_call, via
 *      STAFF_DB_CONNECTION), 11 active staff, bcrypt passwords.
 *
 * RESOLUTION RULE (deterministic, documented): sources are tried in
 * the order Manage Agent → Manage Admin → Call Staff, and the FIRST
 * source whose password verifies wins. A username that exists in
 * more than one source (9 usernames exist in both Call users and
 * Agents, e.g. arko / siam / maruf) therefore logs in with whichever
 * of its passwords the person types — Manage or Call — and the
 * response tags the winning source in `staff.source`
 * (`manage_agent` / `manage_admin` / `call`). When the SAME password
 * verifies in more than one source, Manage wins, because Manage
 * staff are the main staff.
 *
 * Sanctum tokens are always created on the PANEL database
 * (StaffToken), whichever source the person came from. No staff
 * account is created here and no password is ever invented, seeded
 * or re-hashed.
 */
class StaffAuthController extends Controller
{
    /**
     * Schema builder for the CALL database (STAFF_DB_CONNECTION).
     * The panel database has its own `users` table (empty), so an
     * unscoped Schema check would read the WRONG table.
     */
    private function staffSchema()
    {
        $conn = config('staff.connection');
        return $conn
            ? Schema::connection($conn)
            : Schema::connection(config('database.default'));
    }

    /** Query builder bound to the staff (call) connection. */
    private function staffDb()
    {
        $conn = config('staff.connection');
        return $conn
            ? \DB::connection($conn)
            : \DB::connection(config('database.default'));
    }

    public function login(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'login'    => 'required|string',   // username, email or phone
            'password' => 'required|string',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => $validator->errors()->first(),
            ], 422);
        }

        $login = $request->login;
        $password = $request->password;

        // --- 1. Manage Agent (agents table, panel DB, plaintext) ---
        $agent = $this->findAgent($login);
        if ($agent && $this->checkAgentPassword($password, (string) ($agent->password ?? ''))) {
            return $this->issueToken($agent, 'manage_agent');
        }

        // --- 2. Manage Admin (admin table, panel DB, bcrypt) ---
        $admin = $this->findAdmin($login);
        if ($admin && Hash::check($password, (string) ($admin->password ?? ''))) {
            return $this->issueToken($admin, 'manage_admin');
        }

        // --- 3. Call Staff (call DB users table, bcrypt) ---
        $table = config('staff.table', 'staff');
        if ($this->staffSchema()->hasTable($table)) {
            $staff = $this->findCallStaff($login, $table);
            if ($staff) {
                $passwordCol = config('staff.password_column', 'password');
                $stored = (string) ($staff->getAttribute($passwordCol) ?? '');
                if ($this->checkCallPassword($password, $stored, $staff, $passwordCol)) {
                    return $this->issueToken($staff, 'call');
                }
            }
        }

        return response()->json([
            'success' => false,
            'message' => 'Invalid username/email/phone or password',
        ], 401);
    }

    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json([
            'success' => true,
            'message' => 'Logged out',
        ]);
    }

    /**
     * Change the staff member's own password — POST /staff/change-password.
     *
     * Per source, exactly how that source stores passwords:
     * - Manage Agent: the agents table stores PLAINTEXT (the Manage
     *   website compares it plainly), so the new password is written
     *   back PLAINTEXT with a direct query — NEVER hashed, or the
     *   Manage website login breaks for that agent.
     * - Manage Admin: bcrypt (Hash::make, direct query — the model
     *   has a 'hashed' cast, so going through the model would
     *   double-hash).
     * - Call Staff: bcrypt on the Call DB users table (direct query
     *   on that connection, for the same double-hash reason — the
     *   Staff model also has a 'hashed' cast).
     *
     * The current password must verify first, in the same way login
     * verifies it for that source.
     */
    public function changePassword(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'current_password' => 'required|string',
            'new_password' => 'required|string|min:6|confirmed',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }

        $user = $request->user();
        $source = static::sourceOf($user);
        $current = $request->current_password;
        $new = $request->new_password;

        if ($source === 'manage_agent') {
            $stored = (string) ($user->password ?? '');
            if ($stored === '' || ! $this->checkAgentPassword($current, $stored)) {
                return response()->json([
                    'success' => false, 'message' => 'Current password is wrong.',
                ], 422);
            }
            // PLAINTEXT on purpose — see the class docblock.
            \DB::table('agents')->where('id', $user->id)->update(['password' => $new]);
        } elseif ($source === 'manage_admin') {
            if (! Hash::check($current, (string) ($user->password ?? ''))) {
                return response()->json([
                    'success' => false, 'message' => 'Current password is wrong.',
                ], 422);
            }
            \DB::table('admin')->where('id', $user->id)->update(['password' => Hash::make($new)]);
        } else {
            $table = config('staff.table', 'staff');
            $passwordCol = config('staff.password_column', 'password');
            $stored = (string) ($user->getAttribute($passwordCol) ?? '');
            // Guard Hash::check: it throws on a non-bcrypt stored value.
            $ok = $stored !== '' && preg_match('/^\$2[aby]\$/', $stored)
                && Hash::check($current, $stored);
            if (! $ok && config('staff.allow_legacy_md5')
                && preg_match('/^[a-f0-9]{32}$/i', $stored)
                && hash_equals(strtolower($stored), md5($current))) {
                $ok = true;
            }
            if (! $ok) {
                return response()->json([
                    'success' => false, 'message' => 'Current password is wrong.',
                ], 422);
            }
            $this->staffDb()->table($table)
                ->where('id', $user->id)
                ->update([$passwordCol => Hash::make($new)]);
        }

        return response()->json([
            'success' => true,
            'message' => 'Password changed.',
        ]);
    }

    public function profile(Request $request)
    {
        $user = $request->user();

        return response()->json([
            'success' => true,
            'staff'   => $this->present($user),
        ]);
    }

    /**
     * M37 — Edit the staff member's OWN profile (PUT /staff/profile).
     *
     * Only safe identity fields, and only into columns that exist:
     * - Manage Agent (agents: name, phone_number, extension — the
     *   columns the model doc confirms). Username, password, status
     *   and role are NEVER writable here (password has its own
     *   change-password endpoint).
     * - Manage Admin (admin: extension only — the table has no name
     *   or email column).
     * - Call Staff: name / phone / phone_number / email, when the
     *   Call DB users table has those columns.
     */
    public function updateProfile(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'name' => 'nullable|string|max:255',
            'phone' => 'nullable|string|max:30',
            'phone_number' => 'nullable|string|max:30',
            'email' => 'nullable|string|max:255',
            'extension' => 'nullable|string|max:20',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false, 'message' => $validator->errors()->first(),
            ], 422);
        }

        $user = $request->user();
        $source = static::sourceOf($user);
        $phone = $request->input('phone_number', $request->input('phone'));

        if ($source === 'manage_agent') {
            $cols = Schema::getColumnListing('agents');
            $row = [];
            foreach (['name' => $request->input('name'),
                      'phone_number' => $phone,
                      'extension' => $request->input('extension')] as $col => $value) {
                if (in_array($col, $cols, true) && $value !== null && $value !== '') {
                    $row[$col] = $value;
                }
            }
            if (empty($row)) {
                return response()->json(['success' => false, 'message' => 'Nothing to update.'], 422);
            }
            \DB::table('agents')->where('id', $user->id)->update($row);
        } elseif ($source === 'manage_admin') {
            $cols = Schema::getColumnListing('admin');
            if (! in_array('extension', $cols, true) || ! $request->filled('extension')) {
                return response()->json(['success' => false, 'message' => 'Nothing to update.'], 422);
            }
            \DB::table('admin')->where('id', $user->id)
                ->update(['extension' => $request->input('extension')]);
        } else {
            $table = config('staff.table', 'staff');
            $cols = $this->staffSchema()->getColumnListing($table);
            $row = [];
            foreach (['name' => $request->input('name'),
                      'phone' => $phone, 'phone_number' => $phone,
                      'email' => $request->input('email'),
                      'extension' => $request->input('extension')] as $col => $value) {
                if (in_array($col, $cols, true) && $value !== null && $value !== '') {
                    $row[$col] = $value;
                }
            }
            if (empty($row)) {
                return response()->json(['success' => false, 'message' => 'Nothing to update.'], 422);
            }
            $this->staffDb()->table($table)->where('id', $user->id)->update($row);
        }

        // Re-read the user so the response shows the saved values.
        $fresh = $request->user()->fresh();
        return response()->json([
            'success' => true,
            'message' => 'Profile updated.',
            'staff' => $this->present($fresh ?? $user, $source),
        ]);
    }

    // ---- source lookups -------------------------------------------------

    /** Manage Agent by username or phone_number. */
    private function findAgent(string $login): ?ManageAgent
    {
        if (! Schema::hasTable('agents')) {
            return null;
        }
        return ManageAgent::query()
            ->where(function ($q) use ($login) {
                $q->where('username', $login)
                  ->orWhere('phone_number', $login);
            })
            ->first();
    }

    /** Manage Admin by username. */
    private function findAdmin(string $login): ?ManageAdmin
    {
        if (! Schema::hasTable('admin')) {
            return null;
        }
        return ManageAdmin::query()->where('username', $login)->first();
    }

    /** Call Staff by username / email / phone (columns that exist). */
    private function findCallStaff(string $login, string $table): ?Staff
    {
        $loginCols = array_values(array_intersect(
            config('staff.login_columns', ['username', 'email', 'phone']),
            $this->staffSchema()->getColumnListing($table)
        ));
        if (empty($loginCols)) {
            return null;
        }
        return Staff::query()
            ->where(function ($q) use ($loginCols, $login) {
                foreach ($loginCols as $col) {
                    $q->orWhere($col, $login);
                }
            })
            ->first();
    }

    // ---- password checks ------------------------------------------------

    /**
     * Agent passwords are PLAINTEXT (Manage web compares them plainly).
     * Accept bcrypt too, in case one is ever migrated, but NEVER
     * re-hash: writing a bcrypt hash back would break the Manage
     * website login for that agent.
     */
    private function checkAgentPassword(string $plain, string $stored): bool
    {
        if ($stored === '') {
            return false;
        }
        // Only call Hash::check on a real bcrypt hash: Laravel's
        // BcryptHasher throws "This password does not use the Bcrypt
        // algorithm" on a plaintext stored value, which would 500 the
        // login AND the change-password endpoint for every Manage agent
        // (their passwords are plaintext on the server).
        if (preg_match('/^\$2[aby]\$/', $stored) && Hash::check($plain, $stored)) {
            return true;
        }
        return hash_equals($stored, $plain);
    }

    /** Call staff: bcrypt first, legacy MD5 only when configured. */
    private function checkCallPassword(string $plain, string $stored, Staff $staff, string $passwordCol): bool
    {
        if ($stored === '') {
            return false;
        }
        // Same guard as checkAgentPassword: Hash::check throws on a
        // non-bcrypt stored value instead of returning false.
        if (preg_match('/^\$2[aby]\$/', $stored) && Hash::check($plain, $stored)) {
            return true;
        }
        if (config('staff.allow_legacy_md5')
            && preg_match('/^[a-f0-9]{32}$/i', $stored)
            && hash_equals(strtolower($stored), md5($plain))) {
            // Direct query update (not via the model) so the model's
            // 'hashed' password cast cannot double-hash the new value.
            $this->staffDb()->table(config('staff.table', 'staff'))
                ->where('id', $staff->id)
                ->update([$passwordCol => Hash::make($plain)]);
            return true;
        }
        return false;
    }

    // ---- token + presentation -------------------------------------------

    private function issueToken($user, string $source)
    {
        $token = $user->createToken('staff-app')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Login successful',
            'token'   => $token,
            'staff'   => $this->present($user, $source),
        ]);
    }

    /**
     * Source of a token's user, from the tokenable model class.
     * Used by profile() and by StaffController (call-log scoping,
     * call-note attribution) — the token alone does not say which
     * staff group the person came from.
     */
    public static function sourceOf($user): string
    {
        if ($user instanceof ManageAgent) {
            return 'manage_agent';
        }
        if ($user instanceof ManageAdmin) {
            return 'manage_admin';
        }
        return 'call';
    }

    /** Public presentation of any staff user, tagged with its source. */
    private function present($user, ?string $source = null): array
    {
        $source = $source ?? static::sourceOf($user);
        $out = [
            'id' => $user->id,
            'source' => $source,
            // App Permissions (8 Dec 2026): sorted app.* abilities this
            // user effectively has — the app hides/shows its menus from
            // this, and the API enforces the same list per route. Set
            // here once, so login (issueToken), profile AND updateProfile
            // all expose it. Manage admin gets all 33; Manage agent
            // gets their explicit app.* rows (or the legacy website
            // derivation when they have none); Call staff gets their
            // linked agent's set, or the Call core set when unlinked.
            'app_permissions' => AppPermissions::effectiveForUser($user, $source),
        ];
        foreach (['name', 'username', 'email', 'phone', 'phone_number', 'role', 'extension', 'status'] as $c) {
            $v = $user->getAttribute($c);
            if ($v !== null) {
                $out[$c] = $v;
            }
        }
        // The admin table has NO name column (id, username, password,
        // extension) — the profile used to fall back to the generic
        // 'Staff'. Show the admin's username as the display name.
        if ($source === 'manage_admin' && empty($out['name'])) {
            $out['name'] = $out['username'] ?? 'Admin';
        }
        // Agents have no `role` column value other than agent /
        // super_agent, and the admin table has no role column at all.
        if ($source === 'manage_admin' && empty($out['role'])) {
            $out['role'] = 'admin';
        }
        if ($source === 'manage_agent' && empty($out['role'])) {
            $out['role'] = 'agent';
        }
        return $out;
    }
}
