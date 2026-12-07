<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\TeacherCheckIn;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Validator;

/**
 * Teacher check-in sync (Fix 1).
 *
 * POST /demo/{id}/check-in  (auth:sanctum — teacher token)
 *
 * Accepts the teacher's live GPS + accuracy + client-measured distance +
 * mock/root/dev/emulator flags + an optional selfie upload, and stores it
 * in teacher_check_ins — the row staff/admin can audit. The server
 * re-computes the distance itself (haversine from the guardian's pinned
 * coordinates on demo_schedules) and decides genuine/unverified, so a
 * faked client distance cannot pass.
 *
 * The live demo_schedules / demo_otps tables are NOT assumed: every column
 * is read through Schema::getColumnListing with candidate names, so this
 * works whichever exact column names the live schedule endpoint used.
 * If demo_schedules does not exist at all, the check-in is still stored
 * (demo_id + teacher_id only) and marked unverified_no_location.
 */
class TeacherCheckInController extends Controller
{
    /** First present column name wins. */
    private function pickColumn(array $columns, array $candidates): ?string
    {
        foreach ($candidates as $c) {
            if (in_array($c, $columns, true)) {
                return $c;
            }
        }
        return null;
    }

    public function store(Request $request, int $id)
    {
        $validator = Validator::make($request->all(), [
            'lat' => 'required|numeric|between:-90,90',
            'lng' => 'required|numeric|between:-180,180',
            'accuracy' => 'nullable|numeric|min:0',
            'distance_m' => 'nullable|numeric|min:0',
            'is_mock' => 'nullable|boolean',
            'is_rooted' => 'nullable|boolean',
            'is_developer_mode' => 'nullable|boolean',
            'is_real_device' => 'nullable|boolean',
            'selfie' => 'nullable|image|max:5120',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => $validator->errors()->first(),
            ], 422);
        }

        $teacherId = $request->user() ? (int) $request->user()->id : null;

        // ---- Resolve the demo row (if the schedule table exists) --------
        $demo = null;
        $tuitionId = null;
        $guardianLat = null;
        $guardianLng = null;
        if (Schema::hasTable('demo_schedules')) {
            $cols = Schema::getColumnListing('demo_schedules');
            $demo = DB::table('demo_schedules')->where('id', $id)->first();
            if (! $demo) {
                return response()->json([
                    'success' => false,
                    'message' => 'Demo not found.',
                ], 404);
            }
            // Ownership: only enforce when the schedule actually records a
            // teacher id (column name varies — check candidates).
            $teacherCol = $this->pickColumn($cols, ['teacher_id', 'tutor_id', 'user_id']);
            if ($teacherCol !== null && $teacherId !== null
                && (int) $demo->{$teacherCol} !== $teacherId) {
                return response()->json([
                    'success' => false,
                    'message' => 'This demo does not belong to you.',
                ], 403);
            }
            $tuitionCol = $this->pickColumn($cols, ['tuition_id', 'tuitionId']);
            if ($tuitionCol !== null && $demo->{$tuitionCol} !== null) {
                $tuitionId = (int) $demo->{$tuitionCol};
            }
            $latCol = $this->pickColumn($cols, ['guardian_lat', 'guardian_latitude', 'lat']);
            $lngCol = $this->pickColumn($cols, ['guardian_lng', 'guardian_longitude', 'lng']);
            if ($latCol !== null && $lngCol !== null
                && $demo->{$latCol} !== null && $demo->{$lngCol} !== null) {
                $guardianLat = (float) $demo->{$latCol};
                $guardianLng = (float) $demo->{$lngCol};
            }
        }

        $lat = (float) $request->input('lat');
        $lng = (float) $request->input('lng');
        $isMock = (bool) $request->boolean('is_mock');
        $isRooted = (bool) $request->boolean('is_rooted');
        $isDev = (bool) $request->boolean('is_developer_mode');
        $isReal = $request->has('is_real_device')
            ? (bool) $request->boolean('is_real_device')
            : true;

        // ---- Server-side distance + verdict ------------------------------
        $distanceServer = null;
        if ($guardianLat !== null && $guardianLng !== null) {
            $distanceServer = TeacherCheckIn::haversineMeters(
                $lat, $lng, $guardianLat, $guardianLng
            );
        }
        $isGenuine = TeacherCheckIn::computeGenuine(
            $isMock, $isRooted, $isDev, $isReal,
            $guardianLat, $guardianLng, $distanceServer
        );
        $verification = $isMock || $isRooted || $isDev || ! $isReal
            ? 'flagged'
            : ($guardianLat === null || $guardianLng === null
                ? 'unverified_no_location'
                : ($isGenuine ? 'verified' : 'too_far'));

        // ---- Optional selfie (stored, never blocks the check-in) ---------
        $selfiePath = null;
        if ($request->hasFile('selfie')) {
            try {
                $selfiePath = $request->file('selfie')
                    ->store('checkin-selfies', 'public');
            } catch (\Throwable $e) {
                $selfiePath = null;
            }
        }

        $row = TeacherCheckIn::create([
            'demo_id' => $id,
            'teacher_id' => $teacherId,
            'tuition_id' => $tuitionId,
            'lat' => $lat,
            'lng' => $lng,
            'accuracy' => $request->input('accuracy'),
            'distance_m' => $request->input('distance_m'),
            'distance_m_server' => $distanceServer !== null
                ? round($distanceServer, 2)
                : null,
            'guardian_lat' => $guardianLat,
            'guardian_lng' => $guardianLng,
            'is_mock' => $isMock,
            'is_rooted' => $isRooted,
            'is_developer_mode' => $isDev,
            'is_real_device' => $isReal,
            'is_genuine' => $isGenuine,
            'selfie_path' => $selfiePath,
            'verification' => $verification,
        ]);

        return response()->json([
            'success' => true,
            'check_in_id' => $row->id,
            'is_genuine' => $isGenuine,
            'verification' => $verification,
            'distance_m' => $distanceServer !== null
                ? round($distanceServer, 2)
                : null,
            'message' => $isGenuine
                ? 'Check-in recorded — genuine visit verified.'
                : ($verification === 'unverified_no_location'
                    ? 'Check-in recorded, but the guardian location is not '
                        . 'pinned — geofence cannot verify this visit.'
                    : ($verification === 'flagged'
                        ? 'Check-in recorded — flagged as suspicious.'
                        : 'Check-in recorded — outside the 200 m geofence.')),
        ], 201);
    }
}
