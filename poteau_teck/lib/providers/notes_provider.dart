import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/note.dart';
import 'storage_providers.dart';

final StreamProvider<List<Note>> notesAsyncProvider =
    StreamProvider<List<Note>>(
  (Ref ref) => ref.watch(noteRepositoryProvider).watchAll(),
);

final Provider<List<Note>> notesProvider = Provider<List<Note>>(
  (Ref ref) => ref.watch(notesAsyncProvider).valueOrNull ?? const <Note>[],
);
