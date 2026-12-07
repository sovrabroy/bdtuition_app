<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Staff;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Validator;

/**
 * Staff authentication for the mobile app (login / logout / profile).
 * Mirrors GuardianAuthController: on success returns a Sanctum bearer
 * token plus the staff record. All NEW — no existing controller touched.
 *
 * Credentials are the staff's EXISTING call-panel credentials. No staff
 * account is created here and no password is ever invented or seeded.
 * Which table/columns are used is set in config/staff.php (STAFF_TABLE).
 */
class StaffAuthController extends Controller
{
    /**
     * Schema builder for the STAFF database (the call DB when
     * STAFF_DB_CONNECTION is set). The staff table lives in the call
     * database, NOT the panel database — and the panel database has
     * its own `users` table, so an unscoped Schema check would read
     * the WRONG table. Confirmed live 8 Dec 2026: staff accounts are
     * the call panel's `users` table in mohaqtzn_call (bcrypt).
     */
    private function staffSchema()
    {
        $conn = config('staff.connection');
        return $conn
            ? Schema::connection($conn)
            : Schema::connection(config('database.default'));
    }

    /** Query builder bound to the staff connection (for writes). */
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

        $table = config('staff.table', 'staff');
        if (! $this->staffSchema()->hasTable($table)) {
            return response()->json([
                'success' => false,
                'message' => 'Staff accounts are not set up on this server yet. '
                    . 'Ask the admin to confirm the staff table (STAFF_TABLE).',
            ], 503);
        }

        $loginCols = array_values(array_intersect(
            config('staff.login_columns', ['username', 'email', 'phone']),
            $this->staffSchema()->getColumnListing($table)
        ));
        if (empty($loginCols)) {
            return response()->json([
                'success' => false,
                'message' => 'Staff login is not configured on this server yet.',
            ], 503);
        }

        $staff = Staff::query();
        $staff->where(function ($q) use ($loginCols, $request) {
            foreach ($loginCols as $col) {
                $q->orWhere($col, $request->login);
            }
        });
        $staff = $staff->first();

        $passwordCol = config('staff.password_column', 'password');
        $stored = $staff ? ($staff->getAttribute($passwordCol) ?? '') : '';

        if (! $staff || ! $this->checkPassword($request->password, (string) $stored, $staff, $passwordCol)) {
            return response()->json([
                'success' => false,
                'message' => 'Invalid username/email/phone or password',
            ], 401);
        }

        $token = $staff->createToken('staff-app')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Login successful',
            'token'   => $token,
            'staff'   => $this->present($staff),
        ]);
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
        return response()->json([
            'success' => true,
            'staff'   => $this->present($request->user()),
        ]);
    }

    /**
     * bcrypt first. Legacy MD5 only when STAFF_ALLOW_LEGACY_MD5=true, and
     * a successful legacy login is re-hashed to bcrypt immediately.
     */
    private function checkPassword(string $plain, string $stored, Staff $staff, string $passwordCol): bool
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
            // Scoped to the STAFF connection — the staff table is not
            // in the panel database.
            $this->staffDb()->table(config('staff.table', 'staff'))
                ->where('id', $staff->id)
                ->update([$passwordCol => Hash::make($plain)]);
            return true;
        }
        return false;
    }

    private function present(Staff $s): array
    {
        $cols = $this->staffSchema()->getColumnListing(config('staff.table', 'staff'));
        $out = ['id' => $s->id];
        foreach (['name', 'username', 'email', 'phone', 'role', 'extension'] as $c) {
            if (in_array($c, $cols, true)) {
                $out[$c] = $s->getAttribute($c);
            }
        }
        return $out;
    }
}
