import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../core/providers.dart';
import '../../data/models.dart';
import '../patients/registration.dart';
import '../result/result.dart';

final _imageProvider = FutureProvider.autoDispose.family<Uint8List, String>((
  ref,
  path,
) async {
  final store = await ref.watch(storeProvider.future);
  return store.image(path);
});

class RecordsScreen extends ConsumerWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.patientRecords)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ref
                .watch(recordsProvider)
                .when(
                  loading: () => const CircularProgressIndicator(),
                  error: (_, _) => PageBody(
                    children: [
                      Text(l.storageError),
                      gap,
                      OutlinedButton(
                        onPressed: () => ref.invalidate(recordsProvider),
                        child: Text(l.retry),
                      ),
                    ],
                  ),
                  data: (records) {
                    if (records.isEmpty) {
                      return PageBody(
                        children: [
                          const Icon(
                            Icons.folder_open_outlined,
                            size: 70,
                            color: teal,
                          ),
                          gap,
                          Text(
                            l.noRecords,
                            style: context.type.titleLarge,
                            textAlign: TextAlign.center,
                          ),
                          smallGap,
                          Text(l.noRecordsHint, textAlign: TextAlign.center),
                          gap,
                          FilledButton.icon(
                            onPressed: () => context.push('/register'),
                            icon: const Icon(Icons.add),
                            label: Text(l.newScreening),
                          ),
                        ],
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(20),
                      itemCount: records.length,
                      separatorBuilder: (_, _) => smallGap,
                      itemBuilder: (_, i) {
                        final record = records[i];
                        final patient = record.patient;
                        final date = MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(record.screening.createdAt);
                        return Panel(
                          onTap: () => context.push('/detail', extra: record),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                backgroundColor: mist,
                                child: Icon(Icons.person_outline, color: teal),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      patient.name,
                                      style: context.type.titleMedium,
                                    ),
                                    Text('${patient.campName} · $date'),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
          ),
        ),
      ),
    );
  }
}

class RecordDetail extends ConsumerWidget {
  const RecordDetail(this.record, {super.key});
  final PatientRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final p = record.patient;
    final s = record.screening;
    final values = {
      l.age: p.age.toString(),
      l.sex: sexLabel(l, p.sex),
      if (p.phone != null) l.phone: p.phone!,
      l.camp: p.campName,
      l.duration: p.diabetesDuration.toString(),
      if (p.hba1c != null) l.hba1c: '${p.hba1c}%',
      l.screenedOn: MaterialLocalizations.of(
        context,
      ).formatFullDate(s.createdAt),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l.recordDetail)),
      body: PageBody(
        children: [
          Text(p.name, style: context.type.titleLarge),
          gap,
          ResultPanel(s),
          gap,
          Text(l.details, style: context.type.titleMedium),
          smallGap,
          Panel(
            child: Column(
              children: [
                for (final entry in values.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Text(entry.key)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry.value,
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          gap,
          Text(
            '${l.qualityScore} · ${(s.qualityScore * 100).round()}%',
            style: context.type.titleMedium,
          ),
          smallGap,
          ref
              .watch(_imageProvider(s.imagePath))
              .when(
                data: (data) => ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: RetinalPhoto(data),
                ),
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => Text(l.imageError),
              ),
        ],
      ),
    );
  }
}
