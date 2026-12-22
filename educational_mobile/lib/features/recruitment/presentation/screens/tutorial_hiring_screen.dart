import 'package:file_picker/file_picker.dart';
import 'package:educational_mobile/design_system/design_system.dart';
import 'package:educational_mobile/features/auth/data/models/auth_user.dart';
import 'package:educational_mobile/features/auth/state/auth_scope.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/job_application.dart';
import '../../data/models/job_vacancy.dart';
import '../../state/recruitment_controller.dart';
import '../../state/recruitment_scope.dart';

class TutorialHiringScreen extends StatefulWidget {
  const TutorialHiringScreen({super.key});

  @override
  State<TutorialHiringScreen> createState() => _TutorialHiringScreenState();
}

class _TutorialHiringScreenState extends State<TutorialHiringScreen> {
  int? _tutorialId;
  int? _selectedJobId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final AuthUser? user = AuthScope.of(context).state.user;

    if (_tutorialId == null && user?.ownedTutorials.isNotEmpty == true) {
      _tutorialId = user!.ownedTutorials.first.id;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tutorialId != null) {
          RecruitmentScope.of(context).loadCentreJobs(_tutorialId!);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthUser? user = AuthScope.of(context).state.user;

    if (user == null || !user.roles.contains('tutorial_owner')) {
      return const Scaffold(
        body: AppErrorState(
          title: 'Owner access required',
          description: 'Only tutorial owners can manage recruitment.',
        ),
      );
    }

    if (user.ownedTutorials.isEmpty) {
      return const Scaffold(
        body: AppEmptyState(
          title: 'Create a tutorial centre first',
          description: 'Vacancies and applications are managed for a specific tutorial centre.',
          icon: Icons.apartment_outlined,
        ),
      );
    }

    final RecruitmentController? controller = RecruitmentScope.maybeOf(context);

    if (controller == null) {
      return const Scaffold(
        body: AppErrorState(
          title: 'Hiring tools unavailable',
          description: 'The recruitment service is not configured.',
        ),
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final state = controller.state;
        final int tutorialId = _tutorialId ?? user.ownedTutorials.first.id;

        final JobVacancy? selectedJob = state.centreJobs
            .where((job) => job.id == _selectedJobId)
            .firstOrNull;

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Hiring'),
              actions: [
                IconButton(
                  tooltip: 'Create vacancy',
                  onPressed: state.isSubmitting
                      ? null
                      : () => _editVacancy(context, controller, tutorialId),
                  icon: const Icon(Icons.add),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Vacancies'),
                  Tab(text: 'Applicants'),
                ],
              ),
            ),
            body: AppResponsiveContent(
              maxWidth: 960,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.xs,
                    ),
                    child: DropdownButtonFormField<int>(
                      initialValue: tutorialId,
                      decoration: const InputDecoration(
                        labelText: 'Tutorial centre',
                        prefixIcon: Icon(Icons.apartment_outlined),
                      ),
                      items: user.ownedTutorials
                          .map(
                            (tutorial) => DropdownMenuItem(
                              value: tutorial.id,
                              child: Text(tutorial.name),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (id) {
                        if (id == null || id == _tutorialId) {
                          return;
                        }

                        setState(() {
                          _tutorialId = id;
                          _selectedJobId = null;
                        });

                        controller.loadCentreJobs(id);
                      },
                    ),
                  ),
                  if (state.errorMessage case final message?)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: AppErrorState(
                        title: 'Recruitment request failed',
                        description: message,
                        onRetry: () => controller.loadCentreJobs(tutorialId),
                      ),
                    ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _vacancies(context, controller, tutorialId),
                        _applicants(
                          context,
                          controller,
                          tutorialId,
                          selectedJob,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _vacancies(
    BuildContext context,
    RecruitmentController controller,
    int tutorialId,
  ) {
    final state = controller.state;

    if (state.isLoadingCentreJobs && state.centreJobs.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.centreJobs.isEmpty) {
      return AppEmptyState(
        title: 'No vacancies yet',
        description:
            'Create a vacancy for this centre to begin receiving applications.',
        icon: Icons.work_outline,
        action: AppButton(
          label: 'Create vacancy',
          icon: Icons.add,
          onPressed: () => _editVacancy(context, controller, tutorialId),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: state.centreJobs.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final JobVacancy job = state.centreJobs[index];

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '${_label(job.employmentType)} · ${_label(job.workArrangement)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  AppStatusBadge(
                    label: _label(job.status),
                    tone: _vacancyTone(job.status),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${job.applicationCount ?? 0} applications',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _selectedJobId = job.id);
                      controller.loadApplicants(tutorialId, job.id);
                      DefaultTabController.of(context).animateTo(1);
                    },
                    icon: const Icon(Icons.people_outline),
                    label: const Text('View applicants'),
                  ),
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
                  ),                  TextButton.icon(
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
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _applicants(
    BuildContext context,
    RecruitmentController controller,
    int tutorialId,
    JobVacancy? selectedJob,
  ) {
    final state = controller.state;

    if (selectedJob == null) {
      return const AppEmptyState(
        title: 'Choose a vacancy',
        description: 'Select a vacancy to review its applications.',
        icon: Icons.assignment_outlined,
      );
    }

    if (state.isLoadingApplicants && state.applicants.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.applicants.isEmpty) {
      return const AppEmptyState(
        title: 'No applications yet',
        description: 'Applications for this vacancy will appear here.',
        icon: Icons.people_outline,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: state.applicants.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final JobApplication application = state.applicants[index];

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                application.applicantName ?? 'Applicant',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (application.applicantEmail case final email?) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(email, style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: AppSpacing.sm),
              AppStatusBadge(
                label: _label(application.status),
                tone: _applicationTone(application.status),
              ),
              if (application.coverLetter case final coverLetter?
                  when coverLetter.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(coverLetter),
              ],
              if (application.interviewAt case final interviewAt?) ...[
                const SizedBox(height: AppSpacing.sm),
                Text('Interview: ${interviewAt.toLocal()}'),
              ],
              if (application.cvDownloadUrl != null) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: state.isSubmitting
                      ? null
                      : () => _downloadApplicantCv(
                          context,
                          controller,
                          application.id,
                        ),
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Download applicant CV'),
                ),
              ],
              if (application.status != 'hired' &&
                  application.status != 'rejected' &&
                  application.status != 'withdrawn') ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: _availableActions(application.status)
                      .map(
                        (action) => OutlinedButton(
                          onPressed: state.isSubmitting
                              ? null
                              : () => _reviewApplication(
                                  context,
                                  controller,
                                  tutorialId,
                                  selectedJob,
                                  application,
                                  action,
                                ),
                          child: Text(_label(action)),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _downloadApplicantCv(
    BuildContext context,
    RecruitmentController controller,
    int applicationId,
  ) async {
    final file = await controller.downloadApplicationCv(applicationId);

    if (file == null || !context.mounted) {
      final String? message = controller.state.errorMessage;

      if (context.mounted && message != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }

      return;
    }

    try {
      await FilePicker.saveFile(
        fileName: file.fileName,
        bytes: file.bytes,
        mimeType: file.mimeType,
      );
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The applicant CV could not be saved.')),
        );
      }
    }
  }

  Future<void> _editVacancy(
    BuildContext context,
    RecruitmentController controller,
    int tutorialId, {
    JobVacancy? job,
  }) async {
    // The dialog now owns its controllers. They are disposed by the
    // dialog's State.dispose(), after its closing animation completes.
    final Map<String, dynamic>? attributes =
        await showDialog<Map<String, dynamic>>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _VacancyFormDialog(job: job),
        );

    if (attributes == null || !mounted || !context.mounted) {
      return;
    }

    final JobVacancy? result = job == null
        ? await controller.createJob(tutorialId, attributes)
        : await controller.updateJob(tutorialId, job.id, attributes);

    if (result != null && mounted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(job == null ? 'Vacancy created.' : 'Vacancy updated.'),
        ),
      );
    } else if (result == null && mounted && context.mounted) {
      final String? message = controller.state.errorMessage;

      if (message != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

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
              'â€œ${job.title}â€ will be removed from active vacancies. '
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
    BuildContext context,
    RecruitmentController controller,
    int tutorialId,
    JobVacancy job,
    JobApplication application,
    String action,
  ) async {
    final Map<String, dynamic> attributes = {'action': action};

    if (action == 'reject') {
      final bool confirmed =
          await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Reject this application?'),
              content: const Text(
                'The applicant will be notified that their application was not selected.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Keep application'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Reject application'),
                ),
              ],
            ),
          ) ??
          false;

      if (!confirmed || !mounted || !context.mounted) {
        return;
      }
    }

    if (action == 'offer') {
      final int? salary = await _askForSalary(context);

      if (salary == null || !mounted || !context.mounted) {
        return;
      }

      attributes['offer_salary'] = salary;
    } else if (action == 'interview') {
      final DateTime? scheduledAt = await _askForInterviewTime(context);

      if (scheduledAt == null || !mounted || !context.mounted) {
        return;
      }

      attributes['scheduled_at'] = scheduledAt.toUtc().toIso8601String();
      attributes['interview_mode'] = 'online';
    } else if (action == 'hire') {
      attributes['employment_role'] = job.title;
    }

    final JobApplication? updated = await controller.actOnApplication(
      tutorialId,
      application.id,
      attributes,
    );

    if (updated != null && mounted && context.mounted) {
      await controller.loadApplicants(tutorialId, job.id);
    }
  }

  Future<int?> _askForSalary(BuildContext context) async {
    final TextEditingController salary = TextEditingController();

    try {
      return await showDialog<int>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Offer salary'),
          content: TextField(
            controller: salary,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Amount in NGN',
              prefixText: '₦ ',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final int? amount = int.tryParse(salary.text.trim());

                if (amount != null && amount >= 0) {
                  Navigator.pop(dialogContext, amount);
                }
              },
              child: const Text('Continue'),
            ),
          ],
        ),
      );
    } finally {
      // The dialog's TextField may still be mounted during the
      // reverse transition, so disposal is handled separately below.
      // This controller is only used by this dialog.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        salary.dispose();
      });
    }
  }

  Future<DateTime?> _askForInterviewTime(BuildContext context) async {
    final DateTime now = DateTime.now();

    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );

    if (date == null || !mounted || !context.mounted) {
      return null;
    }

    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );

    if (time == null || !mounted || !context.mounted) {
      return null;
    }

    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  static List<String> _availableActions(String status) => switch (status) {
    'submitted' => ['shortlist', 'interview', 'reject'],
    'shortlisted' || 'interview_scheduled' => ['interview', 'offer', 'reject'],
    'offered' => ['hire'],
    _ => const [],
  };

  static String _label(String value) => value
      .split('_')
      .map(
        (part) => part.isEmpty
            ? part
            : '${part[0].toUpperCase()}${part.substring(1)}',
      )
      .join(' ');

  static AppStatusTone _vacancyTone(String status) => switch (status) {
    'published' => AppStatusTone.success,
    'paused' => AppStatusTone.warning,
    'closed' => AppStatusTone.neutral,
    _ => AppStatusTone.info,
  };

  static AppStatusTone _applicationTone(String status) => switch (status) {
    'hired' => AppStatusTone.success,
    'offered' || 'shortlisted' || 'interview_scheduled' => AppStatusTone.info,
    'rejected' || 'withdrawn' => AppStatusTone.error,
    _ => AppStatusTone.warning,
  };
}

