<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\ReviewTutorialMembershipRequest;
use App\Http\Requests\Api\V1\StoreTutorialRequest;
use App\Http\Requests\Api\V1\UpdateTutorialRequest;
use App\Http\Resources\Api\V1\TutorialResource;
use App\Models\Tutorial;
use App\Services\Tutorials\TutorialService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TutorialController extends Controller
{
    public function __construct(private readonly TutorialService $tutorials) {}

    public function index(): JsonResponse
    {
        $page = $this->tutorials->paginateActiveCentres();

        return response()->json([
            'success' => true,
            'message' => 'Tutorial centres retrieved successfully.',
            'data' => [
                'tutorials' => TutorialResource::collection($page->getCollection())->resolve(),
                'pagination' => $this->pagination($page),
            ],
        ]);
    }

    public function store(StoreTutorialRequest $request): JsonResponse
    {
        $tutorial = $this->tutorials->create($request->user(), $request->validated());

        return response()->json([
            'success' => true,
            'message' => 'Tutorial centre created successfully.',
            'data' => ['tutorial' => TutorialResource::make($tutorial)->resolve()],
        ], 201);
    }

    public function show(Tutorial $tutorial): JsonResponse
    {
        $tutorial = $this->tutorials->show($tutorial->id);

        return response()->json([
            'success' => true,
            'message' => 'Tutorial centre retrieved successfully.',
            'data' => ['tutorial' => TutorialResource::make($tutorial)->resolve()],
        ]);
    }

    public function update(UpdateTutorialRequest $request, Tutorial $tutorial): JsonResponse
    {
        $tutorial = $this->tutorials->update($request->user(), $tutorial, $request->validated());

        return response()->json([
            'success' => true,
            'message' => 'Tutorial centre updated successfully.',
            'data' => ['tutorial' => TutorialResource::make($tutorial)->resolve()],
        ]);
    }

    public function destroy(Request $request, Tutorial $tutorial): JsonResponse
    {
        $this->tutorials->delete($request->user(), $tutorial);

        return response()->json([
            'success' => true,
            'message' => 'Tutorial centre deleted successfully. Historical records have been retained.',
            'data' => [],
        ]);
    }

    public function join(Request $request, Tutorial $tutorial): JsonResponse
    {
        $membership = $this->tutorials->requestToJoin($request->user(), $tutorial);
        $joined = $membership->status === 'active';

        return response()->json([
            'success' => true,
            'message' => $joined
                ? 'You have joined the tutorial centre successfully.'
                : 'Your request has been sent to the tutorial centre owner.',
            'data' => [
                'membership_id' => $membership->id,
                'tutorial_id' => $membership->tutorial_id,
                'role' => $membership->role,
                'status' => $membership->status,
                'joined_at' => $membership->joined_at?->toISOString(),
            ],
        ], $joined ? 200 : 202);
    }

    public function memberships(Request $request, Tutorial $tutorial): JsonResponse
    {
        $page = $this->tutorials->paginateMemberships($request->user(), $tutorial);

        return response()->json([
            'success' => true,
            'message' => 'Tutorial memberships retrieved successfully.',
            'data' => [
                'memberships' => $page->getCollection()
                    ->map(fn ($membership): array => [
                        'id' => $membership->id,
                        'tutorial_id' => $membership->tutorial_id,
                        'user' => [
                            'id' => $membership->user->id,
                            'name' => $membership->user->name,
                            'email' => $membership->user->email,
                            'phone' => $membership->user->phone,
                        ],
                        'role' => $membership->role,
                        'status' => $membership->status,
                        'joined_at' => $membership->joined_at?->toISOString(),
                    ])
                    ->values(),
                'pagination' => $this->pagination($page),
            ],
        ]);
    }

    public function reviewMembership(ReviewTutorialMembershipRequest $request, Tutorial $tutorial, int $membership): JsonResponse
    {
        $reviewed = $this->tutorials->reviewMembership(
            $request->user(),
            $tutorial,
            $membership,
            $request->validated('status'),
        );
        $approved = $reviewed->status === 'active';

        return response()->json([
            'success' => true,
            'message' => $approved
                ? 'Student membership approved successfully.'
                : 'Student membership request rejected.',
            'data' => [
                'membership_id' => $reviewed->id,
                'tutorial_id' => $reviewed->tutorial_id,
                'user_id' => $reviewed->user_id,
                'status' => $reviewed->status,
                'joined_at' => $reviewed->joined_at?->toISOString(),
            ],
        ]);
    }

    /**
     * @param  \Illuminate\Contracts\Pagination\LengthAwarePaginator<\App\Models\Tutorial>|\Illuminate\Contracts\Pagination\LengthAwarePaginator<\App\Models\TutorialMembership>  $page
     * @return array{current_page: int, last_page: int, per_page: int, total: int}
     */
    private function pagination($page): array
    {
        return [
            'current_page' => $page->currentPage(),
            'last_page' => $page->lastPage(),
            'per_page' => $page->perPage(),
            'total' => $page->total(),
        ];
    }
}
