import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:firebase_ai/firebase_ai.dart';

import '../core/constants/ai_config.dart';
import '../models/quiz_question.dart';
import '../models/study_pack.dart';
import 'ocr_service.dart';

class AiFailure implements Exception {
  AiFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

class MistakeExplanation {
  const MistakeExplanation({required this.explanation, required this.tip});
  final String explanation;
  final String tip;
}

class AiService {
  AiService({Random? random}) : _random = random ?? Random();

  final Random _random;

  GenerativeModel _model({double temperature = 0.3, Schema? schema}) {
    return FirebaseAI.googleAI().generativeModel(
      model: AiConfig.model,
      generationConfig: GenerationConfig(
        temperature: temperature,
        responseMimeType: schema == null ? null : 'application/json',
        responseSchema: schema,
      ),
    );
  }

  Future<String> readPageImage(String imagePath) async {
    final bytes = await File(imagePath).readAsBytes();
    final lower = imagePath.toLowerCase();
    final mimeType = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';

    const prompt = '''
You are transcribing a photo of a student's study notes.
Write out ALL of the text in the image, exactly as written, in reading order.
- Keep headings and line breaks.
- If there is a diagram or mind map, write it as an indented list that keeps the structure.
- Fix nothing except obvious handwriting misreads; do not add, explain or summarise anything.
- If a word cannot be read, write [unclear].
Return plain text only.''';

    final response = await _guard(() => _model(temperature: 0).generateContent([
          Content.multi([TextPart(prompt), InlineDataPart(mimeType, bytes)]),
        ]));
    final text = OcrService.clean(response.text ?? '');
    if (text.isEmpty) throw AiFailure('The AI could not find any text in this image.');
    return text;
  }

  static int questionCountFor(String notes) {
    final words = notes.trim().split(RegExp(r'\s+')).length;
    return (words ~/ AiConfig.wordsPerQuestion).clamp(AiConfig.minQuestions, AiConfig.maxQuestions);
  }

  Future<StudyPack> generateStudyPack({
    required String subjectName,
    required String topicName,
    required String notes,
  }) async {
    final trimmedNotes =
        notes.length > AiConfig.maxNotesChars ? notes.substring(0, AiConfig.maxNotesChars) : notes;
    final count = questionCountFor(trimmedNotes);

    final schema = Schema.object(properties: {
      'summary': Schema.string(description: 'A 3 to 5 sentence summary of the notes.'),
      'sections': Schema.array(
        description: 'Short notes grouped into 3 to 7 sub-topics.',
        items: Schema.object(properties: {
          'heading': Schema.string(description: 'Short sub-topic heading.'),
          'points': Schema.array(
            description: '2 to 6 concise bullet points.',
            items: Schema.string(),
          ),
        }),
      ),
      'questions': Schema.array(
        description: 'Multiple-choice questions.',
        items: Schema.object(properties: {
          'question': Schema.string(),
          'options': Schema.array(description: 'Exactly 4 answer options.', items: Schema.string()),
          'correctIndex': Schema.integer(description: 'Index (0 to 3) of the correct option.'),
          'subtopic': Schema.string(description: 'Exactly one of the section headings.'),
          'sourceQuote': Schema.string(
            description: 'The exact sentence or phrase from the notes that supports the answer, copied word for word.',
          ),
          'difficulty': Schema.string(description: 'easy, medium or hard'),
        }),
      ),
    });

    final prompt = '''
You are a study assistant helping a university student revise.
Subject: $subjectName
Topic: $topicName

Use ONLY the student's notes below. The notes were extracted from photos and may contain
spelling or OCR mistakes: silently correct obvious mistakes, but never add facts, examples
or definitions that are not in the notes.

Produce:
1. "summary": 3 to 5 sentences covering the main ideas.
2. "sections": short notes grouped into 3 to 7 sub-topics, each with 2 to 6 concise bullet points.
3. "questions": exactly $count multiple-choice questions that test understanding, not just wording.
   - Each has exactly 4 options and only one correct answer.
   - Wrong options must be plausible. Do not use "All of the above" or "None of the above".
   - "subtopic" must match one of the section headings exactly.
   - "sourceQuote" must be copied word for word from the notes.
   - Mix easy, medium and hard questions, and cover every section.

NOTES:
<<<
$trimmedNotes
>>>''';

    final response = await _guard(() => _model(schema: schema).generateContent([Content.text(prompt)]));
    return _parseStudyPack(response.text, trimmedNotes);
  }

