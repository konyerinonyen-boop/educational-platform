<?php

use App\Http\Controllers\Api\V1\Admin\SubscriptionAdminController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\RecruitmentController;
use App\Http\Controllers\Api\V1\SubscriptionController;
use App\Http\Controllers\Api\V1\SubscriptionWebhookController;
use App\Http\Controllers\Api\V1\TutorialController;
use App\Http\Controllers\Api\V1\TutorialInvitationController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| General User Route
|--------------------------------------------------------------------------
*/

Route::get('/user', function (Request $request) {
    return $request->user();
})->middleware(['auth:sanctum', 'active', 'verified']);

/*
|--------------------------------------------------------------------------
| API Version 1
|--------------------------------------------------------------------------
*/

Route::prefix('v1')->group(function () {

    Route::get('/subscription-plans', [SubscriptionController::class, 'plans']);

    Route::post('/subscriptions/webhooks/{provider}', SubscriptionWebhookController::class)
        ->middleware('throttle:60,1');

    /*
    |--------------------------------------------------------------------------
    | Authentication Routes
    |--------------------------------------------------------------------------
    */

    Route::prefix('auth')->group(function () {

        /*
         * Public authentication routes.
         */
        Route::middleware('throttle:6,1')->group(function () {

            Route::post('/register', [AuthController::class, 'register']);

            Route::post('/login', [AuthController::class, 'login']);

            Route::post('/google', [AuthController::class, 'google']);

            // Password recovery using six-digit OTP.
            Route::post('/forgot-password', [AuthController::class, 'forgotPassword']);

            Route::post('/password/verify-code', [
    AuthController::class,
    'verifyPasswordResetCode',
]);

    Route::post('/reset-password', [
        AuthController::class,
        'resetPassword',
    ]);
         // Email verification using six-digit OTP.
            Route::post('/email/verify-code', [AuthController::class, 'verifyEmailCode']);

            Route::post('/email/resend-code', [AuthController::class, 'resendVerificationCode']);

            Route::get('/email/verify/{id}/{hash}', [AuthController::class, 'verifyEmailResult'])
                ->middleware('signed')
                ->name('verification.verify');

        });

        /*
         * Authenticated authentication routes.
         */
        Route::middleware('auth:sanctum')->group(function () {

            Route::post('/logout', [AuthController::class, 'logout']);

            Route::get('/me', [AuthController::class, 'me']);

            Route::post('/email/verification-notification', [AuthController::class, 'sendVerificationNotification'])
                ->middleware('throttle:6,1');

            Route::post('/google/link', [AuthController::class, 'linkGoogle'])
                ->middleware('throttle:6,1');

            Route::post('/onboarding', [AuthController::class, 'completeOnboarding']);

        });

    });

    /*
    |--------------------------------------------------------------------------
    | Tutorial Invitation Routes
    |--------------------------------------------------------------------------
    |
    | These routes allow users to preview, register through, and accept
    | tutorial centre invitations.
    |
    */

    Route::prefix('invitations')
        ->controller(TutorialInvitationController::class)
        ->group(function () {

            Route::get('/{token}', 'show')
                ->name('api.v1.invitations.show');

            Route::post('/{token}/register', 'register')
                ->middleware('throttle:6,1');

            Route::post('/{token}/accept', 'accept')
                ->middleware(['auth:sanctum', 'active', 'verified']);

        });

    /*
    |--------------------------------------------------------------------------
    | Protected Application Routes
    |--------------------------------------------------------------------------
    |
    | All routes below require:
    | - Authentication
    | - An active account
    | - Verified email address
    |
    */

    Route::middleware(['auth:sanctum', 'active', 'verified'])->group(function () {

        /*
        |--------------------------------------------------------------------------
        | Profession and Recruitment
        |--------------------------------------------------------------------------
        */

        Route::get('/professions', [RecruitmentController::class, 'professions']);

        Route::post('/admin/professions', [RecruitmentController::class, 'storeProfession'])
            ->middleware('can:manage professions');

        Route::get('/jobs', [RecruitmentController::class, 'jobs']);

        Route::get('/jobs/{job}', [RecruitmentController::class, 'showJob'])
            ->whereNumber('job');

        Route::post('/jobs/{job}/applications', [RecruitmentController::class, 'apply'])
            ->whereNumber('job');

        Route::get('/me/profession-profile', [RecruitmentController::class, 'professionProfile']);

        Route::patch('/me/profession-profile', [RecruitmentController::class, 'updateProfessionProfile']);

        Route::get('/me/profession-profile/cv', [RecruitmentController::class, 'professionCv']);

        Route::get('/me/job-applications', [RecruitmentController::class, 'myApplications']);

        Route::delete('/me/job-applications/{application}', [RecruitmentController::class, 'withdraw'])
            ->whereNumber('application');

        Route::get('/me/employments', [RecruitmentController::class, 'myEmployments']);

        Route::get('/job-applications/{application}/cv', [RecruitmentController::class, 'applicationCv'])
            ->whereNumber('application')
            ->name('api.v1.job-applications.cv');

        Route::post('/tutorials/{tutorial}/jobs', [RecruitmentController::class, 'storeJob']);

        Route::get('/tutorials/{tutorial}/jobs', [RecruitmentController::class, 'centreJobs']);

        Route::patch('/tutorials/{tutorial}/jobs/{job}', [RecruitmentController::class, 'updateJob'])
            ->whereNumber('job');

        Route::delete('/tutorials/{tutorial}/jobs/{job}', [RecruitmentController::class, 'destroyJob'])
            ->whereNumber('job');

        Route::get('/tutorials/{tutorial}/jobs/{job}/applications', [RecruitmentController::class, 'applications'])
            ->whereNumber('job');

        Route::patch('/tutorials/{tutorial}/job-applications/{application}', [RecruitmentController::class, 'actOnApplication'])
            ->whereNumber('application');

        Route::get('/tutorials/{tutorial}/employments', [RecruitmentController::class, 'centreEmployments']);

        Route::patch('/tutorials/{tutorial}/employments/{employment}', [RecruitmentController::class, 'updateEmployment'])
            ->whereNumber('employment');

        /*
        |--------------------------------------------------------------------------
        | Tutorial Centre Management
        |--------------------------------------------------------------------------
        */

        Route::get('/tutorials', [TutorialController::class, 'index']);

        Route::post('/tutorials', [TutorialController::class, 'store']);

        Route::get('/tutorials/{tutorial}', [TutorialController::class, 'show']);

        Route::patch('/tutorials/{tutorial}', [TutorialController::class, 'update']);

        Route::delete('/tutorials/{tutorial}', [TutorialController::class, 'destroy']);

        /*
        |--------------------------------------------------------------------------
        | Student Membership
        |--------------------------------------------------------------------------
        */

        Route::post('/tutorials/{tutorial}/join', [TutorialController::class, 'join']);

        Route::get('/tutorials/{tutorial}/memberships', [TutorialController::class, 'memberships']);

        Route::patch('/tutorials/{tutorial}/memberships/{membership}', [TutorialController::class, 'reviewMembership']);

        /*
        |--------------------------------------------------------------------------
        | Business Subscriptions and Entitlements
        |--------------------------------------------------------------------------
        */

        Route::prefix('businesses/{tutorial}/subscription')->group(function () {

            Route::get('/', [SubscriptionController::class, 'current']);

            Route::get('/entitlements', [SubscriptionController::class, 'entitlements']);

            Route::get('/dashboard', [SubscriptionController::class, 'dashboard']);

            Route::get('/history', [SubscriptionController::class, 'history']);

            Route::get('/invoices', [SubscriptionController::class, 'invoices']);

            Route::post('/checkout', [SubscriptionController::class, 'checkout']);

            Route::post('/invoices/{invoice}/initialize', [SubscriptionController::class, 'initializePayment']);

            Route::post('/verify', [SubscriptionController::class, 'verifyPayment']);

            Route::post('/change-plan', [SubscriptionController::class, 'changePlan']);

            Route::post('/cancel', [SubscriptionController::class, 'cancel']);

            Route::post('/renew', [SubscriptionController::class, 'renew']);

        });

        Route::middleware('can:manage subscriptions')
            ->prefix('admin/subscriptions')
            ->group(function () {

                Route::get('/plans', [SubscriptionAdminController::class, 'plans']);

                Route::post('/plans', [SubscriptionAdminController::class, 'storePlan']);

                Route::patch('/plans/{plan}', [SubscriptionAdminController::class, 'updatePlan']);

                Route::get('/', [SubscriptionAdminController::class, 'subscriptions']);

                Route::get('/businesses/{tutorial}/history', [SubscriptionAdminController::class, 'history']);

                Route::post('/businesses/{tutorial}/grant', [SubscriptionAdminController::class, 'grant']);

                Route::post('/businesses/{tutorial}/revoke', [SubscriptionAdminController::class, 'revoke']);

                Route::post('/businesses/{tutorial}/suspend', [SubscriptionAdminController::class, 'suspend']);

                Route::post('/businesses/{tutorial}/reactivate', [SubscriptionAdminController::class, 'reactivate']);

                Route::get('/businesses/{tutorial}/audit-logs', [SubscriptionAdminController::class, 'auditLogs']);

            });

        /*
        |--------------------------------------------------------------------------
        | Tutorial Invitations
        |--------------------------------------------------------------------------
        */

        Route::post(
            '/tutorials/{tutorial}/invitations',
            [TutorialInvitationController::class, 'store']
        );

        Route::delete(
            '/tutorials/{tutorial}/invitations/{invitation}',
            [TutorialInvitationController::class, 'destroy']
        );

    });

});
