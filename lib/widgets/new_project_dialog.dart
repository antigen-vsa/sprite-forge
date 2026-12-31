import 'package:material_ui/material_ui.dart';

import '../core/color_utils.dart';
import '../models/sprite_project.dart';
import '../theme.dart';

class NewProjectSpec {
  const NewProjectSpec({
    required this.name,
    required this.width,
    required this.height,
    required this.category,
    required this.palette,
  });

  final String name;
  final int width;
  final int height;
  final String category;
  final PalettePreset palette;
}

Future<NewProjectSpec?> showNewProjectDialog(
  BuildContext context, {
  String? suggestedName,
}) {
  return showDialog<NewProjectSpec>(
    context: context,
    builder: (context) => _NewProjectDialog(suggestedName: suggestedName),
  );
}

const List<int> _sizePresets = <int>[16, 24, 32, 48, 64, 96, 128];

class _NewProjectDialog extends StatefulWidget {
  const _NewProjectDialog({this.suggestedName});

  final String? suggestedName;

  @override
  State<_NewProjectDialog> createState() => _NewProjectDialogState();
}

class _NewProjectDialogState extends State<_NewProjectDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _widthCtrl;
  late final TextEditingController _heightCtrl;
  int _width = 32;
  int _height = 32;
  String _category = 'other';
  PalettePreset _palette = palettePresets.first;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.suggestedName ?? '');
    _widthCtrl = TextEditingController(text: '32');
    _heightCtrl = TextEditingController(text: '32');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _widthCtrl.dispose();
    _heightCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(int size) {
    setState(() {
      _width = size;
      _height = size;
      _widthCtrl.text = '$size';
      _heightCtrl.text = '$size';
      _error = null;
    });
  }

  void _create() {
    final w = int.tryParse(_widthCtrl.text.trim());
    final h = int.tryParse(_heightCtrl.text.trim());
    if (w == null ||
        h == null ||
        w < SpriteProject.minCanvas ||
        h < SpriteProject.minCanvas ||
        w > SpriteProject.maxCanvas ||
        h > SpriteProject.maxCanvas) {
      setState(() {
        _error = 'Canvas sides must be between 1 and 512 pixels.';
      });
      return;
    }
    Navigator.of(context).pop(
      NewProjectSpec(
        name: _nameCtrl.text.trim(),
        width: w,
        height: h,
        category: _category,
        palette: _palette,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text(
        'New sprite',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      scrollable: true,
      content: SizedBox(
        width: 340,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              maxLength: 48,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _create(),
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'Untitled sprite',
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            const _SectionLabel('Canvas size'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final size in _sizePresets)
                  _Pill(
                    label: '$size × $size',
                    selected: _width == size && _height == size,
                    onTap: () => _applyPreset(size),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _widthCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (value) {
                      final parsed = int.tryParse(value.trim());
                      if (parsed != null) {
                        setState(() {
                          _width = parsed;
                          _error = null;
                        });
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Width',
                      suffixText: 'px',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _heightCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (value) {
                      final parsed = int.tryParse(value.trim());
                      if (parsed != null) {
                        setState(() {
                          _height = parsed;
                          _error = null;
                        });
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Height',
                      suffixText: 'px',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(fontSize: 12, color: AppColors.wineBright),
              ),
            ],
            const SizedBox(height: 16),
            const _SectionLabel('Category'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final category in SpriteCategory.all)
                  _Pill(
                    label: SpriteCategory.label(category),
                    selected: _category == category,
                    onTap: () => setState(() => _category = category),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const _SectionLabel('Palette'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in palettePresets)
                  _PalettePill(
                    preset: preset,
                    selected: _palette.name == preset.name,
                    onTap: () => setState(() => _palette = preset),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _create,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Create'),
        ),
      ],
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

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.wine
          : AppColors.surfaceTop.withValues(alpha: 0.7),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.wine : AppColors.outline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? Colors.white : AppColors.text,
            ),
          ),
        ),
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
      color: AppColors.surfaceTop.withValues(alpha: 0.7),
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
