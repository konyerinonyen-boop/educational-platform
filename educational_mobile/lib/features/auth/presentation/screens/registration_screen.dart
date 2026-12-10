import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/account_type.dart';
import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({required this.accountType, super.key});

  final AccountType accountType;

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _firstName = TextEditingController();
  final TextEditingController _lastName = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _passwordConfirmation =
      TextEditingController();

  final TextEditingController _schoolName = TextEditingController();
  final TextEditingController _educationLevel = TextEditingController();
  final TextEditingController _bio = TextEditingController();
  final TextEditingController _qualification = TextEditingController();
  final TextEditingController _yearsExperience = TextEditingController();
  final TextEditingController _subjects = TextEditingController();
  final TextEditingController _tutorialName = TextEditingController();

  DateTime? _dateOfBirth;

  @override
  void dispose() {
    for (final TextEditingController controller in [
      _firstName,
      _lastName,
      _email,
      _phone,
      _password,
      _passwordConfirmation,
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
      title: '${widget.accountType.label} registration',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Create your ${widget.accountType.label.toLowerCase()} account',
              style: theme.textTheme.headlineSmall,
            ),

            const SizedBox(height: AppSpacing.sm),

            Text(
              'Enter your details below. Your account type is validated and assigned by the platform.',
              style: theme.textTheme.bodyLarge,
            ),

            const SizedBox(height: AppSpacing.xl),

            _field(
              label: 'First name',
              controller: _firstName,
              errorKey: 'first_name',
              required: true,
            ),

            const SizedBox(height: AppSpacing.md),

            _field(
              label: 'Last name',
              controller: _lastName,
              errorKey: 'last_name',
              required: true,
            ),

            const SizedBox(height: AppSpacing.md),

            _field(
              label: 'Email address',
              controller: _email,
              errorKey: 'email',
              keyboardType: TextInputType.emailAddress,
              required: true,
              prefixIcon: Icons.alternate_email,
            ),

            const SizedBox(height: AppSpacing.md),

            _field(
              label: 'Phone number (optional)',
              controller: _phone,
              errorKey: 'phone',
              keyboardType: TextInputType.phone,
              prefixIcon: Icons.phone_outlined,
            ),

            if (widget.accountType == AccountType.student) ...[
              const SizedBox(height: AppSpacing.lg),

              _sectionTitle(context, 'Study profile'),

              const SizedBox(height: AppSpacing.md),

              OutlinedButton.icon(
                onPressed: state.isLoading ? null : _selectDateOfBirth,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  _dateOfBirth == null
                      ? 'Date of birth (optional)'
                      : 'Date of birth · ${_formatDate(_dateOfBirth!)}',
                ),
              ),

              if (state.fieldErrors['date_of_birth'] case final errors?)
                _fieldError(context, errors.first),

              const SizedBox(height: AppSpacing.md),

              _field(
                label: 'School name (optional)',
                controller: _schoolName,
                errorKey: 'school_name',
              ),

              const SizedBox(height: AppSpacing.md),

              _field(
                label: 'Education level (optional)',
                controller: _educationLevel,
                errorKey: 'education_level',
              ),
            ],

            if (widget.accountType == AccountType.teacher) ...[
              const SizedBox(height: AppSpacing.lg),

              _sectionTitle(context, 'Teaching profile'),

              const SizedBox(height: AppSpacing.md),

              _field(
                label: 'Short bio (optional)',
                controller: _bio,
                errorKey: 'bio',
                maxLines: 4,
              ),

              const SizedBox(height: AppSpacing.md),

              _field(
                label: 'Qualification (optional)',
                controller: _qualification,
                errorKey: 'qualification',
              ),

              const SizedBox(height: AppSpacing.md),

              _field(
                label: 'Years of experience (optional)',
                controller: _yearsExperience,
                errorKey: 'years_experience',
                keyboardType: TextInputType.number,
                validator: _validateYearsExperience,
              ),

              const SizedBox(height: AppSpacing.md),

              _field(
                label: 'Subjects (comma separated)',
                hint: 'Mathematics, Physics',
                controller: _subjects,
                errorKey: 'subjects',
              ),
            ],

            if (widget.accountType == AccountType.tutorialOwner) ...[
              const SizedBox(height: AppSpacing.lg),

              _sectionTitle(context, 'Tutorial centre'),

              const SizedBox(height: AppSpacing.md),

              _field(
                label: 'Tutorial centre name',
                controller: _tutorialName,
                errorKey: 'tutorial_name',
                required: true,
                prefixIcon: Icons.apartment_outlined,
              ),
            ],

            const SizedBox(height: AppSpacing.xl),

            _field(
              label: 'Password',
              controller: _password,
              errorKey: 'password',
              required: true,
              isPassword: true,
              validator: _validatePassword,
            ),

            const SizedBox(height: AppSpacing.md),

            AppTextField(
              label: 'Confirm password',
              controller: _passwordConfirmation,
              isPassword: true,
              enabled: !state.isLoading,
              validator: (value) {
                if (value != _password.text) {
                  return 'Passwords do not match.';
                }

                return null;
              },
            ),

            if (state.fieldErrors['password_confirmation']?.firstOrNull
                case final error?)
              _fieldError(context, error),

            const SizedBox(height: AppSpacing.xl),

            AppButton(
              label: 'Create account',
              icon: Icons.arrow_forward,
              expand: true,
              isLoading: state.isLoading,
              onPressed: state.isLoading ? null : () => _submit(auth),
            ),

            const SizedBox(height: AppSpacing.md),

            Text(
              'By continuing, you agree to use your own details. Account permissions are assigned by the server.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String errorKey,
    String? hint,
    TextInputType? keyboardType,
    IconData? prefixIcon,
    bool required = false,
    bool isPassword = false,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    final AuthState state = AuthScope.of(context).state;
    final String? serverError = state.fieldErrors[errorKey]?.firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          label: label,
          hint: hint,
          controller: controller,
          keyboardType: keyboardType,
          prefixIcon: prefixIcon,
          isPassword: isPassword,
          maxLines: maxLines,
          enabled: !state.isLoading,
          validator: (value) {
            if (required && (value == null || value.trim().isEmpty)) {
              return '$label is required.';
            }

            if (errorKey == 'email' &&
                value != null &&
                !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                    .hasMatch(value.trim())) {
              return 'Enter a valid email address.';
            }

            return validator?.call(value);
          },
        ),

        if (serverError != null)
          _fieldError(context, serverError),
      ],
    );
  }

  String? _validatePassword(String? value) {
    if (value == null || value.length < 8) {
      return 'Use at least 8 characters.';
    }

    return null;
  }

  String? _validateYearsExperience(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    final int? years = int.tryParse(value.trim());

    if (years == null || years < 0) {
      return 'Enter a whole number of 0 or more.';
    }

    return null;
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge,
    );
  }

  Widget _fieldError(BuildContext context, String message) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
      ),
    );
  }

  Future<void> _selectDateOfBirth() async {
    final DateTime today = DateTime.now();

    final DateTime? date = await showDatePicker(
      context: context,
      initialDate:
          _dateOfBirth ?? DateTime(today.year - 17, today.month, today.day),
      firstDate: DateTime(1900),
      lastDate: today,
    );

    if (date != null && mounted) {
      setState(() {
        _dateOfBirth = date;
      });
    }
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final Map<String, dynamic> attributes = {
      'account_type': widget.accountType.apiValue,
      'first_name': _firstName.text.trim(),
      'last_name': _lastName.text.trim(),
      'email': _email.text.trim(),
      'password': _password.text,
      'password_confirmation': _passwordConfirmation.text,

      if (_phone.text.trim().isNotEmpty)
        'phone': _phone.text.trim(),

      if (widget.accountType == AccountType.student) ...{
        if (_dateOfBirth != null)
          'date_of_birth': _formatDate(_dateOfBirth!),

        if (_schoolName.text.trim().isNotEmpty)
          'school_name': _schoolName.text.trim(),

        if (_educationLevel.text.trim().isNotEmpty)
          'education_level': _educationLevel.text.trim(),
      },

      if (widget.accountType == AccountType.teacher) ...{
        if (_bio.text.trim().isNotEmpty)
          'bio': _bio.text.trim(),

        if (_qualification.text.trim().isNotEmpty)
          'qualification': _qualification.text.trim(),

        if (_yearsExperience.text.trim().isNotEmpty)
          'years_experience': int.parse(_yearsExperience.text.trim()),

        if (_subjects.text.trim().isNotEmpty)
          'subjects': _subjects.text
              .split(',')
              .map((subject) => subject.trim())
              .where((subject) => subject.isNotEmpty)
              .toSet()
              .toList(),
      },

      if (widget.accountType == AccountType.tutorialOwner)
        'tutorial_name': _tutorialName.text.trim(),
    };

    final bool registered = await auth.register(attributes);

    if (registered && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  static String _formatDate(DateTime date) {
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');

    return '${date.year}-$month-$day';
  }
}
