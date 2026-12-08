<?php

namespace App\Http\Middleware;

use App\Http\Controllers\Api\StaffAuthController;
use App\Support\AppPermissions;
use Closure;
use Illuminate\Http\Request;

/**
 * App Permissions gate (8 Dec 2026) — one ability per staff route.
 *
 * Usage in routes/staff_api.php (inside the auth:sanctum group, so
 * the token user is already resolved — this middleware runs AFTER
 * auth:sanctum and only checks the ability):
 *
 *     Route::get('/staff/dashboard', [...])
 *         ->middleware(EnsureAppPermission::class . ':app.dashboard');
 *
 * The ability strings are the 33 in App\Support\AppPermissions
 * (identical to the Manage side's list). A user without the ability
 * gets 403 JSON — the app shows that message and hides the menu.
 * Login, profile (GET), logout and the signed recording URL are NOT
 * gated (the recording URL is a 30-minute signed link issued only by
 * the gated call-logs / recordings endpoints, so the signature IS its
 * authorisation — there is no Sanctum user on that request to check).
 *
 * No alias registration is needed: the routes pass this class by
 * FQCN, which Laravel resolves directly. (If the panel app prefers
 * an alias, `app.permission` can be registered in bootstrap/app.php
 * and the routes switched to `app.permission:<ability>` — same
 * behaviour either way.)
 */
class EnsureAppPermission
{
    public function handle(Request $request, Closure $next, string $ability)
    {
        $user = $request->user();

        if (! $user || ! AppPermissions::has($user, StaffAuthController::sourceOf($user), $ability)) {
            return response()->json([
                'success' => false,
                'message' => 'You do not have access to this feature. Ask the admin.',
            ], 403);
        }

        return $next($request);
    }
}
