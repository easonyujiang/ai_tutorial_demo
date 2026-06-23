import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// 语音服务 — 封装语音识别（ASR）与语音合成（TTS）
///
/// - ASR: 使用 speech_to_text 包，底层在 Web 端走 Web Speech API，
///   移动端走系统原生识别。
/// - TTS: 使用 flutter_tts 包，支持 Android / iOS / Web。
class VoiceService {
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _speechInitialized = false;
  bool _ttsInitialized = false;

  /// 初始化语音识别
  Future<bool> _initSpeech() async {
    if (_speechInitialized) return true;
    try {
      _speechInitialized = await _speech.initialize(
        onError: (e) => debugPrint('语音识别错误: $e'),
        onStatus: (s) => debugPrint('语音识别状态: $s'),
      );
    } catch (e) {
      debugPrint('语音识别初始化失败（已忽略）: $e');
      _speechInitialized = false;
    }
    return _speechInitialized;
  }

  /// 初始化语音合成
  Future<void> _initTts() async {
    if (_ttsInitialized) return;
    try {
      await _tts.setLanguage('zh-CN');
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      // 静默处理 TTS 内部事件，避免控制台报错
      _tts.setErrorHandler((msg) => debugPrint('TTS 错误（已忽略）: $msg'));
      _tts.setStartHandler(() {});
      _tts.setCompletionHandler(() {});
      _ttsInitialized = true;
    } catch (e) {
      debugPrint('TTS 初始化失败（已忽略）: $e');
    }
  }

  /// 开始监听并返回识别到的文字
  ///
  /// [listenFor] 最长监听时间，默认 10 秒
  /// [pauseFor] 停顿多久视为结束，默认 3 秒
  Future<String> startListening({
    Duration listenFor = const Duration(seconds: 10),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    final ok = await _initSpeech();
    if (!ok) throw Exception('语音识别初始化失败，请检查麦克风权限');

    final completer = Completer<String>();
    var latest = '';

    await _speech.listen(
      onResult: (result) {
        latest = result.recognizedWords;
        if (result.finalResult && !completer.isCompleted) {
          completer.complete(latest);
        }
      },
      listenFor: listenFor,
      pauseFor: pauseFor,
      localeId: 'zh_CN',
      listenOptions: SpeechListenOptions(
        cancelOnError: true,
        partialResults: true,
      ),
    );

    // 超时兜底：即使未收到 finalResult 也返回已识别的文字
    Timer(listenFor + const Duration(seconds: 1), () {
      if (!completer.isCompleted) {
        completer.complete(latest);
      }
    });

    return completer.future;
  }

  /// 停止监听
  Future<void> stopListening() async {
    if (_speechInitialized) {
      await _speech.stop();
    }
  }

  /// 语音播报文字
  Future<void> speak(String text) async {
    final t = text.trim();
    if (t.isEmpty) return;
    try {
      await _initTts();
      await _tts.speak(t);
    } catch (e) {
      // Web 端某些浏览器/上下文不支持语音合成，静默忽略避免阻塞交互
      debugPrint('TTS 播报失败（已忽略）: $e');
    }
  }

  /// 停止播报
  Future<void> stopSpeaking() async {
    if (_ttsInitialized) {
      await _tts.stop();
    }
  }

  static void debugPrint(String message) {
    // ignore: avoid_print
    print(message);
  }

  // ── 旧接口兼容（VoiceController 仍引用）──────────────────────────────

  /// 兼容旧版音频流接口，实际不再产生真实音频数据。
  Future<Stream<Uint8List>> startAudioStream({bool demoMode = false}) async {
    final ctrl = StreamController<Uint8List>.broadcast();
    Future.delayed(const Duration(milliseconds: 100), ctrl.close);
    return ctrl.stream;
  }

  /// 兼容旧版停止音频流接口。
  Future<void> stopAudioStream() async {
    await stopListening();
  }
}
