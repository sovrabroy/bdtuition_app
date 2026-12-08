<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\UpdateAgentPermissionRequest;
use App\Models\Agent;
use App\Support\PanelPermission;

class AgentPermissionController extends Controller
{
    public function edit(Agent $agent)
    {
        abort_unless(has_permission('settings.agents.manage'), 403);

        $pageTitle = 'Agent Permissions';
        $groupedAbilities = PanelPermission::groupedAbilityDefinitions();
        $selectedPermissions = $agent->permissions()
            ->pluck('permission')
            ->all();

        return view('admin.settings.agents.permissions', compact(
            'agent',
            'pageTitle',
            'groupedAbilities',
            'selectedPermissions'
        ));
    }

    public function update(UpdateAgentPermissionRequest $request, Agent $agent)
    {
        abort_unless(has_permission('settings.agents.manage'), 403);

        $permissions = collect($request->validated('permissions', []))
            ->map(fn (string $permission): string => trim($permission))
            ->filter()
            ->unique()
            ->values();

        // Website permissions are replaced wholesale here, but app.* rows set
        // in App Permissions must survive — keep them aside and restore them.
        $existingAppPermissions = PanelPermission::appAbilitiesForAgent($agent);
        $hadAppPermissions = $existingAppPermissions !== [];

        $agent->permissions()->delete();

        if ($permissions->isNotEmpty()) {
            $agent->permissions()->createMany(
                $permissions->map(fn (string $permission): array => ['permission' => $permission])->all()
            );
        }

        if ($hadAppPermissions) {
            $agent->permissions()->createMany(
                array_map(fn (string $permission): array => ['permission' => $permission], $existingAppPermissions)
            );
        } else {
            // New agents (or agents never configured for the app) start with
            // app permissions derived from the website permissions just
            // saved, so the app keeps working until the admin trims them
            // in App Permissions.
            PanelPermission::seedAppPermissions($agent);
        }

        return redirect()
            ->route('manage.settings.agents.index')
            ->with('notify', 'Agent permissions updated successfully');
    }
}
