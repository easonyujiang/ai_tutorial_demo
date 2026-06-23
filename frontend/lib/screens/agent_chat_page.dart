import 'dart:ui';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../config.dart';
import '../models/tutorial.dart';
import '../services/overlay_service.dart';
import '../services/tutorial_service.dart';
import '../services/voice_service.dart';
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
  bool _isListening = false;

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

  Future<void> _toggleVoiceInput() async {
    if (_isListening) {
      await _voice.stopListening();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    if (mounted) setState(() => _isListening = true);
    try {
      final text = await _voice.startListening();
      if (mounted) {
        setState(() => _isListening = false);
        if (text.trim().isNotEmpty) {
          _textCtrl.text = text;
          await _sendMessage(text);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isListening = false);
        _add(_ChatItem(role: 'agent', toolCalls: [_ToolCallData(tool: 'fallback', params: {'message': '语音识别失败: $e'})]));
      }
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

  void _applyToolCalls(List calls) async {
    if (calls.isEmpty) return;
    final parsed = calls.map((c) {
      final cm = c as Map<String, dynamic>;
      return _ToolCallData.fromJson(cm);
    }).toList();

    // show_step / start_guide / execute_step → 全屏截图播放器
    for (final tc in parsed) {
      if (tc.tool == 'show_step' || tc.tool == 'start_guide' || tc.tool == 'execute_step') {
        final confirmed = await _pushFullscreenGuide(tc);
        if (confirmed == true) {
          await _onStepConfirm();
        }
      } else {
        _add(_ChatItem(role: 'agent', toolCalls: [tc]));
      }
    }
    _speakToolCalls(parsed);
  }

  Future<bool?> _pushFullscreenGuide(_ToolCallData tc) async {
    final p = tc.params;
    final stepIndex = (p['step_index'] as num?)?.toInt() ?? 0;
    final totalSteps = (p['total_steps'] as num?)?.toInt() ?? 1;
    final rect = (p['highlight_rect'] as Map?)?.cast<String, dynamic>() ?? const {};
    final tutorial = Tutorial(
      id: p['skill_id'] as String? ?? 'demo',
      title: p['title'] as String? ?? '医保经办引导',
      policyBasis: p['policy_basis'] as String? ?? '',
      steps: [
        TutorialStep(
          index: stepIndex,
          instruction: p['instruction'] as String? ?? '',
          targetText: p['target_text'] as String? ?? '',
          pageDescription: p['page_description'] as String? ?? '',
          screenshot: p['screenshot'] as String? ?? '',
          relativeRect: Rect.fromLTWH(
            ((rect['left'] as num?)?.toDouble() ?? 0.1),
            ((rect['top'] as num?)?.toDouble() ?? 0.2),
            ((rect['width'] as num?)?.toDouble() ?? 0.8),
            ((rect['height'] as num?)?.toDouble() ?? 0.08),
          ),
        ),
      ],
    );

    if (!mounted) return null;
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TutorialPlayerPage(
          tutorial: tutorial,
          policyBasis: tutorial.policyBasis.isNotEmpty ? tutorial.policyBasis : null,
          stepMode: true,
        ),
      ),
    );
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
    // 当前页面内联播放器 → 发消息启动引导
    _sendMessage('我要办理$title');
    _scrollToEnd();
  }

  // ── 内嵌引导播放器 ──

  Future<void> _onStepConfirm() async {
    try {
      final resp = await _service.agentStep(_sessionId, 'confirm');
      _applyToolCalls(resp['tool_calls'] as List? ?? []);
    } catch (_) {}
  }

  Future<void> _onStepBack() async {
    try {
      final resp = await _service.agentStep(_sessionId, 'back');
      _applyToolCalls(resp['tool_calls'] as List? ?? []);
    } catch (_) {}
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
            color: const Color(0xFF12122A),
            child: Row(
              children: [
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF1A73E8), Color(0xFF667EEA)]),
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
                      Text('医保经办助手', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                      Text('AI Agent', style: TextStyle(color: Color(0xFF6A6A9A), fontSize: 10)),
                    ],
                  ),
                ),
                Builder(
                  builder: (ctx) => IconButton(
                    icon: const Icon(Icons.menu, color: Color(0xFF8A8AB0), size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Color(0xFF2A2A4A), height: 1),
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
                if (item.isInlineGuide) {
                  return _InlineGuidePlayer(
                    toolCall: item.toolCalls!.first,
                    sessionId: _sessionId,
                    onConfirm: _onStepConfirm,
                    onBack: _onStepBack,
                    onFinish: () {},
                  );
                }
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
            color: const Color(0xFF12122A),
            child: Row(
              children: [
                // 语音按钮暂时停用（识别效果不稳定），保留占位避免布局跳动
                // _VoiceButton(isListening: _isListening, onTap: _toggleVoiceInput, isCompact: isCompact),
                const SizedBox(width: 0),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _textCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: '描述你要办理的业务...',
                      hintStyle: const TextStyle(color: Color(0xFF5A5A8A), fontSize: 13),
                      filled: true,
                      fillColor: const Color(0xFF1A1A35),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: isCompact ? 10 : 12),
                    ),
                    onSubmitted: _sendMessage,
                    textInputAction: TextInputAction.send,
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: const Color(0xFF1A73E8),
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
  final bool isInlineGuide;
  _ChatItem({required this.role, this.text, this.toolCalls, this.isInlineGuide = false});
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
        SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF667EEA))),
        SizedBox(width: 10),
        Text('思考中...', style: TextStyle(color: Color(0xFF6A6A9A), fontSize: 12)),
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
              decoration: BoxDecoration(color: const Color(0xFF667EEA), borderRadius: BorderRadius.circular(16).copyWith(bottomRight: Radius.zero)),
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
            case 'show_step':
            case 'start_guide':
            case 'execute_step':
              return const SizedBox.shrink(); // handled by inline player
            case 'search_result':
              return _SearchResult(params: tc.params, onCardTap: onCardTap);
            case 'ask_user':
              return _AskUser(params: tc.params, onSend: onSend);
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
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(msg, style: const TextStyle(color: Color(0xFF8A8AB0), fontSize: 12))),
      ...cards.map((c) {
        final cm = c as Map<String, dynamic>;
        return Card(
          color: const Color(0xFF1A1A35),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFF1A73E8).withAlpha(30), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.medical_services, color: Color(0xFF1A73E8), size: 20)),
            title: Text('${cm['title'] ?? ''}', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
            subtitle: Text('${cm['description'] ?? ''}  ·  ${cm['steps_count'] ?? 0} 步', style: const TextStyle(color: Color(0xFF6A6A9A), fontSize: 11)),
            trailing: const Icon(Icons.arrow_forward_ios, color: Color(0xFF4A4A7A), size: 14),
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
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [const Icon(Icons.search, color: Color(0xFF667EEA), size: 14), const SizedBox(width: 6), Text(msg, style: const TextStyle(color: Color(0xFF8A8AB0), fontSize: 12))])),
      ...items.map((it) {
        final im = it as Map<String, dynamic>;
        return Card(
          color: const Color(0xFF1A1A35),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.only(bottom: 6),
          child: ListTile(
            leading: const Icon(Icons.play_circle, color: Color(0xFF667EEA), size: 24),
            title: Text('${im['title'] ?? ''}', style: const TextStyle(color: Colors.white, fontSize: 13)),
            subtitle: Text('${im['description'] ?? ''}', style: const TextStyle(color: Color(0xFF5A5A8A), fontSize: 11), maxLines: 2),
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
      color: const Color(0xFF1A2735),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: const Color(0xFFF59E0B).withAlpha(60))),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Icons.help_outline, color: Color(0xFFF59E0B), size: 16), const SizedBox(width: 6), Expanded(child: Text(question, style: const TextStyle(color: Colors.white, fontSize: 13)))]),
          if (inputType == 'select' && options.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: options.map((o) => ActionChip(label: Text(o, style: const TextStyle(color: Colors.white, fontSize: 12)), backgroundColor: const Color(0xFF2A2A4A), onPressed: () => onSend(o))).toList()),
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
      color: const Color(0xFF1A3520),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: const Color(0xFF22C55E).withAlpha(60))),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Icons.check_circle, color: Color(0xFF22C55E), size: 20), const SizedBox(width: 8), Text('$title  ·  已完成', style: const TextStyle(color: Color(0xFF22C55E), fontSize: 15, fontWeight: FontWeight.w700))]),
          const Divider(color: Color(0xFF2A2A4A), height: 20),
          ...summary.map((s) { final sm = s as Map<String, dynamic>; return Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('${sm['label']}', style: const TextStyle(color: Color(0xFF8A8AB0), fontSize: 12)), Text('${sm['value']}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600))])); }),
          if (policy != null) ...[const SizedBox(height: 8), Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: const Color(0xFFFFF8E1).withAlpha(30), borderRadius: BorderRadius.circular(8)), child: Text('📋 $policy', style: const TextStyle(color: Color(0xFF8A8AB0), fontSize: 10)))],
          if (next != null) ...[const SizedBox(height: 8), Text('➡ $next', style: const TextStyle(color: Color(0xFF667EEA), fontSize: 11))],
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
      color: const Color(0xFF1A1A35),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(msg, style: const TextStyle(color: Color(0xFF8A8AB0), fontSize: 13, height: 1.5)),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: suggestions.map((s) => ActionChip(label: Text(s, style: const TextStyle(color: Color(0xFF667EEA), fontSize: 12)), backgroundColor: const Color(0xFF2A2A4A), side: const BorderSide(color: Color(0xFF3A3A6A)), onPressed: () => onSend(s))).toList()),
          ],
        ]),
      ),
    );
  }
}

