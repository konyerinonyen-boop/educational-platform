<?php

namespace App\Http\Controllers\Api\V1;

use App\Exceptions\Authentication\InactiveAccountException;
use App\Exceptions\Authentication\InvalidCredentialsException;
use App\Exceptions\Authentication\InvalidVerificationLinkException;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\LoginRequest;
use App\Http\Requests\Api\V1\RegisterRequest;
use App\Http\Resources\Api\V1\UserResource;
use App\Models\SocialAccount;
use App\Models\User;
use App\Services\Authentication\AuthenticationService;
use App\Services\Authentication\GoogleIdTokenVerifier;
use Illuminate\Auth\Events\PasswordReset;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password as PasswordRule;
use LogicException;

class AuthController extends Controller
{
    public function __construct(private readonly AuthenticationService $authentication) {}

    public function forgotPassword(Request $request): JsonResponse
    {
        $attributes = $request->validate(['email' => ['required', 'email', 'max:255']]);
        Password::sendResetLink($attributes);

        return $this->jsonResponse(true, 'If an account exists for that email, a password reset link has been sent.', null, 202);
    }

    public function resetPassword(Request $request): JsonResponse
    {
        $attributes = $request->validate([
            'email' => ['required', 'email', 'max:255'],
            'token' => ['required', 'string'],
            'password' => ['required', 'confirmed', PasswordRule::defaults()],
        ]);

        $status = Password::reset($attributes, function (User $user, string $password): void {
            $user->forceFill(['password' => Hash::make($password), 'remember_token' => Str::random(60)])->save();
            $user->tokens()->delete();
            event(new PasswordReset($user));
        });

        if ($status !== Password::PASSWORD_RESET) {
            return $this->jsonResponse(false, __($status), null, 422);
        }

        return $this->jsonResponse(true, 'Password reset successful. Please sign in with your new password.', null);
    }

    public function google(Request $request, GoogleIdTokenVerifier $verifier): JsonResponse
    {
        $attributes = $request->validate(['id_token' => ['required', 'string', 'max:10000']]);

        try {
            $identity = $verifier->verify($attributes['id_token']);
        } catch (\RuntimeException) {
            return $this->jsonResponse(false, 'The Google ID token is invalid or expired.', null, 401);
        }

        try {
            $user = DB::transaction(function () use ($identity): User {
                $socialAccount = SocialAccount::query()
                    ->where('provider', 'google')
                    ->where('provider_user_id', $identity['sub'])
                    ->first();

                if ($socialAccount !== null) {
                    $user = $socialAccount->user;
                } else {
                    $user = User::query()->where('email', $identity['email'])->first();

                    if ($user !== null && $user->status !== 'active') {
                        return $user;
                    }

                    if ($user === null) {
                        $nameParts = preg_split('/\s+/', trim($identity['name']), 2) ?: [];
                        $user = User::query()->create([
                            'name' => $identity['name'] !== '' ? $identity['name'] : $identity['email'],
                            'first_name' => $nameParts[0] ?? '',
                            'last_name' => $nameParts[1] ?? '',
                            'email' => $identity['email'],
                            'password' => Str::random(64),
                        ]);
                        $user->forceFill(['email_verified_at' => now()])->save();
                    } elseif (! $user->hasVerifiedEmail()) {
                        // A verified Google email is required before linking to an existing account.
                        $user->forceFill(['email_verified_at' => now()])->save();
                    }

                    if ($user->socialAccounts()->where('provider', 'google')->exists()) {
                        throw new LogicException('A different Google account is already linked.');
                    }

                    $user->socialAccounts()->create([
                        'provider' => 'google',
                        'provider_user_id' => $identity['sub'],
                        'email' => $identity['email'],
                    ]);
                }

                return $user;
            });
        } catch (LogicException) {
            return $this->jsonResponse(false, 'A different Google account is already linked to this email.', null, 409);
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

    public function verifyEmail(int $id, string $hash): JsonResponse
    {
        try {
            $this->authentication->verifyEmail($id, $hash);
        } catch (InvalidVerificationLinkException $exception) {
            return $this->jsonResponse(false, $exception->getMessage(), null, 403);
        }

        return $this->jsonResponse(true, 'Email address verified successfully.', null);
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
