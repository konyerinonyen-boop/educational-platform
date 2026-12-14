import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/tutorial_centre.dart';
import '../../state/tutorial_centre_controller.dart';
import '../../state/tutorial_centre_scope.dart';

class TutorialCentreFormScreen extends StatefulWidget {
  const TutorialCentreFormScreen({this.centre, super.key});

  final TutorialCentre? centre;

  @override
  State<TutorialCentreFormScreen> createState() =>
      _TutorialCentreFormScreenState();
}

class _TutorialCentreFormScreenState extends State<TutorialCentreFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late String _joiningPolicy;

  bool get _isEditing => widget.centre != null;

  @override
  void initState() {
    super.initState();
    final TutorialCentre? centre = widget.centre;
    _nameController = TextEditingController(text: centre?.name ?? '');
    _descriptionController = TextEditingController(
      text: centre?.description ?? '',
    );
    _emailController = TextEditingController(text: centre?.contactEmail ?? '');
    _phoneController = TextEditingController(text: centre?.contactPhone ?? '');
    _addressController = TextEditingController(text: centre?.address ?? '');
    _joiningPolicy = centre?.joiningPolicy ?? 'approval';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TutorialCentreController controller = TutorialCentreScope.of(context);

    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        final state = controller.state;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              _isEditing ? 'Edit tutorial centre' : 'Create tutorial centre',
            ),
          ),
          body: AppResponsiveContent(
            maxWidth: 720,
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Text(
                    _isEditing
                        ? 'Update your centre information and joining policy.'
                        : 'Set up your learning centre for students.',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    label: 'Centre name',
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      final String? serverError = _serverFieldError(
                        state.fieldErrors,
                        'name',
                      );
                      if (serverError != null) {
                        return serverError;
                      }
                      final String name = value?.trim() ?? '';
                      if (name.length < 2) {
                        return 'Enter a name with at least 2 characters.';
                      }
                      if (name.length > 160) {
                        return 'Centre names can be up to 160 characters.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    label: 'Description',
                    controller: _descriptionController,
                    maxLines: 4,
                    textInputAction: TextInputAction.newline,
                    validator: (value) =>
                        _serverFieldError(state.fieldErrors, 'description') ??
                        ((value?.length ?? 0) > 5000
                            ? 'Description can be up to 5,000 characters.'
                            : null),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    label: 'Contact email',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      final String? serverError = _serverFieldError(
                        state.fieldErrors,
                        'contact_email',
                      );
                      if (serverError != null) {
                        return serverError;
                      }
                      final String email = value?.trim() ?? '';
                      if (email.isNotEmpty &&
                          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(email)) {
                        return 'Enter a valid email address.';
                      }
                      if (email.length > 255) {
                        return 'Email addresses can be up to 255 characters.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    label: 'Contact phone',
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    validator: (value) =>
                        _serverFieldError(state.fieldErrors, 'contact_phone') ??
                        ((value?.length ?? 0) > 30
                            ? 'Phone numbers can be up to 30 characters.'
                            : null),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    label: 'Address',
                    controller: _addressController,
                    maxLines: 2,
                    textInputAction: TextInputAction.next,
                    validator: (value) =>
                        _serverFieldError(state.fieldErrors, 'address') ??
                        ((value?.length ?? 0) > 500
                            ? 'Address can be up to 500 characters.'
                            : null),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String>(
                    initialValue: _joiningPolicy,
                    decoration: const InputDecoration(
                      labelText: 'How can students join?',
                    ),
                    validator: (value) =>
                        _serverFieldError(state.fieldErrors, 'joining_policy'),
                    items: const [
                      DropdownMenuItem(
                        value: 'approval',
                        child: Text('Require owner approval'),
                      ),
                      DropdownMenuItem(
                        value: 'automatic',
                        child: Text('Admit students automatically'),
                      ),
                    ],
                    onChanged: state.isSubmitting
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _joiningPolicy = value);
                            }
                          },
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _joiningPolicy == 'approval'
                        ? 'Students will wait for you to approve their requests.'
                        : 'Eligible students will become members immediately.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (state.errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      state.errorMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  AppButton(
                    label: _isEditing ? 'Save changes' : 'Create centre',
                    icon: _isEditing ? Icons.save_outlined : Icons.add,
                    expand: true,
                    isLoading: state.isSubmitting,
                    onPressed: state.isSubmitting ? null : _submit,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final Map<String, dynamic> attributes = {
      'name': _nameController.text.trim(),
      'description': _nullable(_descriptionController.text),
      'contact_email': _nullable(_emailController.text),
      'contact_phone': _nullable(_phoneController.text),
      'address': _nullable(_addressController.text),
      'joining_policy': _joiningPolicy,
    };
    final TutorialCentreController controller = TutorialCentreScope.of(context);
    final TutorialCentre? saved = _isEditing
        ? await controller.updateCentre(widget.centre!.id, attributes)
        : await controller.createCentre(attributes);

    if (saved == null || !mounted) {
      if (mounted && controller.state.fieldErrors.isNotEmpty) {
        _formKey.currentState?.validate();
      }
      return;
    }

    Navigator.of(context).pop(saved);
  }

  static String? _nullable(String value) {
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String? _serverFieldError(
    Map<String, List<String>> fieldErrors,
    String field,
  ) {
    final List<String>? messages = fieldErrors[field];
    return messages == null || messages.isEmpty ? null : messages.first;
  }
}
