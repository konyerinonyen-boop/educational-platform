aram(
    [string]$RepositoryRoot = (Get-Location).Path
)

$ErrorActionPreference = 'Stop'
$RepositoryRoot = (Resolve-Path $RepositoryRoot).Path

$changes = @{}

function Read-RepoFile([string]$RelativePath) {
    $fullPath = Join-Path $RepositoryRoot $RelativePath
    if (-not (Test-Path -LiteralPath $fullPath -PathType Leaf)) {
        throw "Required repository file was not found: $RelativePath"
    }
    return [System.IO.File]::ReadAllText($fullPath)
}

function Replace-Once(
    [string]$RelativePath,
    [string]$OldText,
    [string]$NewText,
    [string]$Description
) {
    if (-not $changes.ContainsKey($RelativePath)) {
        $changes[$RelativePath] = Read-RepoFile $RelativePath
    }

    # Normalize line endings so the same anchors work with Windows CRLF
    # checkouts and LF files fetched from GitHub.
    $content = ([string]$changes[$RelativePath]).Replace("`r`n", "`n")
    $OldText = $OldText.Replace("`r`n", "`n")
    $NewText = $NewText.Replace("`r`n", "`n")
    $count = ([regex]::Matches(
        $content,
        [regex]::Escape($OldText)
    )).Count

    if ($count -ne 1) {
        throw "Cannot safely apply '$Description' in $RelativePath. Expected one matching anchor; found $count. No files have been changed."
    }

    $changes[$RelativePath] = $content.Replace($OldText, $NewText)
}

function Add-NewFile([string]$RelativePath, [string]$Content) {
    $fullPath = Join-Path $RepositoryRoot $RelativePath
    if (Test-Path -LiteralPath $fullPath) {
        throw "The new migration already exists: $RelativePath. No files have been changed."
    }
    $changes[$RelativePath] = $Content
}

# ---------------------------------------------------------------------------
# Laravel: tutorial centre soft deletion and owner-authorized endpoint
# ---------------------------------------------------------------------------

$p = 'educational-api/app/Models/Tutorial.php'
Replace-Once $p "use Illuminate\Database\Eloquent\Model;`r`n" "use Illuminate\Database\Eloquent\Model;`r`nuse Illuminate\Database\Eloquent\SoftDeletes;`r`n" 'import SoftDeletes'
Replace-Once $p "class Tutorial extends Model`r`n{" "class Tutorial extends Model`r`n{`r`n    use SoftDeletes;`r`n" 'enable tutorial soft deletes'

$migration = @'
<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasColumn('tutorials', 'deleted_at')) {
            Schema::table('tutorials', function (Blueprint $table): void {
                $table->softDeletes();
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasColumn('tutorials', 'deleted_at')) {
            Schema::table('tutorials', function (Blueprint $table): void {
                $table->dropSoftDeletes();
            });
        }
    }
};
'@
Add-NewFile 'educational-api/database/migrations/2026_12_20_100000_add_soft_deletes_to_tutorials_table.php' $migration

$p = 'educational-api/app/Repositories/Contracts/TutorialRepositoryInterface.php'
Replace-Once $p 'public function update(Tutorial $tutorial,array $attributes): Tutorial;' 'public function update(Tutorial $tutorial,array $attributes): Tutorial; public function delete(Tutorial $tutorial): void;' 'tutorial repository delete contract'

$p = 'educational-api/app/Repositories/Eloquent/EloquentTutorialRepository.php'
Replace-Once $p 'public function update(Tutorial $tutorial,array $attributes): Tutorial { $tutorial->fill($attributes)->save(); return $tutorial->fresh([''owner''])->loadCount(''activeMemberships''); }' 'public function update(Tutorial $tutorial,array $attributes): Tutorial { $tutorial->fill($attributes)->save(); return $tutorial->fresh([''owner''])->loadCount(''activeMemberships''); }' 'tutorial repository update anchor'
# Add the delete implementation immediately after the existing update method.
Replace-Once $p "public function update(Tutorial `$tutorial,array `$attributes): Tutorial { `$tutorial->fill(`$attributes)->save(); return `$tutorial->fresh(['owner'])->loadCount('activeMemberships'); }" "public function update(Tutorial `$tutorial,array `$attributes): Tutorial { `$tutorial->fill(`$attributes)->save(); return `$tutorial->fresh(['owner'])->loadCount('activeMemberships'); }`r`n public function delete(Tutorial `$tutorial): void { `$tutorial->delete(); }" 'tutorial repository delete implementation'

