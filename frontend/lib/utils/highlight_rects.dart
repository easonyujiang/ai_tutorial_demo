import 'dart:ui';

class HighlightRects {
  static const Map<String, List<Rect>> _rects = {
    'medi_guide_001': [
      Rect.fromLTWH(0.0203, 0.7127, 0.4961, 0.0929),
      Rect.fromLTWH(0.0595, 0.3629, 0.8638, 0.0839),
      Rect.fromLTWH(0.0751, 0.5432, 0.5243, 0.4305),
      Rect.fromLTWH(0.0524, 0.8740, 0.8975, 0.1256),
      Rect.fromLTWH(0.0400, 0.2350, 0.9150, 0.0650),
    ],
    'medi_guide_002': [
      Rect.fromLTWH(0.05, 0.22, 0.50, 0.08),
      Rect.fromLTWH(0.25, 0.60, 0.50, 0.07),
      Rect.fromLTWH(0.10, 0.40, 0.80, 0.12),
      Rect.fromLTWH(0.15, 0.65, 0.70, 0.08),
    ],
    'medi_guide_003': [
      Rect.fromLTWH(0.05, 0.30, 0.55, 0.08),
      Rect.fromLTWH(0.05, 0.35, 0.90, 0.12),
      Rect.fromLTWH(0.05, 0.50, 0.90, 0.15),
      Rect.fromLTWH(0.25, 0.75, 0.50, 0.07),
    ],
    'medi_guide_004': [
      Rect.fromLTWH(0.05, 0.35, 0.45, 0.08),
      Rect.fromLTWH(0.05, 0.30, 0.90, 0.20),
      Rect.fromLTWH(0.25, 0.70, 0.50, 0.07),
    ],
    'medi_guide_005': [
      Rect.fromLTWH(0.05, 0.38, 0.50, 0.08),
      Rect.fromLTWH(0.05, 0.15, 0.90, 0.07),
      Rect.fromLTWH(0.05, 0.30, 0.90, 0.25),
    ],
    'medi_guide_006': [
      Rect.fromLTWH(0.05, 0.35, 0.55, 0.08),
      Rect.fromLTWH(0.30, 0.20, 0.45, 0.07),
      Rect.fromLTWH(0.05, 0.45, 0.90, 0.15),
      Rect.fromLTWH(0.25, 0.72, 0.50, 0.07),
    ],
  };

  static Rect resolve(String skillId, int stepIndex) {
    final list = _rects[skillId];
    if (list == null || stepIndex < 0 || stepIndex >= list.length) {
      return const Rect.fromLTWH(0.1, 0.2, 0.8, 0.08);
    }
    return list[stepIndex];
  }
}
