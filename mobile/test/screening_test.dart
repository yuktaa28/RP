import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:retinapulse/core/design.dart';
import 'package:retinapulse/core/providers.dart';
import 'package:retinapulse/data/models.dart';
import 'package:retinapulse/data/store.dart';
import 'package:retinapulse/features/result/result.dart';
import 'package:retinapulse/main.dart';

import 'quality_images.dart';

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
    var bytes = grayFrame();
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
    // Image decoding and the quality isolate use the real clock.
    Future<void> tapAndWait(String button, String next) async {
      final target = find.text(button);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      for (var i = 0; i < 500 && find.text(next).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text(next), findsOneWidget);
      await tester.pumpAndSettle();
    }

    await tapAndWait('Choose from gallery', 'Check quality');
    await tapAndWait('Check quality', 'Image quality');
    expect(find.textContaining('Retina not clearly visible'), findsOneWidget);
    expect(find.text('0 / 100'), findsOneWidget);
    expect(find.text(disclaimer), findsOneWidget);
    expect(find.text('Save and view result'), findsNothing);
    expect(store.records, isEmpty);
    await press(tester, find.text('Retake').last);
    expect(find.text('Check quality'), findsNothing);

    bytes = img.encodePng(field(size: 320));
    await tapAndWait('Choose from gallery', 'Check quality');
    await tapAndWait('Check quality', 'Image quality');
    expect(find.text('Good'), findsOneWidget);
    expect(find.text(disclaimer), findsOneWidget);
    final score = tester.widget<Text>(find.textContaining(' / 100')).data!;
    await tap('Save and view result');
    expect(store.records, hasLength(1));
    final record = store.records.single;
    expect(record.screening.patientId, record.patient.id);
    expect(record.screening.synced, isFalse);
    expect(
      record.screening.qualityScore,
      int.parse(score.split(' ').first) / 100,
    );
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
