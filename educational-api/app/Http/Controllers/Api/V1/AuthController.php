<?php

namespace App\Http\Controllers\Api\V1;

use App\Exceptions\Authentication\InactiveAccountException;
use App\Exceptions\Authentication\InvalidCredentialsException;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\CompleteOnboardingRequest;
use App\Http\Requests\Api\V1\CompletePasswordResetRequest;
use App\Http\Requests\Api\V1\ForgotPasswordRequest;
use App\Http\Requests\Api\V1\GoogleLoginRequest;
use App\Http\Requests\Api\V1\LoginRequest;
use App\Http\Requests\Api\V1\RegisterRequest;
use App\Http\Requests\Api\V1\VerifyEmailOtpRequest;
use App\Http\Requests\Api\V1\VerifyPasswordResetOtpRequest;
use App\Http\Resources\Api\V1\UserResource;
use App\Models\User;
use App\Services\Authentication\AuthenticationService;
use App\Services\Authentication\EmailOtpService;
use App\Services\Authentication\GoogleAuthenticationService;
use Illuminate\Auth\Events\Verified;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\ConflictHttpException;

class AuthController extends Controller
{
    public function __construct(
        private readonly AuthenticationService $authentication,
        private readonly GoogleAuthenticationService $googleAuthentication,
        private readonly EmailOtpService $emailOtp,
    ) {}

    /**
     * Register a new user.
     */
    public function register(RegisterRequest $request): JsonResponse
    {
        $user = $this->authentication->register($request->validated());

        return $this->jsonResponse(
            true,
            'Registration successful. A six-digit verification code has been sent to your email address.',
            [
                'user' => UserResource::make($user)->resolve($request),
                'email_verification_required' => true,
            ],
            201,
        );
    }

    /**
     * Authenticate a user using email and password.
     */
    public function login(LoginRequest $request): JsonResponse
    {
        $attributes = $request->validated();

        try {
            $user = $this->authentication->authenticate(
                $attributes['email'],
                $attributes['password'],
            );
        } catch (InvalidCredentialsException $exception) {
            return $this->jsonResponse(
                false,
                $exception->getMessage(),
                null,
                401,
            );
        } catch (InactiveAccountException $exception) {
            return $this->jsonResponse(
                false,
                $exception->getMessage(),
                null,
                403,
            );
        }

        $token = $this->authentication->issueToken($user)->plainTextToken;

        return $this->jsonResponse(
            true,
            'Login successful.',
            [
                'user' => UserResource::make($user)->resolve($request),
                'token' => $token,
            ],
        );
    }

    /**
     * Authenticate using Google.
     */
    public function google(GoogleLoginRequest $request): JsonResponse
    {
        try {
            $result = $this->googleAuthentication->signIn(
                $request->validated('id_token'),
            );
        } catch (ConflictHttpException $exception) {
            return $this->jsonResponse(
                false,
                $exception->getMessage(),
                null,
                409,
            );
        } catch (InactiveAccountException $exception) {
            return $this->jsonResponse(
                false,
                $exception->getMessage(),
                null,
                403,
            );
        }

        // Null means that Google token verification failed.
        if ($result === null) {
            return $this->jsonResponse(
                false,
                'Google sign-in failed. The supplied Google identity token could not be verified.',
                null,
                401,
            );
        }

        $user = $this->authentication->getAuthenticatedUser(
            $result['user'],
        );

        $token = $this->authentication->issueToken($user)->plainTextToken;

        return $this->jsonResponse(
            true,
            'Google sign-in successful.',
            [
                'user' => UserResource::make($user)->resolve($request),
                'token' => $token,
                'onboarding_required' => $user->getRoleNames()->isEmpty(),
                'capabilities' => $user->getRoleNames()->values(),
            ],
        );
    }

    /**
     * Link a Google account to an authenticated user.
     */
    public function linkGoogle(GoogleLoginRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        try {
            $result = $this->googleAuthentication->link(
                $user,
                $request->validated('id_token'),
            );
        } catch (ConflictHttpException $exception) {
            return $this->jsonResponse(
                false,
                $exception->getMessage(),
                null,
                409,
            );
        } catch (InactiveAccountException $exception) {
            return $this->jsonResponse(
                false,
                $exception->getMessage(),
                null,
                403,
            );
        }

        if ($result === null) {
            return $this->jsonResponse(
                false,
                'Google account linking failed because the supplied identity token could not be verified.',
                null,
                401,
            );
        }

        $user = $this->authentication->getAuthenticatedUser(
            $result['user'],
        );

        return $this->jsonResponse(
            true,
            'Google account linked successfully.',
            [
                'user' => UserResource::make($user)->resolve($request),
                'onboarding_required' => $user->getRoleNames()->isEmpty(),
                'capabilities' => $user->getRoleNames()->values(),
            ],
        );
    }

    /**
     * Complete user onboarding.
     */
    public function completeOnboarding(
        CompleteOnboardingRequest $request
    ): JsonResponse {
        /** @var User $user */
        $user = $request->user();

        try {
            $user = $this->authentication->completeOnboarding(
                $user,
                $request->validated(),
            );
        } catch (InactiveAccountException $exception) {
            return $this->jsonResponse(
                false,
                $exception->getMessage(),
                null,
                403,
            );
        }

        return $this->jsonResponse(
            true,
            'Onboarding completed successfully.',
            [
                'user' => UserResource::make($user)->resolve($request),
                'onboarding_required' => false,
                'capabilities' => $user->getRoleNames()->values(),
            ],
        );
    }

