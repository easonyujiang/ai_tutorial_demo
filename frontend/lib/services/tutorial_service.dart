import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../data/demo_tutorials.dart';
import '../models/tutorial.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  const ApiException(this.statusCode, this.message);
  @override
  String toString() => 'ApiException($statusCode): $message';
}

class TutorialService {
  final String baseUrl;
  final Duration timeout;

  const TutorialService({required this.baseUrl, this.timeout = const Duration(seconds: 30)});

  static const List<Map<String, dynamic>> demoSkillSeeds = [
    {
      'title': '小米手机隐私相关设置操作指南',
      'description': '教你如何在小米手机设置中找到和管理隐私相关选项，包括辅助功能设置',
      'device_allowlist': 'Xiaomi',
      'os_allowlist': 'MIUI 14',
      'launch_package': 'com.android.settings',
      'launch_activity': '',
      'video_url': '/videos/2e95bf25b68d43de9c89491a6ca0f923.mp4',
      'steps': [
        {
          'instruction': '进入手机设置中的隐私设置页面',
          'target_text': '隐私设置',
          'target_type': 'text',
          'target_description': '页面标题为“隐私设置”',
          'page_description': '手机设置界面，显示隐私相关选项',
        },
        {
          'instruction': '在设置页面中找到并进入“辅助功能设置”',
          'target_text': '辅助功能设置',
          'target_type': 'text',
          'target_description': '页面标题为“辅助功能设置”',
          'page_description': '手机设置界面，显示辅助功能相关选项',
        },
      ],
    },
    {
      'title': '在应用商店搜索APK Pure并查看MIUI14修复信息',
      'description': '通过小米应用商店搜索APK Pure应用，检查更新并查看MIUI14修复相关内容',
      'device_allowlist': 'Xiaomi',
      'os_allowlist': 'MIUI 14',
      'launch_package': 'com.xiaomi.market',
      'launch_activity': '',
      'video_url': '/videos/a2d984223f59470f895238573c105cb4.mp4',
      'steps': [
        {
          'instruction': '在应用商店中搜索“APK Pure”',
          'target_text': 'APK Pure',
          'target_type': 'text',
          'target_description': '搜索框中输入的文字',
          'page_description': '应用商店搜索页面',
        },
        {
          'instruction': '找到APK Pure应用并检查更新',
          'target_text': '找到更新',
          'target_type': 'text',
          'target_description': '页面中显示的“找到更新”按钮',
          'page_description': 'APK Pure应用更新页面',
        },
        {
          'instruction': '查看MIUI14修复相关内容',
          'target_text': '',
          'target_type': 'icon',
          'target_description': '',
          'page_description': '展示手机参数及MIUI14修复信息的页面',
        },
      ],
    },
    {
      'title': '手机管家隐私保护与传感器权限设置教程',
      'description': '通过手机管家应用进入隐私保护，管理应用传感器权限，防止摇一摇广告跳转',
      'device_allowlist': 'Xiaomi',
      'os_allowlist': 'MIUI 14',
      'launch_package': 'com.miui.securitycenter',
      'launch_activity': '',
      'video_url': '/videos/40ef1d2aaf034c28a2ca15c8ea1c78eb.mp4',
      'steps': [
        {
          'instruction': '打开手机管家应用',
          'target_text': '',
          'target_type': 'icon',
          'target_description': '',
          'page_description': '手机桌面或应用列表页面',
        },
        {
          'instruction': '在手机管家中找到并点击“隐私保护”选项',
          'target_text': '隐私保护',
          'target_type': 'text',
          'target_description': '位于手机管家界面中的菜单项',
          'page_description': '手机管家主界面',
        },
        {
          'instruction': '在隐私保护页面中找到并点击“滑到保护”选项',
          'target_text': '滑到保护',
          'target_type': 'text',
          'target_description': '隐私保护子菜单中的选项',
          'page_description': '隐私保护设置页面',
        },
        {
          'instruction': '进入滑到保护设置后，找到并点击“应用权限设置”选项',
          'target_text': '应用权限设置',
          'target_type': 'text',
          'target_description': '滑到保护页面中的选项',
          'page_description': '滑到保护设置页面',
        },
        {
          'instruction': '在应用权限设置中找到并操作“获取加速传感器信息”相关设置',
          'target_text': '获取加速传感器信息',
          'target_type': 'text',
          'target_description': '应用权限设置中的权限项',
          'page_description': '应用权限设置页面',
        },
      ],
    },
  ];

