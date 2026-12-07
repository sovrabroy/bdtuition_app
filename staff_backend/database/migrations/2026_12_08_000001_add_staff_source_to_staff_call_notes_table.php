<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Staff call notes: record WHICH staff group the note author came
 * from. A Call user id and a Manage agent id live in different tables
 * and can collide (e.g. id 4 exists in both), so staff_id alone does
 * not identify the author. Values: 'call' | 'manage_agent' |
 * 'manage_admin'. Run only this migration (see deploy.sh) — plain
 * `php artisan migrate` fails on a pre-existing panel migration.
 */
return new class extends Migration {
    public function up(): void
    {
        Schema::table('staff_call_notes', function (Blueprint $table) {
            $table->string('staff_source', 20)->nullable()->after('staff_id');
        });
    }

    public function down(): void
    {
        Schema::table('staff_call_notes', function (Blueprint $table) {
            $table->dropColumn('staff_source');
        });
    }
};
