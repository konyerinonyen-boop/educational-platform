<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\LoginRequest;
use App\Http\Requests\Api\V1\RegisterRequest;
use App\Http\Resources\Api\V1\UserResource;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\PersonalAccessToken;

class AuthController extends Controller
{
    public function register(RegisterRequest $request): JsonResponse
    {
        $attributes = $request->validated();

        $user = DB::transaction(function () use ($attributes): User {
            $user = User::create([
                'first_name' => $attributes['first_name'],
                'last_name' => $attributes['last_name'],
                'name' => trim($attributes['first_name'].' '.$attributes['last_name']),
                'email' => $attributes['email'],
                'phone' => $attributes['phone'] ?? null,
                'password' => $attributes['password'],
            ]);

            $user->studentProfile()->create();
            $user->assignRole('student');

            return $user;
        });

        $user->sendEmailVerificationNotification();
        $user->load(['roles', 'studentProfile']);

        return $this->jsonResponse(true, 'Registration successful. Please verify your email address.', [
            'user' => UserResource::make($user)->resolve($request),
        ], 201);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $attributes = $request->validated();
        $user = User::query()->where('email', $attributes['email'])->first();

        if (! $user || ! is_string($user->password) || ! Hash::check($attributes['password'], $user->password)) {
            return $this->jsonResponse(false, 'The provided credentials are incorrect.', null, 401);
        }

        if ($user->status !== 'active') {
            return $this->jsonResponse(false, 'This account is not active.', null, 403);
        }

        $token = $user->createToken('auth-token')->plainTextToken;
        $user->load(['roles', 'studentProfile', 'teacherProfile']);

        return $this->jsonResponse(true, 'Login successful.', [
            'user' => UserResource::make($user)->resolve($request),
            'token' => $token,
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $currentAccessToken = $request->user()?->currentAccessToken();

        if ($currentAccessToken instanceof PersonalAccessToken) {
            $currentAccessToken->delete();
        }

        return $this->jsonResponse(true, 'Logout successful.', null);
    }

    public function me(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $user->load(['roles', 'studentProfile', 'teacherProfile']);

        return $this->jsonResponse(true, 'Authenticated user retrieved successfully.', [
            'user' => UserResource::make($user)->resolve($request),
        ]);
    }

    public function sendVerificationNotification(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        if ($user->hasVerifiedEmail()) {
            return $this->jsonResponse(true, 'Email address is already verified.', null);
        }

        $user->sendEmailVerificationNotification();

        return $this->jsonResponse(true, 'Verification email sent.', null, 202);
    }

    public function verifyEmail(int $id, string $hash): JsonResponse
    {
        $user = User::query()->find($id);

        if (! $user) {
            return $this->jsonResponse(false, 'Verification link is invalid.', null, 404);
        }

        if (! hash_equals(sha1($user->getEmailForVerification()), $hash)) {
            return $this->jsonResponse(false, 'Verification link is invalid.', null, 403);
        }

        if (! $user->hasVerifiedEmail()) {
            $user->markEmailAsVerified();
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
