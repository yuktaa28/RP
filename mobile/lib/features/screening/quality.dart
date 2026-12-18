import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../core/providers.dart';
import '../../data/models.dart';
import 'analysis.dart';

class QualityScreen extends ConsumerStatefulWidget {
  const QualityScreen(this.draft, {super.key});
  final Draft draft;

  @override
  ConsumerState<QualityScreen> createState() => _QualityScreenState();
}

class _QualityScreenState extends ConsumerState<QualityScreen> {
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final draft = widget.draft;
    if (_saving || draft.quality.verdict != QualityVerdict.good) return;
    final l = context.l;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final prediction = await ref
          .read(classifierProvider)
          .classify(draft.image);
      if (!mounted) return;
      final screening = Screening(
        patientId: draft.patient.id,
        grade: prediction.grade,
        confidence: prediction.confidence,
        qualityScore: draft.quality.normalized,
      );
      try {
        final store = await ref.read(storeProvider.future);
        await store.save(draft.patient, screening, draft.image);
      } catch (_) {
        _error = l.saveError;
        return;
      }
      if (!mounted) return;
      ref.invalidate(recordsProvider);
      // Replace the unsaved flow so Back cannot save the same draft twice.
      context.go(
        '/result',
        extra: PatientRecord(patient: draft.patient, screening: screening),
      );
    } catch (_) {
      _error = l.analysisError;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final draft = widget.draft;
    final quality = draft.quality;
    final good = quality.verdict == QualityVerdict.good;
    final feedback = switch (quality.reason) {
      QualityReason.good => l.qualityHint,
      QualityReason.blurry => l.qualityBlurry,
      QualityReason.tooDark => l.qualityDark,
      QualityReason.overexposed => l.qualityOverexposed,
      QualityReason.noFundus => l.qualityNoFundus,
      QualityReason.framing => l.qualityFraming,
      QualityReason.invalidImage => l.invalidImage,
    };
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: Text(l.qualityTitle)),
        body: PageBody(
          children: [
            const Stage(3),
            gap,
            if (good)
              Panel(
                color: mist,
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: teal,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.qualityGood, style: context.type.titleMedium),
                          Text(feedback),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
              Notice(l.qualityRetake, feedback),
            gap,
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: ColoredBox(
                      color: ink,
                      child: RetinalPhoto(draft.image, height: 180),
                    ),
                  ),
                  gap,
                  Text(l.qualityScore, style: context.type.titleMedium),
                  Text(
                    '${quality.score} / 100',
                    style: context.type.headlineMedium,
                  ),
                  smallGap,
                  LinearProgressIndicator(
                    value: quality.normalized,
                    color: good ? teal : const Color(0xffa05b00),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ],
              ),
            ),
            gap,
            const Disclaimer(),
            gap,
            if (_error != null) ...[
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              gap,
            ],
            if (good) ...[
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined),
                label: Text(l.viewResult),
              ),
              smallGap,
              OutlinedButton.icon(
                onPressed: _saving ? null : () => context.pop(),
                icon: const Icon(Icons.refresh),
                label: Text(l.retake),
              ),
            ] else
              FilledButton.icon(
                onPressed: () => context.pop(true),
                icon: const Icon(Icons.refresh),
                label: Text(l.qualityRetake),
              ),
          ],
        ),
      ),
    );
  }
}