$p = 'educational-api/app/Services/Tutorials/TutorialService.php'
$anchor = @'
    public function requestToJoin(User $student, Tutorial $tutorial): TutorialMembership
'@
$insert = @'
    public function delete(User $owner, Tutorial $tutorial): void
    {
        $this->ensureOwner($owner, $tutorial);

        if ($tutorial->branches()->exists()) {
            throw ValidationException::withMessages([
                'tutorial' => 'Move or delete this centre’s branches before deleting the parent centre.',
            ]);
        }

        // Soft deletion preserves membership, subscription, payment, employment,
        // and recruitment history while hiding the centre from active queries.
        $this->tutorials->delete($tutorial);
    }

    public function requestToJoin(User $student, Tutorial $tutorial): TutorialMembership
'@
Replace-Once $p $anchor $insert 'tutorial deletion service'

$p = 'educational-api/app/Http/Controllers/Api/V1/TutorialController.php'
$anchor = @'
    public function join(Request $request, Tutorial $tutorial): JsonResponse
'@
$insert = @'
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
'@
Replace-Once $p $anchor $insert 'tutorial delete controller action'

$p = 'educational-api/routes/api.php'
$anchor = "        Route::patch('/tutorials/{tutorial}', [TutorialController::class, 'update']);"
$insert = $anchor + "`r`n`r`n        Route::delete('/tutorials/{tutorial}', [TutorialController::class, 'destroy']);"
Replace-Once $p $anchor $insert 'tutorial delete route'

# ---------------------------------------------------------------------------
# Laravel: vacancy soft-delete endpoint (JobVacancy already uses SoftDeletes)
# ---------------------------------------------------------------------------

$p = 'educational-api/app/Repositories/Contracts/RecruitmentRepositoryInterface.php'
$anchor = '    public function saveJob(JobVacancy $job, array $attributes): JobVacancy;'
$insert = $anchor + "`r`n`r`n    public function deleteJob(JobVacancy `$job): void;"
Replace-Once $p $anchor $insert 'vacancy repository delete contract'

$p = 'educational-api/app/Repositories/Eloquent/EloquentRecruitmentRepository.php'
$anchor = @'
    public function paginateCentreJobs(Tutorial $tutorial, array $filters): LengthAwarePaginator
'@
$insert = @'
    public function deleteJob(JobVacancy $job): void
    {
        // JobVacancy uses SoftDeletes, so application history remains intact.
        $job->delete();
    }

    public function paginateCentreJobs(Tutorial $tutorial, array $filters): LengthAwarePaginator
'@
Replace-Once $p $anchor $insert 'vacancy repository delete implementation'

$p = 'educational-api/app/Services/Recruitment/RecruitmentService.php'
$anchor = @'
    /** @param array<string, mixed> $filters */
    public function centreJobs(User $actor, Tutorial $tutorial, array $filters): LengthAwarePaginator
'@
$insert = @'
    public function deleteJob(User $actor, Tutorial $tutorial, int $jobId): void
    {
        $this->assertCanManageRecruitment($actor, $tutorial);

        $job = $this->recruitment->findJobForCentre($tutorial, $jobId);
        if ($job === null) {
            throw new \Illuminate\Database\Eloquent\ModelNotFoundException();
        }

        $this->recruitment->deleteJob($job);
    }

    /** @param array<string, mixed> $filters */
    public function centreJobs(User $actor, Tutorial $tutorial, array $filters): LengthAwarePaginator
'@
Replace-Once $p $anchor $insert 'vacancy deletion service'

$p = 'educational-api/app/Http/Controllers/Api/V1/RecruitmentController.php'
$anchor = @'
    public function centreJobs(Request $request, Tutorial $tutorial): JsonResponse
'@
$insert = @'
    public function destroyJob(Request $request, Tutorial $tutorial, int $job): JsonResponse
    {
        $this->recruitment->deleteJob($request->user(), $tutorial, $job);

        return $this->response('Vacancy deleted successfully. Applications and recruitment history have been retained.', []);
    }

    public function centreJobs(Request $request, Tutorial $tutorial): JsonResponse
