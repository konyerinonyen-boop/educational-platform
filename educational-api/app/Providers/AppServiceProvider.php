<?php

namespace App\Providers;

use App\Models\User;
use App\Repositories\Contracts\SubscriptionRepositoryInterface;
use App\Repositories\Contracts\AuthOtpRepositoryInterface;
use App\Repositories\Contracts\TutorialRepositoryInterface;
use App\Repositories\Contracts\UserRepositoryInterface;
use App\Repositories\Eloquent\EloquentAuthOtpRepository;
use App\Repositories\Eloquent\EloquentTutorialRepository;
use App\Repositories\Eloquent\EloquentUserRepository;
use App\Repositories\Eloquent\SubscriptionRepository;
use App\Services\Billing\PaymentProviderManager;
use App\Services\Billing\PaystackPaymentProvider;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(UserRepositoryInterface::class, EloquentUserRepository::class);
        $this->app->bind(TutorialRepositoryInterface::class, EloquentTutorialRepository::class);
        $this->app->bind(SubscriptionRepositoryInterface::class, SubscriptionRepository::class);
        $this->app->tag([PaystackPaymentProvider::class], 'subscription.payment-providers');
        $this->app->singleton(
            PaymentProviderManager::class,
            fn ($app): PaymentProviderManager => new PaymentProviderManager($app->tagged('subscription.payment-providers')),
        );
        $this->app->bind(
    AuthOtpRepositoryInterface::class,
    EloquentAuthOtpRepository::class
);
    }

    public function boot(): void
    {
        ResetPassword::createUrlUsing(function (User $user, string $token): string {
            $url = config('services.frontend.password_reset_url');
            if (! is_string($url) || $url === '') {
                return url('/reset-password').'?'.http_build_query(['token' => $token, 'email' => $user->getEmailForPasswordReset()]);
            }

            return $url.'?'.http_build_query(['token' => $token, 'email' => $user->getEmailForPasswordReset()]);
        });
    }
}
