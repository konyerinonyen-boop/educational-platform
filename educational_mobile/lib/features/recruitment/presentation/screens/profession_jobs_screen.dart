import 'package:file_picker/file_picker.dart';
import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/job_application.dart';
import '../../data/models/job_vacancy.dart';
import '../../state/recruitment_controller.dart';
import '../../state/recruitment_scope.dart';
import '../../state/recruitment_state.dart';

class ProfessionJobsScreen extends StatefulWidget {
  const ProfessionJobsScreen({super.key});

  @override
  State<ProfessionJobsScreen> createState() => _ProfessionJobsScreenState();
}

class _ProfessionJobsScreenState extends State<ProfessionJobsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final RecruitmentController controller = RecruitmentScope.of(context);
        controller.loadJobs();
        controller.loadApplications();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final RecruitmentController controller = RecruitmentScope.of(context);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final RecruitmentState state = controller.state;
        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Career opportunities'),
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Find jobs'),
                  Tab(text: 'My applications'),
                ],
              ),
            ),
            body: AppResponsiveContent(
              maxWidth: 960,
              child: TabBarView(
                children: [
                  _jobDiscovery(context, controller, state),
                  _applications(context, controller, state.applications),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _jobDiscovery(
    BuildContext context,
    RecruitmentController controller,
    RecruitmentState state,
  ) {
    final ThemeData theme = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: controller.searchJobs,
            decoration: InputDecoration(
              hintText: 'Search role, subject or location',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Search vacancies',
                onPressed: () => controller.searchJobs(_searchController.text),
                icon: const Icon(Icons.arrow_forward),
              ),
            ),
          ),
        ),
        if (state.errorMessage case final message?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppErrorState(
              title: 'Vacancies could not be loaded',
              description: message,
              onRetry: () => controller.searchJobs(_searchController.text),
            ),
          ),
        Expanded(
          child: state.isLoadingJobs && state.jobs.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : state.jobs.isEmpty
              ? const AppEmptyState(
                  title: 'No matching vacancies yet',
                  description: 'Try a different search or check back as tutorial centres publish new opportunities.',
                  icon: Icons.work_outline,
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: state.jobs.length + (state.hasMoreJobs ? 1 : 0),
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    if (index == state.jobs.length) {
                      return Center(
                        child: TextButton(
                          onPressed: state.isLoadingJobs
                              ? null
                              : () => controller.loadJobs(
                                  search: _searchController.text,
                                  loadMore: true,
                                ),
                          child: const Text('Load more vacancies'),
                        ),
                      );
                    }
                    return _jobCard(context, controller, state.jobs[index]);
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Text(
            'Vacancies shown are published by tutorial centres. Applying does not create student membership.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _jobCard(
    BuildContext context,
    RecruitmentController controller,
    JobVacancy job,
  ) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      onTap: () => _showJobDetails(context, controller, job),
      showShadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(job.title, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            [job.tutorialName, job.location, _label(job.employmentType)]
                .whereType<String>()
                .where((value) => value.isNotEmpty)
                .join(' · '),
            style: theme.textTheme.bodySmall,
          ),
          if (job.profession != null) ...[
            const SizedBox(height: AppSpacing.xs),
            AppStatusBadge(label: job.profession!, tone: AppStatusTone.info),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            _truncate(job.description, 170),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label: 'View and apply',
              icon: Icons.arrow_forward,
              variant: AppButtonVariant.outlined,
              onPressed: () => _showJobDetails(context, controller, job),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showJobDetails(
    BuildContext context,
    RecruitmentController controller,
    JobVacancy job,
  ) async {
    final TextEditingController coverLetter = TextEditingController();
    PlatformFile? selectedCv;
    final bool? applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            MediaQuery.viewInsetsOf(sheetContext).bottom + AppSpacing.lg,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                job.title,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${job.tutorialName ?? 'Tutorial centre'} · ${job.location ?? 'Location not specified'}',
              ),
              const SizedBox(height: AppSpacing.md),
              Text(job.description),
              if (job.responsibilities?.isNotEmpty ?? false) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Responsibilities',
                  style: Theme.of(sheetContext).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(job.responsibilities!),
              ],
              if (job.qualifications.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Required qualifications',
                  style: Theme.of(sheetContext).textTheme.titleSmall,
                ),
                for (final qualification in job.qualifications)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.check_circle_outline, size: 18),
                    title: Text(qualification),
                  ),
              ],
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: coverLetter,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Cover note (optional)',
                  hintText: 'Tell the centre why you are a good fit.',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: controller.state.isSubmitting
                    ? null
                    : () async {
                        final PlatformFile? file = await FilePicker.pickFile(
                          type: FileType.custom,
                          allowedExtensions: const ['pdf', 'doc', 'docx'],
                        );
                        if (file == null || !sheetContext.mounted) {
                          return;
                        }
                        final int? size = await file.length();
                        if (!sheetContext.mounted) {
                          return;
                        }
                        if (size == null || size > 5 * 1024 * 1024) {
                          ScaffoldMessenger.of(sheetContext).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Choose a CV file no larger than 5 MB.',
                              ),
                            ),
                          );
                          return;
                        }
                        setSheetState(() => selectedCv = file);
                      },
                icon: const Icon(Icons.attach_file),
                label: Text(selectedCv?.name ?? 'Attach CV (optional)'),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Submit application',
                icon: Icons.send_outlined,
                isLoading: controller.state.isSubmitting,
                onPressed: controller.state.isSubmitting
                    ? null
                    : () async {
                        final result = await controller.apply(
                          job.id,
                          coverLetter: coverLetter.text.trim().isEmpty
                              ? null
                              : coverLetter.text.trim(),
                          cvFileName: selectedCv?.name,
                          cvBytes: selectedCv == null
                              ? null
                              : await selectedCv!.readAsBytes(),
                        );
                        if (result != null && sheetContext.mounted) {
                          Navigator.of(sheetContext).pop(true);
                        }
                      },
                expand: true,
              ),
            ],
          ),
        ),
      ),
    );
    coverLetter.dispose();

    if (applied == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your application has been submitted.')),
      );
    }
  }

  Widget _applications(
    BuildContext context,
    RecruitmentController controller,
    List<JobApplication> applications,
  ) {
    final state = controller.state;
    if (state.isLoadingApplications && applications.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (applications.isEmpty) {
      return AppEmptyState(
        title: 'No applications yet',
        description: 'When you apply for a vacancy, its review and interview status will appear here.',
        icon: Icons.assignment_outlined,
        action: AppButton(
          label: 'Browse vacancies',
          icon: Icons.search,
          onPressed: () => DefaultTabController.of(context).animateTo(0),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: applications.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final JobApplication application = applications[index];
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                application.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(application.tutorialName ?? 'Tutorial centre'),
              const SizedBox(height: AppSpacing.sm),
              AppStatusBadge(
                label: _label(application.status),
                tone: _statusTone(application.status),
              ),
              if (application.interviewAt case final interviewAt?) ...[
                const SizedBox(height: AppSpacing.sm),
                Text('Interview: ${interviewAt.toLocal()}'),
              ],
              if (![
                'withdrawn',
                'rejected',
                'hired',
              ].contains(application.status)) ...[
                const SizedBox(height: AppSpacing.sm),
                TextButton.icon(
                  onPressed: state.isSubmitting
                      ? null
                      : () => controller.withdraw(application.id),
                  icon: const Icon(Icons.undo),
                  label: const Text('Withdraw application'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  static String _label(String value) => value
      .split('_')
      .map(
        (part) => part.isEmpty
            ? part
            : '${part[0].toUpperCase()}${part.substring(1)}',
      )
      .join(' ');

  static String _truncate(String value, int maxLength) =>
      value.length <= maxLength
      ? value
      : '${value.substring(0, maxLength).trim()}…';

  static AppStatusTone _statusTone(String status) => switch (status) {
    'hired' => AppStatusTone.success,
    'offered' || 'shortlisted' || 'interview_scheduled' => AppStatusTone.info,
    'rejected' || 'withdrawn' => AppStatusTone.error,
    _ => AppStatusTone.warning,
  };
}
