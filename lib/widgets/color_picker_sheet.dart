import 'package:material_ui/material_ui.dart';

import '../core/color_utils.dart';
import '../editor_controller.dart';
import '../theme.dart';

Future<void> showColorPickerSheet(
  BuildContext context,
  EditorController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (context) => ColorPickerSheet(controller: controller),
  );
}

class ColorPickerSheet extends StatefulWidget {
  const ColorPickerSheet({super.key, required this.controller});

  final EditorController controller;

  @override
  State<ColorPickerSheet> createState() => _ColorPickerSheetState();
}

class _ColorPickerSheetState extends State<ColorPickerSheet> {
  late double _hue;
  late double _sat;
  late double _val;
  late double _alpha;
  late final TextEditingController _hexCtrl;
  final FocusNode _hexFocus = FocusNode();

  Color get _color =>
      HSVColor.fromAHSV(_alpha.clamp(0.0, 1.0).toDouble(), _hue, _sat, _val).toColor();

  @override
  void initState() {
    super.initState();
    final initial = widget.controller.color;
    final hsv = HSVColor.fromColor(initial);
    _hue = hsv.hue;
    _sat = hsv.saturation;
    _val = hsv.value;
    _alpha = ((initial.toARGB32() >> 24) & 0xFF) / 255.0;
    _hexCtrl = TextEditingController(text: hexOf(initial, includeAlpha: true));
    _hexFocus.addListener(_onHexFocusChanged);
  }

  @override
  void dispose() {
    _hexFocus.removeListener(_onHexFocusChanged);
    _hexFocus.dispose();
    _hexCtrl.dispose();
    super.dispose();
  }

  void _onHexFocusChanged() {
    if (!_hexFocus.hasFocus) _syncHex(force: true);
  }

