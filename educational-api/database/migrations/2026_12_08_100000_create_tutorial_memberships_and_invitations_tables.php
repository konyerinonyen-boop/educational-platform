<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('tutorials', function (Blueprint $table) {
            $table->id();
            $table->foreignId('owner_user_id')->constrained('users')->restrictOnDelete();
            $table->string('name');
            $table->string('slug')->unique();
            $table->text('description')->nullable();
            $table->string('contact_email')->nullable();
            $table->string('contact_phone')->nullable();
            $table->string('address')->nullable();
            $table->string('status', 30)->default('active');
            $table->timestamps();
            $table->index(['owner_user_id', 'status']);
        });

        Schema::create('tutorial_memberships', function (Blueprint $table) {
            $table->id();
            $table->foreignId('tutorial_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('role', 30);
            $table->string('status', 30)->default('active');
            $table->foreignId('invited_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('joined_at')->nullable();
            $table->timestamps();
            $table->unique(['tutorial_id', 'user_id']);
            $table->index(['user_id', 'status']);
            $table->index(['tutorial_id', 'role', 'status']);
        });

        Schema::create('tutorial_invitations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('tutorial_id')->constrained()->cascadeOnDelete();
            $table->foreignId('invited_by')->constrained('users')->restrictOnDelete();
            $table->string('role', 30);
            $table->char('token_hash', 64)->unique();
            $table->unsignedSmallInteger('max_uses')->default(1);
            $table->unsignedSmallInteger('uses_count')->default(0);
            $table->timestamp('expires_at')->nullable();
            $table->timestamp('accepted_at')->nullable();
            $table->timestamp('revoked_at')->nullable();
            $table->timestamps();
            $table->index(['tutorial_id', 'role', 'revoked_at']);
            $table->index(['expires_at', 'uses_count']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('tutorial_invitations');
        Schema::dropIfExists('tutorial_memberships');
        Schema::dropIfExists('tutorials');
    }
};
