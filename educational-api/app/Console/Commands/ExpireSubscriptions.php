<?php

namespace App\Console\Commands;

use App\Services\Subscriptions\SubscriptionService;
use Illuminate\Console\Command;

class ExpireSubscriptions extends Command
{
    protected $signature = 'subscriptions:expire';

    protected $description = 'Expire subscriptions whose paid or grace period has ended';

    public function handle(SubscriptionService $subscriptions): int
    {
        $expired = $subscriptions->expireDueSubscriptions();
        $this->info(sprintf('%d subscription(s) expired.', $expired));

        return self::SUCCESS;
    }
}
