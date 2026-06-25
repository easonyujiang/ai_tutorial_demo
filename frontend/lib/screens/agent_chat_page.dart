import 'package:flutter/material.dart';

import 'package:uuid/uuid.dart';
import '../config.dart';
import '../models/tutorial.dart';
import '../services/tutorial_service.dart';
import '../services/voice_service.dart';
import '../theme/app_colors.dart';
import '../utils/highlight_rects.dart';
import 'tutorial_player_page.dart';

/// Agent 对话首页 — 默认首页
///
/// 用户输入文字或语音 → Agent 返回 tool_call →
/// show_cards → 卡片列表（点击进入引导）
/// show_step → 内嵌播放器（遮罩+气泡+步骤导航）
/// execute_step → 内嵌播放器带「自动执行」按钮（Android）
/// search_result → 搜索结果
/// complete_task → 完成摘要

class AgentChatPage extends StatefulWidget {
  const AgentChatPage({super.key});

  @override
  State<AgentChatPage> createState() => _AgentChatPageState();
}

class _AgentChatPageState extends State<AgentChatPage> {
  final _textCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _uuid = const Uuid();
  final _service = TutorialService(baseUrl: AppConfig.backendUrl);
  final _voice = VoiceService();
  final _messages = <_ChatItem>[];
  late String _sessionId;
  bool _loading = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _sessionId = _uuid.v4();
    _loadGreeting();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    _voice.stopListening();
    _voice.stopSpeaking();
    super.dispose();
  }

  Future<void> _loadGreeting() async {
    if (_initialized) return;
    setState(() => _initialized = true);
    try {
      final resp = await _service.agentChat(_sessionId, '你好');
      _applyToolCalls(resp['tool_calls'] as List? ?? []);
    } catch (_) {
      _add(_ChatItem(role: 'agent', toolCalls: [_ToolCallData(tool: 'fallback', params: {'message': '网络异常，请刷新重试。'})]));
    }
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty || _loading) return;
    final userText = text.trim();
    _textCtrl.clear();
    _add(_ChatItem(role: 'user', text: userText));
    setState(() => _loading = true);
    try {
      final resp = await _service.agentChat(_sessionId, userText);
      _applyToolCalls(resp['tool_calls'] as List? ?? []);
    } catch (e) {
      _add(_ChatItem(role: 'agent', toolCalls: [_ToolCallData(tool: 'fallback', params: {'message': '请求失败: $e'})]));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _speakToolCalls(List<_ToolCallData> calls) async {
    for (final tc in calls) {
      String? text;
      final p = tc.params;
      switch (tc.tool) {
        case 'show_cards':
          text = p['message'] as String?;
          break;
        case 'show_step':
        case 'start_guide':
        case 'execute_step':
          text = '${p['instruction'] ?? ''}';
          break;
        case 'search_result':
          text = p['message'] as String?;
          break;
        case 'ask_user':
          text = p['question'] as String?;
          break;
        case 'policy_answer':
          text = p['answer'] as String?;
          break;
        case 'complete_task':
          text = '${p['title'] ?? ''} 已完成，${p['next_steps'] ?? ''}';
          break;
        case 'fallback':
          text = p['message'] as String?;
          break;
      }
      if (text != null && text.isNotEmpty) {
        await _voice.speak(text);
      }
    }
  }

  Future<void> _applyToolCalls(List calls) async {
    if (calls.isEmpty) return;
    final parsed = calls.map((c) {
      final cm = c as Map<String, dynamic>;
      return _ToolCallData.fromJson(cm);
    }).toList();

    for (final tc in parsed) {
      if (tc.tool == 'show_step' || tc.tool == 'start_guide' || tc.tool == 'execute_step') {
        await _runFullscreenGuide(tc);
      } else {
        _add(_ChatItem(role: 'agent', toolCalls: [tc]));
      }
    }
    _speakToolCalls(parsed);
  }

  Future<void> _runFullscreenGuide(_ToolCallData initial) async {
    var current = initial;
    var firstPush = true;
    while (mounted) {
      final result = await _pushFullscreenGuide(current, replace: !firstPush);
      firstPush = false;
      if (result == null) break;
      try {
        final resp = await _service.agentStep(_sessionId, result ? 'confirm' : 'back');
        final calls = (resp['tool_calls'] as List?)?.cast<Map<String, dynamic>>() ?? [];
        if (calls.isEmpty) break;
        final nextTc = _ToolCallData.fromJson(calls[0]);
        if (nextTc.tool == 'complete_task') {
          _add(_ChatItem(role: 'agent', toolCalls: [nextTc]));
          if (mounted) Navigator.of(context).pop();
          break;
        }
        if (nextTc.tool == 'show_step' || nextTc.tool == 'start_guide' || nextTc.tool == 'execute_step') {
          current = nextTc;
          continue;
        }
        _add(_ChatItem(role: 'agent', toolCalls: [nextTc]));
        break;
      } catch (_) {
        break;
      }
    }
  }

  Future<bool?> _pushFullscreenGuide(_ToolCallData tc, {bool replace = false}) {
    final p = tc.params;
    final rect = (p['highlight_rect'] as Map?)?.cast<String, dynamic>() ?? const {};
    final step = TutorialStep(
      instruction: p['instruction'] as String? ?? '',
      targetText: p['target_text'] as String? ?? '',
      targetDescription: p['target_description'] as String? ?? '',
      targetType: p['target_type'] as String? ?? 'text',
      pageDescription: p['page_description'] as String? ?? '',
      screenshot: p['screenshot'] as String? ?? '',
      relativeRect: Rect.fromLTWH(
        ((rect['left'] as num?)?.toDouble() ?? 0.1),
        ((rect['top'] as num?)?.toDouble() ?? 0.2),
        ((rect['width'] as num?)?.toDouble() ?? 0.8),
        ((rect['height'] as num?)?.toDouble() ?? 0.08),
      ),
    );
    final tutorial = Tutorial(
      id: p['skill_id'] as String? ?? 'demo',
      title: p['title'] as String? ?? '医保经办引导',
      policyBasis: p['policy_basis'] as String? ?? '',
      steps: [step],
    );

    final route = PageRouteBuilder<bool?>(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (ctx, animation, secondaryAnimation) => TutorialPlayerPage(
        tutorial: tutorial,
        policyBasis: tutorial.policyBasis.isNotEmpty ? tutorial.policyBasis : null,
        stepMode: true,
        stepModeIndex: (p['step_index'] as int?) ?? (p['current_step'] as int?),
        stepModeTotal: p['total_steps'] as int?,
      ),
      transitionsBuilder: (ctx, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0);
        const end = Offset.zero;
        final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: Curves.easeInOut));
        return SlideTransition(position: animation.drive(tween), child: child);
      },
    );

    if (!mounted) return Future.value(null);
    if (replace) {
      return Navigator.of(context).pushReplacement<bool?, bool?>(route);
    }
    return Navigator.of(context).push<bool?>(route);
  }

  void _add(_ChatItem item) {
    setState(() => _messages.add(item));
    Future.delayed(const Duration(milliseconds: 100), _scrollToEnd);
  }

  void _scrollToEnd() {
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  void _startGuide(String skillId, String title, String policy) {
    _openFullGuide(skillId, title, policy);
  }

  Future<void> _openFullGuide(String skillId, String title, String policy) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final data = await _service.fetchSkill(skillId);
      final rawSteps = data['steps'] as List? ?? [];
      final steps = rawSteps.asMap().entries.map<TutorialStep>((entry) {
        final idx = entry.key;
        final s = (entry.value as Map).cast<String, dynamic>();
        return TutorialStep(
          index: idx,
          instruction: (s['instruction'] ?? '') as String,
          targetText: (s['target_text'] ?? '') as String,
          targetDescription: (s['target_description'] ?? '') as String,
          targetType: (s['target_type'] ?? 'text') as String,
          pageDescription: (s['page_description'] ?? '') as String,
          screenshot: (s['screenshot'] ?? '') as String,
          relativeRect: HighlightRects.resolve(skillId, idx),
        );
      }).toList();

      if (steps.isEmpty) {
        await _sendMessage('我要办理$title');
        return;
      }

      final tutorial = Tutorial(
        id: skillId,
        title: (data['title'] ?? title) as String,
        steps: steps,
        launchPackage: (data['launch_package'] ?? '') as String,
        launchActivity: (data['launch_activity'] ?? '') as String,
        policyBasis: (data['policy_basis'] ?? policy) as String,
      );

      if (!mounted) return;
      await _voice.stopSpeaking();
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => TutorialPlayerPage(
            tutorial: tutorial,
            policyBasis: tutorial.policyBasis.isNotEmpty ? tutorial.policyBasis : null,
          ),
        ),
      );
    } catch (_) {
      await _sendMessage('我要办理$title');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final isCompact = screenW < 360;

    return SafeArea(
      child: Column(
        children: [
          // 头部
          Container(
            padding: EdgeInsets.fromLTRB(isCompact ? 10 : 16, 8, isCompact ? 10 : 16, 6),
            color: AppColors.cardBg,
            child: Row(
              children: [
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primary]),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.assistant, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('医保经办助手', style: TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w700)),
                      Text('AI Agent', style: TextStyle(color: AppColors.textSecondary, fontSize: 10)),
                    ],
                  ),
                ),
                Builder(
                  builder: (ctx) => IconButton(
                    icon: const Icon(Icons.menu, color: AppColors.textSecondary, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.border, height: 1),
          // 对话列表（包含内嵌引导）
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: EdgeInsets.symmetric(horizontal: isCompact ? 10 : 14, vertical: 10),
              itemCount: _messages.length + (_loading ? 1 : 0),
              itemBuilder: (_, i) {
                if (i >= _messages.length) {
                  return const _ThinkingIndicator();
                }
                final item = _messages[i];
                return _ChatBubble(
                  item: item,
                  onCardTap: _startGuide,
                  onSend: _sendMessage,
                );
              },
            ),
          ),
          // 输入框
          Container(
            padding: EdgeInsets.fromLTRB(isCompact ? 10 : 12, 6, isCompact ? 10 : 12, 10),
            color: AppColors.cardBg,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textCtrl,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: '描述你要办理的业务...',
                      hintStyle: const TextStyle(color: AppColors.textTertiary, fontSize: 13),
                      filled: true,
                      fillColor: AppColors.cardBg,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: isCompact ? 10 : 12),
                    ),
                    onSubmitted: _sendMessage,
                    textInputAction: TextInputAction.send,
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _sendMessage(_textCtrl.text),
                    child: Padding(
                      padding: EdgeInsets.all(isCompact ? 10 : 12),
                      child: const Icon(Icons.send, color: Colors.white, size: 20),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── 数据模型 ─────────────────────────────────────────────────────────

class _ChatItem {
  final String role;
  final String? text;
  final List<_ToolCallData>? toolCalls;
  _ChatItem({required this.role, this.text, this.toolCalls});
}

class _ToolCallData {
  final String tool;
  final Map<String, dynamic> params;
  _ToolCallData({required this.tool, required this.params});

  factory _ToolCallData.fromJson(Map<String, dynamic> json) {
    return _ToolCallData(
      tool: (json['tool'] ?? '') as String,
      params: (json['params'] as Map?)?.cast<String, dynamic>() ?? {},
    );
  }
}

// ── 思考中指示器 ─────────────────────────────────────────────────────

class _ThinkingIndicator extends StatelessWidget {
  const _ThinkingIndicator();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
        SizedBox(width: 10),
        Text('思考中...', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
      ]),
    );
  }
}