  StudyPack _parseStudyPack(String? raw, String notes) {
    if (raw == null || raw.trim().isEmpty) throw AiFailure('The AI returned an empty response. Please try again.');

    Map<String, dynamic> json;
    try {
      json = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      throw AiFailure('The AI response could not be read. Please try again.');
    }

    final sections = <NoteSection>[];
    for (final s in (json['sections'] as List? ?? const [])) {
      if (s is! Map) continue;
      final heading = (s['heading'] ?? '').toString().trim();
      final points = (s['points'] as List? ?? const [])
          .map((p) => p.toString().trim())
          .where((p) => p.isNotEmpty)
          .toList();
      if (heading.isNotEmpty && points.isNotEmpty) {
        sections.add(NoteSection(heading: heading, points: points));
      }
    }

    final normalisedNotes = _normalise(notes);
    final questions = <QuizQuestion>[];
    for (final q in (json['questions'] as List? ?? const [])) {
      if (q is! Map) continue;
      final options = (q['options'] as List? ?? const []).map((o) => o.toString().trim()).toList();
      final correct = (q['correctIndex'] as num?)?.toInt() ?? -1;
      final text = (q['question'] ?? '').toString().trim();

      if (text.isEmpty || options.length != 4 || correct < 0 || correct > 3) continue;
      if (options.any((o) => o.isEmpty) || options.toSet().length != 4) continue;

      final correctText = options[correct];
      options.shuffle(_random);

      final quote = (q['sourceQuote'] ?? '').toString().trim();
      final grounded = quote.isNotEmpty && normalisedNotes.contains(_normalise(quote));

      questions.add(QuizQuestion(
        question: text,
        options: options,
        correctIndex: options.indexOf(correctText),
        subtopic: (q['subtopic'] ?? 'General').toString().trim(),
        sourceQuote: quote,
        difficulty: (q['difficulty'] ?? 'medium').toString().trim().toLowerCase(),
        grounded: grounded,
        order: questions.length,
      ));
    }

    final summary = (json['summary'] ?? '').toString().trim();
    if (summary.isEmpty || sections.isEmpty || questions.isEmpty) {
      throw AiFailure('The AI response was incomplete. Please try again.');
    }
    return StudyPack(summary: summary, sections: sections, questions: questions);
  }

  Future<MistakeExplanation> explainMistake({
    required String subjectName,
    required String topicName,
    required QuizQuestion question,
    required int selectedIndex,
    required List<String> passages,
  }) async {
    const letters = ['A', 'B', 'C', 'D'];
    final options = [
      for (var i = 0; i < question.options.length; i++) '${letters[i]}. ${question.options[i]}',
    ].join('\n');
    final notes = passages.isEmpty
        ? '(No matching passage was found in the notes.)'
        : [for (var i = 0; i < passages.length; i++) 'Passage ${i + 1}:\n${passages[i]}'].join('\n\n');

    final schema = Schema.object(properties: {
      'explanation': Schema.string(
        description: '2 to 4 short sentences: why the correct answer is right and why the chosen answer is wrong.',
      ),
      'tip': Schema.string(description: 'One short sentence to help remember the idea.'),
    });

    final prompt = """
A university student answered a revision question incorrectly.
Subject: $subjectName
Topic: $topicName

Question: ${question.question}
Options:
$options

The student chose: ${letters[selectedIndex]}. ${question.options[selectedIndex]}
The correct answer is: ${letters[question.correctIndex]}. ${question.correctAnswer}

Explain the mistake using ONLY the passages from the student's own notes below.
Use simple, friendly language and speak to the student as "you".
If the passages do not contain enough information, say so honestly instead of guessing.

NOTES:
<<<
$notes
>>>""";

    final response = await _guard(() => _model(schema: schema).generateContent([Content.text(prompt)]));
    final raw = response.text;
    if (raw == null || raw.trim().isEmpty) {
      throw AiFailure('The AI returned an empty explanation. Please try again.');
    }
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final explanation = (json['explanation'] ?? '').toString().trim();
      if (explanation.isEmpty) throw const FormatException();
      return MistakeExplanation(explanation: explanation, tip: (json['tip'] ?? '').toString().trim());
    } catch (_) {
      throw AiFailure('The explanation could not be read. Please try again.');
    }
  }

  static String _normalise(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  Future<GenerateContentResponse> _guard(Future<GenerateContentResponse> Function() call) async {
    try {
      return await call().timeout(const Duration(seconds: 90));
    } on AiFailure {
      rethrow;
    } catch (e) {
      final msg = e.toString();
      final lower = msg.toLowerCase();
      if (lower.contains('timeout')) {
        throw AiFailure('The AI took too long to respond. Check your connection and try again.');
      }
      if (lower.contains('quota') || lower.contains('429') || lower.contains('resource_exhausted')) {
        throw AiFailure('The free AI limit was reached. Please wait a minute and try again.');
      }
      if (lower.contains('api has not been used') ||
          lower.contains('not enabled') ||
          lower.contains('permission') ||
          lower.contains('api key')) {
        throw AiFailure('Firebase AI Logic is not set up for this project yet. ($msg)');
      }
      if (lower.contains('not found') && lower.contains('model')) {
        throw AiFailure('The AI model "${AiConfig.model}" is not available. Update it in ai_config.dart. ($msg)');
      }
      if (lower.contains('socket') || lower.contains('network') || lower.contains('host')) {
        throw AiFailure('No internet connection. Please check and try again.');
      }
      throw AiFailure('AI request failed: $msg');
    }
  }
}