  void _syncHex({bool force = false}) {
    final text = hexOf(_color, includeAlpha: true);
    if (_hexCtrl.text == text) return;
    if (!force && _hexFocus.hasFocus) return;
    _hexCtrl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _setHsv({double? hue, double? sat, double? val, double? alpha}) {
    setState(() {
      if (hue != null) _hue = hue;
      if (sat != null) _sat = sat.clamp(0.0, 1.0).toDouble();
      if (val != null) _val = val.clamp(0.0, 1.0).toDouble();
      if (alpha != null) _alpha = alpha.clamp(0.0, 1.0).toDouble();
    });
    _syncHex();
  }

  void _setFromColor(Color c) {
    final hsv = HSVColor.fromColor(c);
    setState(() {
      _hue = hsv.hue;
      _sat = hsv.saturation;
      _val = hsv.value;
      _alpha = ((c.toARGB32() >> 24) & 0xFF) / 255.0;
    });
    _syncHex();
  }

  void _onHexChanged(String raw) {
    final argb = parseHex(raw);
    if (argb == null) return;
    final c = Color(argb);
    final hsv = HSVColor.fromColor(c);
    setState(() {
      _hue = hsv.hue;
      _sat = hsv.saturation;
      _val = hsv.value;
      _alpha = ((argb >> 24) & 0xFF) / 255.0;
    });
  }

  void _setRgbChannel(int channel, double raw) {
    final value = raw.round().clamp(0, 255);
    final argb = _color.toARGB32();
    final a = (argb >> 24) & 0xFF;
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    final next = Color.fromARGB(
      a,
      channel == 0 ? value : r,
      channel == 1 ? value : g,
      channel == 2 ? value : b,
    );
    final hsv = HSVColor.fromColor(next);
    setState(() {
      _hue = hsv.hue;
      _sat = hsv.saturation;
      _val = hsv.value;
    });
    _syncHex();
  }

  bool _samePalette(List<int> argbColors, PalettePreset preset) {
    if (argbColors.length != preset.colors.length) return false;
    for (var i = 0; i < argbColors.length; i++) {
      if (argbColors[i] != preset.colors[i].toARGB32()) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final current = _color;
    final argb = current.toARGB32();
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(top: BorderSide(color: AppColors.outline)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.outline,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Color',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: current,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        hexOf(current, includeAlpha: true),
                        style: const TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 13,
                          letterSpacing: 0.6,
                          color: AppColors.text,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SvSquare(
                    hue: _hue,
                    sat: _sat,
                    val: _val,
                    onChanged: (s, v) => _setHsv(sat: s, val: v),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        child: Text(
                          'H',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _GradientBar(
                          t: _hue / 360.0,
                          colors: const [
                            Color(0xFFFF0000),
                            Color(0xFFFFFF00),
                            Color(0xFF00FF00),
                            Color(0xFF00FFFF),
                            Color(0xFF0000FF),
                            Color(0xFFFF00FF),
                            Color(0xFFFF0000),
                          ],
                          onChanged: (t) => _setHsv(hue: (t * 360.0) % 360.0),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        child: Text(
                          'A',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _GradientBar(
                          t: _alpha,
                          colors: [
                            current.withValues(alpha: 0.0),
                            current.withValues(alpha: 1.0),
                          ],
                          onChanged: (t) => _setHsv(alpha: t),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _hexCtrl,
                          focusNode: _hexFocus,
                          autocorrect: false,
                          enableSuggestions: false,
                          textCapitalization: TextCapitalization.characters,
                          onChanged: _onHexChanged,
                          style: const TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 14,
                            letterSpacing: 0.6,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Hex (RRGGBBAA)',
                            isDense: true,
                            filled: true,
                            fillColor: AppColors.surfaceHigh,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.outline),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.outline),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.wine,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: current,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.outline),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 14,
                      ),
                    ),
                    child: Column(
                      children: [
                        _RgbRow(
                          label: 'R',
                          value: r,
                          onChanged: (v) => _setRgbChannel(0, v),
                        ),
                        _RgbRow(
                          label: 'G',
                          value: g,
                          onChanged: (v) => _setRgbChannel(1, v),
                        ),
                        _RgbRow(
                          label: 'B',
                          value: b,
                          onChanged: (v) => _setRgbChannel(2, v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const _SectionLabel('Tints & shades'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final shade in shadesFor(current))
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: _SwatchBox(
                              color: shade,
                              height: 32,
                              selected: shade.toARGB32() == argb,
                              onTap: () => _setFromColor(shade),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _SectionLabel('Harmony'),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: harmoniesFor(current).length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final suggestion = harmoniesFor(current)[index];
                        return Material(
                          color: AppColors.surfaceHigh,
                          shape: StadiumBorder(
                            side: const BorderSide(color: AppColors.outline),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _setFromColor(suggestion.color),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: suggestion.color,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.18,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    suggestion.label,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.text,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _SectionLabel('Recent'),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: ctrl.recents.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final swatch = Color(ctrl.recents[index]);
                        return _SwatchBox(
                          color: swatch,
                          height: 36,
                          width: 36,
                          selected: ctrl.recents[index] == argb,
                          onTap: () => _setFromColor(swatch),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(child: _SectionLabel('Project palette')),
                      TextButton.icon(
                        onPressed: () => ctrl.addPaletteColor(current),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Add color'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: AppColors.rose,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (ctrl.project.palette.isEmpty)
                    const Text(
                      'No colors saved in this project yet.',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    )
                  else
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: ctrl.project.palette.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final value = ctrl.project.palette[index];
                          return GestureDetector(
                            onLongPress: () => ctrl.removePaletteColor(value),
                            child: _SwatchBox(
                              color: Color(value),
                              height: 36,
                              width: 36,
                              selected: value == argb,
                              onTap: () => _setFromColor(Color(value)),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  const _SectionLabel('Presets'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final preset in palettePresets)
                        _PalettePill(
                          preset: preset,
                          selected: _samePalette(ctrl.project.palette, preset),
                          onTap: () {
                            ctrl.applyPalettePreset(preset);
                            _setFromColor(preset.colors[5]);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: () {
                        ctrl.setColor(current);
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.check_rounded, size: 19),
                      label: const Text(
                        'Use color',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SvSquare extends StatelessWidget {
  const _SvSquare({
    required this.hue,
    required this.sat,
    required this.val,
    required this.onChanged,
  });

  final double hue;
  final double sat;
  final double val;
  final void Function(double sat, double val) onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const height = 168.0;
        void update(Offset local) {
          final s = (local.dx / width).clamp(0.0, 1.0).toDouble();
          final v = (1 - local.dy / height).clamp(0.0, 1.0).toDouble();
          onChanged(s, v);
        }

        return SizedBox(
          width: width,
          height: height,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanDown: (d) => update(d.localPosition),
            onPanUpdate: (d) => update(d.localPosition),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _SvPainter(hue)),
                  ),
                  Positioned(
                    left: (sat * width - 11).clamp(-2.0, width - 20).toDouble(),
                    top: ((1 - val) * height - 11).clamp(-2.0, height - 20).toDouble(),
                    child: IgnorePointer(
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.transparent,
                          border: Border.all(color: Colors.white, width: 2.5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SvPainter extends CustomPainter {
  _SvPainter(this.hue);

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final base = HSVColor.fromAHSV(1, hue, 1, 1).toColor();
    canvas.drawRect(rect, Paint()..color = base);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xFF000000)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _SvPainter oldDelegate) => oldDelegate.hue != hue;
}

class _GradientBar extends StatelessWidget {
  const _GradientBar({
    required this.t,
    required this.colors,
    required this.onChanged,
    this.height = 24,
  });

  final double t;
  final List<Color> colors;
  final ValueChanged<double> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        void update(Offset local) {
          onChanged((local.dx / width).clamp(0.0, 1.0).toDouble());
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (d) => update(d.localPosition),
          onPanUpdate: (d) => update(d.localPosition),
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(height / 2),
                      gradient: LinearGradient(colors: colors),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: (t.clamp(0.0, 1.0) * width - 4).clamp(0.0, width - 8).toDouble(),
                  top: -3,
                  child: IgnorePointer(
                    child: Container(
                      width: 8,
                      height: height + 6,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.ink, width: 1.5),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RgbRow extends StatelessWidget {
  const _RgbRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 16,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(0, 255).toDouble(),
            min: 0,
            max: 255,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 32,
          child: Text(
            '$value',
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 12,
              color: AppColors.text,
            ),
          ),
        ),
      ],
    );
  }
}

class _SwatchBox extends StatelessWidget {
  const _SwatchBox({
    required this.color,
    required this.onTap,
    this.height = 34,
    this.width,
    this.radius = 10,
    this.selected = false,
  });

  final Color color;
  final VoidCallback onTap;
  final double height;
  final double? width;
  final double radius;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: const Color(0xFF1A1A22),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(
            color: selected ? Colors.white : Colors.white.withValues(alpha: 0.14),
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: DecoratedBox(decoration: BoxDecoration(color: color)),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 10.5,
        letterSpacing: 1.4,
        fontWeight: FontWeight.w600,
        color: AppColors.muted,
      ),
    );
  }
}

class _PalettePill extends StatelessWidget {
  const _PalettePill({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final PalettePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceHigh,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.wine : AppColors.outline,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final color in preset.colors.take(4))
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 3),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.15),
                      width: 0.5,
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              Text(
                preset.name,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
