import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_gemma/flutter_gemma.dart';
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
        'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it-litert-lm.litertlm',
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
  bool get isReady => _model != null;

  Future<bool> isInstalled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kModelInstalledKey) ?? false;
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
    final token = await getHfToken();
    if (token == null || token.isEmpty) {
      throw StateError(
        'HuggingFace token missing. Save it in onboarding first.',
      );
    }
    onProgress(const ModelDownloadProgress(0, 'Connecting…'));
    await FlutterGemma.installModel(modelType: choice.type)
        .fromNetwork(choice.url, token: token)
        .withProgress((p) {
          onProgress(
            ModelDownloadProgress(p / 100.0, 'Downloading $p%'),
          );
        })
        .install();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kModelInstalledKey, true);
    onProgress(const ModelDownloadProgress(1.0, 'Installed'));
  }

  Future<void> warmUp() async {
    if (_model != null) return;
    _prompt ??= await rootBundle.loadString('assets/data/gemma_prompt.txt');
    _model = await FlutterGemma.getActiveModel(
      maxTokens: 1024,
      preferredBackend: PreferredBackend.gpu,
      supportImage: true,
    );
  }

  Future<FoodRecognitionResult> recognise(Uint8List imageBytes) async {
    await warmUp();
    final chat = await _model!.createChat(
      systemInstruction:
          'You are a strict-JSON food recognition assistant. Return ONLY a single JSON object as the prompt instructs. No markdown, no prose.',
    );
    await chat.addQueryChunk(
      Message.withImages(
        text: _prompt!,
        imageBytes: [imageBytes],
        isUser: true,
      ),
    );
    final response = await chat.generateChatResponse();
    final text = response is TextResponse ? response.token : response.toString();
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
