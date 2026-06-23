import 'package:flutter/material.dart';
import '../config.dart';

/// 加载真实截图来展示每一步的医保 App 界面。
/// 如果步骤配有 screenshot 字段则展示远程图片，否则降级到代码模拟的 iPhone 界面。
class PhoneScreenshot extends StatelessWidget {
  final String pageDescription;
  final String targetText;
  final String? screenshot;
  final String? policyBasis;
  final bool showPolicy;
  final bool edgeToEdge;

  const PhoneScreenshot({
    super.key,
    required this.pageDescription,
    required this.targetText,
    this.screenshot,
    this.policyBasis,
    this.showPolicy = false,
    this.edgeToEdge = false,
  });

  static Uri? screenshotUri(String? filename) {
    if (filename == null || filename.isEmpty) return null;
    final base = AppConfig.backendUrl.replaceAll(RegExp(r'/$'), '');
    return Uri.parse('$base/assets/screenshots/$filename');
  }

  @override
  Widget build(BuildContext context) {
    final uri = screenshotUri(screenshot);
    if (uri != null) {
      return _RealScreenshot(
        uri: uri,
        pageDescription: pageDescription,
        edgeToEdge: edgeToEdge,
      );
    }
    // 降级：无截图时渲染一段说明文字
    return _FallbackScreen(pageDescription: pageDescription, targetText: targetText);
  }
}

class _RealScreenshot extends StatelessWidget {
  final Uri uri;
  final String pageDescription;
  final bool edgeToEdge;

  const _RealScreenshot({
    required this.uri,
    required this.pageDescription,
    this.edgeToEdge = false,
  });

  @override
  Widget build(BuildContext context) {
    final image = Stack(
      fit: StackFit.expand,
      children: [
        Image.network(
          uri.toString(),
          fit: BoxFit.cover,
          errorBuilder: (ctx, err, stack) => _FallbackScreen(
            pageDescription: '$pageDescription\n(图片加载中...)',
            targetText: '',
          ),
          loadingBuilder: (ctx, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              color: const Color(0xFFF1F5F9),
              child: Center(
                child: CircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                      : null,
                  color: const Color(0xFF1A73E8),
                ),
              ),
            );
          },
        ),
        // 底部半透明页面名
        Positioned(
          top: 6,
          left: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              pageDescription,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
          ),
        ),
      ],
    );

    if (edgeToEdge) {
      return image;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: image,
    );
  }
}

class _FallbackScreen extends StatelessWidget {
  final String pageDescription;
  final String targetText;
  const _FallbackScreen({required this.pageDescription, required this.targetText});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.phone_android, size: 32, color: Color(0xFF94A3B8)),
              const SizedBox(height: 8),
              Text(pageDescription,
                  style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                  textAlign: TextAlign.center),
              if (targetText.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('目标: $targetText',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
