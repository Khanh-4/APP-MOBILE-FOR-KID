import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'security_settings.dart';

class PinInput extends StatelessWidget {
  const PinInput({super.key, required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      keyboardType: TextInputType.number,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      validator: (value) => SecuritySettings.validPin(value ?? '')
          ? null
          : 'Nhập từ 4 đến 6 chữ số.',
    );
  }
}
