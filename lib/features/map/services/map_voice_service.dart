import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter_tts/flutter_tts.dart';

class MapVoiceService {
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _initialized = false;
  bool _disposed = false;

  void Function(String)? _statusCallback;

  bool get isListening => _speech.isListening;

  Future<bool> listen({
    required void Function(String) onResult,
    void Function(String)? onStatus,
    bool vietnamese = true,
  }) async {
    if (_disposed) return false;

    _statusCallback = onStatus;

    try {
      await _tts.stop();

      if (_speech.isListening) {
        await _speech.stop();
      }

      if (!_initialized) {
        _initialized = await _speech.initialize(
          onStatus: (status) {
            if (!_disposed) {
              _statusCallback?.call(status);
            }
          },
          onError: (error) {
            if (!_disposed) {
              _statusCallback?.call('error');
            }
          },
          debugLogging: true,
        );
      }

      if (!_initialized || _disposed) {
        return false;
      }

      final locales = await _speech.locales();

      String? localeId;

      if (vietnamese) {
        for (final locale in locales) {
          if (locale.localeId.toLowerCase().startsWith('vi')) {
            localeId = locale.localeId;
            break;
          }
        }
      }

      localeId ??= (await _speech.systemLocale())?.localeId;

      if (_disposed) return false;

      bool submitted = false;

      await _speech.listen(
        localeId: localeId,
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 4),

        onResult: (result) {
          if (_disposed || submitted) return;

          final words = result.recognizedWords.trim();

          if (result.finalResult && words.isNotEmpty) {
            submitted = true;
            onResult(words);
          }
        },

        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.search,
        ),
      );

      return _speech.isListening;
    } catch (_) {
      return false;
    }
  }

  Future<void> speak(String text, {String language = 'vi-VN'}) async {
    if (_disposed || text.trim().isEmpty) return;

    await _speech.stop();
    await _tts.stop();

    await _tts.setLanguage(language);
    await _tts.setSpeechRate(0.48);
    await _tts.setPitch(1.0);
    await _tts.setVolume(1.0);

    await _tts.speak(text);
  }

  Future<void> stopListening() async {
    await _speech.stop();
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
  }

  Future<void> dispose() async {
    _disposed = true;
    _statusCallback = null;

    await _speech.cancel();
    await _tts.stop();
  }
}
