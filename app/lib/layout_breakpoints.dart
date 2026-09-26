/// 布局断点纯逻辑（对应规格书 §5 四档）。
///
/// 独立成文件（无 Flutter 依赖）以便 `dart run` 直接跑单测。
library;

/// 排版断点密度（对应规格书 §5 四档）。
enum PiDensity { phone, phoneLandscape, tablet, wide }

/// 断点判定：
/// - `phoneLandscape`：宽 701–1100 且高 ≤500（如 792×360）
/// - `phone`：宽 <700
/// - `wide`：宽 ≥1101（如 1280×854 四栏）
/// - 其余为 `tablet`
PiDensity resolveDensity(double width, double height) {
  if (width < 700) return PiDensity.phone;
  if (width <= 1100 && height <= 500) return PiDensity.phoneLandscape;
  if (width >= 1101) return PiDensity.wide;
  return PiDensity.tablet;
}
