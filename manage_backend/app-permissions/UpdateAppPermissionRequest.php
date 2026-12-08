<?php

namespace App\Http\Requests\Admin;

use App\Support\PanelPermission;
use Illuminate\Foundation\Http\FormRequest;

class UpdateAppPermissionRequest extends FormRequest
{
    public function authorize(): bool
    {
        return has_permission('settings.agents.manage');
    }

    public function rules(): array
    {
        $validAbilities = implode(',', array_keys(PanelPermission::appAbilityDefinitions()));

        return [
            'permissions' => ['nullable', 'array'],
            'permissions.*' => ['string', 'in:' . $validAbilities],
        ];
    }

    public function messages(): array
    {
        return [
            'permissions.*.in' => 'One of the selected app permissions is invalid.',
        ];
    }
}
