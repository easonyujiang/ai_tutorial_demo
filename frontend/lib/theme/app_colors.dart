import 'package:flutter/material.dart';

/// 医路通 MediGuide 浅色政务风配色
///
/// 用于替代之前深色主题中到处硬编码的 Color(0xFF...)。
class AppColors {
  // 背景
  static const scaffoldBg = Color(0xFFF5F7FA);
  static const cardBg = Colors.white;
  static const inputBg = Color(0xFFF1F5F9);
  static const drawerBg = Colors.white;

  // 文字
  static const textPrimary = Color(0xFF1A2332);
  static const textSecondary = Color(0xFF64748B);
  static const textTertiary = Color(0xFF94A3B8);

  // 边框 / 分隔线
  static const border = Color(0xFFE2E8F0);
  static const divider = Color(0xFFE2E8F0);

  // 主色（政务蓝）
  static const primary = Color(0xFF1A73E8);
  static const primaryLight = Color(0xFFE8F4FD);

  // 辅助色（保留兼容）
  static const accentPurple = Color(0xFF667EEA);
  static const success = Color(0xFF22C55E);
  static const warning = Color(0xFFF59E0B);
  static const error = Color(0xFFEF4444);
}
