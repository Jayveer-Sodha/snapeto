import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../models/meal.dart';
import 'context_builder.dart';
import 'db_service.dart';
import 'gemma_service.dart';
import 'macros_service.dart';
import 'profile_service.dart';

/// User-supplied hints captured on the PreRefineScreen, sent to Gemma so it
/// doesn't have to guess these fields from the photo. Each is optional — if
/// `null` we let the model fall back to its own estimate.
class RecognitionHints {
  final PortionSize? portion;
  final Preparation? preparation;
  final OilLevel? oilLevel;
  final bool? hasGhee;
  final String mealType;
  /// User-typed dish hint ("paneer butter masala with two rotis"). Sent to
  /// Gemma as authoritative ground truth — vastly improves accuracy vs the
  /// model guessing from pixels alone.
  final String? dishHint;

  const RecognitionHints({
    this.portion,
    this.preparation,
    this.oilLevel,
    this.hasGhee,
    required this.mealType,
    this.dishHint,
  });
}

enum PendingStatus { queued, recognising, done, error }

/// A snap-in-progress shown on the dashboard before the AI finishes. Has a
/// stable [tempId] so the UI can find/animate it. Once recognition completes
/// we insert a real [Meal] in SQLite, drop this from the queue, and the
/// `mealsRev` notifier pulses so the dashboard re-renders with the real row.
class PendingMeal {
  final String tempId;
  final String photoPath;
  final RecognitionHints hints;
  final DateTime takenAt;
  PendingStatus status;
  String? errorMessage;
  // Real meal id once the job persisted to DB.
  int? resultMealId;

  PendingMeal({
    required this.tempId,
    required this.photoPath,
    required this.hints,
    required this.takenAt,
    this.status = PendingStatus.queued,
    this.errorMessage,
  });
}

/// FIFO recognition queue. Submitting a job appends it to [pending] and the
/// worker loop picks the next queued item one at a time — so two rapid snaps
/// don't fight for the same Gemma engine.
class RecognitionQueue {
  RecognitionQueue({
    required this.gemma,
    required this.db,
    required this.macros,
    required this.ctx,
    required this.profile,
  });

  final GemmaService gemma;
  final DbService db;
  final MacrosService macros;
  final ContextBuilder ctx;
  final ProfileService profile;

  final ValueNotifier<List<PendingMeal>> pending =
      ValueNotifier<List<PendingMeal>>(<PendingMeal>[]);

  bool _running = false;

  /// Enqueue a snap. Returns the temp id so callers can locate it later.
  String submit({
    required String photoPath,
    required RecognitionHints hints,
  }) {
    final tempId =
        'tmp_${DateTime.now().microsecondsSinceEpoch}_${pending.value.length}';
    final job = PendingMeal(
      tempId: tempId,
      photoPath: photoPath,
      hints: hints,
      takenAt: DateTime.now(),
    );
    pending.value = [...pending.value, job];
    _runLoop();
    return tempId;
  }

  Future<void> _runLoop() async {
    if (_running) return;
    _running = true;
    try {
      while (true) {
        final next = pending.value.firstWhereOrNull(
          (j) => j.status == PendingStatus.queued,
        );
        if (next == null) break;
        await _runJob(next);
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _runJob(PendingMeal job) async {
    _updateStatus(job, PendingStatus.recognising);
    try {
      final bytes = await _resizedBytes(job.photoPath);
      final prof = await profile.load();
      final ctxText = await ctx.forRecognition(prof);
      final userContext = _buildContext(ctxText, job.hints);
      final result =
          await gemma.recognise(bytes, userContext: userContext);

      // Build MealItems honouring the user's hints — these override what the
      // AI returned (the user just told us).
      final items = <MealItem>[];
      for (final d in result.dishes) {
        final portion = job.hints.portion ?? _parsePortion(d.portion);
        final preparation = job.hints.preparation ??
            (d.looksRestaurantStyle
                ? Preparation.restaurant
                : Preparation.home);
        final oil = job.hints.oilLevel ??
            (d.looksOily ? OilLevel.oily : OilLevel.normal);
        final ghee = job.hints.hasGhee ?? d.hasVisibleGhee;
        final m = macros.compute(
          dishKey: d.key,
          portion: portion,
          preparation: preparation,
          oilLevel: oil,
          hasGhee: ghee,
          gramsEstimate: d.gramsEstimate,
        );
        items.add(MealItem(
          dishKey: d.key,
          displayName: d.displayName,
          portion: portion,
          gramsEstimate: d.gramsEstimate,
          preparation: preparation,
          oilLevel: oil,
          hasGhee: ghee,
          macros: m,
        ));
      }

      if (items.isEmpty) {
        // Don't silently persist an empty meal — surface it on the dashboard
        // as a failed job so the user can discard or re-try.
        job.errorMessage = result.dishes.isEmpty
            ? 'AI could not identify any dish in this photo. Try a clearer shot.'
            : 'No items matched our food database. Try retake.';
        _updateStatus(job, PendingStatus.error);
        return;
      }
      final id = await db.insertMeal(Meal(
        takenAt: job.takenAt,
        photoPaths: [job.photoPath],
        items: items,
        sceneNotes: result.sceneNotes,
        mealType: job.hints.mealType,
      ));
      job.resultMealId = id;
      _updateStatus(job, PendingStatus.done);
      _remove(job);
    } catch (e) {
      job.errorMessage = '$e';
      _updateStatus(job, PendingStatus.error);
      // Leave failed jobs in the list so the user can see they failed; UI
      // exposes a "retry / discard" affordance.
    }
  }

  String _buildContext(String baseCtx, RecognitionHints hints) {
    final lines = <String>[baseCtx];
    final stated = <String>[];
    if (hints.dishHint != null && hints.dishHint!.isNotEmpty) {
      stated.add('dish description: "${hints.dishHint!}"');
    }
    if (hints.portion != null) {
      stated.add('portion=${hints.portion!.name}');
    }
    if (hints.preparation != null) {
      stated.add('prepared at ${hints.preparation!.name}');
    }
    if (hints.oilLevel != null) {
      stated.add('oil level=${hints.oilLevel!.name}');
    }
    if (hints.hasGhee != null) {
      stated.add('ghee=${hints.hasGhee! ? "yes" : "no"}');
    }
    if (stated.isNotEmpty) {
      lines.add('');
      lines.add(
          '## User-stated ground truth (TRUST these over your own guess)');
      for (final s in stated) {
        lines.add('- $s');
      }
    }
    return lines.join('\n');
  }

  PortionSize _parsePortion(String p) {
    switch (p) {
      case 'small':
        return PortionSize.small;
      case 'large':
        return PortionSize.large;
      case 'extra_large':
        return PortionSize.extraLarge;
      default:
        return PortionSize.medium;
    }
  }

  Future<Uint8List> _resizedBytes(String path) async {
    final raw = await File(path).readAsBytes();
    final decoded = img.decodeImage(raw);
    if (decoded == null) return raw;
    return Uint8List.fromList(
      img.encodeJpg(img.copyResize(decoded, width: 768), quality: 80),
    );
  }

  void _updateStatus(PendingMeal job, PendingStatus s) {
    job.status = s;
    pending.value = List<PendingMeal>.from(pending.value);
  }

  void _remove(PendingMeal job) {
    pending.value =
        pending.value.where((j) => j.tempId != job.tempId).toList();
  }

  void discard(String tempId) {
    pending.value = pending.value.where((j) => j.tempId != tempId).toList();
  }
}

extension _FirstWhereOrNull<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (final v in this) {
      if (test(v)) return v;
    }
    return null;
  }
}
