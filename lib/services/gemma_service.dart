import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart' show rootBundle, MethodChannel;
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GemmaModelChoice {
  final String label;
  final String url;
  final int sizeBytes;
  final ModelType type;
  const GemmaModelChoice({
    required this.label,
    required this.url,
    required this.sizeBytes,
    required this.type,
  });

  static const e2b = GemmaModelChoice(
    label: 'Gemma 4 E2B (2.4 GB)',
    url:
        'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm',
    sizeBytes: 2400000000,
    type: ModelType.gemma4,
  );
}

class FoodRecognitionResult {
  final List<RecognisedDish> dishes;
  final String? sceneNotes;
  final String rawText;
  const FoodRecognitionResult({
    required this.dishes,
    this.sceneNotes,
    required this.rawText,
  });
}

class RecognisedDish {
  final String key;
  final String displayName;
  final String portion;
  final int gramsEstimate;
  final double confidence;
  final bool looksOily;
  final bool looksRestaurantStyle;
  final bool hasVisibleGhee;

  const RecognisedDish({
    required this.key,
    required this.displayName,
    required this.portion,
    required this.gramsEstimate,
    required this.confidence,
    required this.looksOily,
    required this.looksRestaurantStyle,
    required this.hasVisibleGhee,
  });

  factory RecognisedDish.fromJson(Map<String, dynamic> j) => RecognisedDish(
        key: (j['name'] as String?)?.toLowerCase().replaceAll(' ', '_') ??
            'unknown',
        displayName:
            (j['display_name'] as String?) ?? (j['name'] as String?) ?? 'Unknown',
        portion: (j['portion'] as String?) ?? 'medium',
        gramsEstimate: (j['grams_estimate'] as num?)?.toInt() ?? 150,
        confidence: ((j['confidence'] as num?) ?? 0.5).toDouble(),
        looksOily: (j['looks_oily'] as bool?) ?? false,
        looksRestaurantStyle: (j['looks_restaurant_style'] as bool?) ?? false,
        hasVisibleGhee: (j['has_visible_ghee'] as bool?) ?? false,
      );
}

class ModelDownloadProgress {
  final double percent;
  final String status;
  const ModelDownloadProgress(this.percent, this.status);
}

class GemmaService {
  static const _kHfTokenKey = 'hf_token';
  static const _kModelInstalledKey = 'gemma_model_installed';

  String? _prompt;
  InferenceModel? _model;
  Future<void>? _warmingFuture;
  bool get isReady => _model != null;
  bool get isWarming => _warmingFuture != null && _model == null;
  InferenceModel? get activeModel => _model;

