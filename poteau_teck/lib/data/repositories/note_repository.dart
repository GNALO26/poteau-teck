import 'package:hive/hive.dart';

import '../models/note.dart';

abstract class NoteRepository {
  Stream<List<Note>> watchAll();

  List<Note> getAll();

  Future<void> save(Note note);

  Future<void> delete(String id);
}

class HiveNoteRepository implements NoteRepository {
  HiveNoteRepository(this._box);

  final Box<Note> _box;

  @override
  Stream<List<Note>> watchAll() async* {
    yield getAll();
    await for (final _ in _box.watch()) {
      yield getAll();
    }
  }

  @override
  List<Note> getAll() {
    final List<Note> list = _box.values.toList();
    list.sort((Note a, Note b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<void> save(Note note) => _box.put(note.id, note);

  @override
  Future<void> delete(String id) => _box.delete(id);
}
