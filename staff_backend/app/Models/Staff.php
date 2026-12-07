<?php

namespace App\Models;

use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

/**
 * Staff account model. Uses Sanctum tokens just like the Teacher and
 * Guardian APIs so the mobile app authenticates the same way
 * (Bearer token).
 *
 * IMPORTANT: this model points at the EXISTING staff table used by the
 * call panel (config/staff.php: STAFF_TABLE, default 'staff'). It does
 * NOT create a staff table and NO staff account is seeded anywhere.
 * Confirm the table name before deploy — see staff_backend/README_BANGLA.md.
 */
class Staff extends Authenticatable
{
    use HasApiTokens, Notifiable;

    public function __construct(array $attributes = [])
    {
        $this->table = config('staff.table', 'staff');
        $connection = config('staff.connection');
        if (! empty($connection)) {
            $this->connection = $connection;
        }
        parent::__construct($attributes);
    }

    protected $fillable = [
        'name',
        'username',
        'email',
        'phone',
        'password',
        'role',
        'extension',
    ];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    /**
     * Sanctum tokens for staff MUST be created on the panel database
     * (see StaffToken): the Guard looks tokens up on the default
     * connection, while this model reads credentials from the call
     * database. Without this override a login would create its token
     * in the call DB and every later staff request would 401.
     */
    public function tokens()
    {
        return $this->morphMany(StaffToken::class, 'tokenable');
    }

    protected $casts = [
        'email_verified_at' => 'datetime',
        'password' => 'hashed',
    ];
}
