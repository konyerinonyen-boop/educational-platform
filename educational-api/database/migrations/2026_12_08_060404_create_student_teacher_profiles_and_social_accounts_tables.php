<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('student_profiles', function (Blueprint $table) {
            $table->id();

            $table->foreignId('user_id')
                ->unique()
                ->constrained()
                ->cascadeOnDelete();

            $table->date('date_of_birth')->nullable();
            $table->string('school_name')->nullable();
            $table->string('education_level')->nullable();

            $table->timestamps();
        });

        Schema::create('teacher_profiles', function (Blueprint $table) {
            $table->id();

            $table->foreignId('user_id')
                ->unique()
                ->constrained()
                ->cascadeOnDelete();

            $table->text('bio')->nullable();
            $table->string('qualification')->nullable();
            $table->unsignedSmallInteger('years_experience')->nullable();
            $table->json('subjects')->nullable();
            $table->boolean('is_verified')->default(false);

            $table->timestamps();
        });

        Schema::create('social_accounts', function (Blueprint $table) {
            $table->id();

            $table->foreignId('user_id')
                ->constrained()
                ->cascadeOnDelete();

            $table->string('provider', 30);
            $table->string('provider_user_id');
            $table->string('email')->nullable();

            $table->timestamps();

            $table->unique(
                ['provider', 'provider_user_id'],
                'social_accounts_provider_user_unique'
            );

            $table->unique(
                ['user_id', 'provider'],
                'social_accounts_user_provider_unique'
            );
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('social_accounts');
        Schema::dropIfExists('teacher_profiles');
        Schema::dropIfExists('student_profiles');
    }
};
