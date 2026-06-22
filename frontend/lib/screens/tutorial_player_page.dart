import 'package:flutter/material.dart';
import '../models/tutorial.dart';
import '../widgets/phone_screenshot.dart';

/// 全屏教程引导播放器 — 移动端 Web 优化
///
/// 全屏展示真实截图，半透明白色遮罩 + 高亮边框 + 蓝底气泡。
/// 底部「退出/上一步」+「确认」按钮推进步骤，到达最后一步显示完成摘要。
/// 支持点击高亮区域直接推进（tappable cutout）。
class TutorialPlayerPage extends StatefulWidget {
  final Tutorial tutorial;
  final String? policyBasis;

  const TutorialPlayerPage({super.key, required this.tutorial, this.policyBasis});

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

    // Use full width on mobile; phone ratio 390:844
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(screenW),
            Expanded(
              child: Center(
                child: LayoutBuilder(
                  builder: (ctx, constraints) {
                    // Fill full width on mobile, keep phone ratio
                    final phoneW = constraints.maxWidth;
                    final phoneH = (phoneW * 844 / 390).clamp(0.0, constraints.maxHeight);
                    return SizedBox(
                      width: phoneW,
                      height: phoneH,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // 真实截图背景
                          PhoneScreenshot(
                            pageDescription: step.pageDescription,
                            targetText: step.targetText,
                            screenshot: step.screenshot,
                          ),
                          // 遮罩 + 高亮（可点击推进）
                          GestureDetector(
                            onTap: _advance,
                            child: _CutoutOverlay(targetText: step.targetText),
                          ),
                          // 底部气泡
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
                    );
                  },
                ),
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
      color: const Color(0xFF12122A),
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => Navigator.of(context).pop(),
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.close, color: Colors.white70, size: 20),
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
                  style: TextStyle(color: Colors.white, fontSize: isCompact ? 13 : 14, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '步骤 ${_currentIndex + 1} / ${_tutorial.steps.length}',
                  style: const TextStyle(color: Color(0xFF8A8AB0), fontSize: 11),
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
                color: i <= _currentIndex ? const Color(0xFF667EEA) : const Color(0xFF2A2A4A),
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
      color: const Color(0xFF12122A),
      child: Row(
        children: [
          OutlinedButton(
            onPressed: _goBack,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF8A8AB0),
              side: const BorderSide(color: Color(0xFF2A2A4A)),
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
                backgroundColor: const Color(0xFF667EEA),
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
      backgroundColor: const Color(0xFF0F0F1A),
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
                    gradient: const LinearGradient(colors: [Color(0xFF667EEA), Color(0xFF22C55E)]),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Icon(Icons.check, color: Colors.white, size: 36),
                ),
                const SizedBox(height: 20),
                Text('「${_tutorial.title}」完成',
                    style: TextStyle(color: Colors.white, fontSize: isCompact ? 17 : 20, fontWeight: FontWeight.w700),
                    textAlign: TextAlign.center),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A35),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF2A2A4A)),
                  ),
                  child: Column(
                    children: [
                      _summaryRow('审核周期', '15 个工作日'),
                      const Divider(color: Color(0xFF2A2A4A), height: 20),
                      _summaryRow('预计到账', '审核通过后 3-5 个工作日'),
                      const Divider(color: Color(0xFF2A2A4A), height: 20),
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
                              style: const TextStyle(color: Color(0xFF8A8AB0), fontSize: 11, height: 1.4)),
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
                    onPressed: () => Navigator.of(context).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF667EEA),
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
        Text(label, style: const TextStyle(color: Color(0xFF8A8AB0), fontSize: 13)),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

// ── 遮罩组件（可点击推进） ───────────────────────────────────────────

class _CutoutOverlay extends StatelessWidget {
  final String targetText;
  const _CutoutOverlay({required this.targetText});

  @override
  Widget build(BuildContext context) {
    final targetRect = _resolveTargetRect();
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final r = Rect.fromLTWH(
          targetRect.left * w,
          targetRect.top * h,
          (targetRect.right - targetRect.left) * w,
          (targetRect.bottom - targetRect.top) * h,
        );
        return Stack(
          children: [
            // 四块遮罩
            Positioned(top: 0, left: 0, right: 0, height: r.top,
                child: Container(color: const Color(0x80FFFFFF))),
            Positioned(top: r.bottom, left: 0, right: 0, bottom: 0,
                child: Container(color: const Color(0x80FFFFFF))),
            Positioned(top: r.top, bottom: r.bottom, left: 0, width: r.left,
                child: Container(color: const Color(0x80FFFFFF))),
            Positioned(top: r.top, bottom: r.bottom, right: 0, width: w - r.right,
                child: Container(color: const Color(0x80FFFFFF))),
            // 高亮边框
            Positioned.fromRect(
              rect: r,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF1A73E8), width: 2.5),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  RelativeRect _resolveTargetRect() {
    final t = targetText;
    if (t.contains('异地就医') || t == '异地就医') return RelativeRect.fromLTRB(0.05, 0.34, 0.43, 0.40);
    if (t.contains('快速备案') || t == '快速备案') return RelativeRect.fromLTRB(0.15, 0.28, 0.75, 0.34);
    if (t.contains('提交') && t.contains('登记')) return RelativeRect.fromLTRB(0.15, 0.62, 0.75, 0.69);
    if (t == '提交') return RelativeRect.fromLTRB(0.15, 0.78, 0.75, 0.85);
    if (t.contains('确认提交') || t == '确认提交') return RelativeRect.fromLTRB(0.15, 0.82, 0.85, 0.90);
    if (t.contains('确认绑定') || t == '确认绑定') return RelativeRect.fromLTRB(0.15, 0.82, 0.85, 0.90);
    if (t.contains('医保电子凭证') || t == '医保电子凭证') return RelativeRect.fromLTRB(0.08, 0.12, 0.70, 0.20);
    if (t.contains('立即激活') || t == '立即激活') return RelativeRect.fromLTRB(0.20, 0.72, 0.80, 0.80);
    if (t == '确认') return RelativeRect.fromLTRB(0.20, 0.80, 0.80, 0.88);
    if (t.contains('门诊费用') || t.contains('门诊报销')) return RelativeRect.fromLTRB(0.08, 0.38, 0.65, 0.43);
    if (t.contains('参保登记') || t == '参保登记') return RelativeRect.fromLTRB(0.08, 0.50, 0.50, 0.55);
    if (t.contains('参保类型')) return RelativeRect.fromLTRB(0.10, 0.24, 0.75, 0.30);
    if (t.contains('提交申请')) return RelativeRect.fromLTRB(0.15, 0.78, 0.75, 0.85);
    if (t.contains('药品目录') || t == '药品目录查询') return RelativeRect.fromLTRB(0.08, 0.45, 0.56, 0.50);
    if (t.contains('亲情账户') || t == '亲情账户') return RelativeRect.fromLTRB(0.06, 0.55, 0.44, 0.60);
    if (t.contains('添加家庭') || t == '添加家庭成员') return RelativeRect.fromLTRB(0.15, 0.22, 0.85, 0.28);
    if (t.contains('费用明细')) return RelativeRect.fromLTRB(0.10, 0.45, 0.60, 0.50);
    if (t == '详情') return RelativeRect.fromLTRB(0.78, 0.22, 0.92, 0.27);
    return RelativeRect.fromLTRB(0.10, 0.45, 0.65, 0.52);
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
            color: const Color(0xFF1A73E8),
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
