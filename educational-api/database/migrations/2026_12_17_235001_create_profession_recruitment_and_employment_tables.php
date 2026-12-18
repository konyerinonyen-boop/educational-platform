<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('professions', function (Blueprint $table) {
            $table->id();
            $table->string('name', 120);
            $table->string('slug', 140)->unique();
            $table->string('category', 120)->index();
            $table->boolean('is_active')->default(true);
            $table->timestamps();
            $table->softDeletes();
        });

        Schema::create('profession_profiles', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained()->cascadeOnDelete();
            $table->foreignId('primary_profession_id')->nullable()->constrained('professions')->nullOnDelete();
            $table->string('profile_photo_path')->nullable();
            $table->string('headline', 180)->nullable();
            $table->text('bio')->nullable();
            $table->unsignedSmallInteger('years_experience')->nullable();
            $table->string('employment_type', 30)->nullable();
            $table->string('preferred_location', 180)->nullable();
            $table->string('availability', 40)->default('available');
            $table->boolean('is_job_seeking')->default(true);
            $table->string('cv_path')->nullable();
            $table->string('portfolio_url')->nullable();
            $table->string('linkedin_url')->nullable();
            $table->json('skills')->nullable();
            $table->timestamps();
        });

        Schema::create('profession_profile_profession', function (Blueprint $table) {
            $table->foreignId('profession_profile_id')->constrained()->cascadeOnDelete();
            $table->foreignId('profession_id')->constrained()->cascadeOnDelete();
            $table->primary(['profession_profile_id', 'profession_id'], 'profile_profession_primary');
        });

        Schema::create('profession_qualifications', function (Blueprint $table) {
            $table->id();
            $table->foreignId('profession_profile_id')->constrained()->cascadeOnDelete();
            $table->string('qualification', 180);
            $table->string('institution', 180)->nullable();
            $table->unsignedSmallInteger('year_completed')->nullable();
            $table->timestamps();
        });

        Schema::create('profession_work_experiences', function (Blueprint $table) {
            $table->id();
            $table->foreignId('profession_profile_id')->constrained()->cascadeOnDelete();
            $table->string('job_title', 180);
            $table->string('organization', 180)->nullable();
            $table->text('description')->nullable();
            $table->date('started_on')->nullable();
            $table->date('ended_on')->nullable();
            $table->boolean('is_current')->default(false);
            $table->timestamps();
        });

        Schema::create('job_vacancies', function (Blueprint $table) {
            $table->id();
            $table->foreignId('tutorial_id')->constrained()->cascadeOnDelete();
            $table->foreignId('posted_by')->constrained('users')->restrictOnDelete();
            $table->foreignId('profession_id')->nullable()->constrained()->nullOnDelete();
            $table->string('title', 180);
            $table->text('description');
            $table->json('required_qualifications')->nullable();
            $table->text('responsibilities')->nullable();
            $table->unsignedSmallInteger('experience_years')->nullable();
            $table->unsignedBigInteger('salary_min')->nullable();
            $table->unsignedBigInteger('salary_max')->nullable();
            $table->string('currency', 3)->default('NGN');
            $table->string('employment_type', 30);
            $table->string('location', 180)->nullable();
            $table->string('work_arrangement', 20)->default('onsite');
            $table->timestamp('application_deadline')->nullable();
            $table->string('status', 20)->default('draft');
            $table->timestamps();
            $table->softDeletes();
            $table->index(['status', 'application_deadline']);
            $table->index(['profession_id', 'status']);
            $table->index(['tutorial_id', 'status']);
        });

        Schema::create('job_applications', function (Blueprint $table) {
            $table->id();
            $table->foreignId('job_vacancy_id')->constrained()->cascadeOnDelete();
            $table->foreignId('applicant_id')->constrained('users')->cascadeOnDelete();
            $table->string('cv_path')->nullable();
            $table->text('cover_letter')->nullable();
            $table->string('status', 30)->default('submitted');
            $table->text('review_notes')->nullable();
            $table->foreignId('reviewed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('submitted_at')->nullable();
            $table->timestamp('withdrawn_at')->nullable();
            $table->unsignedBigInteger('offer_salary')->nullable();
            $table->timestamp('offer_expires_at')->nullable();
            $table->timestamp('hired_at')->nullable();
            $table->timestamps();
            $table->unique(['job_vacancy_id', 'applicant_id']);
            $table->index(['applicant_id', 'status']);
            $table->index(['job_vacancy_id', 'status']);
        });

        Schema::create('job_application_interviews', function (Blueprint $table) {
            $table->id();
            $table->foreignId('job_application_id')->constrained()->cascadeOnDelete();
            $table->foreignId('scheduled_by')->constrained('users')->restrictOnDelete();
            $table->timestamp('scheduled_at');
            $table->string('mode', 20)->default('onsite');
            $table->string('location')->nullable();
            $table->text('notes')->nullable();
            $table->string('status', 20)->default('scheduled');
            $table->timestamps();
        });

        Schema::create('tutorial_employments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('tutorial_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('job_application_id')->nullable()->constrained()->nullOnDelete();
            $table->string('role', 120);
            $table->json('permissions')->nullable();
            $table->string('status', 20)->default('active');
            $table->timestamp('started_at')->nullable();
            $table->timestamp('ended_at')->nullable();
            $table->timestamps();
            $table->index(['tutorial_id', 'status']);
            $table->index(['user_id', 'status']);
            $table->unique(['tutorial_id', 'job_application_id']);
        });

        $teacherProfessionId = DB::table('professions')->insertGetId([
            'name' => 'Teacher',
            'slug' => 'teacher',
            'category' => 'Academic',
            'is_active' => true,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        foreach (DB::table('teacher_profiles')->get() as $legacyProfile) {
            $profileId = DB::table('profession_profiles')->insertGetId([
                'user_id' => $legacyProfile->user_id,
                'primary_profession_id' => $teacherProfessionId,
                'bio' => $legacyProfile->bio,
                'years_experience' => $legacyProfile->years_experience,
                'skills' => $legacyProfile->subjects,
                'availability' => 'available',
                'is_job_seeking' => true,
                'created_at' => $legacyProfile->created_at,
                'updated_at' => $legacyProfile->updated_at,
            ]);

            if ($legacyProfile->qualification !== null && $legacyProfile->qualification !== '') {
                DB::table('profession_qualifications')->insert([
                    'profession_profile_id' => $profileId,
                    'qualification' => $legacyProfile->qualification,
                    'created_at' => $legacyProfile->created_at,
                    'updated_at' => $legacyProfile->updated_at,
                ]);
            }
        }

        $legacyTeacherRole = DB::table('roles')->where('name', 'teacher')->get();
        foreach ($legacyTeacherRole as $role) {
            $professionRole = DB::table('roles')
                ->where('name', 'profession')
                ->where('guard_name', $role->guard_name)
                ->first();

            if ($professionRole === null) {
                DB::table('roles')->where('id', $role->id)->update([
                    'name' => 'profession',
                    'updated_at' => now(),
                ]);

                continue;
            }

            if (Schema::hasTable('model_has_roles')) {
                $hasTeams = Schema::hasColumn('model_has_roles', 'team_id');
                $assignments = DB::table('model_has_roles')->where('role_id', $role->id)->get();
                foreach ($assignments as $assignment) {
                    $existingAssignment = DB::table('model_has_roles')
                        ->where('role_id', $professionRole->id)
                        ->where('model_type', $assignment->model_type)
                        ->where('model_id', $assignment->model_id);
                    if ($hasTeams) {
                        $existingAssignment->where('team_id', $assignment->team_id);
                    }

                    if (! $existingAssignment->exists()) {
                        $attributes = (array) $assignment;
                        $attributes['role_id'] = $professionRole->id;
                        DB::table('model_has_roles')->insertOrIgnore($attributes);
                    }
                }
                DB::table('model_has_roles')->where('role_id', $role->id)->delete();
            }

            if (Schema::hasTable('role_has_permissions')) {
                foreach (DB::table('role_has_permissions')->where('role_id', $role->id)->get() as $permission) {
                    $exists = DB::table('role_has_permissions')
                        ->where('role_id', $professionRole->id)
                        ->where('permission_id', $permission->permission_id)
                        ->exists();
                    if (! $exists) {
                        DB::table('role_has_permissions')->insert([
                            'permission_id' => $permission->permission_id,
                            'role_id' => $professionRole->id,
                        ]);
                    }
                }
                DB::table('role_has_permissions')->where('role_id', $role->id)->delete();
            }

            DB::table('roles')->where('id', $role->id)->delete();
        }
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('tutorial_employments');
        Schema::dropIfExists('job_application_interviews');
        Schema::dropIfExists('job_applications');
        Schema::dropIfExists('job_vacancies');
        Schema::dropIfExists('profession_work_experiences');
        Schema::dropIfExists('profession_qualifications');
        Schema::dropIfExists('profession_profile_profession');
        Schema::dropIfExists('profession_profiles');
        Schema::dropIfExists('professions');

        DB::table('roles')->where('name', 'profession')->update(['name' => 'teacher']);
    }
};