// ── 对话气泡 ─────────────────────────────────────────────────────────

class _ChatBubble extends StatelessWidget {
  final _ChatItem item;
  final void Function(String skillId, String title, String policy) onCardTap;
  final void Function(String text) onSend;

  const _ChatBubble({required this.item, required this.onCardTap, required this.onSend});

  @override
  Widget build(BuildContext context) {
    if (item.role == 'user') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          Flexible(
            flex: 3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(16).copyWith(bottomRight: Radius.zero)),
              child: Text(item.text ?? '', style: const TextStyle(color: Colors.white, fontSize: 14)),
            ),
          ),
        ]),
      );
    }
    if (item.toolCalls == null || item.toolCalls!.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: item.toolCalls!.map((tc) {
          switch (tc.tool) {
            case 'show_cards':
              return _SkillCards(params: tc.params, onCardTap: onCardTap);
            case 'search_result':
              return _SearchResult(params: tc.params, onCardTap: onCardTap);
            case 'ask_user':
              return _AskUser(params: tc.params, onSend: onSend);
            case 'policy_answer':
              return _PolicyAnswer(params: tc.params);
            case 'complete_task':
              return _CompleteTask(params: tc.params);
            case 'fallback':
              return _Fallback(params: tc.params, onSend: onSend);
            default:
              return const SizedBox.shrink();
          }
        }).toList(),
      ),
    );
  }
}

