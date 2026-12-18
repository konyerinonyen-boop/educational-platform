<?php

namespace Tests\Feature;

use App\Exceptions\Subscription\EntitlementExceededException;
use App\Exceptions\Subscription\PaymentVerificationException;
use App\Exceptions\Subscription\SubscriptionException;
use App\Models\Subscription;
use App\Models\SubscriptionInvoice;
use App\Models\SubscriptionPayment;
use App\Models\SubscriptionPlan;
use App\Models\Tutorial;
use App\Models\User;
use App\Repositories\Contracts\SubscriptionRepositoryInterface;
use App\Services\Billing\PaymentProvider;
use App\Services\Billing\PaymentProviderManager;
use App\Services\Billing\PaystackPaymentProvider;
use App\Services\Subscriptions\EntitlementService;
use App\Services\Subscriptions\SubscriptionService;
use App\Services\Tutorials\TutorialService;
use Database\Seeders\DatabaseSeeder;
use Database\Seeders\SubscriptionPlanSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\TestCase;

class SubscriptionEngineTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(DatabaseSeeder::class);
        FakeSubscriptionPaymentProvider::$verificationResult = [];
        FakeSubscriptionPaymentProvider::$webhookEvent = null;
        FakeSubscriptionPaymentProvider::$signatureIsValid = true;
        $this->useFakeProvider();
    }

    public function test_public_plan_listing_excludes_custom_plans(): void
    {
        $response = $this->getJson('/api/v1/subscription-plans');

        $response->assertOk();
        $slugs = collect($response->json('data.plans'))->pluck('slug');
        $this->assertTrue($slugs->contains('starter'));
        $this->assertFalse($slugs->contains('enterprise'));
    }

    public function test_self_service_checkout_rejects_custom_plans(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $enterprise = SubscriptionPlan::query()->where('slug', 'enterprise')->firstOrFail();

        try {
            app(SubscriptionService::class)->checkout($owner, $tutorial, $enterprise, 'monthly');
            $this->fail('Expected custom plan checkout to be rejected.');
        } catch (SubscriptionException $exception) {
            $this->assertSame(403, $exception->httpStatus());
        }

        $this->assertDatabaseCount('subscriptions', 0);
    }

    public function test_free_starter_plan_is_activated_without_a_payment_invoice(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();

        $result = app(SubscriptionService::class)->checkout($owner, $tutorial, $starter, 'monthly');

        $this->assertSame(Subscription::ACTIVE, $result['subscription']->status);
        $this->assertNull($result['invoice']);
        $this->assertSame(0, $tutorial->subscriptionInvoices()->count());
    }

    public function test_pending_paid_plan_change_preserves_current_effective_subscription(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();
        $growth = SubscriptionPlan::query()->where('slug', 'growth')->firstOrFail();
        $current = app(SubscriptionService::class)->activate($tutorial, $starter, 'monthly', false, $owner);

        $checkout = app(SubscriptionService::class)->checkout($owner, $tutorial, $growth, 'monthly');

        $this->assertSame(Subscription::ACTIVE, $current->fresh()->status);
        $this->assertSame(Subscription::PENDING, $checkout['subscription']->status);
        $this->assertTrue($current->fresh()->isEffective());
        $this->assertSame($current->getKey(), app(SubscriptionRepositoryInterface::class)->currentFor($tutorial)->getKey());
    }

    public function test_successful_payment_switches_plan_only_after_verification(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();
        $growth = SubscriptionPlan::query()->where('slug', 'growth')->firstOrFail();
        $current = app(SubscriptionService::class)->activate($tutorial, $starter, 'monthly', false, $owner);
        $checkout = app(SubscriptionService::class)->checkout($owner, $tutorial, $growth, 'monthly');
        $payment = $this->paymentFor($checkout['invoice']);
        FakeSubscriptionPaymentProvider::$verificationResult = $this->successfulResult($payment);

        app(SubscriptionService::class)->verifyPayment($owner, $payment->reference, $tutorial);

        $this->assertSame(Subscription::CANCELLED, $current->fresh()->status);
        $this->assertSame(Subscription::ACTIVE, $checkout['subscription']->fresh()->status);
        $this->assertSame('paid', $payment->fresh()->status);
    }

    public function test_failed_plan_change_does_not_remove_existing_entitlements(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();
        $growth = SubscriptionPlan::query()->where('slug', 'growth')->firstOrFail();
        $current = app(SubscriptionService::class)->activate($tutorial, $starter, 'monthly', false, $owner);
        $checkout = app(SubscriptionService::class)->checkout($owner, $tutorial, $growth, 'monthly');
        $payment = $this->paymentFor($checkout['invoice']);
        FakeSubscriptionPaymentProvider::$verificationResult = $this->failedResult($payment);

        app(SubscriptionService::class)->verifyPayment($owner, $payment->reference, $tutorial);

        $this->assertSame(Subscription::ACTIVE, $current->fresh()->status);
        $this->assertTrue($current->fresh()->isEffective());
        $this->assertSame(Subscription::FAILED, $checkout['subscription']->fresh()->status);
        $this->assertSame('failed', $checkout['invoice']->fresh()->status);
    }

    public function test_trial_is_eligible_once_and_expires_at_its_end(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $trialPlan = $this->plan('trial-plan', ['trial_days' => 2]);

        $result = app(SubscriptionService::class)->checkout($owner, $tutorial, $trialPlan, 'monthly', true);
        $subscription = $result['subscription'];
        $this->assertSame(Subscription::TRIALING, $subscription->status);
        $this->assertTrue($subscription->isEffective());
        $this->travel(3)->days();
        $this->assertFalse($subscription->fresh()->isEffective());

        $secondAttempt = app(SubscriptionService::class)->checkout($owner, $tutorial, $trialPlan, 'monthly', true);
        $this->assertSame(Subscription::PENDING, $secondAttempt['subscription']->status);
        $this->assertNotNull($secondAttempt['invoice']);
    }

    public function test_successful_renewal_extends_the_period_once_and_duplicate_webhook_is_idempotent(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $growth = SubscriptionPlan::query()->where('slug', 'growth')->firstOrFail();
        $subscription = app(SubscriptionService::class)->activate($tutorial, $growth, 'monthly', false, $owner);
        $originalEnd = $subscription->ends_at->copy();
        $renewal = app(SubscriptionService::class)->renew($owner, $tutorial);
        $payment = $this->paymentFor($renewal['invoice']);
        FakeSubscriptionPaymentProvider::$verificationResult = $this->successfulResult($payment);

        app(SubscriptionService::class)->verifyPayment($owner, $payment->reference, $tutorial);
        $firstUpdatedEnd = $subscription->fresh()->ends_at;

        $this->assertTrue($firstUpdatedEnd->equalTo($originalEnd->copy()->addMonth()));
        $this->assertTrue($subscription->fresh()->starts_at->equalTo($originalEnd));
        $this->assertSame('paid', $renewal['invoice']->fresh()->status);

        app(SubscriptionService::class)->verify($payment->reference);
        $this->assertTrue($subscription->fresh()->ends_at->equalTo($firstUpdatedEnd));

        FakeSubscriptionPaymentProvider::$webhookEvent = [
            'event_id' => 'renewal-event-1',
            'event_type' => 'charge.success',
            'reference' => $payment->reference,
        ];
        $payload = ['data' => ['reference' => $payment->reference]];
        $service = app(SubscriptionService::class);
        $this->assertSame('processed', $service->processWebhook('fake', $payload));
        $this->assertSame('duplicate', $service->processWebhook('fake', $payload));
        $this->assertTrue($subscription->fresh()->ends_at->equalTo($firstUpdatedEnd));
    }

    public function test_failed_renewal_enters_configured_grace_period(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $growth = SubscriptionPlan::query()->where('slug', 'growth')->firstOrFail();
        $subscription = app(SubscriptionService::class)->activate($tutorial, $growth, 'monthly', false, $owner);
        $renewal = app(SubscriptionService::class)->renew($owner, $tutorial);
        $payment = $this->paymentFor($renewal['invoice']);
        FakeSubscriptionPaymentProvider::$verificationResult = $this->failedResult($payment);

        app(SubscriptionService::class)->verifyPayment($owner, $payment->reference, $tutorial);

        $this->assertSame(Subscription::PAST_DUE, $subscription->fresh()->status);
        $this->assertTrue($subscription->fresh()->grace_ends_at->isFuture());
        $this->assertTrue($subscription->fresh()->isEffective());
    }

    public function test_expired_subscription_renewal_starts_a_new_period_from_now(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $growth = SubscriptionPlan::query()->where('slug', 'growth')->firstOrFail();
        $subscription = app(SubscriptionService::class)->activate($tutorial, $growth, 'monthly', false, $owner);
        $subscription->forceFill([
            'status' => Subscription::EXPIRED,
            'ends_at' => now()->subDays(5),
            'grace_ends_at' => null,
        ])->save();
        $renewal = app(SubscriptionService::class)->renew($owner, $tutorial);
        $payment = $this->paymentFor($renewal['invoice']);
        FakeSubscriptionPaymentProvider::$verificationResult = $this->successfulResult($payment);

        app(SubscriptionService::class)->verifyPayment($owner, $payment->reference, $tutorial);

        $this->assertTrue($subscription->fresh()->starts_at->isToday());
        $this->assertTrue($subscription->fresh()->ends_at->isFuture());
    }

    public function test_student_cannot_read_business_financial_data_but_owner_can(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $student = $this->student();
        $tutorial->memberships()->create(['user_id' => $student->getKey(), 'role' => 'student', 'status' => 'active']);
        $url = '/api/v1/businesses/'.$tutorial->getKey().'/subscription/invoices';

        $this->actingAs($student, 'sanctum')->getJson($url)->assertForbidden();
        $this->actingAs($student, 'sanctum')->getJson('/api/v1/businesses/'.$tutorial->getKey().'/subscription/history')->assertForbidden();
        $this->actingAs($owner, 'sanctum')->getJson($url)->assertOk();
    }

    public function test_owner_can_cancel_and_an_administrator_can_reactivate(): void
    {
        $owner = $this->owner();
        $admin = User::factory()->create();
        $admin->assignRole('platform_admin');
        $tutorial = $this->tutorial($owner);
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();
        $subscription = app(SubscriptionService::class)->activate($tutorial, $starter, 'monthly', false, $owner);

        app(SubscriptionService::class)->cancel($owner, $tutorial, true);
        $this->assertSame(Subscription::CANCELLED, $subscription->fresh()->status);

        app(SubscriptionService::class)->reactivate($admin, $tutorial);
        $this->assertSame(Subscription::ACTIVE, $subscription->fresh()->status);
        $this->assertTrue($subscription->fresh()->isEffective());
    }

    public function test_administrator_can_grant_and_revoke_custom_plan_access(): void
    {
        $owner = $this->owner();
        $admin = User::factory()->create();
        $admin->assignRole('platform_admin');
        $tutorial = $this->tutorial($owner);
        $enterprise = SubscriptionPlan::query()->where('slug', 'enterprise')->firstOrFail();

        $subscription = app(SubscriptionService::class)->grant($admin, $tutorial, $enterprise, 'monthly', ['custom_integrations' => ['type' => 'boolean', 'enabled' => true]], 'Approved enterprise contract');

        $this->assertSame(Subscription::ACTIVE, $subscription->status);
        $this->assertTrue(app(EntitlementService::class)->can($tutorial, 'custom_integrations'));

        app(SubscriptionService::class)->revoke($admin, $tutorial, 'Contract ended');
        $this->assertSame(Subscription::CANCELLED, $subscription->fresh()->status);
    }

    public function test_branch_inherits_parent_entitlements_and_usage_scope(): void
    {
        $owner = $this->owner();
        $parent = $this->tutorial($owner);
        $branch = $this->tutorial($owner, 'approval', $parent);
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();
        app(SubscriptionService::class)->activate($parent, $starter, 'monthly', false, $owner);
        $entitlements = app(EntitlementService::class);

        $this->assertTrue($entitlements->can($branch, 'students'));
        $entitlements->reserve($branch, 'students', 1, null, 'user', 9001);
        $this->assertSame(1, $entitlements->usage($parent, 'students'));
        $this->assertSame(1, $entitlements->usage($branch, 'students'));
    }

    public function test_disabled_limit_entitlement_is_not_available(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();
        app(SubscriptionService::class)->activate($tutorial, $starter, 'monthly', false, $owner);
        $starter->entitlements()->where('feature', 'students')->update(['enabled' => false]);
        $entitlements = app(EntitlementService::class);

        $this->assertFalse($entitlements->can($tutorial, 'students'));
        $this->assertFalse($entitlements->isUnlimited($tutorial, 'students'));
        $this->expectException(EntitlementExceededException::class);
        $entitlements->assertCan($tutorial, 'students');
    }

    public function test_resource_reservation_is_idempotent_and_capacity_is_not_exceeded(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();
        app(SubscriptionService::class)->activate($tutorial, $starter, 'monthly', false, $owner);
        $starter->entitlements()->where('feature', 'students')->update(['limit' => 1]);
        $entitlements = app(EntitlementService::class);

        $entitlements->reserve($tutorial, 'students', 1, null, 'user', 1001);
        $entitlements->reserve($tutorial, 'students', 1, null, 'user', 1001);
        $this->assertSame(1, $entitlements->usage($tutorial, 'students'));

        try {
            $entitlements->reserve($tutorial, 'students', 1, null, 'user', 1002);
            $this->fail('The second reservation should exceed the configured limit.');
        } catch (EntitlementExceededException) {
            $this->assertSame(1, $entitlements->usage($tutorial, 'students'));
        }

        $entitlements->release($tutorial, 'students', 1, null, 'user', 1001);
        $entitlements->release($tutorial, 'students', 1, null, 'user', 1001);
        $this->assertSame(0, $entitlements->usage($tutorial, 'students'));
    }

    public function test_abandoned_checkout_expires_without_changing_the_previous_subscription(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();
        $growth = SubscriptionPlan::query()->where('slug', 'growth')->firstOrFail();
        $professional = SubscriptionPlan::query()->where('slug', 'professional')->firstOrFail();
        $current = app(SubscriptionService::class)->activate($tutorial, $starter, 'monthly', false, $owner);
        $abandoned = app(SubscriptionService::class)->checkout($owner, $tutorial, $growth, 'monthly');
        $this->travel(25)->hours();

        $replacement = app(SubscriptionService::class)->checkout($owner, $tutorial, $professional, 'monthly');

        $this->assertSame(Subscription::ACTIVE, $current->fresh()->status);
        $this->assertSame(Subscription::EXPIRED, $abandoned['subscription']->fresh()->status);
        $this->assertSame('voided', $abandoned['invoice']->fresh()->status);
        $this->assertSame(Subscription::PENDING, $replacement['subscription']->status);
    }

    public function test_amount_and_currency_mismatch_never_activates_a_subscription(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $growth = SubscriptionPlan::query()->where('slug', 'growth')->firstOrFail();
        $checkout = app(SubscriptionService::class)->checkout($owner, $tutorial, $growth, 'monthly');
        $payment = $this->paymentFor($checkout['invoice']);
        FakeSubscriptionPaymentProvider::$verificationResult = array_merge($this->successfulResult($payment), [
            'amount' => (int) $payment->amount + 1,
        ]);

        try {
            app(SubscriptionService::class)->verifyPayment($owner, $payment->reference, $tutorial);
            $this->fail('The mismatched payment should be rejected.');
        } catch (PaymentVerificationException) {
            $this->assertSame(Subscription::PENDING, $checkout['subscription']->fresh()->status);
            $this->assertSame('pending', $payment->fresh()->status);
        }
    }

    public function test_currency_mismatch_never_activates_a_subscription(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $growth = SubscriptionPlan::query()->where('slug', 'growth')->firstOrFail();
        $checkout = app(SubscriptionService::class)->checkout($owner, $tutorial, $growth, 'monthly');
        $payment = $this->paymentFor($checkout['invoice']);
        FakeSubscriptionPaymentProvider::$verificationResult = array_merge($this->successfulResult($payment), ['currency' => 'USD']);

        try {
            app(SubscriptionService::class)->verifyPayment($owner, $payment->reference, $tutorial);
            $this->fail('The currency mismatch should be rejected.');
        } catch (PaymentVerificationException) {
            $this->assertSame(Subscription::PENDING, $checkout['subscription']->fresh()->status);
        }
    }

    public function test_invalid_webhook_signature_is_rejected(): void
    {
        FakeSubscriptionPaymentProvider::$signatureIsValid = false;

        $this->postJson('/api/v1/subscriptions/webhooks/fake', ['event' => 'charge.success'], [
            'x-test-signature' => 'invalid',
        ])->assertUnauthorized();
    }

    public function test_default_payment_provider_uses_subscription_configuration(): void
    {
        config([
            'subscriptions.default_provider' => 'fake',
            'services.subscriptions.default_provider' => 'missing-provider',
        ]);

        $manager = new PaymentProviderManager([new FakeSubscriptionPaymentProvider, new PaystackPaymentProvider]);

        $this->assertSame('fake', $manager->provider()->name());
    }

    public function test_plan_seeding_does_not_overwrite_administrator_customizations(): void
    {
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();
        $starter->forceFill(['monthly_price' => 12345])->save();
        $starter->entitlements()->where('feature', 'students')->update(['limit' => 77]);

        $this->seed(SubscriptionPlanSeeder::class);

        $this->assertSame(12345, $starter->fresh()->monthly_price);
        $this->assertSame(77, $starter->entitlements()->where('feature', 'students')->value('limit'));
    }

    public function test_automatic_joining_reserves_students_but_approval_requests_do_not(): void
    {
        $owner = $this->owner();
        $automatic = $this->tutorial($owner, 'automatic');
        $approval = $this->tutorial($owner, 'approval');
        $starter = SubscriptionPlan::query()->where('slug', 'starter')->firstOrFail();
        app(SubscriptionService::class)->activate($automatic, $starter, 'monthly', false, $owner);
        $student = $this->student();
        $tutorialService = app(TutorialService::class);

        $active = $tutorialService->requestToJoin($student, $automatic);
        $pending = $tutorialService->requestToJoin($this->student(), $approval);

        $this->assertSame('active', $active->status);
        $this->assertSame('pending', $pending->status);
        $this->assertSame(1, app(EntitlementService::class)->usage($automatic, 'students'));
    }

    public function test_paystack_provider_can_initialize_and_verify_using_fake_http_responses(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $growth = SubscriptionPlan::query()->where('slug', 'growth')->firstOrFail();
        $checkout = app(SubscriptionService::class)->checkout($owner, $tutorial, $growth, 'monthly');
        config([
            'services.paystack.secret_key' => 'test-secret',
            'services.paystack.base_url' => 'https://api.paystack.co',
        ]);
        Http::fake([
            'api.paystack.co/transaction/initialize' => Http::response([
                'status' => true,
                'data' => ['reference' => $checkout['invoice']->number, 'authorization_url' => 'https://example.test/checkout'],
            ]),
            'api.paystack.co/transaction/verify/*' => Http::response([
                'status' => true,
                'data' => [
                    'status' => 'success',
                    'reference' => $checkout['invoice']->number,
                    'amount' => $checkout['invoice']->amount,
                    'currency' => $checkout['invoice']->currency,
                ],
            ]),
        ]);
        $provider = new PaystackPaymentProvider;

        $initialized = $provider->initialize($checkout['invoice'], $owner->email, 'https://example.test/callback');
        $verified = $provider->verify($checkout['invoice']->number);

        $this->assertSame('https://example.test/checkout', $initialized['authorization_url']);
        $this->assertTrue($verified['successful']);
        Http::assertSentCount(2);
    }

    private function owner(): User
    {
        $user = User::factory()->create();
        $user->assignRole('tutorial_owner');

        return $user;
    }

    private function student(): User
    {
        $user = User::factory()->create();
        $user->assignRole('student');

        return $user;
    }

    private function tutorial(User $owner, string $joiningPolicy = 'approval', ?Tutorial $parent = null): Tutorial
    {
        $tutorial = Tutorial::query()->create([
            'owner_user_id' => $owner->getKey(),
            'parent_tutorial_id' => $parent?->getKey(),
            'name' => fake()->company(),
            'slug' => Str::lower(Str::random(20)),
            'status' => 'active',
            'joining_policy' => $joiningPolicy,
        ]);
        $tutorial->memberships()->create([
            'user_id' => $owner->getKey(),
            'role' => 'owner',
            'status' => 'active',
            'joined_at' => now(),
        ]);

        return $tutorial;
    }

    /** @param array<string, mixed> $overrides */
    private function plan(string $slug, array $overrides = []): SubscriptionPlan
    {
        return SubscriptionPlan::query()->create(array_merge([
            'name' => Str::title(str_replace('-', ' ', $slug)),
            'slug' => $slug,
            'description' => 'Test subscription plan',
            'currency' => 'NGN',
            'monthly_price' => 250000,
            'annual_price' => 2500000,
            'is_free' => false,
            'is_active' => true,
            'is_custom' => false,
            'trial_days' => 0,
            'grace_days' => 3,
            'sort_order' => 100,
        ], $overrides));
    }

    private function paymentFor(SubscriptionInvoice $invoice): SubscriptionPayment
    {
        return SubscriptionPayment::query()->create([
            'uuid' => (string) Str::uuid(),
            'subscription_invoice_id' => $invoice->getKey(),
            'tutorial_id' => $invoice->tutorial_id,
            'provider' => 'fake',
            'reference' => $invoice->number,
            'type' => 'payment',
            'status' => 'pending',
            'amount' => $invoice->amount,
            'currency' => $invoice->currency,
        ]);
    }

    /** @return array<string, mixed> */
    private function successfulResult(SubscriptionPayment $payment): array
    {
        return [
            'successful' => true,
            'reference' => $payment->reference,
            'amount' => (int) $payment->amount,
            'currency' => $payment->currency,
            'provider_reference' => 'fake-transaction-'.$payment->getKey(),
            'paid_at' => now()->toISOString(),
            'payload' => ['status' => 'success'],
            'failure_reason' => null,
        ];
    }

    /** @return array<string, mixed> */
    private function failedResult(SubscriptionPayment $payment): array
    {
        return [
            'successful' => false,
            'reference' => $payment->reference,
            'amount' => (int) $payment->amount,
            'currency' => $payment->currency,
            'provider_reference' => 'fake-transaction-'.$payment->getKey(),
            'paid_at' => null,
            'payload' => ['status' => 'failed'],
            'failure_reason' => 'The test payment failed.',
        ];
    }

    private function useFakeProvider(): void
    {
        app()->instance(PaymentProviderManager::class, new PaymentProviderManager([
            new FakeSubscriptionPaymentProvider,
        ]));
    }
}

class FakeSubscriptionPaymentProvider implements PaymentProvider
{
    /** @var array<string, mixed> */
    public static array $verificationResult = [];

    /** @var array<string, string>|null */
    public static ?array $webhookEvent = null;

    public static bool $signatureIsValid = true;

    public function name(): string
    {
        return 'fake';
    }

    public function initialize(SubscriptionInvoice $invoice, string $email, string $callbackUrl): array
    {
        return [
            'reference' => $invoice->number,
            'authorization_url' => 'https://example.test/checkout',
        ];
    }

    public function verify(string $reference): array
    {
        return self::$verificationResult;
    }

    public function validWebhookSignature(string $payload, ?string $signature): bool
    {
        return self::$signatureIsValid && $signature === 'valid';
    }

    public function webhookSignatureHeader(): string
    {
        return 'x-test-signature';
    }

    /** @param array<string, mixed> $payload */
    public function webhookEvent(array $payload): ?array
    {
        return self::$webhookEvent;
    }
}
