import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/note_page.dart';
import '../models/quiz_attempt.dart';
import '../models/quiz_question.dart';
import '../models/study_pack.dart';
import '../models/subject.dart';
import '../models/topic.dart';
import 'local_image_store.dart';

class DataService {
  DataService({required this.uid, FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final String uid;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _userDoc => _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> get _subjects => _userDoc.collection('subjects');
  CollectionReference<Map<String, dynamic>> get _topics => _userDoc.collection('topics');
  CollectionReference<Map<String, dynamic>> get _attempts => _userDoc.collection('attempts');
  CollectionReference<Map<String, dynamic>> _pages(String topicId) =>
      _topics.doc(topicId).collection('pages');
  CollectionReference<Map<String, dynamic>> _questions(String topicId) =>
      _topics.doc(topicId).collection('questions');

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

  Future<void> deleteSubject(String subjectId) async {
    final topics = await _topics.where('subjectId', isEqualTo: subjectId).get();
    for (final doc in topics.docs) {
      await deleteTopic(doc.id);
    }
    await _subjects.doc(subjectId).delete();
  }

  Stream<List<Topic>> watchAllTopics() {
    return _topics.snapshots().map((snap) => snap.docs.map(Topic.fromDoc).toList());
  }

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

  Future<void> deleteTopic(String topicId) async {
    final pages = await _pages(topicId).get();
    final questions = await _questions(topicId).get();
    final batch = _db.batch();
    for (final doc in pages.docs) {
      await LocalImageStore.deleteQuietly(doc.data()['localImagePath'] as String?);
      batch.delete(doc.reference);
    }
    for (final doc in questions.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_topics.doc(topicId));
    await batch.commit();
  }

  Future<void> updateTopic(String topicId, Map<String, dynamic> fields) {
    return _topics.doc(topicId).update(fields);
  }

  Stream<List<NotePage>> watchPages(String topicId) {
    return _pages(topicId)
        .orderBy('index')
        .snapshots()
        .map((snap) => snap.docs.map(NotePage.fromDoc).toList());
  }

  Future<void> addPage(
    String topicId, {
    required String text,
    String? localImagePath,
    String source = 'ocr',
    bool sync = true,
  }) async {
    final last = await _pages(topicId).orderBy('index', descending: true).limit(1).get();
    final nextIndex =
        last.docs.isEmpty ? 0 : ((last.docs.first.data()['index'] as num?)?.toInt() ?? 0) + 1;

    await _pages(topicId).add({
      'index': nextIndex,
      'text': text,
      'localImagePath': localImagePath,
      'source': source,
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (sync) await syncTopicText(topicId);
  }

  Future<void> updatePageText(String topicId, String pageId, String text, {String source = 'edited'}) async {
    await _pages(topicId).doc(pageId).update({'text': text, 'source': source});
    await syncTopicText(topicId);
  }

  Future<void> deletePage(String topicId, NotePage page) async {
    await _pages(topicId).doc(page.id).delete();
    await LocalImageStore.deleteQuietly(page.localImagePath);
    await syncTopicText(topicId);
  }

  Future<void> syncTopicText(String topicId) async {
    final snap = await _pages(topicId).orderBy('index').get();
    final pages = snap.docs.map(NotePage.fromDoc).toList();

    final buffer = StringBuffer();
    for (var i = 0; i < pages.length; i++) {
      final text = pages[i].text.trim();
      if (text.isEmpty) continue;
      buffer
        ..writeln('[Page ${i + 1}]')
        ..writeln(text)
        ..writeln();
    }
    final combined = buffer.toString().trim();

    await _topics.doc(topicId).update({
      'extractedText': combined.isEmpty ? null : combined,
      'pageCount': pages.length,
      'textUpdatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> saveStudyPack(String topicId, StudyPack pack) async {
    final old = await _questions(topicId).get();
    final batch = _db.batch();
    for (final doc in old.docs) {
      batch.delete(doc.reference);
    }
    for (final q in pack.questions) {
      batch.set(_questions(topicId).doc(), q.toMap());
    }
    batch.update(_topics.doc(topicId), {
      'summary': pack.summary,
      'shortNotes': pack.notesMarkdown,
      'questionCount': pack.questions.length,
      'groundedCount': pack.groundedCount,
      'notesGeneratedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<List<QuizQuestion>> getQuestions(String topicId) async {
    final snap = await _questions(topicId).orderBy('order').get();
    return snap.docs.map(QuizQuestion.fromDoc).toList();
  }
  Future<void> saveAttempt(QuizAttempt attempt) async {
    final batch = _db.batch();
    batch.set(_attempts.doc(), attempt.toMap());
    if (!attempt.isRetry) {
      batch.update(_topics.doc(attempt.topicId), {
        'lastScore': attempt.score,
        'lastQuizAt': FieldValue.serverTimestamp(),
        'attemptCount': FieldValue.increment(1),
      });
    }
    await batch.commit();
  }
}
