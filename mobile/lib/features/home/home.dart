import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../core/providers.dart';

const _languages = {
  'en': 'English',
  'hi': 'हिन्दी',
  'mr': 'मराठी',
  'te': 'తెలుగు',
  'kn': 'ಕನ್ನಡ',
};

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final records = ref.watch(recordsProvider);
    final count = records.valueOrNull?.where((r) => !r.screening.synced).length;
    final language = Localizations.localeOf(context).languageCode;
    return Scaffold(
      body: PageBody(
        children: [
          smallGap,
          Row(
            children: [
              const Icon(Icons.remove_red_eye_rounded, color: teal, size: 30),
              const SizedBox(width: 8),
              Expanded(child: Text(l.appName, style: context.type.titleLarge)),
              TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () async {
                  final code = await showModalBottomSheet<String>(
                    context: context,
                    showDragHandle: true,
                    useSafeArea: true,
                    builder: (ctx) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 8,
                            ),
                            child: Text(l.language, style: ctx.type.titleLarge),
                          ),
                          for (final entry in _languages.entries)
                            ListTile(
                              title: Text(entry.value),
                              selected: entry.key == language,
                              trailing: entry.key == language
                                  ? const Icon(Icons.check_circle)
                                  : null,
                              onTap: () => Navigator.pop(ctx, entry.key),
                            ),
                        ],
                      ),
                    ),
                  );
                  if (code != null && context.mounted) {
                    ref.read(localeProvider.notifier).state = Locale(code);
                  }
                },
                icon: const Icon(Icons.language, size: 21),
                label: Text(_languages[language]!),
              ),
            ],
          ),
          Text(l.tagline),
          const SizedBox(height: 26),
          if (records.hasError) ...[
            Text(l.storageError),
            OutlinedButton.icon(
              onPressed: () {
                if (ref.read(storeProvider).hasError) {
                  ref.invalidate(storeProvider);
                } else {
                  ref.invalidate(recordsProvider);
                }
              },
              icon: const Icon(Icons.refresh),
              label: Text(l.retry),
            ),
            gap,
          ],
          Material(
            borderRadius: BorderRadius.circular(26),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xff083853), Color(0xff006d6c)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: InkWell(
                onTap: records.hasError
                    ? null
                    : () => context.push('/register'),
                child: Stack(
                  children: [
                    const Positioned(
                      top: -42,
                      right: -28,
                      child: CustomPaint(
                        painter: _Iris(),
                        size: Size.square(186),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CircleAvatar(
                            radius: 25,
                            backgroundColor: Color(0xffa1f5dc),
                            child: Icon(
                              Icons.add_rounded,
                              size: 34,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l.newScreening,
                                  style: context.type.headlineSmall?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                            ],
                          ),
                          smallGap,
                          Text(
                            l.startHint,
                            style: const TextStyle(
                              color: Color(0xffd8f5f5),
                              fontSize: 16,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          gap,
          _Shortcut(
            icon: Icons.folder_shared_outlined,
            title: l.patientRecords,
            subtitle: l.onDevice,
            onTap: () => context.push('/records'),
          ),
          const SizedBox(height: 12),
          _Shortcut(
            icon: Icons.cloud_off_outlined,
            title: l.syncStatus,
            subtitle: l.offline,
            onTap: () => showInfo(
              context,
              l.syncStatus,
              [
                if (count != null) '${l.pending} · $count',
                l.syncHint,
              ].join('\n\n'),
            ),
          ),
          const SizedBox(height: 24),
          Notice(l.demo, l.demoHelp),
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    child: Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: mist,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: teal, size: 26),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.type.titleMedium),
              const SizedBox(height: 3),
              Text(subtitle, style: context.type.bodyMedium),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded, color: muted),
      ],
    ),
  );
}

// A static iris motif keeps the home card independent of image assets.
class _Iris extends CustomPainter {
  const _Iris();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x55a1f5dc);
    for (final radius in [26.0, 34.0, 66.0, 74.0, 89.0]) {
      canvas.drawCircle(center, radius, pen);
    }
    for (int i = 0; i < 96; i++) {
      final angle = i * math.pi / 48;
      canvas.drawLine(
        center + Offset.fromDirection(angle, 35 + 6 * math.sin(angle * 8)),
        center + Offset.fromDirection(angle, i.isEven ? 65 : 58),
        pen,
      );
    }
    canvas.drawCircle(
      center + const Offset(-12, -12),
      7,
      pen..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_Iris oldDelegate) => false;
}
