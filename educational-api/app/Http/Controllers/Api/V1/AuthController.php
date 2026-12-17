<?php

namespace App\Http\Controllers\Api\V1;

use App\Exceptions\Authentication\InactiveAccountException;
use App\Exceptions\Authentication\InvalidCredentialsException;
use App\Exceptions\Authentication\InvalidVerificationLinkException;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\CompleteOnboardingRequest;
use App\Http\Requests\Api\V1\ForgotPasswordRequest;
use App\Http\Requests\Api\V1\GoogleLoginRequest;
use App\Http\Requests\Api\V1\LoginRequest;
use App\Http\Requests\Api\V1\RegisterRequest;
use App\Http\Requests\Api\V1\ResetPasswordRequest;
use App\Http\Resources\Api\V1\UserResource;
use App\Http\Responses\Api\V1\EmailVerificationResultResponse;
use App\Models\User;
use App\Services\Authentication\AuthenticationService;
use App\Services\Authentication\GoogleAuthenticationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Password;

class AuthController extends Controller
{
    public function __construct(
        private readonly AuthenticationService $authentication,
        private readonly GoogleAuthenticationService $googleAuthentication,
    ) {}

    public function register(RegisterRequest $request): JsonResponse
    {
        $user = $this->authentication->register($request->validated());

        return $this->jsonResponse(true, 'Registration successful. Please verify your email address.', [
            'user' => UserResource::make($user)->resolve($request),
        ], 201);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $attributes = $request->validated();

        try {
            $user = $this->authentication->authenticate($attributes['email'], $attributes['password']);
        } catch (InvalidCredentialsException $exception) {
            return $this->jsonResponse(false, $exception->getMessage(), null, 401);
        } catch (InactiveAccountException $exception) {
            return $this->jsonResponse(false, $exception->getMessage(), null, 403);
        }

        $token = $this->authentication->issueToken($user)->plainTextToken;

        return $this->jsonResponse(true, 'Login successful.', [
            'user' => UserResource::make($user)->resolve($request),
            'token' => $token,
        ]);
    }

    public function google(GoogleLoginRequest $request): JsonResponse
    {
        $result = $this->googleAuthentication->signIn($request->validated('id_token'));

        if ($result === null) {
            return $this->jsonResponse(
                false,
                'Google sign-in failed. The token may be invalid or the account may already exist.',
                null,
                401,
            );
        }

        $user = $this->authentication->getAuthenticatedUser($result['user']);
        $token = $this->authentication->issueToken($user)->plainTextToken;

        return $this->jsonResponse(true, 'Google sign-in successful.', [
            'user' => UserResource::make($user)->resolve($request),
            'token' => $token,
            'onboarding_required' => $user->getRoleNames()->isEmpty(),
            'capabilities' => $user->getRoleNames()->values(),
        ]);
    }

    public function linkGoogle(GoogleLoginRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        $result = $this->googleAuthentication->link($user, $request->validated('id_token'));

        if ($result === null) {
            return $this->jsonResponse(
                false,
                'Google account linking failed. The token may be invalid or the Google account may already be linked.',
                null,
                401,
            );
        }

        $user = $this->authentication->getAuthenticatedUser($result['user']);

        return $this->jsonResponse(true, 'Google account linked successfully.', [
            'user' => UserResource::make($user)->resolve($request),
            'onboarding_required' => $user->getRoleNames()->isEmpty(),
            'capabilities' => $user->getRoleNames()->values(),
        ]);
    }

    public function completeOnboarding(CompleteOnboardingRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        try {
            $user = $this->authentication->completeOnboarding($user, $request->validated());
        } catch (InactiveAccountException $exception) {
            return $this->jsonResponse(false, $exception->getMessage(), null, 403);
        }

        return $this->jsonResponse(true, 'Onboarding completed successfully.', [
            'user' => UserResource::make($user)->resolve($request),
            'onboarding_required' => false,
            'capabilities' => $user->getRoleNames()->values(),
        ]);
    }

    
    public function forgotPassword(ForgotPasswordRequest $request): JsonResponse
    {
        $email = $request->validated('email');

        $status = $this->authentication->sendPasswordResetLink($email);

        if ($status === Password::RESET_LINK_SENT) {
            return $this->jsonResponse(
                true,
                'Your password reset link has been sent. Please check your inbox and spam folder.',
                null,
                202
            );
        }

        if ($status === Password::INVALID_USER) {
            return $this->jsonResponse(
                false,
                'We could not find an account with that email address. Please check your email or create an account.',
                [
                    'email' => [
                        'No account is registered with this email address.',
                    ],
                ],
                404
            );
        }

        if ($status === Password::RESET_THROTTLED) {
            return $this->jsonResponse(
                false,
                'You recently requested a password reset. Please wait a few minutes before trying again.',
                null,
                429
            );
        }

        Log::warning('Password reset request could not be processed.', [
            'status' => $status,
        ]);

        return $this->jsonResponse(
            false,
            'We could not send your password reset email right now. Please try again later.',
            null,
            500
        );
    }


    public function resetPassword(ResetPasswordRequest $request): JsonResponse
    {
        $status = $this->authentication->resetPassword($request->validated());

        if ($status !== Password::PASSWORD_RESET) {
            return $this->jsonResponse(false, __($status), null, 422);
        }

        return $this->jsonResponse(true, 'Password reset successful. Please sign in with your new password.', null);
    }

    public function logout(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $this->authentication->revokeCurrentToken($user);

        return $this->jsonResponse(true, 'Logout successful.', null);
    }

    public function me(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $user = $this->authentication->getAuthenticatedUser($user);

        return $this->jsonResponse(true, 'Authenticated user retrieved successfully.', [
            'user' => UserResource::make($user)->resolve($request),
        ]);
    }

    public function sendVerificationNotification(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        if (! $this->authentication->sendVerificationNotification($user)) {
            return $this->jsonResponse(true, 'Email address is already verified.', null);
        }

        return $this->jsonResponse(true, 'Verification email sent.', null, 202);
    }

    public function verifyEmail(int $id, string $hash): Response
    {
        try {
            $this->authentication->verifyEmail($id, $hash);
        } catch (InvalidVerificationLinkException $exception) {
            return EmailVerificationResultResponse::failure($exception->getMessage());
        }

        return EmailVerificationResultResponse::success(config('services.frontend.sign_in_url'));
    }

    public function verifyEmailResult(int $id, string $hash): Response
    {
        if ($this->authentication->emailAlreadyVerified($id, $hash)) {
            return EmailVerificationResultResponse::alreadyVerified(config('services.frontend.sign_in_url'));
        }

        return $this->verifyEmail($id, $hash);
    }

    /**
     * @param  array<string, mixed>|null  $data
     */
    private function jsonResponse(bool $success, string $message, ?array $data, int $status = 200): JsonResponse
    {
        return response()->json([
            'success' => $success,
            'message' => $message,
            'data' => $data,
        ], $status);
    }
}
