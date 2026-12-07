<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

/**
 * One teacher check-in synced from the app (POST /demo/{id}/check-in).
 * Table: teacher_check_ins. See the migration
 * 2026_12_08_000002_create_teacher_check_ins_table.php.
 */
class TeacherCheckIn extends Model
{
    protected $table = 'teacher_check_ins';

    protected $fillable = [
        'demo_id',
        'teacher_id',
        'tuition_id',
        'lat',
        'lng',
        'accuracy',
        'distance_m',
        'distance_m_server',
        'guardian_lat',
        'guardian_lng',
        'is_mock',
        'is_rooted',
        'is_developer_mode',
        'is_real_device',
        'is_genuine',
        'selfie_path',
        'verification',
    ];

    protected $casts = [
        'lat' => 'float',
        'lng' => 'float',
        'accuracy' => 'float',
        'distance_m' => 'float',
        'distance_m_server' => 'float',
        'guardian_lat' => 'float',
        'guardian_lng' => 'float',
        'is_mock' => 'boolean',
        'is_rooted' => 'boolean',
        'is_developer_mode' => 'boolean',
        'is_real_device' => 'boolean',
        'is_genuine' => 'boolean',
    ];

    /** Geofence radius (metres) — must match DemoClass.geofenceRadiusMeters. */
    public const GEOFENCE_RADIUS_METERS = 200;

    /**
     * Server-side genuine-visit verdict. Same rule as the app's
     * DemoClass.isGenuineVisit: clean device flags AND a pinned guardian
     * location AND server-measured distance within 200 m. No pinned
     * location = unverified, never genuine.
     */
    public static function computeGenuine(
        bool $isMock,
        bool $isRooted,
        bool $isDeveloperMode,
        bool $isRealDevice,
        ?float $guardianLat,
        ?float $guardianLng,
        ?float $distanceMServer,
    ): bool {
        if ($isMock || $isRooted || $isDeveloperMode || ! $isRealDevice) {
            return false;
        }
        if ($guardianLat === null || $guardianLng === null) {
            return false;
        }
        if ($distanceMServer === null) {
            return false;
        }
        return $distanceMServer <= self::GEOFENCE_RADIUS_METERS;
    }

    /** Haversine distance in metres between two lat/lng points. */
    public static function haversineMeters(
        float $lat1,
        float $lng1,
        float $lat2,
        float $lng2,
    ): float {
        $earthRadius = 6371000; // metres
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = sin($dLat / 2) * sin($dLat / 2)
            + cos(deg2rad($lat1)) * cos(deg2rad($lat2))
            * sin($dLng / 2) * sin($dLng / 2);
        $c = 2 * atan2(sqrt($a), sqrt(1 - $a));
        return $earthRadius * $c;
    }
}