'@
Replace-Once $p $anchor $insert 'vacancy delete controller action'

$p = 'educational-api/routes/api.php'
$anchor = @'
        Route::patch('/tutorials/{tutorial}/jobs/{job}', [RecruitmentController::class, 'updateJob'])
            ->whereNumber('job');
'@
$insert = $anchor + @'


        Route::delete('/tutorials/{tutorial}/jobs/{job}', [RecruitmentController::class, 'destroyJob'])
            ->whereNumber('job');
'@
Replace-Once $p $anchor $insert 'vacancy delete route'

# ---------------------------------------------------------------------------
# Flutter: vacancy delete API -> repository -> controller
# ---------------------------------------------------------------------------

$p = 'educational_mobile/lib/features/recruitment/data/services/recruitment_api_service.dart'
$anchor = @'
  Future<PaginatedResult<JobVacancy>> centreJobs({
'@
$insert = @'
  Future<void> deleteJob({
    required String bearerToken,
    required int tutorialId,
    required int jobId,
  }) async {
    await _client.delete(
      '/api/v1/tutorials/$tutorialId/jobs/$jobId',
      bearerToken: bearerToken,
    );
  }

  Future<PaginatedResult<JobVacancy>> centreJobs({
'@
Replace-Once $p $anchor $insert 'Flutter vacancy delete API'

$p = 'educational_mobile/lib/features/recruitment/data/repositories/recruitment_repository.dart'
$anchor = @'
  Future<JobVacancy> updateJob(
    int tutorialId,
    int jobId,
    Map<String, dynamic> attributes,
  );

'@
$insert = $anchor + '  Future<void> deleteJob(int tutorialId, int jobId);' + "`r`n`r`n"
Replace-Once $p $anchor $insert 'Flutter vacancy repository contract'
$anchor = @'
  @override
  Future<PaginatedResult<JobApplication>> applicants(
'@
$insert = @'
  @override
  Future<void> deleteJob(int tutorialId, int jobId) async {
    await _api.deleteJob(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
      jobId: jobId,
    );
  }

  @override
  Future<PaginatedResult<JobApplication>> applicants(
'@
Replace-Once $p $anchor $insert 'Flutter vacancy repository implementation'

$p = 'educational_mobile/lib/features/recruitment/state/recruitment_controller.dart'
$anchor = @'
  Future<JobApplication?> actOnApplication(
'@
$insert = @'
  Future<bool> deleteJob(int tutorialId, int jobId) async {
    if (_state.isSubmitting) {
      return false;
    }

    _update(_state.copyWith(isSubmitting: true, clearError: true));
    try {
      await _repository.deleteJob(tutorialId, jobId);
      _update(
        _state.copyWith(
          centreJobs: _state.centreJobs
              .where((job) => job.id != jobId)
              .toList(growable: false),
          applicants: const [],
          isSubmitting: false,
          clearError: true,
        ),
      );
      return true;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return false;
    }
  }

  Future<JobApplication?> actOnApplication(
'@
Replace-Once $p $anchor $insert 'Flutter vacancy delete controller'

# ---------------------------------------------------------------------------
# Flutter: tutorial delete API -> repository -> controller
# ---------------------------------------------------------------------------

$p = 'educational_mobile/lib/features/tutorial_centres/data/services/tutorial_centre_api_service.dart'
$anchor = @'
  Future<TutorialMembership> join({
'@
$insert = @'
  Future<void> delete({
    required String bearerToken,
    required int tutorialId,
  }) async {
    await _client.delete(
      '/api/v1/tutorials/$tutorialId',
      bearerToken: bearerToken,
    );
  }

  Future<TutorialMembership> join({
'@
Replace-Once $p $anchor $insert 'Flutter tutorial delete API'

$p = 'educational_mobile/lib/features/tutorial_centres/data/repositories/tutorial_centre_repository.dart'
$anchor = @'
  Future<TutorialCentre> update(
    int tutorialId,
    Map<String, dynamic> attributes,
  );

'@
$insert = $anchor + '  Future<void> delete(int tutorialId);' + "`r`n`r`n"
Replace-Once $p $anchor $insert 'Flutter tutorial repository contract'
$anchor = @'
  @override
  Future<TutorialMembership> join(int tutorialId) async {
'@
$insert = @'
  @override
  Future<void> delete(int tutorialId) async {
    await _api.delete(
      bearerToken: await _requiredToken(),
      tutorialId: tutorialId,
    );
  }

  @override
  Future<TutorialMembership> join(int tutorialId) async {
'@
Replace-Once $p $anchor $insert 'Flutter tutorial repository implementation'

$p = 'educational_mobile/lib/features/tutorial_centres/state/tutorial_centre_controller.dart'
$anchor = @'
  Future<TutorialMembership?> joinCentre(int tutorialId) async {
'@
$insert = @'
  Future<bool> deleteCentre(int tutorialId) async {
    if (_state.isSubmitting) {
      return false;
    }

    _beginSubmission();
    try {
      await _repository.delete(tutorialId);
      await refreshAuthenticatedUser?.call();
      _update(
        _state.copyWith(
          isSubmitting: false,
          clearDetail: true,
          clearError: true,
        ),
      );
      return true;
    } on Object catch (error) {
      await _handleFailure(error);
      _update(_state.copyWith(isSubmitting: false));
      return false;
    }
  }

  Future<TutorialMembership?> joinCentre(int tutorialId) async {
'@
Replace-Once $p $anchor $insert 'Flutter tutorial delete controller'

# ---------------------------------------------------------------------------
# Flutter: owner centre screen delete menu and confirmation
# ---------------------------------------------------------------------------

$p = 'educational_mobile/lib/features/tutorial_centres/presentation/screens/tutorial_owner_centres_screen.dart'
$anchor = '                      trailing: const Icon(Icons.chevron_right),'
$insert = @'
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PopupMenuButton<String>(
                            tooltip: 'Centre actions',
                            onSelected: (value) {
                              if (value == 'delete') {
                                _deleteCentre(
                                  context,
                                  tutorial.id,
                                  tutorial.name,
                                );
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem<String>(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline,
                                      color: Theme.of(context).colorScheme.error,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    const Text('Delete centre'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
'@
Replace-Once $p $anchor $insert 'owner centre delete menu'

$anchor = @'
  Future<void> _createCentre(BuildContext context) async {
'@
$insert = @'
  Future<void> _deleteCentre(
    BuildContext context,
    int tutorialId,
    String tutorialName,
  ) async {
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete tutorial centre?'),
            content: Text(
              '$tutorialName will be removed from your active centres. '
              'Existing memberships, subscriptions, payments and employment '
              'records will be retained. A parent centre with branches cannot '
              'be deleted until those branches are moved or removed.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Delete centre'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed || !context.mounted) {
      return;
    }

    final controller = TutorialCentreScope.maybeOf(context);
    if (controller == null) {
      AuthScope.of(context).showNotice(
        'Tutorial centre management is unavailable.',
        type: AuthNoticeType.error,
      );
      return;
    }

    final bool deleted = await controller.deleteCentre(tutorialId);
    if (!context.mounted) {
      return;
    }

    if (deleted) {
      AuthScope.of(context).showNotice(
        '$tutorialName was deleted. Historical records were retained.',
        type: AuthNoticeType.success,
      );
    } else if (controller.state.errorMessage case final message?) {
      AuthScope.of(context).showNotice(
        message,
        type: AuthNoticeType.error,
      );
    }
  }

  Future<void> _createCentre(BuildContext context) async {
'@
Replace-Once $p $anchor $insert 'owner centre delete action'

# ---------------------------------------------------------------------------
# Flutter: vacancy delete button + confirmation + form layout improvements
# ---------------------------------------------------------------------------

$p = 'educational_mobile/lib/features/recruitment/presentation/screens/tutorial_hiring_screen.dart'
$anchor = @'
                  TextButton.icon(
                    onPressed: state.isSubmitting
                        ? null
                        : () => _editVacancy(
                            context,
                            controller,
                            tutorialId,
                            job: job,
                          ),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
'@
$insert = $anchor + @'
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    onPressed: state.isSubmitting
                        ? null
                        : () => _deleteVacancy(
                            context,
                            controller,
                            tutorialId,
                            job,
                          ),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
'@
Replace-Once $p $anchor $insert 'vacancy delete button'

$anchor = @'
  Future<void> _reviewApplication(
'@
$insert = @'
  Future<void> _deleteVacancy(
    BuildContext context,
    RecruitmentController controller,
    int tutorialId,
    JobVacancy job,
  ) async {
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete vacancy?'),
            content: Text(
              '“${job.title}” will be removed from active vacancies. '
              'Existing applications and recruitment history will be retained.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Delete vacancy'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed || !mounted || !context.mounted) {
      return;
    }

    final bool deleted = await controller.deleteJob(tutorialId, job.id);
    if (!mounted || !context.mounted) {
      return;
    }

    if (deleted) {
      if (_selectedJobId == job.id) {
        setState(() => _selectedJobId = null);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vacancy deleted.')),
      );
    } else if (controller.state.errorMessage case final message?) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _reviewApplication(
'@
Replace-Once $p $anchor $insert 'vacancy delete confirmation'

# Give the dialog a deliberate outer layout and constrained scroll area.
$anchor = @'
    return AlertDialog(
      title: Text(isEditing ? 'Edit vacancy' : 'Create vacancy'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Form(
'@
$insert = @'
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.lg,
      ),
      titlePadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      contentPadding: EdgeInsets.zero,
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      title: Text(isEditing ? 'Edit vacancy' : 'Create vacancy'),
      content: SizedBox(
        width: 520,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.70,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Form(
'@
Replace-Once $p $anchor $insert 'vacancy form padding'

# Add consistent vertical gaps between every form field using Flex.spacing.
$anchor = @'
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
'@
$insert = @'
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.md,
              children: [
'@
Replace-Once $p $anchor $insert 'vacancy form field spacing'

# Add section labels to make the long form easier to scan.
$anchor = @'
              children: [
                TextFormField(
                  controller: _titleController,
'@
$insert = @'
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Role details',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextFormField(
                  controller: _titleController,
'@
Replace-Once $p $anchor $insert 'vacancy form role section'
$anchor = @'
                TextFormField(
                  controller: _qualificationsController,
'@
$insert = @'
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Requirements and responsibilities',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextFormField(
                  controller: _qualificationsController,
'@
Replace-Once $p $anchor $insert 'vacancy form requirements section'
$anchor = @'
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _salaryMinController,
'@
$insert = @'
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Compensation and publishing',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _salaryMinController,
'@
Replace-Once $p $anchor $insert 'vacancy form compensation section'

# Validate the salary range when both values are supplied.
$anchor = @'
  void _submit() {
    if (_isReturning) {
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isReturning = true);
'@
$insert = @'
  void _submit() {
    if (_isReturning) {
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final int? minimum = int.tryParse(_salaryMinController.text.trim());
    final int? maximum = int.tryParse(_salaryMaxController.text.trim());
    if (minimum != null && maximum != null && maximum < minimum) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maximum salary cannot be lower than minimum salary.'),
        ),
      );
      return;
    }

    setState(() => _isReturning = true);
'@
Replace-Once $p $anchor $insert 'salary range validation'

# ---------------------------------------------------------------------------
# All transformations are prepared and validated before any file is written.
# Back up each existing file, then write the complete updated contents.
# ---------------------------------------------------------------------------

$backupRoot = Join-Path $RepositoryRoot '.axora-change-backups'
New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null

foreach ($relativePath in $changes.Keys) {
    $target = Join-Path $RepositoryRoot $relativePath
    $directory = Split-Path -Parent $target
    New-Item -ItemType Directory -Force -Path $directory | Out-Null

    if (Test-Path -LiteralPath $target) {
        $backup = Join-Path $backupRoot ($relativePath -replace '[\\/]', '__')
        Copy-Item -LiteralPath $target -Destination $backup -Force
    }

    [System.IO.File]::WriteAllText(
        $target,
        [string]$changes[$relativePath],
        [System.Text.UTF8Encoding]::new($false)
    )
}

Write-Host ''
Write-Host 'AXORA vacancy and tutorial-centre deletion changes were applied.' -ForegroundColor Green
Write-Host ("Updated/created files: {0}" -f $changes.Count)
Write-Host ("Backups: {0}" -f $backupRoot)
Write-Host ''
Write-Host 'Next: run Laravel migrations/tests and Flutter format/analyze/tests.'
