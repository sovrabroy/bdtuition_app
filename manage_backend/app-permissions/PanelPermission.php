<?php

namespace App\Support;

use App\Models\Agent;
use App\Models\Assignment;
use App\Models\Transaction;

class PanelPermission
{
    /**
     * @var array<int, array<int, string>>
     */
    protected static array $resolvedAbilities = [];

    /**
     * @var array<string, array{group: string, label: string, description: string}>
     */
    protected const ABILITY_DEFINITIONS = [
        'dashboard.view' => ['group' => 'Main', 'label' => 'Dashboard', 'description' => 'Show dashboard menu and page'],
        'tuitions.view' => ['group' => 'Tuitions', 'label' => 'View Tuitions', 'description' => 'Open tuition list and copy view'],
        'tuitions.create' => ['group' => 'Tuitions', 'label' => 'Create Tuition', 'description' => 'Show add tuition button and create page'],
        'tuitions.edit' => ['group' => 'Tuitions', 'label' => 'Edit Tuition', 'description' => 'Show edit button and edit page'],
        'tuitions.status' => ['group' => 'Tuitions', 'label' => 'Change Tuition Status', 'description' => 'Change tuition status from forms, bulk actions, and cancellation status tools'],
        'tuitions.approve' => ['group' => 'Tuitions', 'label' => 'Approve / Reject Tuition', 'description' => 'Approve or reject Unapproved tuitions (teachers see a tuition only after approval)'],
        'tuitions.pending-cancellations.view' => ['group' => 'Tuitions', 'label' => 'Manage Pending Cancellation Checker', 'description' => 'Open the Available + pending cancellation checker page, button, approve, and reset actions'],
        'tuitions.upload' => ['group' => 'Tuitions', 'label' => 'Upload Tuitions', 'description' => 'Show upload excel button and upload action'],
        'tuitions.delete' => ['group' => 'Tuitions', 'label' => 'Delete Tuitions', 'description' => 'Delete single or bulk tuitions'],
        'tuitions.guardian-number.view' => ['group' => 'Tuitions', 'label' => 'Call Guardian (Call Now)', 'description' => 'Show the Call Now button to call guardians (the number stays hidden)'],
        'teachers.view' => ['group' => 'Teachers', 'label' => 'View Teachers', 'description' => 'Open teacher list'],
        'teachers.filters.full' => ['group' => 'Teachers', 'label' => 'Use Full Teacher Filters', 'description' => 'Show all teacher filter options instead of only teacher code, contact number, and WhatsApp number'],
        'teachers.create' => ['group' => 'Teachers', 'label' => 'Create Teacher', 'description' => 'Show add teacher button and create page'],
        'teachers.edit' => ['group' => 'Teachers', 'label' => 'Edit Teacher', 'description' => 'Show edit button and edit page'],
        'teachers.export' => ['group' => 'Teachers', 'label' => 'Export Teachers', 'description' => 'Show export CSV button'],
        'teachers.delete' => ['group' => 'Teachers', 'label' => 'Delete Teachers', 'description' => 'Delete teachers'],
        'teachers.verification.manage' => ['group' => 'Teachers', 'label' => 'Manage Verification Requests', 'description' => 'Review documents and approve or reject teacher verification payments'],
        'assignments.view' => ['group' => 'Assignments', 'label' => 'View Assignments', 'description' => 'Open assignment list pages and see only own booked_by and assignment_by assignments'],
        'assignments.view-all' => ['group' => 'Assignments', 'label' => 'View All Assignments', 'description' => 'See every agent assignment instead of only own booked_by and assignment_by assignments'],
        'assignments.create' => ['group' => 'Assignments', 'label' => 'Create Assignments', 'description' => 'Add new assignments'],
        'assignments.update' => ['group' => 'Assignments', 'label' => 'Edit Assignments', 'description' => 'Edit allowed assignments'],
        'assignments.status' => ['group' => 'Assignments', 'label' => 'Change Assignment Status', 'description' => 'Change assignment status from the edit page'],
        'assignments.comment' => ['group' => 'Assignments', 'label' => 'Add Assignment Comments', 'description' => 'Add assignment comments'],
        'assignments.comment.delete' => ['group' => 'Assignments', 'label' => 'Delete Assignment Comments', 'description' => 'Delete assignment comments'],
        'assignments.delete' => ['group' => 'Assignments', 'label' => 'Delete Assignments', 'description' => 'Delete assignments and bulk refund updates'],
        'assignments.cancellation-requests.view' => ['group' => 'Assignments', 'label' => 'View Cancellation Requests', 'description' => 'Open cancellation request page'],
        'assignments.cancellation-requests.decide' => ['group' => 'Assignments', 'label' => 'Approve Cancellation Requests', 'description' => 'Approve or reject cancellation requests'],
        'lead-cancel-requests.view' => ['group' => 'Call Center', 'label' => 'View Lead Cancel Requests', 'description' => 'Open lead cancel request page'],
        'lead-cancel-requests.decide' => ['group' => 'Call Center', 'label' => 'Approve Lead Cancel Requests', 'description' => 'Approve or reject lead cancel requests'],
        'assignments.recordings.view' => ['group' => 'Assignments', 'label' => 'Play Call Recordings', 'description' => 'Listen to guardian call recordings for own booked_by and assignment_by assignments'],
        'requests.tutor.view' => ['group' => 'Requests', 'label' => 'View Guardian Requests', 'description' => 'Open guardian request page'],
        'requests.tutor.delete' => ['group' => 'Requests', 'label' => 'Delete Guardian Requests', 'description' => 'Delete guardian requests'],
        'requests.guardian-number.manage' => ['group' => 'Requests', 'label' => 'Approve Guardian Number Requests', 'description' => 'See teacher requests for guardian numbers and approve or reject them'],
        'requests.tuition.view' => ['group' => 'Requests', 'label' => 'View Tutor Requests', 'description' => 'Open tutor request page'],
        'requests.tuition.qualify' => ['group' => 'Requests', 'label' => 'Qualify Tutor Requests', 'description' => 'Mark tutor requests as qualified or unqualified'],
        'requests.tuition.note' => ['group' => 'Requests', 'label' => 'Edit Tutor Request Notes', 'description' => 'Edit tutor request notes'],
        'requests.tuition.archive' => ['group' => 'Requests', 'label' => 'Archive Tutor Requests', 'description' => 'Archive, unarchive, delete selected, and notify'],
        'transactions.view' => ['group' => 'Transactions', 'label' => 'View Transactions', 'description' => 'Open transaction list'],
        'transactions.view-all' => ['group' => 'Transactions', 'label' => 'View All Transactions', 'description' => 'See every agent transaction and advanced filters'],
        'transactions.create' => ['group' => 'Transactions', 'label' => 'Create Transactions', 'description' => 'Add transactions'],
        'transactions.receipt' => ['group' => 'Transactions', 'label' => 'View Transaction Receipt', 'description' => 'Open payment receipts'],
        'transactions.delete' => ['group' => 'Transactions', 'label' => 'Delete Transactions', 'description' => 'Delete transactions'],
        'transactions.office-costs.manage' => ['group' => 'Transactions', 'label' => 'Manage Office Costs', 'description' => 'Open and manage office costs'],
        'settings.agents.manage' => ['group' => 'Settings', 'label' => 'Manage Agent Accounts', 'description' => 'Create, edit, and delete agent accounts'],
        'settings.agents.edit-self' => ['group' => 'Settings', 'label' => 'Edit Own Agent Profile', 'description' => 'Open own profile/password page'],
        'settings.profile.manage' => ['group' => 'Settings', 'label' => 'Admin Settings', 'description' => 'Manage admin profile and templates'],
        'notifications.manage' => ['group' => 'Settings', 'label' => 'Send Notifications', 'description' => 'Open notification page'],
        'areas.manage' => ['group' => 'Settings', 'label' => 'Selected Area', 'description' => 'Manage selected area settings'],
        // --- App permissions (BDTuition mobile app) ---------------------------------
        // These live in the same agent_permissions table as the website abilities.
        // The admin sets them from the dedicated "App Permissions" menu
        // (AppPermissionController), and the staff API enforces them per route.
        'app.dashboard' => ['group' => 'App (Call)', 'label' => 'App Dashboard', 'description' => 'Show the staff dashboard in the app'],
        'app.my_tuition' => ['group' => 'App (Call)', 'label' => 'My Tuition (App)', 'description' => 'Open assigned tuitions in the app: call, status, notes, folders'],
        'app.call_leads' => ['group' => 'App (Call)', 'label' => 'Call Leads (App)', 'description' => 'Open the call leads list in the app'],
        'app.call_logs' => ['group' => 'App (Call)', 'label' => 'Call Logs (App)', 'description' => 'Open call logs and My Calls stats in the app'],
        'app.recordings' => ['group' => 'App (Call)', 'label' => 'Play Call Recordings (App)', 'description' => 'Listen to call recordings in the app'],
        'app.demos' => ['group' => 'App (Call)', 'label' => 'Demo Classes (App)', 'description' => 'Open demo classes and schedule demos in the app'],
        'app.call_guardian' => ['group' => 'App (Call)', 'label' => 'Call Guardian (App)', 'description' => 'Call guardians from the app (the number stays hidden)'],
        'app.approve' => ['group' => 'App (Call)', 'label' => 'Approve Tuition (App)', 'description' => 'Approve tuitions in the app after calling'],
        'app.assign_teacher' => ['group' => 'App (Call)', 'label' => 'Assign Teacher (App)', 'description' => 'Assign a teacher to a tuition in the app'],
        'app.tuitions' => ['group' => 'App (Manage)', 'label' => 'Tuitions (App)', 'description' => 'Open the tuition list in the app'],
        'app.tuition_create' => ['group' => 'App (Manage)', 'label' => 'Create Tuition (App)', 'description' => 'Create tuitions from the app'],
        'app.tuition_edit' => ['group' => 'App (Manage)', 'label' => 'Edit Tuition (App)', 'description' => 'Edit tuitions from the app'],
        'app.tuition_delete' => ['group' => 'App (Manage)', 'label' => 'Delete Tuition (App)', 'description' => 'Delete tuitions from the app'],
        'app.teachers' => ['group' => 'App (Manage)', 'label' => 'Teachers (App)', 'description' => 'Open the teacher list in the app'],
        'app.teacher_create' => ['group' => 'App (Manage)', 'label' => 'Create Teacher (App)', 'description' => 'Create teachers from the app'],
        'app.teacher_edit' => ['group' => 'App (Manage)', 'label' => 'Edit Teacher (App)', 'description' => 'Edit teachers from the app'],
        'app.teacher_delete' => ['group' => 'App (Manage)', 'label' => 'Delete Teacher (App)', 'description' => 'Delete teachers from the app'],
        'app.teacher_export' => ['group' => 'App (Manage)', 'label' => 'Export Teachers (App)', 'description' => 'Export teachers to CSV from the app'],
        'app.assignments' => ['group' => 'App (Manage)', 'label' => 'Assignments (App)', 'description' => 'Open the assignment list in the app'],
        'app.assignment_create' => ['group' => 'App (Manage)', 'label' => 'Create Assignment (App)', 'description' => 'Create assignments from the app'],
        'app.assignment_edit' => ['group' => 'App (Manage)', 'label' => 'Edit Assignment (App)', 'description' => 'Edit or delete assignments from the app'],
        'app.assignment_comment' => ['group' => 'App (Manage)', 'label' => 'Assignment Comments (App)', 'description' => 'Add or delete assignment comments from the app'],
        'app.guardian_requests' => ['group' => 'App (Manage)', 'label' => 'Guardian Requests (App)', 'description' => 'Open guardian requests in the app'],
        'app.tutor_requests' => ['group' => 'App (Manage)', 'label' => 'Tutor Requests (App)', 'description' => 'Open tutor requests and guardian-number requests in the app'],
        'app.transactions' => ['group' => 'App (Manage)', 'label' => 'Transactions (App)', 'description' => 'Open transactions in the app'],
        'app.transaction_create' => ['group' => 'App (Manage)', 'label' => 'Create Transaction (App)', 'description' => 'Create transactions from the app'],
        'app.cancellation_requests' => ['group' => 'App (Manage)', 'label' => 'Cancellation Requests (App)', 'description' => 'Open cancellation requests in the app'],
        'app.chat' => ['group' => 'App (Manage)', 'label' => 'Chat (App)', 'description' => 'Chat with teachers and guardians from the app'],
        'app.notifications' => ['group' => 'App (Manage)', 'label' => 'Notifications Inbox (App)', 'description' => 'Open the notifications inbox in the app'],
        'app.areas' => ['group' => 'App (Manage)', 'label' => 'Areas (App)', 'description' => 'Manage areas from the app'],
        'app.settings' => ['group' => 'App (Manage)', 'label' => 'Settings (App)', 'description' => 'Open settings from the app'],
        'app.profile_edit' => ['group' => 'App (Manage)', 'label' => 'Edit Own Profile (App)', 'description' => 'Edit own staff profile from the app'],
        'app.change_password' => ['group' => 'App (Manage)', 'label' => 'Change Own Password (App)', 'description' => 'Change own password from the app'],
    ];

