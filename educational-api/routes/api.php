<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\TutorialInvitationController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

Route::get('/user', function (Request $request) {
    return $request->user();
})->middleware(['auth:sanctum', 'active', 'verified']);

Route::prefix('v1')->group(function () {
    Route::prefix('auth')->group(function () {
        Route::middleware('throttle:6,1')->group(function () {
            Route::post('/register', [AuthController::class, 'register']);
            Route::post('/login', [AuthController::class, 'login']);
            Route::post('/google', [AuthController::class, 'google']);
            Route::post('/forgot-password', [AuthController::class, 'forgotPassword']);
            Route::post('/reset-password', [AuthController::class, 'resetPassword']);
            Route::get('/email/verify/{id}/{hash}', [AuthController::class, 'verifyEmailResult'])
                ->middleware('signed')
                ->name('verification.verify');
        });

        Route::middleware('auth:sanctum')->group(function () {
            Route::post('/logout', [AuthController::class, 'logout']);
            Route::get('/me', [AuthController::class, 'me']);
            Route::post('/email/verification-notification', [AuthController::class, 'sendVerificationNotification'])
                ->middleware('throttle:6,1');
            Route::post('/google/link', [AuthController::class, 'linkGoogle'])->middleware('throttle:6,1');
            Route::post('/onboarding', [AuthController::class, 'completeOnboarding']);
        });
    });

    Route::prefix('invitations')->controller(TutorialInvitationController::class)->group(function () {
        Route::get('/{token}', 'show')->name('api.v1.invitations.show');
        Route::post('/{token}/register', 'register')->middleware('throttle:6,1');
        Route::post('/{token}/accept', 'accept')->middleware(['auth:sanctum', 'active', 'verified']);
    });

    Route::middleware(['auth:sanctum', 'active', 'verified'])->group(function () {
        Route::post('/tutorials/{tutorial}/invitations', [TutorialInvitationController::class, 'store']);
        Route::delete('/tutorials/{tutorial}/invitations/{invitation}', [TutorialInvitationController::class, 'destroy']);
    });
});
