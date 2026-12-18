<?php

namespace App\Models;

use Illuminate\Auth\MustVerifyEmail as MustVerifyEmailTrait;
use Illuminate\Contracts\Auth\MustVerifyEmail;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;
use Spatie\Permission\Traits\HasRoles;
use App\Notifications\QueuedResetPassword;
use App\Notifications\QueuedVerifyEmail;

#[Fillable(['name', 'first_name', 'last_name', 'email', 'phone', 'password', 'status'])]
#[Hidden(['password', 'remember_token'])]
class User extends Authenticatable implements MustVerifyEmail
{
    use HasApiTokens, HasFactory, HasRoles, Notifiable;
    use MustVerifyEmailTrait;

    protected string $guard_name = 'web';

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'phone_verified_at' => 'datetime',
            'password' => 'hashed',
        ];
    }

    protected function fullName(): Attribute
    {
        return Attribute::get(fn (): string => implode(' ', array_filter([
            $this->first_name,
            $this->last_name,
        ])) ?: (string) $this->name);
    }

    public function sendEmailVerificationNotification(): void
{
    $this->notify(
        (new QueuedVerifyEmail())->onQueue('emails')
    );
}

public function sendPasswordResetNotification($token): void
{
    $this->notify(
        (new QueuedResetPassword($token))->onQueue('emails')
    );
}

    public function studentProfile(): HasOne
    {
        return $this->hasOne(StudentProfile::class);
    }

    public function teacherProfile(): HasOne
    {
        return $this->hasOne(TeacherProfile::class);
    }

    public function professionProfile(): HasOne
    {
        return $this->hasOne(ProfessionProfile::class);
    }

    public function socialAccounts(): HasMany
    {
        return $this->hasMany(SocialAccount::class);
    }

    public function tutorialMemberships(): HasMany
    {
        return $this->hasMany(TutorialMembership::class);
    }

    public function ownedTutorials(): HasMany
    {
        return $this->hasMany(Tutorial::class, 'owner_user_id');
    }

    public function tutorialEmployments(): HasMany
    {
        return $this->hasMany(TutorialEmployment::class);
    }

    public function sentTutorialInvitations(): HasMany
    {
        return $this->hasMany(TutorialInvitation::class, 'invited_by');
    }
}
