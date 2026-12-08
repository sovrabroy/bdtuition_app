<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\UpdateAppPermissionRequest;
use App\Models\Agent;
use App\Support\PanelPermission;

class AppPermissionController extends Controller
{
    /**
     * Dedicated "App Permissions" menu: pick a staff member, then tick the
     * app features they get. Website permissions are NOT touched here — only
     * app.* rows are ever deleted or inserted, so the website permission
     * page keeps working exactly as before.
     */
    public function index()
    {
        abort_unless(has_permission('settings.agents.manage'), 403);

        $pageTitle = 'App Permissions';
        $agents = Agent::with('permissions')->orderBy('name')->get();
        $appAbilities = PanelPermission::appAbilityDefinitions();

        $agentsWithCounts = $agents->map(function (Agent $agent) {
            $agent->app_permission_count = collect($agent->permissions)
                ->pluck('permission')
                ->filter(fn ($permission) => str_starts_with((string) $permission, 'app.'))
                ->unique()
                ->count();

            return $agent;
        });

        return view('admin.settings.app-permissions.index', [
            'pageTitle' => $pageTitle,
            'agents' => $agentsWithCounts,
            'appAbilityCount' => count($appAbilities),
        ]);
    }

    public function edit(Agent $agent)
    {
        abort_unless(has_permission('settings.agents.manage'), 403);

        $pageTitle = 'App Permissions';
        $groupedAbilities = PanelPermission::groupedAppAbilityDefinitions();
        $selectedPermissions = PanelPermission::appAbilitiesForAgent($agent);

        return view('admin.settings.app-permissions.edit', compact(
            'agent',
            'pageTitle',
            'groupedAbilities',
            'selectedPermissions'
        ));
    }

    public function update(UpdateAppPermissionRequest $request, Agent $agent)
    {
        abort_unless(has_permission('settings.agents.manage'), 403);

        $permissions = collect($request->validated('permissions', []))
            ->map(fn (string $permission): string => trim($permission))
            ->filter()
            ->unique()
            ->values();

        // Only app.* rows are replaced — website permissions stay untouched.
        $agent->permissions()->where('permission', 'like', 'app.%')->delete();

        if ($permissions->isNotEmpty()) {
            $agent->permissions()->createMany(
                $permissions->map(fn (string $permission): array => ['permission' => $permission])->all()
            );
        }

        return redirect()
            ->route('manage.settings.app-permissions.index')
            ->with('notify', 'App permissions updated successfully for ' . $agent->name);
    }
}