// ── 内嵌引导播放器 ───────────────────────────────────────────────────

class _InlineGuidePlayer extends StatefulWidget {
  final _ToolCallData toolCall;
  final String sessionId;
  final VoidCallback onConfirm;
  final VoidCallback onBack;
  final VoidCallback onFinish;

  const _InlineGuidePlayer({
    required this.toolCall,
    required this.sessionId,
    required this.onConfirm,
    required this.onBack,
    required this.onFinish,
  });

  @override
  State<_InlineGuidePlayer> createState() => _InlineGuidePlayerState();
}

class _InlineGuidePlayerState extends State<_InlineGuidePlayer> {
  bool _showPolicy = false;
  bool _executing = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.toolCall.params;
    final tool = widget.toolCall.tool;
    final stepIdx = p['step_index'] as int? ?? 0;
    final total = p['total_steps'] as int? ?? 0;
    final instruction = p['instruction'] as String? ?? '';
    final pageDesc = p['page_description'] as String? ?? '';
    final screenshot = p['screenshot'] as String? ?? '';
    final policy = p['policy_basis'] as String?;
    final highlight = p['highlight_rect'] as Map? ?? {};
    final screenW = MediaQuery.of(context).size.width;
    final isCompact = screenW < 360;
    final isFirst = stepIdx == 0;
    final isLast = stepIdx >= total - 1;
    final isExecuteStep = tool == 'execute_step';
    final launchPackage = p['launch_package'] as String? ?? '';
    final targetText = p['target_text'] as String? ?? '';
    // 当前版本只实现高亮引导，不展示自动执行按钮
    final canAutoExecute = false;

