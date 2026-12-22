<?php
namespace App\Repositories\Contracts;
use App\Models\Tutorial; use App\Models\TutorialMembership; use Illuminate\Contracts\Pagination\LengthAwarePaginator;
interface TutorialRepositoryInterface { public function create(array $attributes): Tutorial; public function findActiveById(int $id): ?Tutorial; public function paginateActive(int $perPage=20): LengthAwarePaginator; public function update(Tutorial $tutorial,array $attributes): Tutorial; public function delete(Tutorial $tutorial): void; public function paginateMemberships(Tutorial $tutorial,int $perPage=20): LengthAwarePaginator; public function findMembershipForUpdate(Tutorial $tutorial,int $membershipId): ?TutorialMembership; }
