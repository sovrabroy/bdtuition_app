<?php

namespace App\Support;

use App\Http\Controllers\Api\StaffAuthController;
use App\Models\ManageAgent;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * App Permissions — which staff-app features a logged-in staff member
 * may use (the staff-API half of the App Permissions feature, 8 Dec 2026).
 *
 * The Manage website owns the `agent_permissions` table in the PANEL
 * database (mohaqtzn_wp37): one row per (agent_id, permission), with
 * website abilities like `tuitions.view` and the newer `app.*`
 * abilities grouped "App (Call)" / "App (Manage)". The Manage side
 * assigns the `app.*` rows per agent on the website and seeds existing
 * agents from their website permissions. This class only READS that
 * table — it never writes permissions, never creates agents, and never
 * touches any password.
 *
 * ABILITY STRINGS MUST STAY IDENTICAL to the Manage side's list
 * (same 33 strings, same groups). The app hides/shows its menus from
 * the `app_permissions` array in the login/profile responses, and the
 * EnsureAppPermission middleware enforces the same list per route.
 *
 * EFFECTIVE-PERMISSION RULES (exactly as specified):
 * - Manage admin (`manage_admin`) → ALL app.* abilities.
 * - Manage agent (`manage_agent`) → the agent's explicit `app.*` rows
 *   in agent_permissions. If the agent has ZERO app.* rows, derive
 *   from their website permissions with WEBSITE_TO_APP (LEGACY
 *   FALLBACK — for agents seeded before the Manage side wrote any
 *   app.* rows; once an agent has even one app.* row the fallback no
 *   longer applies to them).
 * - Call staff (`call`) → the Manage agent linked by the same
 *   username (the reverse of StaffController::resolveCallStaffId,
 *   which links a Manage login to a Call staff id by username). If a
 *   linked agent exists, that agent's permissions as above; if NO
 *   linked agent exists, the Call core set (CALL_CORE).
 * - Every agent that receives ANY app permission also gets
 *   `app.notifications` and `app.change_password` (mirrors the seed
 *   rule, applied here at read time so the API stays correct even
 *   for agents seeded before that rule existed).
 * - A missing `agent_permissions` table, or any DB error while
 *   reading it, fails CLOSED: the agent gets no permissions (the
 *   route middleware then answers 403). It never fails open.
 */
