<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\AcceptInvitationRegistrationRequest;
use App\Http\Requests\Api\V1\CreateTutorialInvitationRequest;
use App\Http\Resources\Api\V1\UserResource;
use App\Models\Tutorial;
use App\Models\TutorialInvitation;
use App\Models\User;
use App\Services\Authentication\TutorialInvitationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TutorialInvitationController extends Controller
{
    public function __construct(
        private readonly TutorialInvitationService $invitations,
    ) {
    }

    public function store(CreateTutorialInvitationRequest $request, Tutorial $tutorial): JsonResponse
    {
        /** @var User $owner */
        $owner = $request->user();
        $data = $request->validated();

        $result = $this->invitations->create(
            $owner,
            $tutorial,
            $data['role'],
            (int) ($data['expires_in_days'] ?? 14),
            (int) ($data['max_uses'] ?? 1),
        );

        return response()->json([
            'success' => true,
            'message' => 'Invitation created successfully.',
            'data' => [
                'id' => $result['invitation']->id,
                'role' => $result['invitation']->role,
                'invitation_url' => $result['invitation_url'],
                'token' => $result['token'],
                'expires_at' => $result['invitation']->expires_at?->toISOString(),
                'max_uses' => $result['invitation']->max_uses,
            ],
        ], 201);
    }

    public function show(string $token): JsonResponse
    {
        return response()->json([
            'success' => true,
            'message' => 'Invitation retrieved successfully.',
            'data' => $this->invitations->preview($token),
        ]);
    }

    public function register(AcceptInvitationRegistrationRequest $request, string $token): JsonResponse
    {
        $user = $this->invitations->register($token, $request->validated());

        return response()->json([
            'success' => true,
            'message' => 'Account created and tutorial invitation accepted. Please verify your email address.',
            'data' => ['user' => UserResource::make($user)->resolve($request)],
        ], 201);
    }

    public function accept(Request $request, string $token): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $membership = $this->invitations->accept($token, $user);

        return response()->json([
            'success' => true,
            'message' => 'Tutorial invitation accepted successfully.',
            'data' => [
                'tutorial_id' => $membership->tutorial_id,
                'tutorial_name' => $membership->tutorial->name,
                'role' => $membership->role,
                'status' => $membership->status,
            ],
        ]);
    }

    public function destroy(Request $request, Tutorial $tutorial, TutorialInvitation $invitation): JsonResponse
    {
        /** @var User $owner */
        $owner = $request->user();
        $this->invitations->revoke($owner, $tutorial, $invitation);

        return response()->json([
            'success' => true,
            'message' => 'Invitation revoked successfully.',
            'data' => null,
        ]);
    }
}
