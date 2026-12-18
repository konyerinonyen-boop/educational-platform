<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('tutorial_memberships', function (Blueprint $table) {
            $table->index(
                ['tutorial_id', 'status'],
                'tutorial_memberships_tutorial_status_index'
            );
        });

        Schema::table('tutorials', function (Blueprint $table) {
            $table->index(
                ['status', 'name'],
                'tutorials_status_name_index'
            );
        });
    }

    public function down(): void
    {
        Schema::table('tutorials', function (Blueprint $table) {
            $table->dropIndex('tutorials_status_name_index');
        });

        Schema::table('tutorial_memberships', function (Blueprint $table) {
            $table->dropIndex('tutorial_memberships_tutorial_status_index');
        });
    }
};
