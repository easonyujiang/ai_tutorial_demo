import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/tutorial.dart';
import '../widgets/phone_screenshot.dart';
import '../theme/app_colors.dart';

/// 全屏教程引导播放器 — 移动端 Web 优化
///
/// 全屏展示真实截图，半透明白色遮罩 + 高亮边框 + 蓝底气泡。
/// 底部「退出/上一步」+「确认」按钮推进步骤，到达最后一步显示完成摘要。
/// 支持点击高亮区域直接推进（tappable cutout）。
class TutorialPlayerPage extends StatefulWidget {
  final Tutorial tutorial;
  final String? policyBasis;
  final bool stepMode;
  final int? stepModeIndex;
  final int? stepModeTotal;

  const TutorialPlayerPage({
    super.key,
    required this.tutorial,
    this.policyBasis,
    this.stepMode = false,
    this.stepModeIndex,
    this.stepModeTotal,
  });

  @override
  State<TutorialPlayerPage> createState() => _TutorialPlayerPageState();
}

class _TutorialPlayerPageState extends State<TutorialPlayerPage> {
  late Tutorial _tutorial;
  int _currentIndex = 0;
  bool _showSummary = false;

  @override
  void initState() {
    super.initState();
    _tutorial = widget.tutorial;
  }

  TutorialStep get _currentStep => _tutorial.steps[_currentIndex];
  int get _displayIndex => widget.stepMode ? (widget.stepModeIndex ?? _currentIndex) : _currentIndex;
  int get _displayTotal => widget.stepMode ? (widget.stepModeTotal ?? _tutorial.steps.length) : _tutorial.steps.length;
  bool get _isLastStep => _displayIndex >= _displayTotal - 1;

  void _advance() {
    if (widget.stepMode) {
      Navigator.of(context).pop(true);
      return;
    }
    if (_isLastStep) {
      setState(() => _showSummary = true);
      return;
    }
    setState(() {
      _currentIndex++;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showSummary) return _buildSummaryScreen();

    final step = _currentStep;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (ctx, constraints) {
                  final phoneW = constraints.maxWidth;
                  final phoneH = (phoneW * 844 / 390).clamp(0.0, constraints.maxHeight);
                  return Center(
                    child: SizedBox(
                      width: phoneW,
                      height: phoneH,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          PhoneScreenshot(
                            pageDescription: step.pageDescription,
                            targetText: step.targetText,
                            screenshot: step.screenshot,
                            edgeToEdge: true,
                          ),
                          _CutoutOverlay(
                            relativeRect: step.relativeRect,
                            onAdvance: _advance,
                          ),
                          _buildExitButton(),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExitButton() {
    return Positioned(
      top: 12,
      left: 12,
      child: Material(
        color: Colors.black.withAlpha(96),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.of(context).pop(),
          child: const SizedBox(
            width: 40,
            height: 40,
            child: Icon(Icons.close, color: Colors.white, size: 24),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryScreen() {
    final screenW = MediaQuery.of(context).size.width;
    final isCompact = screenW < 360;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isCompact ? 16 : 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72, height: 72,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [AppColors.primary, Color(0xFF22C55E)]),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Icon(Icons.check, color: Colors.white, size: 36),
                ),
                const SizedBox(height: 20),
                Text('「${_tutorial.title}」完成',
                    style: TextStyle(color: AppColors.textPrimary, fontSize: isCompact ? 17 : 20, fontWeight: FontWeight.w700),
                    textAlign: TextAlign.center),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      _summaryRow('审核周期', '15 个工作日'),
                      const Divider(color: AppColors.border, height: 20),
                      _summaryRow('预计到账', '审核通过后 3-5 个工作日'),
                      const Divider(color: AppColors.border, height: 20),
                      _summaryRow('完成步骤', '${_tutorial.steps.length} 步'),
                    ],
                  ),
                ),
                if (widget.policyBasis != null && widget.policyBasis!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A1A00).withAlpha(40),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFFE082).withAlpha(60)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('📋', style: TextStyle(fontSize: 14)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(widget.policyBasis!,
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, height: 1.4)),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('返回首页', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        Text(value, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

// ── 遮罩组件（仅高亮区域可点击推进） ───────────────────────────────────

class _CutoutOverlay extends StatelessWidget {
  final Rect relativeRect;
  final VoidCallback onAdvance;

  const _CutoutOverlay({required this.relativeRect, required this.onAdvance});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final r = Rect.fromLTWH(
          relativeRect.left * w,
          relativeRect.top * h,
          relativeRect.width * w,
          relativeRect.height * h,
        );

        // 最小触摸热区 44×44 逻辑像素
        final touchPadding = 22.0;
        final touchR = r.inflate(touchPadding).intersect(Rect.fromLTWH(0, 0, w, h));

        return Stack(
          children: [
            // 四块遮罩（非可点击），带平滑位移动画
            AnimatedPositioned(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeInOut,
              top: 0, left: 0, right: 0, height: r.top,
              child: Container(color: const Color(0x80FFFFFF)),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeInOut,
              top: r.bottom, left: 0, right: 0, bottom: 0,
              child: Container(color: const Color(0x80FFFFFF)),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeInOut,
              top: r.top, bottom: r.bottom, left: 0, width: r.left,
              child: Container(color: const Color(0x80FFFFFF)),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeInOut,
              top: r.top, bottom: r.bottom, right: 0, width: w - r.right,
              child: Container(color: const Color(0x80FFFFFF)),
            ),
            // 高亮边框
            AnimatedPositioned.fromRect(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeInOut,
              rect: r,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.primary, width: 2.5),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            // 仅高亮区域可点击
            AnimatedPositioned.fromRect(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeInOut,
              rect: touchR,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  HapticFeedback.lightImpact();
                  onAdvance();
                },
                child: Container(color: Colors.transparent),
              ),
            ),
          ],
        );
      },
    );
  }
}
