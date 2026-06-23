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

  const TutorialPlayerPage({
    super.key,
    required this.tutorial,
    this.policyBasis,
    this.stepMode = false,
  });

  @override
  State<TutorialPlayerPage> createState() => _TutorialPlayerPageState();
}

class _TutorialPlayerPageState extends State<TutorialPlayerPage> {
  late Tutorial _tutorial;
  int _currentIndex = 0;
  bool _showPolicy = false;
  bool _showSummary = false;

  @override
  void initState() {
    super.initState();
    _tutorial = widget.tutorial;
  }

  TutorialStep get _currentStep => _tutorial.steps[_currentIndex];
  bool get _isLastStep => _currentIndex >= _tutorial.steps.length - 1;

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
      _showPolicy = false;
    });
  }

  void _goBack() {
    if (widget.stepMode) {
      Navigator.of(context).pop(false);
      return;
    }
    if (_currentIndex <= 0) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _currentIndex--;
      _showPolicy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showSummary) return _buildSummaryScreen();

    final step = _currentStep;
    final screenW = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(screenW),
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
                          _PolicyBubble(
                            step: step,
                            screenW: phoneW,
                            policyBasis: widget.policyBasis,
                            showPolicy: _showPolicy,
                            onTogglePolicy: () => setState(() => _showPolicy = !_showPolicy),
                            onAdvance: _advance,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            _buildBottomNav(screenW),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(double screenW) {
    final isCompact = screenW < 360;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 8 : 12, vertical: 4),
      color: AppColors.cardBg,
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => Navigator.of(context).pop(),
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.close, color: AppColors.textSecondary, size: 20),
              ),
            ),
          ),
          SizedBox(width: isCompact ? 6 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _tutorial.title,
                  style: TextStyle(color: AppColors.textPrimary, fontSize: isCompact ? 13 : 14, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '步骤 ${_currentIndex + 1} / ${_tutorial.steps.length}',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
          // 步骤指示器
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(_tutorial.steps.length, (i) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: i == _currentIndex ? 12 : 5,
              height: 5,
              decoration: BoxDecoration(
                color: i <= _currentIndex ? AppColors.primary : AppColors.border,
                borderRadius: BorderRadius.circular(3),
              ),
            )),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav(double screenW) {
    final isCompact = screenW < 360;
    return Container(
      padding: EdgeInsets.fromLTRB(isCompact ? 10 : 16, 8, isCompact ? 10 : 16, 10),
      color: AppColors.cardBg,
      child: Row(
        children: [
          OutlinedButton(
            onPressed: _goBack,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              minimumSize: Size(isCompact ? 60 : 72, 44),
              padding: EdgeInsets.symmetric(horizontal: isCompact ? 10 : 14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.arrow_back, size: 16),
                const SizedBox(width: 4),
                Text(_currentIndex == 0 ? '退出' : '上一步', style: TextStyle(fontSize: isCompact ? 12 : 13)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              onPressed: _advance,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(0, 46),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(_isLastStep ? '完成' : '确认', style: TextStyle(fontSize: isCompact ? 14 : 15, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 6),
                  Icon(Icons.check, size: isCompact ? 18 : 20),
                ],
              ),
            ),
          ),
        ],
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

// ── 底部气泡组件 ─────────────────────────────────────────────────────

class _PolicyBubble extends StatelessWidget {
  final TutorialStep step;
  final double screenW;
  final String? policyBasis;
  final bool showPolicy;
  final VoidCallback onTogglePolicy;
  final VoidCallback onAdvance;

  const _PolicyBubble({
    required this.step,
    required this.screenW,
    required this.policyBasis,
    required this.showPolicy,
    required this.onTogglePolicy,
    required this.onAdvance,
  });

  @override
  Widget build(BuildContext context) {
    final hasPolicy = policyBasis != null && policyBasis!.isNotEmpty;
    final isCompact = screenW < 360;
    return Positioned(
      bottom: 16,
      left: 16,
      right: 16,
      child: GestureDetector(
        onTap: onAdvance,
        child: Container(
          padding: EdgeInsets.all(isCompact ? 12 : 14),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [BoxShadow(color: Colors.black.withAlpha(40), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(step.instruction,
                        style: TextStyle(color: Colors.white, fontSize: isCompact ? 13 : 15, fontWeight: FontWeight.w600, height: 1.4)),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 28, height: 28,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(40),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.touch_app, color: Colors.white, size: 16),
                  ),
                ],
              ),
              // 页面描述
              if (step.pageDescription.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(step.pageDescription,
                    style: TextStyle(color: const Color(0xFFBBDEFB), fontSize: isCompact ? 11 : 12)),
              ],
              // 政策依据折叠
              if (hasPolicy) ...[
                const SizedBox(height: 8),
                const Divider(color: Color(0x40FFFFFF), height: 1),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: onTogglePolicy,
                  child: Row(
                    children: [
                      const Text('📋', style: TextStyle(fontSize: 13)),
                      const SizedBox(width: 6),
                      const Text('政策依据', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w500)),
                      const Spacer(),
                      Icon(showPolicy ? Icons.expand_less : Icons.expand_more, color: Colors.white70, size: 18),
                    ],
                  ),
                ),
                if (showPolicy) ...[
                  const SizedBox(height: 6),
                  Text(policyBasis!,
                      style: TextStyle(color: const Color(0xFFE8F4FD), fontSize: isCompact ? 10 : 11, height: 1.5)),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}