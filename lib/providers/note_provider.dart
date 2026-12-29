import 'dart:async';
import 'package:flutter/material.dart';
import '../models/note_model.dart';
import '../services/local_store.dart';

class NoteProvider with ChangeNotifier {
  final LocalStore _store = LocalStore.instance;
  List<NoteModel> _notes = [];
  StreamSubscription? _notesSubscription;
  bool _isLoading = false;

  List<NoteModel> get notes => _notes;
  bool get isLoading => _isLoading;

  void startListening() {
    _notesSubscription?.cancel();
    _isLoading = true;
    notifyListeners();

    _notesSubscription = _store.getNotes().listen((notes) {
      _notes = [
        ...notes.where((n) => n.pinned),
        ...notes.where((n) => !n.pinned),
      ];
      _isLoading = false;
      notifyListeners();
    });
  }

  void stopListening() {
    _notesSubscription?.cancel();
    _notesSubscription = null;
    _notes = [];
  }

  Future<String> addNote(NoteModel note) async {
    return _store.addNote(note);
  }

  Future<void> updateNote(NoteModel note) async {
    await _store.updateNote(note);
  }

  Future<void> deleteNote(NoteModel note) async {
    await _store.deleteNote(note);
  }

  @override
  void dispose() {
    _notesSubscription?.cancel();
    super.dispose();
  }
}
