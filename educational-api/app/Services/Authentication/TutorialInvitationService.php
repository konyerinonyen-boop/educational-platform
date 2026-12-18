<?php

namespace App\Services\Authentication;

use App\Models\Tutorial;
use App\Models\TutorialInvitation;
use App\Models\TutorialMembership;
use App\Models\User;
use App\Services\Subscriptions\EntitlementService;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class TutorialInvitationService
{
    public function __construct(
        private readonly AuthenticationService $authentication,
        private readonly EntitlementService $entitlements,
    ) {}

    /**
     * @return array{invitation: TutorialInvitation, token: string, invitation_url: string}
     */
    public function create(
        User $owner,
        Tutorial $tutorial,
        string $role,
        int $expiresInDays = 14,
        int $maxUses = 1,
    ): array {
        $isOwner = $tutorial->memberships()
            ->where('user_id', $owner->getKey())
            ->where('role', 'owner')
            ->where('status', 'active')
            ->exists();

        if (! $isOwner || ! $owner->hasRole('tutorial_owner')) {
            throw new ModelNotFoundException('Tutorial not found.');
        }

        $token = Str::random(64);
        $invitation = $tutorial->invitations()->create([
            'invited_by' => $owner->getKey(),
            'role' => $role,
            'token_hash' => hash('sha256', $token),
            'max_uses' => $maxUses,
            'expires_at' => now()->addDays($expiresInDays),
        ]);

        $baseUrl = rtrim((string) config('invitations.frontend_url'), '/');

        return [
            'invitation' => $invitation,
            'token' => $token,
            'invitation_url' => $baseUrl.'/invite/'.$token,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public function preview(string $token): array
    {
        $invitation = $this->findUsableInvitation($token);

        return [
            'tutorial' => [
                'id' => $invitation->tutorial->id,
                'name' => $invitation->tutorial->name,
            ],
            'role' => $invitation->role,
            'expires_at' => $invitation->expires_at?->toISOString(),
        ];
    }

    /**
     * @param  array<string, mixed>  $attributes
     */
    public function register(string $token, array $attributes): User
    {
        return DB::transaction(function () use ($token, $attributes): User {
            $invitation = $this->findUsableInvitation($token, true);
            $user = $this->authentication->registerFromInvitation($attributes, $invitation);
            $membership = TutorialMembership::query()
                ->where('tutorial_id', $invitation->tutorial_id)
                ->where('user_id', $user->getKey())
                ->firstOrFail();
            $this->reserveMembershipEntitlement($invitation->tutorial, $membership, $invitation->role);
            $this->consume($invitation);

            return $user;
        });
    }

    public function accept(string $token, User $user): TutorialMembership
    {
        return DB::transaction(function () use ($token, $user): TutorialMembership {
            $invitation = $this->findUsableInvitation($token, true);

            $membership = TutorialMembership::query()->firstOrCreate(
                [
                    'tutorial_id' => $invitation->tutorial_id,
                    'user_id' => $user->getKey(),
                ],
                [
                    'role' => $invitation->role,
                    'status' => 'active',
                    'invited_by' => $invitation->invited_by,
                    'joined_at' => now(),
                ],
            );

            if (! $membership->wasRecentlyCreated && $membership->status !== 'active') {
                $membership->forceFill([
                    'role' => $invitation->role,
                    'status' => 'active',
                    'invited_by' => $invitation->invited_by,
                    'joined_at' => now(),
                ])->save();
            } elseif (! $membership->wasRecentlyCreated) {
                throw ValidationException::withMessages([
                    'invitation' => 'This account is already a member of this tutorial.',
                ]);
            }

            $this->reserveMembershipEntitlement($invitation->tutorial, $membership, $invitation->role);
            $user->assignRole($this->globalRoleFor($invitation->role));
            $this->ensureRoleProfile($user, $invitation->role);
            $this->consume($invitation);

            return $membership->fresh(['tutorial']);
        });
    }

    public function revoke(User $owner, Tutorial $tutorial, TutorialInvitation $invitation): void
    {
        $isOwner = $tutorial->memberships()
            ->where('user_id', $owner->getKey())
            ->where('role', 'owner')
            ->where('status', 'active')
            ->exists();

        if (! $isOwner || $invitation->tutorial_id !== $tutorial->id) {
            throw new ModelNotFoundException('Invitation not found.');
        }

        $invitation->forceFill(['revoked_at' => now()])->save();
    }

    private function findUsableInvitation(string $token, bool $lockForUpdate = false): TutorialInvitation
    {
        $query = TutorialInvitation::query()
            ->with('tutorial')
            ->where('token_hash', hash('sha256', $token))
            ->whereNull('revoked_at')
            ->where(function ($query): void {
                $query->whereNull('expires_at')->orWhere('expires_at', '>', now());
            })
            ->whereColumn('uses_count', '<', 'max_uses');

        if ($lockForUpdate) {
            $query->lockForUpdate();
        }

        return $query->first() ?? throw ValidationException::withMessages([
            'invitation' => 'This invitation is invalid, expired, revoked or has already been used.',
        ]);
    }

    private function consume(TutorialInvitation $invitation): void
    {
        $invitation->increment('uses_count');
        $invitation->refresh();

        if ($invitation->uses_count >= $invitation->max_uses) {
            $invitation->forceFill(['accepted_at' => now()])->save();
        }
    }

    private function globalRoleFor(string $tutorialRole): string
    {
        return match ($tutorialRole) {
            'student' => 'student',
            'teacher' => 'profession',
            'staff' => 'tutorial_staff',
            default => throw ValidationException::withMessages([
                'invitation' => 'This invitation role is not supported.',
            ]),
        };
    }

    private function ensureRoleProfile(User $user, string $tutorialRole): void
    {
        if ($tutorialRole === 'student') {
            $user->studentProfile()->firstOrCreate();
        }

        if ($tutorialRole === 'teacher') {
            $user->professionProfile()->firstOrCreate();
        }
    }

    private function reserveMembershipEntitlement(Tutorial $tutorial, TutorialMembership $membership, string $tutorialRole): void
    {
        if ($tutorialRole === 'student') {
            $this->entitlements->reserveMembership($tutorial, $membership, 'students', ['student']);
        } elseif (in_array($tutorialRole, ['teacher', 'staff'], true)) {
            $this->entitlements->reserveMembership($tutorial, $membership, 'staff_members', ['teacher', 'staff']);
        }
    }
}