    /*
    |--------------------------------------------------------------------------
    | Password Recovery
    |--------------------------------------------------------------------------
    */

    /**
     * Request a six-digit password-reset code.
     */
    public function forgotPassword(
        ForgotPasswordRequest $request
    ): JsonResponse {
        $this->emailOtp->requestPasswordResetCode(
            $request->validated('email'),
        );

        return $this->jsonResponse(
            true,
            'If an account exists for that email address, a password reset code has been sent.',
            null,
            202,
        );
    }

    /**
     * Verify the six-digit password-reset code.
     */
    public function verifyPasswordResetCode(
        VerifyPasswordResetOtpRequest $request
    ): JsonResponse {
        $data = $request->validated();

        $resetToken = $this->emailOtp->verifyPasswordResetCode(
            $data['email'],
            $data['code'],
        );

        return $this->jsonResponse(
            true,
            'Verification successful. You can now create your new password.',
            [
                'reset_token' => $resetToken,
                'expires_in' => 600,
            ],
        );
    }

    /**
     * Complete password recovery using the reset authorization token.
     */
    public function resetPassword(
        CompletePasswordResetRequest $request
    ): JsonResponse {
        $data = $request->validated();

        $this->emailOtp->resetPasswordWithGrant(
            $data['email'],
            $data['reset_token'],
            $data['password'],
        );

        return $this->jsonResponse(
            true,
            'Password reset successful. All existing sessions have been signed out. Please sign in again.',
            null,
        );
    }

    /*
    |--------------------------------------------------------------------------
    | Email Verification
    |--------------------------------------------------------------------------
    */

    /**
     * Verify email using a six-digit OTP.
     */
    public function verifyEmailCode(
        VerifyEmailOtpRequest $request
    ): JsonResponse {
        $data = $request->validated();

        $user = User::query()
            ->where('email', mb_strtolower(trim($data['email'])))
            ->first();

        if ($user === null) {
            throw ValidationException::withMessages([
                'code' => 'The verification code is invalid or has expired.',
            ]);
        }

        $this->emailOtp->verifyEmailCode(
            $user,
            $data['code'],
        );

        $user = $this->authentication->getAuthenticatedUser($user);

        return $this->jsonResponse(
            true,
            'Email address verified successfully.',
            [
                'user' => UserResource::make($user)->resolve($request),
                'email_verified' => true,
            ],
        );
    }

    /**
     * Resend email verification OTP.
     */
    public function resendVerificationCode(
        ForgotPasswordRequest $request
    ): JsonResponse {
        $email = mb_strtolower(trim($request->validated('email')));

        $user = User::query()
            ->where('email', $email)
            ->first();

        if ($user !== null && ! $user->hasVerifiedEmail()) {
            $this->emailOtp->resendVerificationCode($user);
        }

        return $this->jsonResponse(
            true,
            'If the account requires email verification, a new code has been sent.',
            null,
            202,
        );
    }

    /**
     * Resend verification code for an authenticated user.
     */
    public function sendVerificationNotification(
        Request $request
    ): JsonResponse {
        $user = $request->user();

        if (! $user instanceof User) {
            abort(401);
        }

        if (! $user->hasVerifiedEmail()) {
            $this->emailOtp->resendVerificationCode($user);
        }

        return $this->jsonResponse(
            true,
            'If the account requires email verification, a new code has been sent.',
            null,
            202,
        );
    }

    /**
     * Legacy signed verification result endpoint.
     */
    public function verifyEmailResult(
        Request $request,
        int $id,
        string $hash
    ): JsonResponse {
        $user = User::query()->findOrFail($id);

        if (! hash_equals(
            sha1($user->getEmailForVerification()),
            $hash,
        )) {
            abort(403);
        }

        $message = 'Email is already verified. Continue to sign in.';

        if (! $user->hasVerifiedEmail()) {
            $user->markEmailAsVerified();

            event(new Verified($user));

            $message = 'Email verified successfully. Continue to sign in.';
        }

        return $this->jsonResponse(
            true,
            $message,
            [
                'email_verified' => true,
            ],
        );
    }

    /*
    |--------------------------------------------------------------------------
    | Session Management
    |--------------------------------------------------------------------------
    */

    /**
     * Logout the authenticated user from the current device.
     */
    public function logout(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        $this->authentication->revokeCurrentToken($user);

        return $this->jsonResponse(
            true,
            'Logout successful.',
            null,
        );
    }

    /**
     * Retrieve the authenticated user's details.
     */
    public function me(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        $user = $this->authentication->getAuthenticatedUser($user);

        return $this->jsonResponse(
            true,
            'Authenticated user retrieved successfully.',
            [
                'user' => UserResource::make($user)->resolve($request),
            ],
        );
    }

    /**
     * Standard API response.
     *
     * @param array<string, mixed>|null $data
     */
    private function jsonResponse(
        bool $success,
        string $message,
        ?array $data,
        int $status = 200
    ): JsonResponse {
        return response()->json([
            'success' => $success,
            'message' => $message,
            'data' => $data,
        ], $status);
    }
}