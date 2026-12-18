<?php

namespace App\Providers;

use App\Repositories\Contracts\AuthOtpRepositoryInterface;
use App\Repositories\Contracts\RecruitmentRepositoryInterface;
use App\Repositories\Contracts\SubscriptionRepositoryInterface;
use App\Repositories\Contracts\TutorialRepositoryInterface;
use App\Repositories\Contracts\UserRepositoryInterface;
use App\Repositories\Eloquent\EloquentAuthOtpRepository;
use App\Repositories\Eloquent\EloquentRecruitmentRepository;
use App\Repositories\Eloquent\EloquentTutorialRepository;
use App\Repositories\Eloquent\EloquentUserRepository;
use App\Repositories\Eloquent\SubscriptionRepository;
use App\Services\Billing\PaymentProviderManager;
use App\Services\Billing\PaystackPaymentProvider;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(
            UserRepositoryInterface::class,
            EloquentUserRepository::class
        );

        $this->app->bind(
            TutorialRepositoryInterface::class,
            EloquentTutorialRepository::class
        );

        $this->app->bind(
            SubscriptionRepositoryInterface::class,
            SubscriptionRepository::class
        );

        $this->app->bind(
            RecruitmentRepositoryInterface::class,
            EloquentRecruitmentRepository::class
        );

        $this->app->bind(
            AuthOtpRepositoryInterface::class,
            EloquentAuthOtpRepository::class
        );

        $this->app->singleton(
            PaymentProviderManager::class,
            fn (): PaymentProviderManager => new PaymentProviderManager([
                new PaystackPaymentProvider(),
            ])
        );
    }

    public function boot(): void
    {
        // Password recovery no longer generates reset URLs.
    }
}
