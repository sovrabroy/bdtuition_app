<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

/**
 * One row of a teacher's in-app notifications inbox.
 *
 * Table: teacher_notifications (NOT `notifications` — that name is Laravel's
 * default table for the Notifiable trait, and colliding with it would break
 * framework notifications. The app inbox is deliberately separate.)
 *
 * One row is created per push the backend sends (see
 * NotificationController::createForTeacher() — call it from the tuition
 * posting / FCM code next to the existing FcmV1 send, so the inbox and the
 * tray always agree). The app lists them at GET /notifications and
 * deep-links on `type` + `tuition_id` / `demo_id`:
 *   type=tuition -> tuition detail, type=demo -> demo dashboard,
 *   anything else -> no deep-link, the body is the whole message.
 */
class TeacherNotification extends Model
{
    protected $table = 'teacher_notifications';

    protected $fillable = [
        'teacher_id',
        'type',
        'title',
        'body',
        'tuition_id',
        'demo_id',
        'read_at',
    ];

    protected $casts = [
        'read_at' => 'datetime',
    ];

    public function scopeUnread($query)
    {
        return $query->whereNull('read_at');
    }

    public function getIsReadAttribute(): bool
    {
        return $this->read_at !== null;
    }
}
