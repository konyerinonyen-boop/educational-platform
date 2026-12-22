<?php

namespace App\Services\Tutorials;

use App\Models\Tutorial;
use App\Models\TutorialMembership;
use App\Models\User;
use App\Repositories\Contracts\TutorialRepositoryInterface;
use App\Services\Subscriptions\EntitlementService;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class TutorialService
{
    public function __construct(
        private readonly TutorialRepositoryInterface $tutorials,
        private readonly EntitlementService $entitlements,
    ) {}

    /** @param array<string, mixed> $attributes */
    public function create(User $owner, array $attributes): Tutorial
    {
        if (! $owner->hasRole('tutorial_owner')) {
            throw ValidationException::withMessages(['account' => 'Only tutorial owners can create tutorial centres.']);
        }

        return DB::transaction(function () use ($owner, $attributes): Tutorial {
            $tutorial = $this->tutorials->create([
                'owner_user_id' => $owner->getKey(),
                'name' => $attributes['name'],
                'slug' => Str::slug($attributes['name']).'-'.Str::lower(Str::random(6)),
                'description' => $attributes['description'] ?? null,
                'contact_email' => $attributes['contact_email'] ?? $owner->email,
                'contact_phone' => $attributes['contact_phone'] ?? $owner->phone,
                'address' => $attributes['address'] ?? null,
                'status' => 'active',
                'joining_policy' => $attributes['joining_policy'] ?? 'approval',
            ]);
            $tutorial->memberships()->create([
                'user_id' => $owner->getKey(),
                'role' => 'owner',
                'status' => 'active',
                'joined_at' => now(),
            ]);

            return $tutorial->load('owner')->loadCount('activeMemberships');
        });
    }

    public function paginateActiveCentres(): LengthAwarePaginator
    {
        return $this->tutorials->paginateActive();
    }

    public function show(int $id): Tutorial
    {
        return $this->tutorials->findActiveById($id)
            ?? throw (new ModelNotFoundException)->setModel(Tutorial::class, [$id]);
    }

    /** @param array<string, mixed> $attributes */
    public function update(User $owner, Tutorial $tutorial, array $attributes): Tutorial
    {
        $this->ensureOwner($owner, $tutorial);

        return $this->tutorials->update($tutorial, $attributes);
    }

    public function delete(User $owner, Tutorial $tutorial): void
    {
        $this->ensureOwner($owner, $tutorial);

        if ($tutorial->branches()->exists()) {
            throw ValidationException::withMessages([
                'tutorial' => 'Move or delete this centreâ€™s branches before deleting the parent centre.',
            ]);
        }

        // Soft deletion preserves membership, subscription, payment, employment,
        // and recruitment history while hiding the centre from active queries.
        $this->tutorials->delete($tutorial);
    }

    public function requestToJoin(User $student, Tutorial $tutorial): TutorialMembership
    {
        if (! $student->hasRole('student')) {
            throw ValidationException::withMessages(['account' => 'Only student accounts can request to join a tutorial centre.']);
        }
        if ($tutorial->status !== 'active') {
            throw ValidationException::withMessages(['tutorial' => 'This tutorial centre is not currently accepting members.']);
        }

        return DB::transaction(function () use ($student, $tutorial): TutorialMembership {
            Tutorial::query()->whereKey($tutorial->billingBusiness()->getKey())->lockForUpdate()->firstOrFail();
            $membership = TutorialMembership::query()
                ->where('tutorial_id', $tutorial->getKey())
                ->where('user_id', $student->getKey())
                ->lockForUpdate()
                ->first();

            if ($membership?->status === 'active') {
                throw ValidationException::withMessages(['membership' => 'You are already a member of this tutorial centre.']);
            }
            if ($membership?->status === 'pending') {
                throw ValidationException::withMessages(['membership' => 'Your request is already awaiting approval.']);
            }

            $status = $tutorial->joining_policy === 'automatic' ? 'active' : 'pending';
            if ($membership === null) {
                $membership = $tutorial->memberships()->create([
                    'user_id' => $student->getKey(),
                    'role' => 'student',
                    'status' => $status,
                    'joined_at' => $status === 'active' ? now() : null,
                ]);
            } else {
                $membership->fill([
                    'role' => 'student',
                    'status' => $status,
                    'invited_by' => null,
                    'joined_at' => $status === 'active' ? now() : null,
                ])->save();
            }

            if ($status === 'active') {
                $this->entitlements->reserveMembership($tutorial, $membership, 'students', ['student']);
            }

            return $membership->fresh(['tutorial']);
        });
    }

    public function paginateMemberships(User $owner, Tutorial $tutorial): LengthAwarePaginator
    {
        $this->ensureOwner($owner, $tutorial);

        return $this->tutorials->paginateMemberships($tutorial);
    }

    public function reviewMembership(User $owner, Tutorial $tutorial, int $id, string $decision): TutorialMembership
    {
        $this->ensureOwner($owner, $tutorial);
        if (! in_array($decision, ['active', 'rejected'], true)) {
            throw ValidationException::withMessages(['status' => 'Choose active or rejected.']);
        }

        return DB::transaction(function () use ($tutorial, $id, $decision): TutorialMembership {
            Tutorial::query()->whereKey($tutorial->billingBusiness()->getKey())->lockForUpdate()->firstOrFail();
            $membership = $this->tutorials->findMembershipForUpdate($tutorial, $id);
            if ($membership === null) {
                throw (new ModelNotFoundException)->setModel(TutorialMembership::class, [$id]);
            }
            if ($membership->role !== 'student') {
                throw ValidationException::withMessages(['membership' => 'Only student membership requests can be reviewed here.']);
            }
            if ($membership->status !== 'pending') {
                throw ValidationException::withMessages(['membership' => 'This membership request has already been reviewed.']);
            }
            if ($decision === 'active') {
                $this->entitlements->reserveMembership($tutorial, $membership, 'students', ['student']);
            }

            $membership->fill([
                'status' => $decision,
                'joined_at' => $decision === 'active' ? now() : null,
            ])->save();

            return $membership->fresh(['user', 'tutorial']);
        });
    }

    private function ensureOwner(User $owner, Tutorial $tutorial): void
    {
        $isOwner = (int) $tutorial->owner_user_id === (int) $owner->getKey()
            && $owner->hasRole('tutorial_owner')
            && $tutorial->memberships()
                ->where('user_id', $owner->getKey())
                ->where('role', 'owner')
                ->where('status', 'active')
                ->exists();
        if (! $isOwner) {
            throw (new ModelNotFoundException)->setModel(Tutorial::class, [$tutorial->getKey()]);
        }
    }
}