class AppPermissions
{
    /**
     * All 33 app.* abilities: string => [group, label].
     * Group names match the Manage side ("App (Call)" / "App (Manage)").
     */
    public const ABILITIES = [
        // App (Call) — 9
        'app.dashboard'       => ['group' => 'App (Call)', 'label' => 'Dashboard'],
        'app.my_tuition'      => ['group' => 'App (Call)', 'label' => 'My Tuition'],
        'app.call_leads'      => ['group' => 'App (Call)', 'label' => 'Call Leads'],
        'app.call_logs'       => ['group' => 'App (Call)', 'label' => 'Call Logs'],
        'app.recordings'      => ['group' => 'App (Call)', 'label' => 'Recordings'],
        'app.demos'           => ['group' => 'App (Call)', 'label' => 'Demos'],
        'app.call_guardian'   => ['group' => 'App (Call)', 'label' => 'Call Guardian'],
        'app.approve'         => ['group' => 'App (Call)', 'label' => 'Approve Tuition / Lead'],
        'app.assign_teacher'  => ['group' => 'App (Call)', 'label' => 'Assign Teacher'],
        // App (Manage) — 24
        'app.tuitions'              => ['group' => 'App (Manage)', 'label' => 'Tuitions'],
        'app.tuition_create'        => ['group' => 'App (Manage)', 'label' => 'Create Tuition'],
        'app.tuition_edit'          => ['group' => 'App (Manage)', 'label' => 'Edit Tuition'],
        'app.tuition_delete'        => ['group' => 'App (Manage)', 'label' => 'Delete Tuition'],
        'app.teachers'              => ['group' => 'App (Manage)', 'label' => 'Teachers'],
        'app.teacher_create'        => ['group' => 'App (Manage)', 'label' => 'Create Teacher'],
        'app.teacher_edit'          => ['group' => 'App (Manage)', 'label' => 'Edit Teacher'],
        'app.teacher_delete'        => ['group' => 'App (Manage)', 'label' => 'Delete Teacher'],
        'app.teacher_export'        => ['group' => 'App (Manage)', 'label' => 'Export Teachers'],
        'app.assignments'           => ['group' => 'App (Manage)', 'label' => 'Assignments'],
        'app.assignment_create'     => ['group' => 'App (Manage)', 'label' => 'Create Assignment'],
        'app.assignment_edit'       => ['group' => 'App (Manage)', 'label' => 'Edit Assignment'],
        'app.assignment_comment'    => ['group' => 'App (Manage)', 'label' => 'Assignment Comments'],
        'app.guardian_requests'     => ['group' => 'App (Manage)', 'label' => 'Guardian Requests'],
        'app.tutor_requests'        => ['group' => 'App (Manage)', 'label' => 'Tutor Requests'],
        'app.transactions'          => ['group' => 'App (Manage)', 'label' => 'Transactions'],
        'app.transaction_create'    => ['group' => 'App (Manage)', 'label' => 'Create Transaction'],
        'app.cancellation_requests' => ['group' => 'App (Manage)', 'label' => 'Cancellation Requests'],
        'app.chat'                  => ['group' => 'App (Manage)', 'label' => 'Chat'],
        'app.notifications'         => ['group' => 'App (Manage)', 'label' => 'Notifications'],
        'app.areas'                 => ['group' => 'App (Manage)', 'label' => 'Areas'],
        'app.settings'              => ['group' => 'App (Manage)', 'label' => 'Settings'],
        'app.profile_edit'          => ['group' => 'App (Manage)', 'label' => 'Edit Profile'],
        'app.change_password'       => ['group' => 'App (Manage)', 'label' => 'Change Password'],
    ];

    /**
     * Website permission => app.* abilities it grants (legacy fallback
     * + the Manage side's seed rule). Use exactly this map — the
     * Manage side seeds from the same map, so the fallback and the
     * seed agree for every agent.
     */
    public const WEBSITE_TO_APP = [
        'dashboard.view'                  => ['app.dashboard'],
        'tuitions.view'                   => ['app.tuitions', 'app.chat'],
        'tuitions.create'                 => ['app.tuition_create'],
        'tuitions.edit'                   => ['app.tuition_edit'],
        'tuitions.delete'                 => ['app.tuition_delete'],
        'tuitions.guardian-number.view'   => ['app.call_guardian', 'app.my_tuition', 'app.call_leads', 'app.call_logs', 'app.demos'],
        'tuitions.status'                 => ['app.approve'],
        'assignments.view'                => ['app.assignments', 'app.my_tuition', 'app.call_leads', 'app.call_logs', 'app.demos', 'app.approve', 'app.assign_teacher'],
        'assignments.create'              => ['app.assignment_create', 'app.assign_teacher'],
        'assignments.update'              => ['app.assignment_edit'],
        'assignments.comment'             => ['app.assignment_comment'],
        'assignments.recordings.view'     => ['app.recordings'],
        'assignments.cancellation-requests.view' => ['app.cancellation_requests'],
        'teachers.view'                   => ['app.teachers'],
        'teachers.create'                 => ['app.teacher_create'],
        'teachers.edit'                   => ['app.teacher_edit'],
        'teachers.delete'                 => ['app.teacher_delete'],
        'teachers.export'                 => ['app.teacher_export'],
        'requests.tutor.view'             => ['app.guardian_requests'],
        'requests.tuition.view'           => ['app.tutor_requests'],
        'requests.guardian-number.manage' => ['app.tutor_requests'],
        'transactions.view'               => ['app.transactions'],
        'transactions.create'             => ['app.transaction_create'],
        'areas.manage'                    => ['app.areas'],
        'settings.profile.manage'         => ['app.settings'],
        'settings.agents.edit-self'       => ['app.profile_edit', 'app.change_password'],
    ];

