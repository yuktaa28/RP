import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../data/models.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen(this.record, {super.key});
  final PatientRecord record;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l.resultTitle)),
    body: PageBody(
      children: [
        const Stage(4),
        gap,
        Text(record.patient.name, style: context.type.titleLarge),
        smallGap,
        ResultPanel(record.screening),
        gap,
        OutlinedButton.icon(
          onPressed: () => context.go('/'),
          icon: const Icon(Icons.home_outlined),
          label: Text(context.l.backHome),
        ),
      ],
    ),
  );
}

class ResultPanel extends StatelessWidget {
  const ResultPanel(this.screening, {super.key});
  final Screening screening;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final grade = screening.grade;
    final label = [
      l.noDr,
      l.mild,
      l.moderate,
      l.severe,
      l.proliferative,
    ][grade];
    final (risk, color, referral) = switch (grade) {
      0 || 1 => (l.riskLow, const Color(0xff086044), l.routine),
      2 => (l.riskModerate, const Color(0xff955200), l.refer),
      _ => (l.riskHigh, const Color(0xffab252a), l.urgent),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Notice(l.simulated, l.simulatedHint),
        gap,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.grade),
              smallGap,
              Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    child: Text(
                      '$grade',
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: context.type.titleLarge),
                        Text(
                          risk,
                          style: context.type.titleMedium?.copyWith(
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              gap,
              Text(
                '${l.confidence} · ${(screening.confidence * 100).round()}%',
                style: context.type.titleMedium,
              ),
              const Divider(height: 28),
              Text(l.referral),
              smallGap,
              Text(referral, style: context.type.titleMedium),
            ],
          ),
        ),
        gap,
        const Disclaimer(),
        gap,
        Panel(
          child: Row(
            children: [
              const Icon(Icons.layers_outlined, size: 32, color: muted),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.heatmap, style: context.type.titleMedium),
                    Text(l.heatmapHint),
                  ],
                ),
              ),
            ],
          ),
        ),
        gap,
        FilledButton.icon(
          onPressed: () => showInfo(context, l.generateReport, l.reportHint),
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: Text(l.generateReport),
        ),
      ],
    );
  }
}
