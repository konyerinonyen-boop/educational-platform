<?php

namespace App\Http\Middleware;

use App\Models\Tutorial;
use App\Services\Subscriptions\EntitlementService;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureEntitlement
{
    public function __construct(private readonly EntitlementService $entitlements) {}

    public function handle(Request $request, Closure $next, string $feature): Response
    {
        $tutorial = $request->route('tutorial');
        if (! $tutorial instanceof Tutorial) {
            abort(404);
        }

        $this->entitlements->assertCan($tutorial, $feature);

        return $next($request);
    }
}
