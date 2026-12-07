import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/subject.dart';
import '../models/topic.dart';

/// All Firestore reads and writes for one signed-in user.
/// Everything lives under users/{uid}, which the security rules protect.
class DataService {
  DataService({required this.uid, FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final String uid;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _userDoc => _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> get _subjects => _userDoc.collection('subjects');
  CollectionReference<Map<String, dynamic>> get _topics => _userDoc.collection('topics');

  // ---------- Subjects ----------

  Stream<List<Subject>> watchSubjects() {
    return _subjects
        .orderBy('createdAt')
        .snapshots()
        .map((snap) => snap.docs.map(Subject.fromDoc).toList());
  }

  Future<void> addSubject({required String name, required int colorValue}) {
    return _subjects.add({
      'name': name.trim(),
      'colorValue': colorValue,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> renameSubject(String subjectId, String name) {
    return _subjects.doc(subjectId).update({'name': name.trim()});
  }

  /// Deletes the subject and all of its topics in one batch.
  Future<void> deleteSubject(String subjectId) async {
    final topics = await _topics.where('subjectId', isEqualTo: subjectId).get();
    final batch = _db.batch();
    for (final doc in topics.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_subjects.doc(subjectId));
    await batch.commit();
  }

  // ---------- Topics ----------

  /// Every topic the user has, across all subjects (used for counts,
  /// the review schedule and the dashboard).
  Stream<List<Topic>> watchAllTopics() {
    return _topics.snapshots().map((snap) => snap.docs.map(Topic.fromDoc).toList());
  }

  /// Topics of one subject, oldest first. Sorted on the device so that no
  /// composite Firestore index is needed.
  Stream<List<Topic>> watchTopics(String subjectId) {
    return _topics.where('subjectId', isEqualTo: subjectId).snapshots().map((snap) {
      final topics = snap.docs.map(Topic.fromDoc).toList();
      topics.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return topics;
    });
  }

  Stream<Topic?> watchTopic(String topicId) {
    return _topics.doc(topicId).snapshots().map((doc) => doc.exists ? Topic.fromDoc(doc) : null);
  }

  Future<void> addTopic({required String subjectId, required String name}) {
    return _topics.add({
      'subjectId': subjectId,
      'name': name.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'pageCount': 0,
      'easiness': 2.5,
      'repetitions': 0,
      'intervalDays': 0,
    });
  }

  Future<void> renameTopic(String topicId, String name) {
    return _topics.doc(topicId).update({'name': name.trim()});
  }

  Future<void> deleteTopic(String topicId) {
    return _topics.doc(topicId).delete();
  }

  /// Generic partial update, used by later steps (extracted text, notes, SM-2).
  Future<void> updateTopic(String topicId, Map<String, dynamic> fields) {
    return _topics.doc(topicId).update(fields);
  }
}
