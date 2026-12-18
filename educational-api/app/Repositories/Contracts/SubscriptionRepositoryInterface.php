<?php

namespace App\Repositories\Contracts;

use App\Models\Subscription;
use App\Models\SubscriptionInvoice;
use App\Models\Tutorial;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Collection;

interface SubscriptionRepositoryInterface
{
    public function currentFor(Tutorial $tutorial): ?Subscription;

    public function lockBusiness(Tutorial $tutorial): Tutorial;

    /** @return Collection<int, Subscription> */
    public function historyFor(Tutorial $tutorial): Collection;

    /** @return LengthAwarePaginator<SubscriptionInvoice> */
    public function invoicesFor(Tutorial $tutorial, int $perPage = 20): LengthAwarePaginator;

    /** @return Collection<int, Subscription> */
    public function dueForExpiration(): Collection;
}
