<?php

namespace Database\Seeders;

use App\Models\SubscriptionPlan;
use Illuminate\Database\Seeder;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\Models\Role;

class SubscriptionPlanSeeder extends Seeder
{
    public function run(): void
    {
        $manageSubscriptions = Permission::query()->firstOrCreate([
            'name' => 'manage subscriptions',
            'guard_name' => 'web',
        ]);
        Role::findOrCreate('super_admin', 'web')->givePermissionTo($manageSubscriptions);
        Role::findOrCreate('platform_admin', 'web')->givePermissionTo($manageSubscriptions);

        $plans = [
            [
                'name' => 'Starter',
                'slug' => 'starter',
                'description' => 'Essential business management for new tutorial businesses.',
                'monthly_price' => 0,
                'annual_price' => 0,
                'is_free' => true,
                'trial_days' => 0,
                'grace_days' => 0,
                'sort_order' => 10,
                'entitlements' => [
                    ['feature' => 'business_profile', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'student_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'programme_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'enrolment_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'payment_records', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'basic_analytics', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'students', 'type' => 'limit', 'enabled' => true, 'limit' => 50],
                    ['feature' => 'staff_members', 'type' => 'limit', 'enabled' => true, 'limit' => 2],
                    ['feature' => 'active_programmes', 'type' => 'limit', 'enabled' => true, 'limit' => 5],
                    ['feature' => 'branches', 'type' => 'limit', 'enabled' => true, 'limit' => 1],
                ],
            ],
            [
                'name' => 'Growth',
                'slug' => 'growth',
                'description' => 'Operational tools for growing tutorial businesses.',
                'monthly_price' => 750000,
                'annual_price' => 7500000,
                'trial_days' => 14,
                'grace_days' => 3,
                'sort_order' => 20,
                'entitlements' => [
                    ['feature' => 'business_profile', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'student_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'programme_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'enrolment_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'payment_records', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'basic_analytics', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'staff_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'attendance_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'class_scheduling', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'fee_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'financial_reports', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'student_communication', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'students', 'type' => 'limit', 'enabled' => true, 'limit' => 500],
                    ['feature' => 'staff_members', 'type' => 'limit', 'enabled' => true, 'limit' => 15],
                    ['feature' => 'active_programmes', 'type' => 'limit', 'enabled' => true, 'limit' => 50],
                    ['feature' => 'branches', 'type' => 'limit', 'enabled' => true, 'limit' => 1],
                    ['feature' => 'monthly_communications', 'type' => 'limit', 'enabled' => true, 'limit' => 1000],
                ],
            ],
            [
                'name' => 'Professional',
                'slug' => 'professional',
                'description' => 'Advanced management, analytics, and automation for established academies.',
                'monthly_price' => 1800000,
                'annual_price' => 18000000,
                'trial_days' => 14,
                'grace_days' => 5,
                'sort_order' => 30,
                'entitlements' => [
                    ['feature' => 'business_profile', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'student_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'programme_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'enrolment_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'payment_records', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'basic_analytics', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'staff_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'attendance_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'class_scheduling', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'fee_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'financial_reports', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'student_communication', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'advanced_analytics', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'expense_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'advanced_payment_tracking', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'marketing_tools', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'automated_notifications', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'advanced_performance_reports', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'students', 'type' => 'limit', 'enabled' => true, 'limit' => 5000],
                    ['feature' => 'staff_members', 'type' => 'limit', 'enabled' => true, 'limit' => 100],
                    ['feature' => 'active_programmes', 'type' => 'limit', 'enabled' => true, 'limit' => null],
                    ['feature' => 'branches', 'type' => 'limit', 'enabled' => true, 'limit' => 1],
                    ['feature' => 'monthly_communications', 'type' => 'limit', 'enabled' => true, 'limit' => 20000],
                ],
            ],
            [
                'name' => 'Enterprise',
                'slug' => 'enterprise',
                'description' => 'Custom multi-branch administration and integrations.',
                'monthly_price' => 0,
                'annual_price' => 0,
                'is_custom' => true,
                'trial_days' => 0,
                'grace_days' => 14,
                'sort_order' => 40,
                'entitlements' => [
                    ['feature' => 'business_profile', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'student_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'programme_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'enrolment_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'payment_records', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'advanced_analytics', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'staff_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'attendance_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'class_scheduling', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'fee_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'financial_reports', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'student_communication', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'expense_management', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'advanced_payment_tracking', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'marketing_tools', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'automated_notifications', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'multiple_branches', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'centralized_administration', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'advanced_roles', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'consolidated_financial_reporting', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'custom_integrations', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'priority_support', 'type' => 'boolean', 'enabled' => true],
                    ['feature' => 'students', 'type' => 'limit', 'enabled' => true, 'limit' => null],
                    ['feature' => 'staff_members', 'type' => 'limit', 'enabled' => true, 'limit' => null],
                    ['feature' => 'active_programmes', 'type' => 'limit', 'enabled' => true, 'limit' => null],
                    ['feature' => 'branches', 'type' => 'limit', 'enabled' => true, 'limit' => null],
                ],
            ],
        ];

        foreach ($plans as $attributes) {
            $entitlements = $attributes['entitlements'];
            unset($attributes['entitlements']);
            $plan = SubscriptionPlan::query()->firstOrCreate(['slug' => $attributes['slug']], $attributes + ['currency' => 'NGN']);
            foreach ($entitlements as $entitlement) {
                $plan->entitlements()->firstOrCreate(['feature' => $entitlement['feature']], $entitlement);
            }
        }
    }
}