    final r = highlight.isNotEmpty
        ? Rect.fromLTWH(
            ((highlight['left'] as num?)?.toDouble() ?? 0.1),
            ((highlight['top'] as num?)?.toDouble() ?? 0.34),
            ((highlight['width'] as num?)?.toDouble() ?? 0.35),
            ((highlight['height'] as num?)?.toDouble() ?? 0.06),
          )
        : null;

    return Card(
      color: const Color(0xFF12122A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: const Color(0xFF1A73E8).withAlpha(100))),
      margin: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 截图 + 遮罩
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: AspectRatio(
              aspectRatio: 390 / 844,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 真实截图
                  screenshot.isNotEmpty
                      ? Image.network(
                          '${AppConfig.backendUrl.replaceAll(RegExp(r'/$'), '')}/assets/screenshots/$screenshot',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(color: const Color(0xFFF1F5F9), child: const Center(child: Text('医保App截图', style: TextStyle(color: Color(0xFF94A3B8))))),
                          loadingBuilder: (_, child, progress) {
                            if (progress == null) return child;
                            return Container(color: const Color(0xFFF1F5F9), child: Center(child: CircularProgressIndicator(value: progress.expectedTotalBytes != null ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes! : null, color: const Color(0xFF1A73E8))));
                          },
                        )
                      : Container(color: const Color(0xFFF1F5F9)),
                  // 遮罩 + 高亮
                  if (r != null)
                    _InlineCutout(rect: r),
                ],
              ),
            ),
          ),
          // 步骤信息
          Padding(
            padding: EdgeInsets.all(isCompact ? 10 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: const Color(0xFF1A73E8), borderRadius: BorderRadius.circular(6)), child: Text('${stepIdx + 1}/$total', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600))),
                  const SizedBox(width: 8),
                  Text(pageDesc, style: TextStyle(color: const Color(0xFF8A8AB0), fontSize: isCompact ? 10 : 11)),
                ]),
                const SizedBox(height: 8),
                Text(instruction, style: TextStyle(color: Colors.white, fontSize: isCompact ? 13 : 14)),
                // 政策折叠
                if (policy != null && policy.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => setState(() => _showPolicy = !_showPolicy),
                    child: Row(children: [
                      const Text('📋', style: TextStyle(fontSize: 12)),
                      const SizedBox(width: 4),
                      const Text('政策依据', style: TextStyle(color: Color(0xFF667EEA), fontSize: 11)),
                      const Spacer(),
                      Icon(_showPolicy ? Icons.expand_less : Icons.expand_more, color: const Color(0xFF667EEA), size: 16),
                    ]),
                  ),
                  if (_showPolicy) ...[
                    const SizedBox(height: 4),
                    Text(policy, style: const TextStyle(color: Color(0xFF8A8AB0), fontSize: 10, height: 1.4)),
                  ],
                ],
              ],
            ),
          ),
          // 底部按钮
          Padding(
            padding: EdgeInsets.fromLTRB(isCompact ? 10 : 14, 0, isCompact ? 10 : 14, isCompact ? 10 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  OutlinedButton(
                    onPressed: widget.onBack,
                    style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF8A8AB0), side: const BorderSide(color: Color(0xFF2A2A4A)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), minimumSize: Size(isCompact ? 56 : 68, 42)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.arrow_back, size: 15), const SizedBox(width: 4), Text(isFirst ? '退出' : '上步', style: TextStyle(fontSize: isCompact ? 11 : 12))]),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: widget.onConfirm,
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1A73E8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), minimumSize: const Size(0, 44)),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text(isLast ? '完成' : '确认', style: TextStyle(fontSize: isCompact ? 13 : 14, fontWeight: FontWeight.w600)), const SizedBox(width: 6), Icon(Icons.check, size: isCompact ? 17 : 19)]),
                    ),
                  ),
                ]),
                if (canAutoExecute) ...[
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _executing ? null : () => _onAutoExecute(launchPackage, targetText),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF22C55E), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), minimumSize: const Size(0, 44)),
                    icon: _executing
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.auto_fix_high, size: 18),
                    label: Text(_executing ? '执行中...' : '自动执行', style: TextStyle(fontSize: isCompact ? 13 : 14, fontWeight: FontWeight.w600)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onAutoExecute(String package, String targetText) async {
    if (package.isEmpty || targetText.isEmpty) return;
    setState(() => _executing = true);
    try {
      await OverlayService.launchApp(package);
      await Future.delayed(const Duration(seconds: 2));
      final ok = await OverlayService.performAutoClick(targetText);
      if (ok) {
        widget.onConfirm();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('未找到目标按钮，请手动点击'), backgroundColor: Color(0xFFF59E0B)),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('自动执行失败: $e'), backgroundColor: const Color(0xFFEF4444)),
        );
      }
    } finally {
      if (mounted) setState(() => _executing = false);
    }
  }
}

