import 'package:flutter/material.dart';
import 'package:locallink/shared/widgets/uz_phone_input.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

class ContactModeSelector extends StatefulWidget {
  final String initialMode;
  final String? initialCustomPhone;
  final ValueChanged<String> onModeChanged;
  final ValueChanged<String?> onPhoneChanged;

  const ContactModeSelector({
    super.key,
    this.initialMode = 'registered',
    this.initialCustomPhone,
    required this.onModeChanged,
    required this.onPhoneChanged,
  });

  @override
  State<ContactModeSelector> createState() => _ContactModeSelectorState();
}

class _ContactModeSelectorState extends State<ContactModeSelector> {
  late String _mode;
  late TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    
    // Convert normalized (+998...) to masked format if exists
    final initialDisplay = widget.initialCustomPhone != null 
        ? uzPhoneFromNormalized(widget.initialCustomPhone!)
        : '';
        
    _phoneController = TextEditingController(text: initialDisplay);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Способ связи',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _mode,
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFFF7F9FC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          dropdownColor: Colors.white,
          style: AdaptiveFonts.soraLike(
            color: const Color(0xFF1E3552),
            fontSize: 16,
          ),
          items: const [
            DropdownMenuItem(
              value: 'registered',
              child: Text('Использовать мой номер'),
            ),
            DropdownMenuItem(
              value: 'custom',
              child: Text('Указать другой номер'),
            ),
            DropdownMenuItem(
              value: 'none',
              child: Text('Не звонить (только сообщения)'),
            ),
          ],
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _mode = value;
              });
              widget.onModeChanged(value);
              
              if (_mode == 'custom') {
                 widget.onPhoneChanged(uzPhoneNormalize(_phoneController.text));
              } else {
                 widget.onPhoneChanged(null);
              }
            }
          },
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          child: _mode == 'custom'
              ? Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: UzPhoneField(
                    controller: _phoneController,
                    labelText: 'Номер телефона',
                    onChanged: (value) {
                      widget.onPhoneChanged(uzPhoneNormalize(value));
                    },
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