// ── 工具渲染组件 ─────────────────────────────────────────────────────

class _SkillCards extends StatelessWidget {
  final Map<String, dynamic> params;
  final void Function(String, String, String) onCardTap;
  const _SkillCards({required this.params, required this.onCardTap});

  @override
  Widget build(BuildContext context) {
    final msg = params['message'] as String? ?? '';
    final cards = params['cards'] as List? ?? [];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (msg.isNotEmpty)
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(msg, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12))),
      ...cards.map((c) {
        final cm = c as Map<String, dynamic>;
        return Card(
          color: AppColors.cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: AppColors.primary.withAlpha(30), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.medical_services, color: AppColors.primary, size: 20)),
            title: Text('${cm['title'] ?? ''}', style: const TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
            subtitle: Text('${cm['description'] ?? ''}  ·  ${cm['steps_count'] ?? 0} 步', style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
            trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.textTertiary, size: 14),
            onTap: () => onCardTap('${cm['id'] ?? ''}', '${cm['title'] ?? ''}', '${cm['policy_basis'] ?? ''}'),
          ),
        );
      }),
    ]);
  }
}

class _SearchResult extends StatelessWidget {
  final Map<String, dynamic> params;
  final void Function(String, String, String) onCardTap;
  const _SearchResult({required this.params, required this.onCardTap});