    public static function allows(string $ability, mixed $subject = null): bool
    {
        if (is_admin_user()) {
            return true;
        }

        $agent = agent_user();

        if (! $agent instanceof Agent) {
            return false;
        }

        if (! in_array($ability, self::abilitiesForAgent($agent), true)) {
            return false;
        }

        return match ($ability) {
            'assignments.update', 'assignments.comment', 'assignments.comment.delete', 'assignments.recordings.view' => self::canAccessAssignment($subject),
            'transactions.receipt' => self::canAccessTransaction($subject),
            'settings.agents.edit-self' => self::canEditAgentSelf($subject),
            default => true,
        };
    }

    protected static function canAccessAssignment(mixed $subject): bool
    {
        if (has_permission('assignments.view-all')) {
            return true;
        }

        if (! $subject instanceof Assignment) {
            return true;
        }

        $agentIdentifiers = self::agentIdentifiers();

        return self::matchesAnyAgentIdentifier($subject->booked_by, $agentIdentifiers)
            || self::matchesAnyAgentIdentifier($subject->assignment_by, $agentIdentifiers);
    }

    protected static function canAccessTransaction(mixed $subject): bool
    {
        if (has_permission('transactions.view-all')) {
            return true;
        }

        if (! $subject instanceof Transaction) {
            return true;
        }

        $agentIdentifiers = self::agentIdentifiers();

        return self::matchesAnyAgentIdentifier($subject->assignment?->booked_by, $agentIdentifiers)
            || self::matchesAnyAgentIdentifier($subject->assignment?->assignment_by, $agentIdentifiers);
    }