class _InlineCutout extends StatelessWidget {
  final Rect rect;
  const _InlineCutout({required this.rect});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final r = Rect.fromLTWH(rect.left * w, rect.top * h, rect.width * w, rect.height * h);
        return Stack(
          children: [
            Positioned(top: 0, left: 0, right: 0, height: r.top, child: Container(color: const Color(0x80FFFFFF))),
            Positioned(top: r.bottom, left: 0, right: 0, bottom: 0, child: Container(color: const Color(0x80FFFFFF))),
            Positioned(top: r.top, bottom: r.bottom, left: 0, width: r.left, child: Container(color: const Color(0x80FFFFFF))),
            Positioned(top: r.top, bottom: r.bottom, right: 0, width: w - r.right, child: Container(color: const Color(0x80FFFFFF))),
            Positioned.fromRect(rect: r, child: Container(decoration: BoxDecoration(border: Border.all(color: const Color(0xFF1A73E8), width: 2.5), borderRadius: BorderRadius.circular(6)))),
          ],
        );
      },
    );
  }
}

// ── 语音输入按钮 ─────────────────────────────────────────────────────

class _VoiceButton extends StatelessWidget {
  final bool isListening;
  final VoidCallback onTap;
  final bool isCompact;

  const _VoiceButton({
    required this.isListening,
    required this.onTap,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final color = isListening ? Colors.red : const Color(0xFF667EEA);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: isCompact ? 40 : 44,
        height: isCompact ? 40 : 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withAlpha(30),
          border: Border.all(color: color.withAlpha(100), width: 1.5),
        ),
        child: Icon(
          isListening ? Icons.mic : Icons.keyboard_voice,
          color: color,
          size: isCompact ? 20 : 22,
        ),
      ),
    );
  }
}