  @override
  Widget build(BuildContext context) {
    final msg = params['message'] as String? ?? '';
    final items = params['items'] as List? ?? [];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [const Icon(Icons.search, color: AppColors.primary, size: 14), const SizedBox(width: 6), Text(msg, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12))])),
      ...items.map((it) {
        final im = it as Map<String, dynamic>;
        return Card(
          color: AppColors.cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.only(bottom: 6),
          child: ListTile(
            leading: const Icon(Icons.play_circle, color: AppColors.primary, size: 24),
            title: Text('${im['title'] ?? ''}', style: const TextStyle(color: AppColors.textPrimary, fontSize: 13)),
            subtitle: Text('${im['description'] ?? ''}', style: const TextStyle(color: AppColors.textTertiary, fontSize: 11), maxLines: 2),
            trailing: TextButton(onPressed: () => onCardTap('${im['skill_id'] ?? ''}', '${im['title'] ?? ''}', ''), child: const Text('查看', style: TextStyle(fontSize: 12))),
          ),
        );
      }),
    ]);
  }
}

class _AskUser extends StatelessWidget {
  final Map<String, dynamic> params;
  final void Function(String) onSend;
  const _AskUser({required this.params, required this.onSend});

  @override
  Widget build(BuildContext context) {
    final question = params['question'] as String? ?? '';
    final inputType = params['input_type'] as String? ?? 'text';
    final options = (params['options'] as List?)?.map((o) => o.toString()).toList() ?? [];
    return Card(
      color: const Color(0xFFFFF8E1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: const Color(0xFFF59E0B).withAlpha(60))),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Icons.help_outline, color: Color(0xFFF59E0B), size: 16), const SizedBox(width: 6), Expanded(child: Text(question, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13)))]),
          if (inputType == 'select' && options.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: options.map((o) => ActionChip(label: Text(o, style: const TextStyle(color: AppColors.textPrimary, fontSize: 12)), backgroundColor: AppColors.border, onPressed: () => onSend(o))).toList()),
          ],
        ]),
      ),
    );
  }
}

