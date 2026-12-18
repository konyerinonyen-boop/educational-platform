import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class OtpCodeField extends StatefulWidget {
  const OtpCodeField({
    required this.controller,
    required this.enabled,
    this.onChanged,
    this.onCompleted,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;

  @override
  State<OtpCodeField> createState() => _OtpCodeFieldState();
}

class _OtpCodeFieldState extends State<OtpCodeField> {
  static const int _length = 6;

  final List<FocusNode> _focusNodes = List.generate(
    _length,
    (_) => FocusNode(),
  );

  late final List<TextEditingController> _controllers = List.generate(
    _length,
    (_) => TextEditingController(),
  );

  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncFromExternal);
  }

  @override
  void didUpdateWidget(covariant OtpCodeField oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncFromExternal);
      widget.controller.addListener(_syncFromExternal);
      _syncFromExternal();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromExternal);

    for (final node in _focusNodes) {
      node.dispose();
    }

    for (final controller in _controllers) {
      controller.dispose();
    }

    super.dispose();
  }

  void _syncFromExternal() {
    final String value = widget.controller.text;

    for (int i = 0; i < _length; i++) {
      final String digit = i < value.length ? value[i] : '';

      if (_controllers[i].text != digit) {
        _controllers[i].text = digit;
      }
    }

    if (mounted) setState(() {});
  }

  void _updateCode(String value) {
    widget.controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );

    widget.onChanged?.call(value);

    if (value.length == _length) {
      widget.onCompleted?.call(value);
      FocusScope.of(context).unfocus();
    }

    setState(() {});
  }

  void _handleInput(int index, String value) {
    if (!widget.enabled) return;

    final String digits = value.replaceAll(RegExp(r'\D'), '');

    if (digits.length > 1) {
      final String pasted = digits.substring(
        0,
        digits.length > _length ? _length : digits.length,
      );

      _updateCode(pasted);

      final int next = pasted.length < _length ? pasted.length : _length - 1;

      _activeIndex = next;

      if (pasted.length < _length) {
        _focusNodes[next].requestFocus();
      }

      return;
    }

    final List<String> current = List.generate(
      _length,
      (i) => _controllers[i].text,
    );

    current[index] = digits;

    _updateCode(current.join());

    if (digits.isNotEmpty && index < _length - 1) {
      _activeIndex = index + 1;
      _focusNodes[_activeIndex].requestFocus();
    } else if (digits.isEmpty && index > 0) {
      _activeIndex = index - 1;
      _focusNodes[_activeIndex].requestFocus();
    }
  }

  KeyEventResult _handleKey(int index, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        _controllers[index].text.isEmpty &&
        index > 0) {
      _controllers[index - 1].clear();

      final String value = _controllers.map((c) => c.text).join();
      _updateCode(value);

      _activeIndex = index - 1;
      _focusNodes[_activeIndex].requestFocus();

      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color primary = theme.colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AutofillGroup(
          child: Row(
            children: List.generate(_length, (index) {
              final bool focused = _activeIndex == index;
              final bool filled = _controllers[index].text.isNotEmpty;

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index == _length - 1 ? 0 : 7),
                  child: Focus(
                    onKeyEvent: (_, event) => _handleKey(index, event),
                    child: SizedBox(
                      height: 60,
                      child: TextField(
                        controller: _controllers[index],
                        focusNode: _focusNodes[index],
                        enabled: widget.enabled,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        autofillHints: index == 0
                            ? const [AutofillHints.oneTimeCode]
                            : null,
                        maxLength: 6,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          filled: true,
                          fillColor: focused
                              ? primary.withValues(alpha: 0.07)
                              : theme.colorScheme.surface,
                          contentPadding: EdgeInsets.zero,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: BorderSide(
                              color: theme.colorScheme.outline.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: BorderSide(
                              color: focused || filled
                                  ? primary
                                  : theme.colorScheme.outline.withValues(
                                      alpha: 0.35,
                                    ),
                              width: focused ? 2 : 1,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: BorderSide(color: primary, width: 2),
                          ),
                        ),
                        onTap: () {
                          _activeIndex = index;
                          setState(() {});
                        },
                        onChanged: (value) => _handleInput(index, value),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}
