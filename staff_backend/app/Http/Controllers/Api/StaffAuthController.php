<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ManageAdmin;
use App\Models\ManageAgent;
use App\Models\Staff;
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

    public function profile(Request $request)
    {
        $user = $request->user();

        return response()->json([
            'success' => true,
            'staff'   => $this->present($user),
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
        if (Hash::check($plain, $stored)) {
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
        if (Hash::check($plain, $stored)) {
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
        ];
        foreach (['name', 'username', 'email', 'phone', 'phone_number', 'role', 'extension', 'status'] as $c) {
            $v = $user->getAttribute($c);
            if ($v !== null) {
                $out[$c] = $v;
            }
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
