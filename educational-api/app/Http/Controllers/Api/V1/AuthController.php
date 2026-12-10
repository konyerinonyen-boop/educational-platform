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
use App\Services\Authentication\GoogleIdTokenVerifier;
use Illuminate\Auth\Events\PasswordReset;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;

class AuthController extends Controller
{
    public function __construct(private readonly AuthenticationService $authentication) {}

    public function forgotPassword(ForgotPasswordRequest $request): JsonResponse
    {
        Password::sendResetLink($request->validated());

        return $this->jsonResponse(true, 'If an account exists for that email, a password reset link has been sent.', null, 202);
    }

    public function resetPassword(ResetPasswordRequest $request): JsonResponse
    {
        $status = Password::reset($request->validated(), function (User $user, string $password): void {
            $user->forceFill(['password' => Hash::make($password), 'remember_token' => Str::random(60)])->save();
            $user->tokens()->delete();
            event(new PasswordReset($user));
        });

        if ($status !== Password::PASSWORD_RESET) {
            return $this->jsonResponse(false, __($status), null, 422);
        }

        return $this->jsonResponse(true, 'Password reset successful. Please sign in with your new password.', null);
    }

    public function google(
        GoogleLoginRequest $request,
        GoogleIdTokenVerifier $verifier,
        GoogleAuthenticationService $googleAuthentication,
    ): JsonResponse {
        try {
            $identity = $verifier->verify($request->validated('id_token'));
        } catch (\RuntimeException) {
            return $this->jsonResponse(false, 'The Google ID token is invalid or expired.', null, 401);
        }

        $user = $googleAuthentication->findOrCreateUser($identity);

        if ($user === null) {
            return $this->jsonResponse(
                false,
                'An account with this email already exists. Sign in, then link Google from your account settings.',
                null,
                409,
            );
        }

        if ($user->status !== 'active') {
            return $this->jsonResponse(false, 'This account is not active.', null, 403);
        }

        $user = $this->authentication->getAuthenticatedUser($user);
        $token = $this->authentication->issueToken($user)->plainTextToken;

        return $this->jsonResponse(true, 'Google sign-in successful.', [
            'user' => UserResource::make($user)->resolve($request),
            'token' => $token,
            'onboarding_required' => $user->getRoleNames()->isEmpty(),
            'capabilities' => $user->getRoleNames()->values(),
        ]);
    }

    public function linkGoogle(
        GoogleLoginRequest $request,
        GoogleIdTokenVerifier $verifier,
        GoogleAuthenticationService $googleAuthentication,
    ): JsonResponse {
        /** @var User $user */
        $user = $request->user();

        if ($user->status !== 'active') {
            return $this->jsonResponse(false, 'This account is not active.', null, 403);
        }

        try {
            $identity = $verifier->verify($request->validated('id_token'));
        } catch (\RuntimeException) {
            return $this->jsonResponse(false, 'The Google ID token is invalid or expired.', null, 401);
        }

        if (! $googleAuthentication->linkToUser($user, $identity)) {
            return $this->jsonResponse(false, 'This Google account is already linked to another user.', null, 409);
        }

        $user = $this->authentication->getAuthenticatedUser($user);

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
        $user = \App\Models\User::query()->find($id);

        if ($user !== null && $user->hasVerifiedEmail() && hash_equals(sha1($user->getEmailForVerification()), $hash)) {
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
