import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../controllers/chat_controller.dart';
import '../controllers/voice_controller.dart';
import '../models/tutorial.dart';
import '../services/tutorial_service.dart';
import '../widgets/chat_panel.dart';

class AnalysisPage extends StatefulWidget {
  final Future<void> Function(Tutorial tutorial, String? sessionId) onStartTutorial;

  const AnalysisPage({super.key, required this.onStartTutorial});

  @override
  State<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends State<AnalysisPage> {
  List<Map<String, dynamic>> _demos = [];
  bool _demosLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchDemos();
  }

  Future<void> _fetchDemos() async {
    if (_demosLoading) return;
    setState(() => _demosLoading = true);
    try {
      final service = TutorialService(baseUrl: AppConfig.backendUrl);
      final demos = await service.fetchDemos();
      if (mounted) setState(() => _demos = demos.cast<Map<String, dynamic>>());
    } catch (_) {
    } finally {
      if (mounted) setState(() => _demosLoading = false);
    }
  }

  void _startDemo(Map<String, dynamic> demo) {
    final title = (demo['title'] ?? '演示教程') as String;
    final steps = (demo['steps'] as List?)
            ?.map((s) => TutorialStep.fromJson(s as Map<String, dynamic>))
            .toList() ??
        const <TutorialStep>[];
    final tutorial = Tutorial(
      id: demo['id'] as String? ?? 'demo',
      title: title,
      steps: steps,
      launchPackage: (demo['launch_package'] ?? '') as String,
      launchActivity: (demo['launch_activity'] ?? '') as String,
    );
    widget.onStartTutorial(tutorial, null);
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final isCompact = screenW < 380;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(isCompact ? 10 : 20, 8, isCompact ? 10 : 20, 2),
            child: Row(
              children: [
                Builder(
                  builder: (ctx) => IconButton(
                    icon: const Icon(Icons.menu, color: Color(0xFF8A8AB0), size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF667EEA), Color(0xFF764BA2)]),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.auto_awesome, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('视频解析', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                      Text('粘贴链接生成教程', style: TextStyle(color: Color(0xFF6A6A9A), fontSize: 10)),
                    ],
                  ),
                ),
                _buildStatusDot(),
              ],
            ),
          ),
          if (_demos.isNotEmpty) _buildDemoBar(isCompact),
          const SizedBox(height: 6),
          Expanded(
            child: Container(
              margin: EdgeInsets.fromLTRB(isCompact ? 8 : 14, 0, isCompact ? 8 : 14, isCompact ? 8 : 14),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A35),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF2A2A4A)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Consumer2<ChatController, VoiceController>(
                  builder: (_, chat, voice, child) {
                    return ChatPanel(
                      chatController: chat,
                      voiceController: voice,
                      onStartTutorial: widget.onStartTutorial,
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusDot() {
    return Container(
      width: 6,
      height: 6,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF22C55E)),
    );
  }

  Widget _buildDemoBar(bool compact) {
    return Container(
      height: compact ? 90 : 100,
      margin: EdgeInsets.symmetric(horizontal: compact ? 8 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 6),
            child: Row(
              children: [
                Icon(Icons.rocket_launch, color: Color(0xFF667EEA), size: 14),
                SizedBox(width: 4),
                Text('预分析演示（秒开）',
                    style: TextStyle(color: Color(0xFF8A8AB0), fontSize: 11)),
              ],
            ),
          ),
          Expanded(
            child: _demosLoading
                ? const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _demos.length,
                    separatorBuilder: (context, index) => const SizedBox(width: 10),
                    itemBuilder: (ctx, i) {
                      final d = _demos[i];
                      final title = (d['title'] ?? '演示') as String;
                      final steps = (d['steps'] as List?)?.length ?? 0;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _startDemo(d),
                        child: Container(
                          width: compact ? 140 : 160,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1E1E4A), Color(0xFF2A1A4A)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF3A3A6A)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.play_circle_fill, color: Color(0xFF667EEA), size: 16),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF667EEA).withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text('$steps 步', style: const TextStyle(color: Color(0xFF667EEA), fontSize: 10)),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
