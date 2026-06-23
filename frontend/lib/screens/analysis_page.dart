import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/chat_controller.dart';
import '../controllers/voice_controller.dart';
import '../models/tutorial.dart';
import '../widgets/chat_panel.dart';
import '../theme/app_colors.dart';

class AnalysisPage extends StatefulWidget {
  final Future<void> Function(Tutorial tutorial, String? sessionId) onStartTutorial;

  const AnalysisPage({super.key, required this.onStartTutorial});

  @override
  State<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends State<AnalysisPage> {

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
                    icon: const Icon(Icons.menu, color: AppColors.textSecondary, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [AppColors.primary, AppColors.accentPurple]),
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
                      Text('视频解析', style: TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w700)),
                      Text('粘贴链接生成教程', style: TextStyle(color: AppColors.textSecondary, fontSize: 10)),
                    ],
                  ),
                ),
                _buildStatusDot(),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Container(
              margin: EdgeInsets.fromLTRB(isCompact ? 8 : 14, 0, isCompact ? 8 : 14, isCompact ? 8 : 14),
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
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
}