  Future<bool> isInstalled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kModelInstalledKey) ?? false;
  }

  Future<void> clearInstalled() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kModelInstalledKey);
    _model = null;
    // Use flutter_gemma's uninstall so its internal "installed" metadata is
    // cleared too — otherwise install() will see isInstalled=true and skip
    // the real download, leaving the active spec pointing at a stale path.
    try {
      await FlutterGemma.uninstallModel('gemma-4-E2B-it.litertlm');
    } catch (_) {}
    // Belt-and-braces: also wipe any stray file the scanner can find.
    for (final dir in [
      await getApplicationDocumentsDirectory(),
      await getApplicationSupportDirectory(),
    ]) {
      final found = await _findLitertlm(dir);
      if (found != null) {
        try { await found.delete(); } catch (_) {}
      }
    }
  }

  Future<void> saveHfToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kHfTokenKey, token.trim());
  }

  Future<String?> getHfToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kHfTokenKey);
  }

  Future<void> install(
    GemmaModelChoice choice,
    void Function(ModelDownloadProgress) onProgress,
  ) async {
    // Wipe any stale model file (e.g. from iCloud restore) before downloading
    // — otherwise flutter_gemma sees the file on disk and skips the download.
    await clearInstalled();
    final token = await getHfToken();
    onProgress(const ModelDownloadProgress(0, 'Connecting…'));
    final installer = FlutterGemma.installModel(
      modelType: choice.type,
      fileType: ModelFileType.litertlm,
    );
    final fromNet = (token == null || token.isEmpty)
        ? installer.fromNetwork(choice.url)
        : installer.fromNetwork(choice.url, token: token);
    await fromNet
        .withProgress((p) {
          onProgress(
            ModelDownloadProgress(p / 100.0, 'Downloading $p%'),
          );
        })
        .install();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kModelInstalledKey, true);
    await _excludeModelFromICloudBackup();
    onProgress(const ModelDownloadProgress(1.0, 'Installed'));
  }

  // On iOS, mark the downloaded .litertlm as excluded from iCloud backup —
  // a 2.4 GB binary file restored from backup is the #1 source of corrupt
  // engine loads after a reinstall.
  Future<void> _excludeModelFromICloudBackup() async {
    if (!Platform.isIOS) return;
    const channel = MethodChannel('snapeto/ios_fs');
    for (final dir in [
      await getApplicationDocumentsDirectory(),
      await getApplicationSupportDirectory(),
    ]) {
      final found = await _findLitertlm(dir);
      if (found != null) {
        try {
          await channel.invokeMethod('excludeFromBackup', {'path': found.path});
        } catch (_) {}
      }
    }
  }

  Future<void> warmUp() {
    if (_model != null) return Future.value();
    return _warmingFuture ??= _doWarmUp();
  }

  Future<void> _doWarmUp() async {
    try {
      _prompt ??= await rootBundle.loadString('assets/data/gemma_prompt.txt');
      if (!FlutterGemma.hasActiveModel()) {
        await _tryRecoverActiveModel();
      }
      _model = await FlutterGemma.getActiveModel(
        maxTokens: 4096,
        preferredBackend: Platform.isIOS
            ? PreferredBackend.cpu
            : PreferredBackend.gpu,
        supportImage: true,
      );
    } catch (e) {
      // Model file is corrupt or missing — clear the installed flag so the
      // next boot sends the user back to onboarding for a fresh download.
      await clearInstalled();
      rethrow;
    } finally {
      _warmingFuture = null;
    }
  }

  /// flutter_gemma's "active model spec" is in-process and can be lost
  /// across APK reinstalls even though the downloaded file is still on disk.
  /// Scan known directories for the .litertlm file and re-register via
  /// fromFile() so we don't force the user to re-download.
  Future<void> _tryRecoverActiveModel() async {
    final candidates = <Directory>[
      await getApplicationDocumentsDirectory(),
      await getApplicationSupportDirectory(),
    ];
    for (final dir in candidates) {
      try {
        final found = await _findLitertlm(dir);
        if (found != null) {
          await FlutterGemma.installModel(
            modelType: ModelType.gemma4,
            fileType: ModelFileType.litertlm,
          ).fromFile(found.path).install();
          return;
        }
      } catch (_) {}
    }
  }

  Future<File?> _findLitertlm(Directory dir) async {
    if (!await dir.exists()) return null;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File && entity.path.toLowerCase().endsWith('.litertlm')) {
        return entity;
      }
    }
    return null;
  }

  /// Bumped every time a non-chat workflow (e.g. food recognition) hijacks the
  /// underlying flutter_gemma chat session with its own system instruction.
  /// ChatService listens to this and recreates its conversational session so
  /// the JSON-strict food-recognition prompt never leaks into chat replies.
  final ValueNotifier<int> sessionRev = ValueNotifier<int>(0);

  /// flutter_gemma stores ONE active chat per model. Recogniser + chat both
  /// call `model.createChat(...)`, which means a chat reply running while a
  /// new photo is recognised will see its session yanked out mid-stream. We
  /// serialize all model access through this lock.
  Future<T> withLock<T>(Future<T> Function() body) async {
    while (_locked) {
      await _unlockSignal.future;
    }
    _locked = true;
    try {
      return await body();
    } finally {
      _locked = false;
      final completer = _unlockSignal;
      _unlockSignal = Completer<void>();
      completer.complete();
    }
  }

  bool _locked = false;
  Completer<void> _unlockSignal = Completer<void>();

  Future<FoodRecognitionResult> recognise(
    Uint8List imageBytes, {
    String? userContext,
  }) {
    return withLock(() async {
      await warmUp();
      // Ephemeral session — own KV cache initialised only with the strict-JSON
      // system instruction. Closed at the end so no state leaks into the next
      // chat or recognition call. (Researched pattern: MediaPipe LLM lifecycle
      // + flutter_gemma README "Close sessions and models when not needed".)
      final session = await _model!.createSession(
        temperature: 0.0,
        randomSeed: 1,
        topK: 1,
        enableVisionModality: true,
        systemInstruction:
            'You are a strict-JSON food recognition assistant for Indian users tracking Indian meals. Return ONLY a single JSON object as the prompt instructs. No markdown, no prose.',
      );
      try {
        _prompt ??=
            await rootBundle.loadString('assets/data/gemma_prompt.txt');
        final fullPrompt = userContext == null || userContext.isEmpty
            ? _prompt!
            : '${_prompt!}\n\n$userContext';
        await session.addQueryChunk(
          Message.withImages(
            text: fullPrompt,
            imageBytes: [imageBytes],
            isUser: true,
          ),
        );
        final buf = StringBuffer();
        await for (final token in session.getResponseAsync()) {
          buf.write(token);
        }
        final text = buf.toString();
        final clean = _extractJson(text);
        final raw = clean ?? text;
        try {
          final j = jsonDecode(raw) as Map<String, dynamic>;
          final dishesJson = (j['dishes'] as List?) ?? const [];
          final dishes = dishesJson
              .whereType<Map<String, dynamic>>()
              .map(RecognisedDish.fromJson)
              .toList();
          return FoodRecognitionResult(
            dishes: dishes,
            sceneNotes: j['scene_notes'] as String?,
            rawText: text,
          );
        } catch (_) {
          return FoodRecognitionResult(dishes: const [], rawText: text);
        }
      } finally {
        await session.close();
      }
    });
  }

  String? _extractJson(String text) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) return null;
    return text.substring(start, end + 1);
  }

  Future<void> dispose() async {
    await _model?.close();
    _model = null;
  }
}
