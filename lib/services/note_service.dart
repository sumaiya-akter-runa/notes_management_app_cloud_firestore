import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/note.dart';

class NoteService {
  final CollectionReference notesCollection =
      FirebaseFirestore.instance.collection('notes');

  Stream<List<Note>> getNotes() {
    return notesCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => Note.fromMap(doc.id, doc.data() as Map<String, dynamic>))
          .toList();
    });
  }

  // Duplicate-title check removed: it caused slow saves and false-positive
  // SnackBars from Firestore's offline cache. The list screen reflects the
  // real data, so duplicates (if any) are visible there.

  Future<void> addNote(Note note) async {
    await notesCollection.add(note.toMap());
  }

  Future<void> updateNote(String id, Note note) async {
    await notesCollection.doc(id).update(note.toMap());
  }

  Future<void> deleteNote(String id) async {
    await notesCollection.doc(id).delete();
  }
}