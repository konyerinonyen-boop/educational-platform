<?php

namespace App\Providers;

use App\Models\User;
use App\Repositories\Contracts\UserRepositoryInterface;
use App\Repositories\Eloquent\EloquentUserRepository;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        $this->app->bind(UserRepositoryInterface::class, EloquentUserRepository::class);
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        ResetPassword::createUrlUsing(function (User $user, string $token): string {
            $frontendUrl = config('services.frontend.password_reset_url');

            if (! is_string($frontendUrl) || $frontendUrl === '') {
                return url('/reset-password').'?'.http_build_query(['token' => $token, 'email' => $user->getEmailForPasswordReset()]);
            }

            return $frontendUrl.'?'.http_build_query(['token' => $token, 'email' => $user->getEmailForPasswordReset()]);
        });
    }
}