/// Owns all form controllers for creating and editing vacancies.
///
/// Flutter disposes this State only after the dialog has been removed
/// from the widget tree, preventing the controller lifecycle assertion.
class _VacancyFormDialog extends StatefulWidget {
  const _VacancyFormDialog({this.job});

  final JobVacancy? job;

  @override
  State<_VacancyFormDialog> createState() => _VacancyFormDialogState();
}

class _VacancyFormDialogState extends State<_VacancyFormDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _locationController;
  late final TextEditingController _qualificationsController;
  late final TextEditingController _responsibilitiesController;
  late final TextEditingController _salaryMinController;
  late final TextEditingController _salaryMaxController;

  late String _employmentType;
  late String _workArrangement;
  late String _status;

  bool _isReturning = false;

  @override
  void initState() {
    super.initState();

    final JobVacancy? job = widget.job;

    _titleController = TextEditingController(text: job?.title ?? '');
    _descriptionController = TextEditingController(
      text: job?.description ?? '',
    );
    _locationController = TextEditingController(text: job?.location ?? '');
    _qualificationsController = TextEditingController(
      text: job?.qualifications.join('\n') ?? '',
    );
    _responsibilitiesController = TextEditingController(
      text: job?.responsibilities ?? '',
    );
    _salaryMinController = TextEditingController(
      text: job?.salaryMin?.toString() ?? '',
    );
    _salaryMaxController = TextEditingController(
      text: job?.salaryMax?.toString() ?? '',
    );

    _employmentType = job?.employmentType ?? 'full_time';
    _workArrangement = job?.workArrangement ?? 'onsite';
    _status = job?.status ?? 'published';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _qualificationsController.dispose();
    _responsibilitiesController.dispose();
    _salaryMinController.dispose();
    _salaryMaxController.dispose();

    super.dispose();
  }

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

    Navigator.of(context).pop<Map<String, dynamic>>({
      'title': _titleController.text.trim(),
      'description': _descriptionController.text.trim(),
      'location': _nullableText(_locationController.text),
      'employment_type': _employmentType,
      'work_arrangement': _workArrangement,
      'required_qualifications': _qualificationsController.text
          .split(RegExp(r'[\n,]'))
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false),
      'responsibilities': _nullableText(_responsibilitiesController.text),
      'salary_min': int.tryParse(_salaryMinController.text.trim()),
      'salary_max': int.tryParse(_salaryMaxController.text.trim()),
      'currency': 'NGN',
      'status': _status,
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isEditing = widget.job != null;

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
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.md,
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
                  decoration: const InputDecoration(labelText: 'Job title'),
                  validator: _requiredField,
                  textCapitalization: TextCapitalization.sentences,
                ),
                TextFormField(
                  controller: _descriptionController,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    alignLabelWithHint: true,
                  ),
                  validator: _requiredField,
                ),
                TextFormField(
                  controller: _locationController,
                  decoration: const InputDecoration(labelText: 'Location'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _employmentType,
                  decoration: const InputDecoration(
                    labelText: 'Employment type',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'full_time',
                      child: Text('Full time'),
                    ),
                    DropdownMenuItem(
                      value: 'part_time',
                      child: Text('Part time'),
                    ),
                    DropdownMenuItem(
                      value: 'contract',
                      child: Text('Contract'),
                    ),
                    DropdownMenuItem(
                      value: 'internship',
                      child: Text('Internship'),
                    ),
                    DropdownMenuItem(
                      value: 'temporary',
                      child: Text('Temporary'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _employmentType = value);
                    }
                  },
                ),
                DropdownButtonFormField<String>(
                  initialValue: _workArrangement,
                  decoration: const InputDecoration(
                    labelText: 'Work arrangement',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'onsite', child: Text('On-site')),
                    DropdownMenuItem(value: 'hybrid', child: Text('Hybrid')),
                    DropdownMenuItem(value: 'remote', child: Text('Remote')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _workArrangement = value);
                    }
                  },
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Requirements and responsibilities',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextFormField(
                  controller: _qualificationsController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Required qualifications',
                    hintText: 'One item per line',
                  ),
                ),
                TextFormField(
                  controller: _responsibilitiesController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Responsibilities',
                    alignLabelWithHint: true,
                  ),
                ),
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
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Minimum salary (NGN)',
                        ),
                        validator: _optionalInteger,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TextFormField(
                        controller: _salaryMaxController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Maximum salary (NGN)',
                        ),
                        validator: _optionalInteger,
                      ),
                    ),
                  ],
                ),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(
                    labelText: 'Vacancy status',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'draft', child: Text('Draft')),
                    DropdownMenuItem(
                      value: 'published',
                      child: Text('Published'),
                    ),
                    DropdownMenuItem(value: 'paused', child: Text('Paused')),
                    DropdownMenuItem(value: 'closed', child: Text('Closed')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _status = value);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isReturning ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isReturning ? null : _submit,
          child: Text(isEditing ? 'Save' : 'Create'),
        ),
      ],
    );
  }

  static String? _requiredField(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  static String? _optionalInteger(String? value) {
    if (value == null ||
        value.trim().isEmpty ||
        int.tryParse(value.trim()) != null) {
      return null;
    }

    return 'Enter a whole number.';
  }

  static String? _nullableText(String value) =>
      value.trim().isEmpty ? null : value.trim();
}