    /**
     * Default set for Call staff with NO linked Manage agent.
     * (Already includes app.notifications + app.change_password.)
     */
    public const CALL_CORE = [
        'app.dashboard',
        'app.my_tuition',
        'app.call_leads',
        'app.call_logs',
        'app.recordings',
        'app.demos',
        'app.call_guardian',
        'app.approve',
        'app.assign_teacher',
        'app.chat',
        'app.notifications',
        'app.change_password',
    ];

    /** Added to every non-empty agent permission set (see class docblock). */
    public const ALWAYS_ADD = ['app.notifications', 'app.change_password'];

    /** All 33 ability strings, in ABILITIES order. */
    public static function allAbilities(): array
    {
        return array_keys(static::ABILITIES);
    }

    /**
     * Effective app.* permissions for a token user.
     * $source is one of manage_agent / manage_admin / call; when null
     * it is resolved from the user's model class (same as
     * StaffAuthController::sourceOf). Returns a sorted string array.
     */
    public static function effectiveForUser($user, ?string $source = null): array
    {
        $source = $source ?? StaffAuthController::sourceOf($user);

        if ($source === 'manage_admin') {
            return static::allAbilities();
        }

        if ($source === 'manage_agent') {
            return static::effectiveForAgentId((int) $user->id);
        }

        // Call staff: linked Manage agent by username, else CALL_CORE.
        $username = $user->username ?? null;
        if (! empty($username)) {
            $agent = static::findAgentByUsername((string) $username);
            if ($agent) {
                return static::effectiveForAgentId((int) $agent->id);
            }
        }
        return static::sorted(static::CALL_CORE);
    }

    /** Does this user have this one ability? */
    public static function has($user, ?string $source, string $ability): bool
    {
        return in_array($ability, static::effectiveForUser($user, $source), true);
    }

    /**
     * Effective permissions for one Manage agent id: explicit app.*
     * rows, or — when the agent has ZERO app.* rows — the legacy
     * derivation from their website permissions. Non-empty sets also
     * get ALWAYS_ADD (app.notifications + app.change_password).
     */
    public static function effectiveForAgentId(int $agentId): array
    {
        $all = static::readAgentPermissions($agentId);
        if (empty($all)) {
            return [];
        }

        $explicit = array_values(array_filter($all, function ($p) {
            return str_starts_with((string) $p, 'app.');
        }));

        if (! empty($explicit)) {
            return static::sorted(array_merge($explicit, static::ALWAYS_ADD));
        }

        // LEGACY FALLBACK: no app.* rows yet — derive from website rows.
        $derived = [];
        foreach ($all as $permission) {
            foreach (static::WEBSITE_TO_APP[(string) $permission] ?? [] as $app) {
                $derived[] = $app;
            }
        }
        if (empty($derived)) {
            return [];
        }
        return static::sorted(array_merge($derived, static::ALWAYS_ADD));
    }

    /**
     * All `permission` strings for one agent from agent_permissions
     * (panel DB, default connection). Empty array when the table does
     * not exist (Manage side not deployed yet) or on any DB error —
     * the caller fails closed on an empty set.
     */
    private static function readAgentPermissions(int $agentId): array
    {
        try {
            if (! Schema::hasTable('agent_permissions')) {
                return [];
            }
            return DB::table('agent_permissions')
                ->where('agent_id', $agentId)
                ->pluck('permission')
                ->all();
        } catch (\Throwable $e) {
            return [];
        }
    }

    /** Manage agent row by username (panel DB `agents` table). */
    private static function findAgentByUsername(string $username): ?ManageAgent
    {
        try {
            if (! Schema::hasTable('agents')) {
                return null;
            }
            return ManageAgent::query()->where('username', $username)->first();
        } catch (\Throwable $e) {
            return null;
        }
    }

    /** Unique + sorted (stable order for login/profile responses). */
    private static function sorted(array $abilities): array
    {
        $abilities = array_values(array_unique($abilities));
        sort($abilities);
        return $abilities;
    }
}
