<?php

namespace App\Http\Controllers\Api\V1;

use App\Exceptions\Authentication\InactiveAccountException;
use App\Exceptions\Authentication\InvalidCredentialsException;
use App\Exceptions\Authentication\InvalidVerificationLinkException;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\LoginRequest;
use App\Http\Requests\Api\V1\RegisterRequest;
use App\Http\Resources\Api\V1\UserResource;
use App\Models\User;
use App\Services\Authentication\AuthenticationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AuthController extends Controller
{
    public function __construct(private readonly AuthenticationService $authentication) {}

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
