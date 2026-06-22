import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config.dart';

class WorkflowService {
  static final String _baseUrl = '${AppConfig.backendUrl}/api/workflow';

  static Future<Map<String, dynamic>> startWorkflow({
    required String project,
    required String task,
    double durationHours = 4,
    String? notifyChatId,
  }) async {
    final body = <String, dynamic>{
      'project': project,
      'task': task,
      'duration_hours': durationHours,
    };
    if (notifyChatId != null) {
      body['notify_chat_id'] = notifyChatId;
    }
    final response = await http.post(
      Uri.parse('$_baseUrl/start'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['detail']?.toString() ?? '启动失败');
    }
    return data;
  }

  static Future<Map<String, dynamic>> stopWorkflow(String workflowId) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/stop'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'workflow_id': workflowId}),
    );
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['detail']?.toString() ?? '停止失败');
    }
    return data;
  }

  static Future<List<dynamic>> getStatus() async {
    final response = await http.get(Uri.parse('$_baseUrl/status'));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['detail']?.toString() ?? '获取状态失败');
    }
    return data['workflows'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> getLogs(String workflowId, String component) async {
    final response = await http.get(Uri.parse('$_baseUrl/logs/$workflowId/$component'));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['detail']?.toString() ?? '获取日志失败');
    }
    return data;
  }
}