class _CompleteTask extends StatelessWidget {
  final Map<String, dynamic> params;
  const _CompleteTask({required this.params});

  @override
  Widget build(BuildContext context) {
    final title = params['title'] as String? ?? '';
    final summary = params['summary'] as List? ?? [];
    final policy = params['policy_basis'] as String?;
    final next = params['next_steps'] as String?;
    return Card(
      color: const Color(0xFFE8F5E9),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: const Color(0xFF22C55E).withAlpha(60))),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Icons.check_circle, color: Color(0xFF22C55E), size: 20), const SizedBox(width: 8), Text('$title  ·  已完成', style: const TextStyle(color: Color(0xFF22C55E), fontSize: 15, fontWeight: FontWeight.w700))]),
          const Divider(color: AppColors.border, height: 20),
          ...summary.map((s) { final sm = s as Map<String, dynamic>; return Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('${sm['label']}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)), Text('${sm['value']}', style: const TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600))])); }),
          if (policy != null) ...[const SizedBox(height: 8), Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: const Color(0xFFFFF8E1).withAlpha(30), borderRadius: BorderRadius.circular(8)), child: Text('📋 $policy', style: const TextStyle(color: AppColors.textSecondary, fontSize: 10)))],
          if (next != null) ...[const SizedBox(height: 8), Text('➡ $next', style: const TextStyle(color: AppColors.primary, fontSize: 11))],
        ]),
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  final Map<String, dynamic> params;
  final void Function(String) onSend;
  const _Fallback({required this.params, required this.onSend});

  @override
  Widget build(BuildContext context) {
    final msg = params['message'] as String? ?? '';
    final suggestions = (params['suggestions'] as List?)?.map((o) => o.toString()).toList() ?? [];
    return Card(
      color: AppColors.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(msg, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.5)),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: suggestions.map((s) => ActionChip(label: Text(s, style: const TextStyle(color: AppColors.primary, fontSize: 12)), backgroundColor: AppColors.border, side: const BorderSide(color: AppColors.textTertiary), onPressed: () => onSend(s))).toList()),
          ],
        ]),
      ),
    );
  }
}


class _PolicyAnswer extends StatelessWidget {
  final Map<String, dynamic> params;
  const _PolicyAnswer({required this.params});

  @override
  Widget build(BuildContext context) {
    final answer = params['answer'] as String? ?? '';
    final sources = (params['sources'] as List?) ?? [];
    final confidence = (params['confidence'] as num?)?.toDouble() ?? 0.0;
    return Card(
      color: AppColors.primaryLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: AppColors.primary.withAlpha(60))),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.policy, color: AppColors.primary, size: 18),
              const SizedBox(width: 6),
              const Expanded(child: Text('政策解答', style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600))),
              if (confidence > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.primary.withAlpha(40), borderRadius: BorderRadius.circular(4)),
                  child: Text('置信度 ${(confidence * 100).toInt()}%', style: const TextStyle(color: AppColors.primary, fontSize: 10)),
                ),
            ]),
            const SizedBox(height: 10),
            Text(answer, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, height: 1.6)),
            if (sources.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Divider(color: AppColors.border, height: 1),
              const SizedBox(height: 8),
              Text('参考条款', style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
              const SizedBox(height: 6),
              ...sources.map((s) {
                final sm = s as Map<String, dynamic>;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• ', style: TextStyle(color: AppColors.primary, fontSize: 12)),
                      Expanded(child: Text('${sm['title'] ?? ''} · ${sm['section'] ?? ''}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 11))),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