    /**
     * @return array<int, string>
     */
    protected static function agentIdentifiers(): array
    {
        $agent = agent_user();

        if (! $agent instanceof Agent) {
            return [];
        }

        return array_values(array_filter([
            $agent->name,
            $agent->username,
        ], fn ($value) => filled($value)));
    }

    /**
     * @param  array<int, string>  $agentIdentifiers
     */
    protected static function matchesAnyAgentIdentifier(?string $storedValue, array $agentIdentifiers): bool
    {
        $storedValue = strtolower(trim((string) $storedValue));

        if ($storedValue === '') {
            return false;
        }

        foreach ($agentIdentifiers as $agentIdentifier) {
            if ($storedValue === strtolower(trim($agentIdentifier))) {
                return true;
            }
        }

        return false;
    }

    protected static function canEditAgentSelf(mixed $subject): bool
    {
        if (is_admin_user()) {
            return true;
        }

        if (! $subject instanceof \App\Models\Agent) {
            return true;
        }

        return $subject->is(agent_user());
    }

    /**
     * @return array<int, string>
     */
    public static function abilitiesForAgent(Agent $agent): array
    {
        if (isset(self::$resolvedAbilities[$agent->id])) {
            return self::$resolvedAbilities[$agent->id];
        }

        $allowedAbilityKeys = array_keys(self::ABILITY_DEFINITIONS);
        $permissions = $agent->relationLoaded('permissions')
            ? $agent->permissions
            : $agent->permissions()->get();

        return self::$resolvedAbilities[$agent->id] = $permissions
            ->pluck('permission')
            ->map('strval')
            ->filter(fn (string $permission): bool => in_array($permission, $allowedAbilityKeys, true))
            ->unique()
            ->values()
            ->all();
    }

