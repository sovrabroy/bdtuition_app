<?php

namespace App\Models;

use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

/**
 * Manage admin for the mobile app's unified staff login.
 *
 * The Manage website (manage.bdtuition.com) has ONE admin account in
 * the `admin` table of the panel database (mohaqtzn_wp37), columns:
 * id, username, password, extension. Confirmed live 8 Dec 2026:
 * username `b-tuition`, extension 1111, password is 60-char bcrypt
 * (Auth::attempt on the web guard uses Hash::check).
 *
 * Tokens live on the panel database (StaffToken), same as Call staff.
 */
class ManageAdmin extends Authenticatable
{
    use HasApiTokens, Notifiable;

    protected $table = 'admin';

    // No $connection: the admin table lives on the panel database,
    // which IS the default connection.

    public $timestamps = false;

    protected $fillable = [
        'name',
        'username',
        'password',
        'extension',
    ];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    protected $casts = [
        'password' => 'hashed',
    ];

    public function tokens()
    {
        return $this->morphMany(StaffToken::class, 'tokenable');
    }
}
