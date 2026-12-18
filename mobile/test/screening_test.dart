import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retinapulse/core/design.dart';
import 'package:retinapulse/core/providers.dart';
import 'package:retinapulse/data/models.dart';
import 'package:retinapulse/data/store.dart';
import 'package:retinapulse/features/result/result.dart';
import 'package:retinapulse/main.dart';

class MemoryStore implements RecordStore {
  final records = <PatientRecord>[];
  late Uint8List data;

  @override
  Future<void> save(
    Patient patient,
    Screening screening,
    Uint8List image,
  ) async {
    data = image;
    records.add(PatientRecord(patient: patient, screening: screening));
  }

  @override
  Future<List<PatientRecord>> list() async => List.of(records);
  @override
  Future<Uint8List> image(String imagePath) async => data;
  @override
  Future<void> close() async {}
}

const disclaimer =
    'Screening aid only. Not a diagnosis. Consult an ophthalmologist.';

Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home switches languages and shows offline sync status', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storeProvider.overrideWith((_) async => MemoryStore())],
        child: const RetinaPulse(),
      ),
    );
    await tester.pumpAndSettle();
    for (final entry in {
      'hi': 'हिन्दी',
      'mr': 'मराठी',
      'te': 'తెలుగు',
      'kn': 'ಕನ್ನಡ',
      'en': 'English',
    }.entries) {
      await press(tester, find.byIcon(Icons.language));
      await press(tester, find.text(entry.value));
      final l = lookupAppLocalizations(Locale(entry.key));
      expect(find.text(l.newScreening), findsOneWidget);
      await press(tester, find.text(l.syncStatus));
      expect(find.textContaining(l.syncHint), findsOneWidget);
      await press(tester, find.text(l.close));
    }
  });

  testWidgets('offline gallery flow saves one result and reopens it', (
    tester,
  ) async {
    final store = MemoryStore();
    // A single transparent pixel exercises image decoding without patient data.
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    const channel = MethodChannel('retinapulse/images');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'camera') throw PlatformException(code: 'permission');
      return bytes;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storeProvider.overrideWith((_) async => store)],
        child: const RetinaPulse(),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String label) => press(tester, find.text(label));
    await tap('New Screening');
    for (final entry in {
      'name': 'Demo Person',
      'age': '40',
      'duration': '2',
      'camp': 'Camp A',
    }.entries) {
      await tester.enterText(find.byKey(ValueKey(entry.key)), entry.value);
    }
    await press(tester, find.byKey(const ValueKey('sex')));
    await press(tester, find.text('Female').last);
    await tap('Continue');
    await tap('Take photo');
    expect(find.textContaining('Allow camera access'), findsOneWidget);
    // The engine's image decoder runs outside the fake widget-test clock.
    final gallery = find.text('Choose from gallery');
    await tester.ensureVisible(gallery);
    await tester.pumpAndSettle();
    await tester.tap(gallery);
    for (
      var attempt = 0;
      attempt < 150 && find.text('Check quality').evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(find.text('Check quality'), findsOneWidget);
    await tap('Check quality');
    expect(find.text(disclaimer), findsOneWidget);
    expect(store.records, isEmpty);
    await tap('Change image');
    await tap('Check quality');
    await tap('Save and view result');
    expect(store.records, hasLength(1));
    final record = store.records.single;
    expect(record.screening.patientId, record.patient.id);
    expect(record.screening.synced, isFalse);
    expect(store.data, bytes);
    expect(find.text('Moderate'), findsOneWidget);
    expect(find.text(disclaimer), findsOneWidget);
    await tap('Generate Report');
    expect(find.textContaining('PDF generation'), findsOneWidget);
    await tap('Close');
    await tap('Back to home');
    await tap('Patient Records');
    await tap('Demo Person');
    expect(find.text('Camp A'), findsOneWidget);
    expect(find.text(disclaimer), findsOneWidget);
    expect(store.records, hasLength(1));
  });

  testWidgets(
    'all locales display the English disclaimer and a translated grade on small screens',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final (grade, locale) in AppLocalizations.supportedLocales.indexed) {
        final l = lookupAppLocalizations(locale);
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: appTheme(),
            home: Scaffold(
              body: PageBody(
                children: [
                  ResultPanel(
                    Screening(
                      patientId: 'test',
                      grade: grade,
                      confidence: 0.75,
                      qualityScore: 0.9,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining(disclaimer), findsOneWidget);
        expect(find.textContaining(l.disclaimer), findsOneWidget);
        expect(
          find.text(
            [l.noDr, l.mild, l.moderate, l.severe, l.proliferative][grade],
          ),
          findsOneWidget,
        );
      }
    },
  );
}
