import 'package:flutter/material.dart';

class MeterNumberField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;

  const MeterNumberField({super.key, required this.controller, required this.label, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      onChanged: onChanged,
      decoration: InputDecoration(labelText: label, prefixIcon: const Icon(Icons.speed)),
    );
  }
}