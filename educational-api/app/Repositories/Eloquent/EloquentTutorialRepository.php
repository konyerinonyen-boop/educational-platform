<?php
namespace App\Repositories\Eloquent;
use App\Models\Tutorial; use App\Models\TutorialMembership; use App\Repositories\Contracts\TutorialRepositoryInterface; use Illuminate\Contracts\Pagination\LengthAwarePaginator;
class EloquentTutorialRepository implements TutorialRepositoryInterface {
 public function create(array $attributes): Tutorial { return Tutorial::query()->create($attributes); }
 public function findActiveById(int $id): ?Tutorial { return Tutorial::query()->with('owner:id,name')->withCount('activeMemberships')->where('status','active')->find($id); }
 public function paginateActive(int $perPage=20): LengthAwarePaginator { return Tutorial::query()->with('owner:id,name')->withCount('activeMemberships')->where('status','active')->orderBy('name')->paginate($perPage); }
 public function update(Tutorial $tutorial,array $attributes): Tutorial { $tutorial->fill($attributes)->save(); return $tutorial->fresh(['owner'])->loadCount('activeMemberships'); }
 public function delete(Tutorial $tutorial): void { $tutorial->delete(); }
 public function paginateMemberships(Tutorial $tutorial,int $perPage=20): LengthAwarePaginator { return $tutorial->memberships()->with('user:id,name,email,phone')->orderByRaw("CASE status WHEN 'pending' THEN 1 WHEN 'active' THEN 2 WHEN 'rejected' THEN 3 ELSE 4 END")->latest()->paginate($perPage); }
 public function findMembershipForUpdate(Tutorial $tutorial,int $membershipId): ?TutorialMembership { return $tutorial->memberships()->lockForUpdate()->find($membershipId); }
}
