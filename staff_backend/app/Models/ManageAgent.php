<?php

namespace App\Models;

use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

/**
 * Manage staff (Agent) for the mobile app's unified staff login.
 *
 * Manage staff are the `agents` table in the PANEL database
 * (mohaqtzn_wp37) — the same table the Manage website
 * (manage.bdtuition.com) logs in with. Confirmed live 8 Dec 2026:
 * 83 agents (82 × role `agent` + 1 × `super_agent`), all status
 * `Active`, columns: id, name, phone_number, username,
 * chatwoot_user_id, password, status, role, date, extension.
 *
 * *** PASSWORDS ARE PLAINTEXT in this table. *** The Manage website
 * itself logs agents in with a plain comparison
 * (AuthController: Agent::where('username', …)->where('password', $plain)),
 * so this model MUST NOT hash or re-hash the password — doing so would
 * break the Manage website login for that agent. The unified login
 * checks an agent password with a constant-time plain comparison only.
 * No password is ever written by this model.
 *
 * Tokens live on the panel database (StaffToken), same as Call staff.
 */
class ManageAgent extends Authenticatable
{
    use HasApiTokens, Notifiable;

    protected $table = 'agents';

    // No $connection: agents live on the panel database, which IS the
    // default connection. (The Call staff model is the one on a second
    // connection; these Manage models must stay on the default.)

    public $timestamps = false;

    protected $guarded = [];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    public function tokens()
    {
        return $this->morphMany(StaffToken::class, 'tokenable');
    }
}
