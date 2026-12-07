<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

/**
 * One message in a per-tuition chat thread.
 *
 * Table: tuition_messages. One thread per `tuition_id`, shared by the
 * teacher, the guardian and staff through the same endpoints
 * (GET/POST /tuitions/{tuitionId}/messages). `sender_type` is one of
 * `teacher` | `guardian` | `staff` and is derived server-side from the
 * Sanctum token — clients never send a sender type, so nobody can pose
 * as another party. `sender_id` is the id of the authenticated user in
 * their own table (teachers / guardians / staff).
 *
 * No message content is ever faked: rows only exist when a real user sent
 * them through the endpoint.
 */
class TuitionMessage extends Model
{
    protected $table = 'tuition_messages';

    protected $fillable = [
        'tuition_id',
        'sender_type',
        'sender_id',
        'sender_name',
        'body',
    ];

    public const SENDER_TEACHER = 'teacher';
    public const SENDER_GUARDIAN = 'guardian';
    public const SENDER_STAFF = 'staff';

    public const VALID_SENDERS = [
        self::SENDER_TEACHER,
        self::SENDER_GUARDIAN,
        self::SENDER_STAFF,
    ];
}
