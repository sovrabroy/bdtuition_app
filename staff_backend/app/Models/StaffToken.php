<?php

namespace App\Models;

use Laravel\Sanctum\PersonalAccessToken;

/**
 * Sanctum token model for STAFF logins.
 *
 * WHY THIS EXISTS: the Staff model reads credentials from the CALL
 * database (STAFF_DB_CONNECTION=call), but Sanctum's Guard looks
 * tokens up on the DEFAULT (panel) connection. Laravel propagates a
 * parent model's connection to related models, so a token created
 * through the plain Staff model would be written into the call
 * database — where Sanctum would never find it again, and every
 * staff request after login would 401.
 *
 * This subclass pins the token to the panel database (the default
 * connection) at construction time, so `newRelatedInstance` in
 * Eloquent leaves it alone. The token row then lives in
 * panel.personal_access_tokens (which already exists), the Guard
 * finds it, and the tokenable Staff record still loads from the
 * call database via the morph. No token data is ever stored in the
 * call database.
 */
class StaffToken extends PersonalAccessToken
{
    /**
     * Same table as Sanctum's own token model. This Sanctum version
     * does NOT set $table on PersonalAccessToken (it relies on the
     * class-name convention), so a subclass would otherwise resolve
     * to a non-existent `staff_tokens` table.
     */
    protected $table = 'personal_access_tokens';

    public function __construct(array $attributes = [])
    {
        // Set BEFORE parent::__construct: Eloquent only keeps a
        // related model's connection when it is already set.
        $this->connection = config('database.default');
        parent::__construct($attributes);
    }
}
