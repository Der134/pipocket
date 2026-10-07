/// 主题选择器：22 套主题（01–20 设计风格 + 21/22 官方原生），运行时可切换。
///
/// 亮度开关只对官方双变体主题（PiPoC/PiPoG）生效；其余 20 套为设计固定亮度，
/// 选择器如实标注（不伪造未定义的变体）。
library;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'primitives.dart';

/// 打开主题选择底栏。
Future<void> showThemePicker(BuildContext context) {
  final current = themeNotifier.value;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: PiTokens.of(context).bgRaised,
    builder: (_) => _ThemePickerSheet(initial: current),
  );
}

class _ThemePickerSheet extends StatefulWidget {
  const _ThemePickerSheet({required this.initial});
  final ThemeConfig initial;

  @override
  State<_ThemePickerSheet> createState() => _ThemePickerSheetState();
}

class _ThemePickerSheetState extends State<_ThemePickerSheet> {
  late BrightnessMode _mode = widget.initial.mode;
  late String _themeId = widget.initial.themeId;

  void _apply() {
    themeNotifier.value = ThemeConfig(_mode, _themeId);
    themeNotifier.value.save();
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final spec = piThemeSpecById(_themeId) ?? piThemeSpecById('pipoc')!;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 8, 4),
            child: Row(children: [
              Text('外观 · 22 套主题', style: piTitle(t, size: 15, applyScale: false)),
              const Spacer(),
              PiIconButton(
                icon: Icons.close,
                tooltip: '关闭',
                onTap: () => Navigator.of(context).pop(),
              ),
            ]),
          ),
          _brightnessRow(t, spec),
          Divider(height: 1, color: t.border),
          Flexible(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
              children: [
                _groupLabel(t, '设计风格 01–20'),
                const SizedBox(height: 8),
                _grid(piThemeSpecs.where((PiThemeSpec s) => !s.official).toList()),
                const SizedBox(height: 16),
                _groupLabel(t, '官方原生 21–22'),
                const SizedBox(height: 8),
                _grid(piThemeSpecs.where((PiThemeSpec s) => s.official).toList()),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _brightnessRow(PiTokens t, PiThemeSpec spec) {
    final bool fixed = !spec.brightnessVariants;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      child: Row(children: [
        PiSegmented<BrightnessMode>(
          options: const [
            (value: BrightnessMode.light, label: '浅色'),
            (value: BrightnessMode.dark, label: '深色'),
            (value: BrightnessMode.system, label: '跟随系统'),
          ],
          value: _mode,
          onChanged: fixed
              ? null
              : (BrightnessMode m) {
                  setState(() => _mode = m);
                  _apply();
                },
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            fixed ? '该主题为设计固定亮度' : '仅官方主题支持浅/深双亮度',
            style: piText(t, size: 10.5, color: t.text3),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ]),
    );
  }

  Widget _groupLabel(PiTokens t, String text) => Text(
        text,
        style: piText(t, size: 10.5, weight: FontWeight.w700, mono: true, color: t.text3, letterSpacing: .6),
      );

  Widget _grid(List<PiThemeSpec> specs) => LayoutBuilder(builder: (context, c) {
        final double w = (c.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final PiThemeSpec s in specs) SizedBox(width: w, child: _card(s)),
          ],
        );
      });

  Widget _card(PiThemeSpec s) {
    final bool selected = s.id == _themeId;
    Color c(int v) => Color(v);
    return InkWell(
      onTap: () {
        setState(() => _themeId = s.id);
        _apply();
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c(s.card),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? c(s.accent) : c(s.border),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(
              s.num.toString().padLeft(2, '0'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: c(s.accent),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                s.nameZh,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c(s.text),
                  fontFamily: piThemeFonts[s.id]?.body ?? piFontFamily(s.bodyFont),
                ),
              ),
            ),
            if (selected) Icon(Icons.check_circle, size: 15, color: c(s.accent)),
          ]),
          const SizedBox(height: 7),
          Row(children: [
            _swatch(c(s.canvas)),
            _swatch(c(s.accent)),
            _swatch(c(s.cardAlt)),
            _swatch(c(s.soft)),
            const Spacer(),
            Text(
              s.dark ? 'DARK' : 'LIGHT',
              style: TextStyle(
                fontSize: 8.5,
                letterSpacing: .8,
                fontWeight: FontWeight.w700,
                color: c(s.text3),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            s.nameEn,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 9.5, color: c(s.text2)),
          ),
        ]),
      ),
    );
  }

  Widget _swatch(Color color) => Container(
        width: 16,
        height: 16,
        margin: const EdgeInsets.only(right: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: const Color(0x33000000)),
        ),
      );
}
