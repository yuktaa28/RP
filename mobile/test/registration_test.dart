import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:retinapulse/core/design.dart';
import 'package:retinapulse/data/models.dart';
import 'package:retinapulse/features/patients/registration.dart';

Future<AppLocalizations> showForm(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
  ValueChanged<Patient>? onCapture,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const RegistrationScreen()),
      GoRoute(
        path: '/capture',
        builder: (_, state) {
          onCapture?.call(state.extra! as Patient);
          return const Scaffold();
        },
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(
      routerConfig: router,
      theme: appTheme(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
  await tester.pumpAndSettle();
  return tester.element(find.byType(RegistrationScreen)).l;
}

Future<void> enterFields(
  WidgetTester tester,
  Map<String, String> values,
) async {
  for (final field in values.entries) {
    final input = find.byKey(ValueKey(field.key));
    await tester.ensureVisible(input);
    await tester.enterText(input, field.value);
    await tester.pumpAndSettle();
  }
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> selectSex(WidgetTester tester, String label) async {
  await tap(tester, find.byKey(const ValueKey('sex')));
  await tap(tester, find.text(label).last);
}

void main() {
  testWidgets('empty form flags only required fields', (tester) async {
    final l = await showForm(tester);
    await tap(tester, find.text(l.next));
    expect(find.byType(RegistrationScreen), findsOneWidget);
    // Name, age, camp and duration share the same required-field error.
    expect(find.text(l.requiredField), findsNWidgets(4));
    expect(find.text(l.selectSex), findsOneWidget);
    expect(find.text(l.invalidPhone), findsNothing);
    expect(find.text(l.invalidHba1c), findsNothing);
  });

  testWidgets('invalid details block capture with localized errors', (
    tester,
  ) async {
    final l = await showForm(tester, locale: const Locale('mr'));
    await enterFields(tester, {
      'name': '123',
      'age': '१२१',
      'phone': '123',
      'camp': '  ',
      'duration': '-1',
      'hba1c': '101',
    });
    await tap(tester, find.text(l.next));
    expect(find.byType(RegistrationScreen), findsOneWidget);
    for (final message in [
      l.invalidName,
      l.invalidAge,
      l.invalidPhone,
      l.requiredField,
      l.invalidDuration,
      l.invalidHba1c,
    ]) {
      expect(find.text(message), findsOneWidget);
    }
  });

  testWidgets('duration cannot exceed age and optional values can be omitted', (
    tester,
  ) async {
    Patient? submitted;
    final l = await showForm(tester, onCapture: (p) => submitted = p);
    await selectSex(tester, l.other);
    await enterFields(tester, {
      'name': '  Demo Patient  ',
      'age': '45',
      'camp': '  Test camp  ',
      'duration': '45.5',
    });
    await tap(tester, find.text(l.next));
    expect(find.text(l.invalidDuration), findsOneWidget);
    expect(submitted, isNull);

    await enterFields(tester, {'duration': '0'});
    await tap(tester, find.text(l.next));
    final patient = submitted!;
    expect(patient.name, 'Demo Patient');
    expect(patient.campName, 'Test camp');
    expect(patient.sex, 'other');
    expect(patient.diabetesDuration, 0);
    expect(patient.phone, isNull);
    expect(patient.hba1c, isNull);
  });

  testWidgets('preserves Unicode names and normalizes native keyboard digits', (
    tester,
  ) async {
    Patient? submitted;
    final l = await showForm(
      tester,
      locale: const Locale('hi'),
      onCapture: (p) => submitted = p,
    );
    await selectSex(tester, l.female);
    await enterFields(tester, {
      'name': 'नमूना',
      'age': '४२',
      'phone': '+९१ ०००००-०००००',
      'camp': 'शिविर',
      'duration': '౩.౫',
      'hba1c': '೭.೮',
    });
    await tap(tester, find.text(l.next));
    final patient = submitted!;
    expect(patient.name, 'नमूना');
    expect(patient.age, 42);
    expect(patient.sex, 'female');
    expect(patient.phone, '+910000000000');
    expect(patient.campName, 'शिविर');
    expect(patient.diabetesDuration, 3.5);
    expect(patient.hba1c, 7.8);
  });
}
