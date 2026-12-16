<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('tutorials', function (Blueprint $table) {
            $table->foreignId('parent_tutorial_id')->nullable()->constrained('tutorials')->nullOnDelete();
            $table->index(['parent_tutorial_id', 'status']);
        });

        Schema::create('subscription_plans', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('slug')->unique();
            $table->text('description')->nullable();
            $table->string('currency', 3)->default('NGN');
            $table->unsignedBigInteger('monthly_price')->default(0)->comment('Minor currency units');
            $table->unsignedBigInteger('annual_price')->default(0)->comment('Minor currency units');
            $table->boolean('is_free')->default(false);
            $table->boolean('is_active')->default(true);
            $table->boolean('is_custom')->default(false);
            $table->unsignedSmallInteger('trial_days')->default(0);
            $table->unsignedSmallInteger('grace_days')->default(0);
            $table->unsignedSmallInteger('sort_order')->default(0);
            $table->json('metadata')->nullable();
            $table->timestamps();
        });

        Schema::create('plan_entitlements', function (Blueprint $table) {
            $table->id();
            $table->foreignId('subscription_plan_id')->constrained()->cascadeOnDelete();
            $table->string('feature', 100);
            $table->string('type', 20)->default('boolean');
            $table->boolean('enabled')->default(false);
            $table->bigInteger('limit')->nullable()->comment('Null means unlimited for limit entitlements');
            $table->timestamps();
            $table->unique(['subscription_plan_id', 'feature']);
            $table->index('feature');
        });

        Schema::create('subscriptions', function (Blueprint $table) {
            $table->id();
            $table->uuid('uuid')->unique();
            $table->foreignId('tutorial_id')->constrained()->restrictOnDelete();
            $table->foreignId('subscription_plan_id')->constrained()->restrictOnDelete();
            $table->string('status', 30)->default('pending');
            $table->string('billing_cycle', 20);
            $table->unsignedBigInteger('price')->default(0)->comment('Minor currency units');
            $table->string('currency', 3);
            $table->timestamp('starts_at')->nullable();
            $table->timestamp('ends_at')->nullable();
            $table->timestamp('trial_ends_at')->nullable();
            $table->timestamp('grace_ends_at')->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->timestamp('cancels_at')->nullable();
            $table->timestamp('suspended_at')->nullable();
            $table->string('suspension_reason')->nullable();
            $table->json('custom_entitlements')->nullable();
            $table->text('admin_notes')->nullable();
            $table->foreignId('granted_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
            $table->index(['tutorial_id', 'status']);
            $table->index(['status', 'ends_at']);
        });

        Schema::create('subscription_invoices', function (Blueprint $table) {
            $table->id();
            $table->uuid('uuid')->unique();
            $table->string('number')->unique();
            $table->foreignId('tutorial_id')->constrained()->restrictOnDelete();
            $table->foreignId('subscription_id')->constrained()->restrictOnDelete();
            $table->string('type', 30)->default('subscription');
            $table->string('status', 30)->default('pending');
            $table->unsignedBigInteger('amount');
            $table->unsignedBigInteger('refunded_amount')->default(0);
            $table->string('currency', 3);
            $table->string('billing_cycle', 20);
            $table->timestamp('period_starts_at')->nullable();
            $table->timestamp('period_ends_at')->nullable();
            $table->timestamp('due_at')->nullable();
            $table->timestamp('paid_at')->nullable();
            $table->timestamp('voided_at')->nullable();
            $table->json('metadata')->nullable();
            $table->timestamps();
            $table->index(['tutorial_id', 'status']);
        });

        Schema::create('subscription_payments', function (Blueprint $table) {
            $table->id();
            $table->uuid('uuid')->unique();
            $table->foreignId('subscription_invoice_id')->constrained()->restrictOnDelete();
            $table->foreignId('tutorial_id')->constrained()->restrictOnDelete();
            $table->string('provider', 50);
            $table->string('reference')->unique();
            $table->string('provider_reference')->nullable()->index();
            $table->string('type', 30)->default('payment');
            $table->string('status', 30)->default('pending');
            $table->unsignedBigInteger('amount');
            $table->string('currency', 3);
            $table->timestamp('paid_at')->nullable();
            $table->timestamp('failed_at')->nullable();
            $table->timestamp('verified_at')->nullable();
            $table->text('failure_reason')->nullable();
            $table->foreignId('refunded_payment_id')->nullable()->constrained('subscription_payments')->nullOnDelete();
            $table->json('provider_payload')->nullable();
            $table->timestamps();
            $table->index(['tutorial_id', 'status']);
        });

        Schema::create('subscription_usage_counters', function (Blueprint $table) {
            $table->id();
            $table->foreignId('tutorial_id')->constrained()->restrictOnDelete();
            $table->string('feature', 100);
            $table->string('period', 30)->default('lifetime');
            $table->unsignedBigInteger('used')->default(0);
            $table->unsignedBigInteger('version')->default(0);
            $table->timestamps();
            $table->unique(['tutorial_id', 'feature', 'period']);
        });

        Schema::create('subscription_webhook_events', function (Blueprint $table) {
            $table->id();
            $table->string('provider', 50);
            $table->string('event_id');
            $table->string('event_type', 100);
            $table->string('status', 30)->default('processing');
            $table->string('payment_reference')->nullable();
            $table->json('payload');
            $table->timestamp('processed_at')->nullable();
            $table->text('error')->nullable();
            $table->timestamps();
            $table->unique(['provider', 'event_id']);
        });

        Schema::create('subscription_audit_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('tutorial_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('subscription_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('actor_user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('action', 100);
            $table->json('before')->nullable();
            $table->json('after')->nullable();
            $table->text('reason')->nullable();
            $table->timestamps();
            $table->index(['tutorial_id', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('subscription_audit_logs');
        Schema::dropIfExists('subscription_webhook_events');
        Schema::dropIfExists('subscription_usage_counters');
        Schema::dropIfExists('subscription_payments');
        Schema::dropIfExists('subscription_invoices');
        Schema::dropIfExists('subscriptions');
        Schema::dropIfExists('plan_entitlements');
        Schema::dropIfExists('subscription_plans');
        Schema::table('tutorials', function (Blueprint $table) {
            $table->dropConstrainedForeignId('parent_tutorial_id');
        });
    }
};