  bool _shouldRetry(int statusCode) {
    return statusCode == 408 || statusCode == 429 || statusCode == 502 || statusCode == 503 || statusCode == 504;
  }

  Future<http.Response> _requestWithRetry(Future<http.Response> Function() fn) async {
    const delays = [Duration(milliseconds: 300), Duration(milliseconds: 800)];
    for (var attempt = 0; attempt <= delays.length; attempt++) {
      try {
        final response = await fn();
        if (response.statusCode >= 200 && response.statusCode < 300) return response;
        if (attempt < delays.length && _shouldRetry(response.statusCode)) {
          await Future.delayed(delays[attempt]);
          continue;
        }
        return response;
      } on TimeoutException {
        if (attempt < delays.length) {
          await Future.delayed(delays[attempt]);
          continue;
        }
        rethrow;
      } on http.ClientException {
        if (attempt < delays.length) {
          await Future.delayed(delays[attempt]);
          continue;
        }
        rethrow;
      }
    }
    return fn();
  }

  Future<Map<String, dynamic>> _post(String path, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse('$baseUrl$path');
    try {
      final response = await _requestWithRetry(() {
        if (body != null) {
          return http.post(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode(body)).timeout(timeout);
        }
        return http.post(uri, headers: {'Content-Type': 'application/json'}).timeout(timeout);
      });
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(response.statusCode, _extractMessage(response.body));
      }
      return jsonDecode(response.body) as Map<String, dynamic>;
    } on TimeoutException {
      throw ApiException(408, '请求超时，请检查网络连接');
    } on http.ClientException {
      throw const ApiException(503, '网络异常，请检查网络连接');
    }
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final uri = Uri.parse('$baseUrl$path');
    try {
      final response = await _requestWithRetry(() {
        return http.get(uri, headers: {'Content-Type': 'application/json'}).timeout(timeout);
      });
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(response.statusCode, _extractMessage(response.body));
      }
      return jsonDecode(response.body) as Map<String, dynamic>;
    } on TimeoutException {
      throw ApiException(408, '请求超时，请检查网络连接');
    } on http.ClientException {
      throw const ApiException(503, '网络异常，请检查网络连接');
    }
  }

  Future<List<dynamic>> _getList(String path) async {
    final uri = Uri.parse('$baseUrl$path');
    try {
      final response = await _requestWithRetry(() {
        return http.get(uri, headers: {'Content-Type': 'application/json'}).timeout(timeout);
      });
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(response.statusCode, _extractMessage(response.body));
      }
      final decoded = jsonDecode(response.body);
      if (decoded is List) return decoded;
      throw ApiException(500, '接口返回格式错误：期望数组');
    } on TimeoutException {
      throw ApiException(408, '请求超时，请检查网络连接');
    } on http.ClientException {
      throw const ApiException(503, '网络异常，请检查网络连接');
    }
  }

  String _extractMessage(String body) {
    try {
      final data = jsonDecode(body);
      return data['detail'] ?? data['message'] ?? body;
    } catch (_) {
      return body;
    }
  }

  Future<String> createSession(String videoUrl) async {
    final data = await _post('/api/v1/tutorial/create', body: {'url': videoUrl});
    return data['session_id'] as String;
  }

  Future<SessionStatusData> getStatus(String sessionId) async {
    final data = await _get('/api/v1/tutorial/$sessionId/status');
    return SessionStatusData.fromJson(data);
  }

  Future<bool> waitForReady(String sessionId, {int intervalMs = 1000, int maxRetries = 120}) async {
    for (int i = 0; i < maxRetries; i++) {
      final status = await getStatus(sessionId);
      if (status.status == 'ready') return true;
      if (status.status == 'error') {
        throw ApiException(500, status.errorMessage.isNotEmpty ? status.errorMessage : '分析失败');
      }
      await Future.delayed(Duration(milliseconds: intervalMs));
    }
    throw ApiException(408, '教程分析超时，请稍后重试');
  }

  Future<ExecuteData> executeStep(String sessionId) async {
    final data = await _post('/api/v1/tutorial/$sessionId/execute');
    return ExecuteData.fromJson(data);
  }

  Future<OcrResultData> uploadScreenshot(String sessionId, int stepIndex, String imageBase64, int screenWidth, int screenHeight) async {
    final data = await _post('/api/v1/tutorial/$sessionId/screenshot', body: {
      'step_index': stepIndex,
      'image_base64': imageBase64,
      'screen_width': screenWidth,
      'screen_height': screenHeight,
    });
    return OcrResultData.fromJson(data);
  }

  Future<StepActionData> confirmStep(String sessionId, int stepIndex) async {
    final data = await _post('/api/v1/tutorial/$sessionId/confirm', body: {'step_index': stepIndex});
    return StepActionData.fromJson(data);
  }

  Future<StepActionData> skipStep(String sessionId, int stepIndex, {String reason = ''}) async {
    final data = await _post('/api/v1/tutorial/$sessionId/skip', body: {'step_index': stepIndex, 'reason': reason});
    return StepActionData.fromJson(data);
  }

  Future<Map<String, dynamic>> cancelSession(String sessionId) async {
    final uri = Uri.parse('$baseUrl/api/v1/tutorial/$sessionId');
    try {
      final response = await http.delete(uri).timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(response.statusCode, _extractMessage(response.body));
      }
      return jsonDecode(response.body) as Map<String, dynamic>;
    } on TimeoutException {
      throw ApiException(408, '请求超时，请检查网络连接');
    }
  }

  Future<List<Map<String, dynamic>>> fetchSkills() async {
    final raw = await _getList('/api/skills');
    return raw.map((e) => e as Map<String, dynamic>).toList();
  }

  Future<Map<String, dynamic>> createSkill(Map<String, dynamic> body) async {
    return await _post('/api/skills', body: body);
  }

  Future<int> seedDemoSkills({bool force = false}) async {
    final existing = await fetchSkills();
    final existingTitles = existing.map((e) => (e['title'] ?? '') as String).toSet();
    var created = 0;
    for (final seed in demoSkillSeeds) {
      final title = (seed['title'] ?? '') as String;
      if (!force && existingTitles.contains(title)) continue;
      await createSkill(seed);
      created += 1;
    }
    return created;
  }

  Future<Map<String, dynamic>> analyzeUrlForSkill(String videoUrl) async {
    return await _post('/api/skills/analyze', body: {'url': videoUrl});
  }

  Future<List<Map<String, dynamic>>> fetchDemos() async {
    final raw = await _getList('/api/videos/demos');
    return raw.map((e) => e as Map<String, dynamic>).toList();
  }

  Future<Map<String, dynamic>> fetchDemo(String demoId) async {
    return await _get('/api/videos/demos/$demoId');
  }

  // ── Agent API ──

  Future<Map<String, dynamic>> agentChat(String sessionId, String text) async {
    return await _post('/api/agent/chat', body: {'session_id': sessionId, 'text': text});
  }

  Future<Map<String, dynamic>> agentStep(String sessionId, String action) async {
    return await _post('/api/agent/step', body: {'session_id': sessionId, 'action': action});
  }
}


