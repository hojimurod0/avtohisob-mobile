import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Ovozli bildirishnomalar (Text-to-Speech) xizmati.
/// Bildirishnoma kelganda yoki hodisa yuz berganda matnni ovoz chiqarib aytadi.
class VoiceService {
  VoiceService({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  bool _initialized = false;
  // O'zbekcha TTS ovoz chiqarish talab qilinmagani sababli o'chirilgan
  bool enabled = false;

  Future<void> init() async {
    if (_initialized) return;
    try {
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);

      // Agar o'zbek tili mavjud bo'lsa uz-UZ, aks holda standart ovoz
      final langs = await _tts.getLanguages;
      if (langs is List) {
        final langList = langs.map((e) => e.toString().toLowerCase()).toList();
        if (langList.any((l) => l.contains('uz'))) {
          await _tts.setLanguage('uz-UZ');
        } else if (langList.any((l) => l.contains('ru'))) {
          await _tts.setLanguage('ru-RU');
        }
      }
      _initialized = true;
    } catch (e) {
      debugPrint('VoiceService init error: $e');
    }
  }

  Future<void> speak(String text) async {
    if (!enabled || text.trim().isEmpty) return;
    try {
      if (!_initialized) await init();
      await _tts.stop();
      await _tts.speak(text);
    } catch (e) {
      debugPrint('VoiceService speak error: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
