<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\TeacherNotification;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

/**
 * In-app notifications inbox (audit item 13).
 *
 * The backend stores one teacher_notifications row per push it sends, so
 * the app can list notifications even after the OS tray copy is cleared.
 * The FCM push itself is unchanged (existing FcmV1 flow) — this is only
 * the durable inbox copy. Call ::createForTeacher() from the tuition
 * posting / FCM code at the same moment the push is sent.
 *
 * Endpoints (auth:sanctum, teacher token):
 *   GET  /notifications               — own inbox, unread first, newest first
 *   GET  /notifications/unread-count  — { unread_count }
 *   POST /notifications/{id}/read     — mark one row read (own rows only)
 *   POST /notifications               — create a row (staff/admin/server-side
 *                                        use; teachers may NOT create rows
 *                                        for other teachers — see store()).
 */
class NotificationController extends Controller
{
    /**
     * Server-side helper: record an inbox row at the moment a push is sent.
     * Call from the tuition-posting code next to the FcmV1 send, e.g.:
     *
     *   \App\Http\Controllers\Api\NotificationController::createForTeacher(
     *       $teacherId, 'tuition', 'New tuition near you',
     *       "$code — $area, ৳$salary/month", $tuition->id
     *   );
     */
    public static function createForTeacher(
        int $teacherId,
        string $type,
        string $title,
        string $body,
        ?int $tuitionId = null,
        ?int $demoId = null,
    ): TeacherNotification {
        return TeacherNotification::create([
            'teacher_id' => $teacherId,
            'type' => $type,
            'title' => $title,
            'body' => $body,
            'tuition_id' => $tuitionId,
            'demo_id' => $demoId,
        ]);
    }

    /** GET /notifications — the logged-in teacher's own inbox. */
    public function index(Request $request)
    {
        $teacherId = (int) $request->user()->id;

        $rows = TeacherNotification::where('teacher_id', $teacherId)
            ->orderByRaw('read_at IS NOT NULL') // unread first
            ->orderByDesc('created_at')
            ->paginate(20);

        return response()->json([
            'success' => true,
            'data' => $rows->items(),
            'meta' => [
                'current_page' => $rows->currentPage(),
                'last_page' => $rows->lastPage(),
                'total' => $rows->total(),
            ],
        ]);
    }

    /** GET /notifications/unread-count — cheap badge count. */
    public function unreadCount(Request $request)
    {
        $count = TeacherNotification::where('teacher_id', (int) $request->user()->id)
            ->unread()
            ->count();

        return response()->json([
            'success' => true,
            'data' => ['unread_count' => $count],
        ]);
    }

    /** POST /notifications/{id}/read — mark one OWN row read. */
    public function markRead(Request $request, int $id)
    {
        $row = TeacherNotification::where('id', $id)
            ->where('teacher_id', (int) $request->user()->id)
            ->first();

        if (! $row) {
            return response()->json([
                'success' => false,
                'message' => 'Notification not found.',
            ], 404);
        }

        if ($row->read_at === null) {
            $row->update(['read_at' => now()]);
        }

        return response()->json(['success' => true]);
    }

    /**
     * POST /notifications — create a row for a teacher.
     *
     * Intended for staff/admin/server-side use. A teacher token may NOT
     * create rows for another teacher (403); other token types (staff /
     * admin) may. If the deployer prefers, delete this route and only use
     * ::createForTeacher() from server code — the app never calls it.
     */
    public function store(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'teacher_id' => 'required|integer|min:1',
            'type' => 'required|string|max:32',
            'title' => 'required|string|max:255',
            'body' => 'required|string|max:1000',
            'tuition_id' => 'nullable|integer|min:1',
            'demo_id' => 'nullable|integer|min:1',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => $validator->errors()->first(),
            ], 422);
        }

        $user = $request->user();
        $isTeacherToken = $user !== null
            && class_basename($user) === 'Teacher';
        if ($isTeacherToken && (int) $request->input('teacher_id') !== (int) $user->id) {
            return response()->json([
                'success' => false,
                'message' => 'Teachers cannot create notifications for other teachers.',
            ], 403);
        }

        $row = self::createForTeacher(
            (int) $request->input('teacher_id'),
            (string) $request->input('type'),
            (string) $request->input('title'),
            (string) $request->input('body'),
            $request->input('tuition_id') !== null
                ? (int) $request->input('tuition_id')
                : null,
            $request->input('demo_id') !== null
                ? (int) $request->input('demo_id')
                : null,
        );

        return response()->json([
            'success' => true,
            'data' => $row,
        ], 201);
    }
}