class MockTutorialService extends TutorialService {
  final Tutorial _demoTutorial = DemoTutorials.wifiTutorial;

  MockTutorialService() : super(baseUrl: 'http://localhost:8000');

  @override
  Future<String> createSession(String videoUrl) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return 'mock_session_001';
  }

  @override
  Future<bool> waitForReady(String sessionId, {int intervalMs = 2000, int maxRetries = 150}) async {
    await Future.delayed(const Duration(seconds: 2));
    return true;
  }

  @override
  Future<SessionStatusData> getStatus(String sessionId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return SessionStatusData(
      sessionId: sessionId,
      status: 'ready',
      title: _demoTutorial.title,
      totalSteps: _demoTutorial.steps.length,
      currentStep: 0,
      steps: _demoTutorial.steps,
    );
  }

  @override
  Future<ExecuteData> executeStep(String sessionId) async {
    await Future.delayed(const Duration(milliseconds: 200));
    final steps = _demoTutorial.steps;
    return ExecuteData(
      completed: false,
      stepIndex: 0,
      totalSteps: steps.length,
      instruction: steps[0].instruction,
      targetText: steps[0].targetText,
      pageDescription: steps[0].pageDescription,
    );
  }

  @override
  Future<StepActionData> confirmStep(String sessionId, int stepIndex) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return StepActionData(ok: true, nextStep: stepIndex + 1);
  }

  @override
  Future<StepActionData> skipStep(String sessionId, int stepIndex, {String reason = ''}) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return StepActionData(ok: true, nextStep: stepIndex + 1);
  }
}
