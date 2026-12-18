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
    final formKey = GlobalKey<FormState>();
    final title = TextEditingController(text: job?.title);
    final description = TextEditingController(text: job?.description);
    final location = TextEditingController(text: job?.location);
    final qualifications = TextEditingController(
      text: job?.qualifications.join('\n'),
    );
    final responsibilities = TextEditingController(text: job?.responsibilities);
    final salaryMin = TextEditingController(text: job?.salaryMin?.toString());
    final salaryMax = TextEditingController(text: job?.salaryMax?.toString());
    String employmentType = job?.employmentType ?? 'full_time';
    String workArrangement = job?.workArrangement ?? 'onsite';
    String status = job?.status ?? 'published';

    final Map<String, dynamic>?
    attributes = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(job == null ? 'Create vacancy' : 'Edit vacancy'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: title,
                      decoration: const InputDecoration(labelText: 'Job title'),
                      validator: _requiredField,
                    ),
                    TextFormField(
                      controller: description,
                      minLines: 3,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        alignLabelWithHint: true,
                      ),
                      validator: _requiredField,
                    ),
                    TextFormField(
                      controller: location,
                      decoration: const InputDecoration(labelText: 'Location'),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: employmentType,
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
                          setDialogState(() => employmentType = value);
                        }
                      },
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: workArrangement,
                      decoration: const InputDecoration(
                        labelText: 'Work arrangement',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'onsite',
                          child: Text('On-site'),
                        ),
                        DropdownMenuItem(
                          value: 'hybrid',
                          child: Text('Hybrid'),
                        ),
                        DropdownMenuItem(
                          value: 'remote',
                          child: Text('Remote'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => workArrangement = value);
                        }
                      },
                    ),
                    TextFormField(
                      controller: qualifications,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Required qualifications',
                        hintText: 'One item per line',
                      ),
                    ),
                    TextFormField(
                      controller: responsibilities,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Responsibilities',
                        alignLabelWithHint: true,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: salaryMin,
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
                            controller: salaryMax,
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
                      initialValue: status,
                      decoration: const InputDecoration(
                        labelText: 'Vacancy status',
                      ),
                      items: const [
                        DropdownMenuItem(value: 'draft', child: Text('Draft')),
                        DropdownMenuItem(
                          value: 'published',
                          child: Text('Published'),
                        ),
                        DropdownMenuItem(
                          value: 'paused',
                          child: Text('Paused'),
                        ),
                        DropdownMenuItem(
                          value: 'closed',
                          child: Text('Closed'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => status = value);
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
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) {
                  return;
                }
                Navigator.pop(dialogContext, {
                  'title': title.text.trim(),
                  'description': description.text.trim(),
                  'location': _nullableText(location.text),
                  'employment_type': employmentType,
                  'work_arrangement': workArrangement,
                  'required_qualifications': qualifications.text
                      .split(RegExp(r'[\n,]'))
                      .map((item) => item.trim())
                      .where((item) => item.isNotEmpty)
                      .toList(growable: false),
                  'responsibilities': _nullableText(responsibilities.text),
                  'salary_min': int.tryParse(salaryMin.text.trim()),
                  'salary_max': int.tryParse(salaryMax.text.trim()),
                  'currency': 'NGN',
                  'status': status,
                });
              },
              child: Text(job == null ? 'Create' : 'Save'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    description.dispose();
    location.dispose();
    qualifications.dispose();
    responsibilities.dispose();
    salaryMin.dispose();
    salaryMax.dispose();

    if (attributes == null) {
      return;
    }
    final JobVacancy? result = job == null
        ? await controller.createJob(tutorialId, attributes)
        : await controller.updateJob(tutorialId, job.id, attributes);
    if (result != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(job == null ? 'Vacancy created.' : 'Vacancy updated.'),
        ),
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
    if (updated != null) {
      await controller.loadApplicants(tutorialId, job.id);
    }
  }

  Future<int?> _askForSalary(BuildContext context) async {
    final TextEditingController salary = TextEditingController();
    final int? result = await showDialog<int>(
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
    salary.dispose();
    return result;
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

  static String? _requiredField(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  static String? _optionalInteger(String? value) {
    if (value == null || value.trim().isEmpty || int.tryParse(value) != null) {
      return null;
    }
    return 'Enter a whole number.';
  }

  static String? _nullableText(String value) =>
      value.trim().isEmpty ? null : value.trim();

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
