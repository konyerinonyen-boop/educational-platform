<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('subscription_usage_reservations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('tutorial_id')->constrained()->restrictOnDelete();
            $table->string('feature', 100);
            $table->string('period', 30)->default('lifetime');
            $table->string('resource_type', 80);
            $table->unsignedBigInteger('resource_id');
            $table->unsignedBigInteger('quantity')->default(1);
            $table->timestamp('released_at')->nullable();
            $table->timestamps();
            $table->unique(
                ['tutorial_id', 'feature', 'period', 'resource_type', 'resource_id'],
                'subscription_usage_reservations_resource_unique',
            );
            $table->index(['tutorial_id', 'feature', 'period', 'released_at'], 'subscription_usage_reservations_active_index');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('subscription_usage_reservations');
    }
};
