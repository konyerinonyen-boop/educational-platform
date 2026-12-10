import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/account_type.dart';
import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';

class GoogleOnboardingScreen extends StatefulWidget {
  const GoogleOnboardingScreen({super.key});

  @override
  State<GoogleOnboardingScreen> createState() => _GoogleOnboardingScreenState();
}

class _GoogleOnboardingScreenState extends State<GoogleOnboardingScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _schoolName = TextEditingController();
  final TextEditingController _educationLevel = TextEditingController();
  final TextEditingController _bio = TextEditingController();
  final TextEditingController _qualification = TextEditingController();
  final TextEditingController _yearsExperience = TextEditingController();
  final TextEditingController _subjects = TextEditingController();
  final TextEditingController _tutorialName = TextEditingController();
  AccountType _accountType = AccountType.student;

  @override
  void dispose() {
    for (final TextEditingController controller in [
      _schoolName,
      _educationLevel,
      _bio,
      _qualification,
      _yearsExperience,
      _subjects,
      _tutorialName,
    ]) {
      controller.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);
    final AuthState state = auth.state;
    final ThemeData theme = Theme.of(context);

    return AuthPageScaffold(
      title: 'Complete your account',
      showBackButton: false,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'How will you use EduPlatform?',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Choose a capability to finish setting up your Google account. You can only select roles supported by the platform.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.lg),
            for (final AccountType type in AccountType.values) ...[
              AppCard(
                onTap: state.isLoading
                    ? null
                    : () => setState(() => _accountType = type),
                child: Row(
                  children: [
                    Icon(
                      _accountType == type
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        type.label,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
              ),
              if (type != AccountType.values.last)
                const SizedBox(height: AppSpacing.sm),
            ],
            if (state.fieldErrors['account_type']?.firstOrNull
                case final error?)
              _fieldError(context, error),
            if (_accountType == AccountType.student) ...[
              const SizedBox(height: AppSpacing.lg),
              _field('School name (optional)', _schoolName, 'school_name'),
              const SizedBox(height: AppSpacing.md),
              _field(
                'Education level (optional)',
                _educationLevel,
                'education_level',
              ),
            ],
            if (_accountType == AccountType.teacher) ...[
              const SizedBox(height: AppSpacing.lg),
              _field('Short bio (optional)', _bio, 'bio', maxLines: 3),
              const SizedBox(height: AppSpacing.md),
              _field(
                'Qualification (optional)',
                _qualification,
                'qualification',
              ),
              const SizedBox(height: AppSpacing.md),
              _field(
                'Years of experience (optional)',
                _yearsExperience,
                'years_experience',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: AppSpacing.md),
              _field('Subjects (comma separated)', _subjects, 'subjects'),
            ],
            if (_accountType == AccountType.tutorialOwner) ...[
              const SizedBox(height: AppSpacing.lg),
              _field(
                'Tutorial centre name',
                _tutorialName,
                'tutorial_name',
                required: true,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              label: 'Complete account setup',
              expand: true,
              isLoading: state.isLoading,
              onPressed: state.isLoading ? null : () => _submit(auth),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller,
    String errorKey, {
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    final AuthState state = AuthScope.of(context).state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          label: label,
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          enabled: !state.isLoading,
          validator: (String? value) =>
              required && (value == null || value.trim().isEmpty)
              ? '$label is required.'
              : null,
        ),
        if (state.fieldErrors[errorKey]?.firstOrNull case final error?)
          _fieldError(context, error),
      ],
    );
  }

  Widget _fieldError(BuildContext context, String message) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.error),
      ),
    );
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final Map<String, dynamic> attributes = {
      'account_type': _accountType.apiValue,
      if (_accountType == AccountType.student) ...{
        if (_schoolName.text.trim().isNotEmpty)
          'school_name': _schoolName.text.trim(),
        if (_educationLevel.text.trim().isNotEmpty)
          'education_level': _educationLevel.text.trim(),
      },
      if (_accountType == AccountType.teacher) ...{
        if (_bio.text.trim().isNotEmpty) 'bio': _bio.text.trim(),
        if (_qualification.text.trim().isNotEmpty)
          'qualification': _qualification.text.trim(),
        if (_yearsExperience.text.trim().isNotEmpty)
          'years_experience': int.tryParse(_yearsExperience.text.trim()),
        if (_subjects.text.trim().isNotEmpty)
          'subjects': _subjects.text
              .split(',')
              .map((String subject) => subject.trim())
              .where((String subject) => subject.isNotEmpty)
              .toSet()
              .toList(),
      },
      if (_accountType == AccountType.tutorialOwner)
        'tutorial_name': _tutorialName.text.trim(),
    };

    await auth.completeOnboarding(attributes);
  }
}