    /**
     * @return array<string, array<string, array{group: string, label: string, description: string}>>
     */
    public static function groupedAbilityDefinitions(): array
    {
        $grouped = [];

        foreach (self::ABILITY_DEFINITIONS as $ability => $definition) {
            $grouped[$definition['group']][$ability] = $definition;
        }

        return $grouped;
    }

    /**
     * @return array<string, array{group: string, label: string, description: string}>
     */
    public static function abilityDefinitions(): array
    {
        return self::ABILITY_DEFINITIONS;
    }

    // --- App permissions ---------------------------------------------------------
    // The staff mobile app reads these from the same agent_permissions table.
    // The staff API (panel.bdtuition.com) enforces them per route and returns
    // them in the staff profile; the app hides features the staff lacks.
    // The strings here MUST stay identical to staff_backend/app/Support/AppPermissions.php.

    /**
     * Website ability => app abilities granted when seeding an agent that has
     * never had app permissions set. Mirrors the staff API's WEBSITE_TO_APP.
     *
     * @var array<string, array<int, string>>
     */
    protected const WEBSITE_TO_APP_MAP = [
        'dashboard.view' => ['app.dashboard'],
        'tuitions.view' => ['app.tuitions', 'app.chat'],
        'tuitions.create' => ['app.tuition_create'],
        'tuitions.edit' => ['app.tuition_edit'],
        'tuitions.delete' => ['app.tuition_delete'],
        'tuitions.guardian-number.view' => ['app.call_guardian', 'app.my_tuition', 'app.call_leads', 'app.call_logs', 'app.demos'],
        'tuitions.status' => ['app.approve'],
        'assignments.view' => ['app.assignments', 'app.my_tuition', 'app.call_leads', 'app.call_logs', 'app.demos', 'app.approve', 'app.assign_teacher'],
        'assignments.create' => ['app.assignment_create', 'app.assign_teacher'],
        'assignments.update' => ['app.assignment_edit'],
        'assignments.comment' => ['app.assignment_comment'],
        'assignments.recordings.view' => ['app.recordings'],
        'assignments.cancellation-requests.view' => ['app.cancellation_requests'],
        'teachers.view' => ['app.teachers'],
        'teachers.create' => ['app.teacher_create'],
        'teachers.edit' => ['app.teacher_edit'],
        'teachers.delete' => ['app.teacher_delete'],
        'teachers.export' => ['app.teacher_export'],
        'requests.tutor.view' => ['app.guardian_requests'],
        'requests.tuition.view' => ['app.tutor_requests'],
        'requests.guardian-number.manage' => ['app.tutor_requests'],
        'transactions.view' => ['app.transactions'],
        'transactions.create' => ['app.transaction_create'],
        'areas.manage' => ['app.areas'],
        'settings.profile.manage' => ['app.settings'],
        'settings.agents.edit-self' => ['app.profile_edit', 'app.change_password'],
    ];

