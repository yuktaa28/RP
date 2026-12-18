import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../data/models.dart';

String sexLabel(AppLocalizations l, String sex) => switch (sex) {
  'female' => l.female,
  'male' => l.male,
  _ => l.other,
};

// Some Android keyboards send native digits even in numeric mode.
String _digits(String text) => String.fromCharCodes(
  text.trim().runes.map((code) {
    for (final zero in [0x0966, 0x0c66, 0x0ce6]) {
      if (code >= zero && code < zero + 10) return code - zero + 48;
    }
    return code;
  }),
);

double? _decimal(String text) {
  final value = _digits(text);
  return RegExp(r'^(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)$').hasMatch(value)
      ? double.tryParse(value)
      : null;
}

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});
  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _form = GlobalKey<FormState>();
  final _values = <String, String>{};
  bool _submitted = false;

  String _get(String key) => _values[key]?.trim() ?? '';
  int? get _age => int.tryParse(_digits(_get('age')), radix: 10);

  void _submit() {
    FocusScope.of(context).unfocus();
    setState(() => _submitted = true);
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context, alignment: 0.15);
      return;
    }
    final phone = _digits(_get('phone')).replaceAll(RegExp(r'[ -]'), '');
    final patient = Patient(
      name: _get('name'),
      age: _age!,
      sex: _get('sex'),
      phone: phone.isEmpty ? null : phone,
      diabetesDuration: _decimal(_get('duration'))!,
      hba1c: _decimal(_get('hba1c')),
      campName: _get('camp'),
    );
    context.push('/capture', extra: patient);
  }

  Widget _field(
    String key,
    String label, {
    bool optional = false,
    TextInputType keyboard = TextInputType.text,
    String? Function(String text)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey(key),
      onChanged: (v) => _values[key] = v,
      decoration: InputDecoration(labelText: label),
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: keyboard,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) return optional ? null : context.l.requiredField;
        return check?.call(text);
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    const decimal = TextInputType.numberWithOptions(decimal: true);
    return Scaffold(
      appBar: AppBar(title: Text(l.registration)),
      body: Form(
        key: _form,
        autovalidateMode: _submitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: PageBody(
          children: [
            const Stage(1),
            gap,
            Text(l.details, style: context.type.titleLarge),
            gap,
            _field(
              'name',
              l.name,
              check: (v) => RegExp(r'\p{L}', unicode: true).hasMatch(v)
                  ? null
                  : l.invalidName,
            ),
            _field(
              'age',
              l.age,
              keyboard: TextInputType.number,
              check: (v) =>
                  (_age ?? 0) >= 1 && _age! <= 120 ? null : l.invalidAge,
            ),
            DropdownButtonFormField<String>(
              key: const ValueKey('sex'),
              decoration: InputDecoration(labelText: l.sex),
              isExpanded: true,
              items: [
                for (final sex in ['female', 'male', 'other'])
                  DropdownMenuItem(value: sex, child: Text(sexLabel(l, sex))),
              ],
              onChanged: (value) => _values['sex'] = value ?? '',
              validator: (value) => value == null ? l.selectSex : null,
            ),
            gap,
            _field(
              'phone',
              l.phone,
              optional: true,
              keyboard: TextInputType.phone,
              check: (v) =>
                  RegExp(
                    r'^\+?[0-9]{7,15}$',
                  ).hasMatch(_digits(v).replaceAll(RegExp(r'[ -]'), ''))
                  ? null
                  : l.invalidPhone,
            ),
            _field('camp', l.camp),
            smallGap,
            Text(l.medicalHistory, style: context.type.titleLarge),
            gap,
            _field(
              'duration',
              l.duration,
              keyboard: decimal,
              check: (v) {
                final years = _decimal(v);
                return years != null && years <= (_age ?? 120)
                    ? null
                    : l.invalidDuration;
              },
            ),
            _field(
              'hba1c',
              l.hba1c,
              keyboard: decimal,
              optional: true,
              check: (v) {
                final value = _decimal(v);
                return value != null && value > 0 && value <= 100
                    ? null
                    : l.invalidHba1c;
              },
            ),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.arrow_forward),
              label: Text(l.next),
            ),
          ],
        ),
      ),
    );
  }
}
