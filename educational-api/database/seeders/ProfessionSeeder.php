<?php

namespace Database\Seeders;

use App\Models\Profession;
use Illuminate\Database\Seeder;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\Models\Role;

class ProfessionSeeder extends Seeder
{
    public function run(): void
    {
        $catalogue = [
            'Academic' => ['Teacher', 'Subject Instructor', 'Tutor', 'Academic Coordinator', 'Examination Officer', 'Lesson Planner'],
            'Management' => ['Tutorial Centre Manager', 'Branch Manager', 'Operations Manager', 'Human Resources Manager', 'Administrative Manager'],
            'Administration and Finance' => ['Accountant', 'Finance Officer', 'Receptionist', 'Secretary', 'Administrative Assistant', 'Cashier'],
            'Marketing and Business Development' => ['Marketing Officer', 'Social Media Manager', 'Business Development Officer', 'Sales Representative', 'Content Creator'],
            'Technical and Support' => ['IT Support Officer', 'Software Developer', 'Graphic Designer', 'Customer Support Officer', 'Data Entry Officer'],
        ];

        foreach ($catalogue as $category => $names) {
            foreach ($names as $name) {
                Profession::query()->firstOrCreate(
                    ['slug' => str()->slug($name)],
                    ['name' => $name, 'category' => $category, 'is_active' => true],
                );
            }
        }

        $permission = Permission::query()->firstOrCreate([
            'name' => 'manage professions',
            'guard_name' => 'web',
        ]);
        $recruitmentPermission = Permission::query()->firstOrCreate([
            'name' => 'manage recruitment',
            'guard_name' => 'web',
        ]);
        Role::query()->firstOrCreate(['name' => 'super_admin', 'guard_name' => 'web']);
        Role::query()->whereIn('name', ['platform_admin', 'super_admin'])->where('guard_name', 'web')->get()
            ->each(function (Role $role) use ($permission, $recruitmentPermission): void {
                $role->givePermissionTo([$permission, $recruitmentPermission]);
            });
    }
}
