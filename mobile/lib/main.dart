import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/design.dart';
import 'core/providers.dart';
import 'data/models.dart';
import 'features/home/home.dart';
import 'features/patients/registration.dart';
import 'features/records/records.dart';
import 'features/result/result.dart';
import 'features/screening/analysis.dart';
import 'features/screening/capture.dart';
import 'features/screening/quality.dart';

void main() => runApp(const ProviderScope(child: RetinaPulse()));

final _routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const HomeScreen(),
        routes: [
          GoRoute(
            path: 'register',
            builder: (_, _) => const RegistrationScreen(),
          ),
          GoRoute(
            path: 'capture',
            builder: (_, s) => CaptureScreen(s.extra! as Patient),
          ),
          GoRoute(
            path: 'quality',
            builder: (_, s) => QualityScreen(s.extra! as Draft),
          ),
          GoRoute(
            path: 'result',
            builder: (_, s) => ResultScreen(s.extra! as PatientRecord),
          ),
          GoRoute(path: 'records', builder: (_, _) => const RecordsScreen()),
          GoRoute(
            path: 'detail',
            builder: (_, s) => RecordDetail(s.extra! as PatientRecord),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class RetinaPulse extends ConsumerWidget {
  const RetinaPulse({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Open the encrypted store on first launch, before starting a screening.
    ref.watch(storeProvider);
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => context.l.appName,
      theme: appTheme(),
      locale: ref.watch(localeProvider),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(_routerProvider),
    );
  }
}
