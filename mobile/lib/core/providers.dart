import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/store.dart';

final localeProvider = StateProvider<Locale?>((ref) => null);

final storeProvider = FutureProvider<RecordStore>((ref) async {
  final store = await SqlCipherStore.open();
  ref.onDispose(store.close);
  return store;
});

final recordsProvider = FutureProvider<List<PatientRecord>>((ref) async {
  final store = await ref.watch(storeProvider.future);
  return store.list();
});