    /** App abilities every agent with any app access also gets. */
    protected const APP_ALWAYS_ADD = ['app.notifications', 'app.change_password'];

    /**
     * @return array<string, array{group: string, label: string, description: string}>
     */
    public static function appAbilityDefinitions(): array
    {
        return array_filter(
            self::ABILITY_DEFINITIONS,
            fn (string $ability): bool => str_starts_with($ability, 'app.'),
            ARRAY_FILTER_USE_KEY
        );
    }

    /**
     * @return array<string, array<string, array{group: string, label: string, description: string}>>
     */
    public static function groupedAppAbilityDefinitions(): array
    {
        $grouped = [];

        foreach (self::appAbilityDefinitions() as $ability => $definition) {
            $grouped[$definition['group']][$ability] = $definition;
        }

        return $grouped;
    }

    /** @return array<int, string> the agent's explicit app.* permissions. */
    public static function appAbilitiesForAgent(Agent $agent): array
    {
        return $agent->permissions()
            ->where('permission', 'like', 'app.%')
            ->pluck('permission')
            ->map('strval')
            ->filter(fn (string $permission): bool => array_key_exists($permission, self::appAbilityDefinitions()))
            ->unique()
            ->values()
            ->all();
    }

    /**
     * Derive the app permissions an agent should start with, from the website
     * permissions they already hold. Used once per agent, never overwrites
     * anything the admin set by hand.
     *
     * @return array<int, string>
     */
    public static function deriveAppAbilitiesForAgent(Agent $agent): array
    {
        $granted = [];

        foreach (self::abilitiesForAgent($agent) as $ability) {
            foreach (self::WEBSITE_TO_APP_MAP[$ability] ?? [] as $appAbility) {
                $granted[] = $appAbility;
            }
        }

        if ($granted !== []) {
            array_push($granted, ...self::APP_ALWAYS_ADD);
        }

        return array_values(array_unique($granted));
    }

    /**
     * Insert the derived app permissions for an agent (skipping ones already
     * stored). Returns the full explicit app.* set afterwards.
     *
     * @return array<int, string>
     */
    public static function seedAppPermissions(Agent $agent): array
    {
        $existing = self::appAbilitiesForAgent($agent);
        $missing = array_diff(self::deriveAppAbilitiesForAgent($agent), $existing);

        if ($missing !== []) {
            $agent->permissions()->createMany(
                array_map(fn (string $permission): array => ['permission' => $permission], array_values($missing))
            );
        }

        return self::appAbilitiesForAgent($agent);
    }

    /**
     * Seed derived app permissions only when the agent has none yet, so an
     * admin trimming an agent down to zero is never silently re-granted.
     *
     * @return array<int, string>
     */
    public static function seedAppPermissionsIfEmpty(Agent $agent): array
    {
        if (self::appAbilitiesForAgent($agent) !== []) {
            return self::appAbilitiesForAgent($agent);
        }

        return self::seedAppPermissions($agent);
    }
}
