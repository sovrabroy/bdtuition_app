<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\TuitionMessage;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Validator;

/**
 * Per-tuition chat (audit item 14) — one thread per tuition, shared by
 * teacher / guardian / staff through the SAME endpoints. The guardian and
 * staff apps wire these routes from their own side; nothing here is
 * teacher-only except the ownership check below.
 *
 * Endpoints (auth:sanctum — any Sanctum token: teacher, guardian, staff):
 *   GET  /tuitions/{tuitionId}/messages[?after_id=…&limit=…]
 *        — thread in chronological order (oldest first). `after_id` returns
 *          only messages newer than that id (polling). `limit` default 50,
 *          max 100.
 *   POST /tuitions/{tuitionId}/messages  { "body": "…" }
 *        — sends one message. The server sets sender_type/sender_id from
 *          the token; the client never sends them.
 *
 * Sender types (derived from the token's model class):
 *   App\Models\Teacher   -> teacher
 *   App\Models\Guardian  -> guardian
 *   anything else (Staff, ManageAgent, ManageAdmin, …) -> staff
 * If a future model needs its own type, extend ::senderTypeFor() — do not
 * let clients pass sender_type.
 *
 * Teacher access: when an assignments-style table exists
 * (`assignments` with teacher_id + tuition_id columns) the teacher must
 * be assigned to that tuition (403 otherwise). When no such table exists
 * the check is skipped — the table names on the live panel were not
 * available in this repo, so the deployer MUST confirm the table/column
 * names in ::teacherCanAccessTuition() before relying on this check.
 * Guardians and staff are not ownership-checked here: they reach a thread
 * only through a tuition they are already involved with, and the thread
 * itself contains no phone numbers or private data beyond the messages.
 */
class TuitionMessageController extends Controller
{
    /** Map the authenticated token's model to a sender_type. */
    public static function senderTypeFor($user): string
    {
        if ($user === null) {
            return TuitionMessage::SENDER_STAFF;
        }
        return match (class_basename($user)) {
            'Teacher' => TuitionMessage::SENDER_TEACHER,
            'Guardian' => TuitionMessage::SENDER_GUARDIAN,
            default => TuitionMessage::SENDER_STAFF,
        };
    }

    /**
     * Best-effort teacher ownership check. Returns true when the check
     * cannot be performed (no assignments table) — see class docblock.
     */
    private function teacherCanAccessTuition(int $teacherId, int $tuitionId): bool
    {
        if (! Schema::hasTable('assignments')) {
            return true;
        }
        $cols = Schema::getColumnListing('assignments');
        if (! in_array('teacher_id', $cols, true)
            || ! in_array('tuition_id', $cols, true)) {
            return true;
        }
        return (bool) \DB::table('assignments')
            ->where('teacher_id', $teacherId)
            ->where('tuition_id', $tuitionId)
            ->exists();
    }

    /** GET /tuitions/{tuitionId}/messages */
    public function index(Request $request, int $tuitionId)
    {
        $user = $request->user();
        if (self::senderTypeFor($user) === TuitionMessage::SENDER_TEACHER
            && ! $this->teacherCanAccessTuition((int) $user->id, $tuitionId)) {
            return response()->json([
                'success' => false,
                'message' => 'This tuition is not assigned to you.',
            ], 403);
        }

        $limit = (int) $request->query('limit', 50);
        $limit = max(1, min($limit, 100));
        $afterId = $request->query('after_id');

        $query = TuitionMessage::where('tuition_id', $tuitionId)
            ->orderBy('id', 'asc');
        if ($afterId !== null && is_numeric($afterId)) {
            $query->where('id', '>', (int) $afterId);
        }

        return response()->json([
            'success' => true,
            'data' => $query->limit($limit)->get(),
        ]);
    }

    /** POST /tuitions/{tuitionId}/messages */
    public function store(Request $request, int $tuitionId)
    {
        $validator = Validator::make($request->all(), [
            'body' => 'required|string|max:2000',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => $validator->errors()->first(),
            ], 422);
        }

        $user = $request->user();
        $senderType = self::senderTypeFor($user);
        if ($senderType === TuitionMessage::SENDER_TEACHER
            && ! $this->teacherCanAccessTuition((int) $user->id, $tuitionId)) {
            return response()->json([
                'success' => false,
                'message' => 'This tuition is not assigned to you.',
            ], 403);
        }

        $row = TuitionMessage::create([
            'tuition_id' => $tuitionId,
            'sender_type' => $senderType,
            'sender_id' => $user ? (int) $user->id : null,
            'sender_name' => $user
                ? ($user->teacher_name ?? $user->name ?? null)
                : null,
            'body' => trim((string) $request->input('body')),
        ]);

        return response()->json([
            'success' => true,
            'data' => $row,
        ], 201);
    }
}
