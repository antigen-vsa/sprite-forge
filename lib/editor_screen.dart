import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'core/color_utils.dart';
import 'editor_controller.dart';
import 'engine/exporter.dart';
import 'models/sprite_project.dart';
import 'services/library_controller.dart';
import 'services/platform_bridge.dart';
import 'theme.dart';
import 'widgets/canvas_view.dart';
import 'widgets/color_picker_sheet.dart';
import 'widgets/dialogs.dart';
import 'widgets/layers_sheet.dart';
import 'widgets/orbital_aura.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.library,
    required this.project,
  });

  final LibraryController library;
  final SpriteProject project;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final EditorController _controller;
  final CanvasViewport _viewport = CanvasViewport();

  @override
  void initState() {
    super.initState();
    _controller = EditorController(
      project: widget.project,
      library: widget.library,
    );
    _controller.onNotice = _notice;
  }

  void _notice(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 1800),
      ),
    );
  }

  @override
  void dispose() {
    widget.library.markDirty(widget.project, immediate: true);
    _controller.dispose();
    _viewport.dispose();
    super.dispose();
  }

  Future<void> _renameProject() async {
    final name = await showRenameDialog(
      context,
      title: 'Rename sprite',
      initial: widget.project.name,
    );
    if (name == null) return;
    widget.library.rename(widget.project.id, name);
    if (mounted) setState(() {});
  }

  Future<void> _sharePng({required bool spritesheet}) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final project = widget.project;
      final base = Exporter.slugify(project.name);
      if (spritesheet) {
        final result = Exporter.spritesheet(project);
        final pngName = '${base}_sheet.png';
        final jsonName = '${base}_sheet.json';
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(result.png, mimeType: 'image/png', name: pngName),
              XFile.fromData(
                Uint8List.fromList(utf8.encode(result.metadata)),
                mimeType: 'application/json',
                name: jsonName,
              ),
            ],
            fileNameOverrides: [pngName, jsonName],
            text: '${project.name} spritesheet — made with Sprite Forge',
          ),
        );
      } else {
        final frame = _controller.frameIndex;
        final png = Exporter.framePng(project, frame);
        final name = project.frameIds.length > 1
            ? '${base}_frame${frame + 1}.png'
            : '$base.png';
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(png, mimeType: 'image/png', name: name)],
            fileNameOverrides: [name],
            text: '${project.name} — made with Sprite Forge',
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the share sheet.')),
      );
    }
  }

  Future<void> _saveToGallery() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final project = widget.project;
      final png = Exporter.framePng(project, _controller.frameIndex);
      final frame = _controller.frameIndex;
      final base = Exporter.slugify(project.name);
      final name = project.frameIds.length > 1
          ? '${base}_frame${frame + 1}.png'
          : '$base.png';
      final uri = await PlatformBridge.saveToGallery(png, name);
      if (!mounted) return;
      if (uri == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Saving to the gallery is available in the Android app.'),
          ),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(content: Text('Saved to Pictures/SpriteForge as $name')),
        );
      }
    } on GallerySaveException catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not save the image.')),
      );
    }
  }

  Future<void> _showFpsDialog() async {
    var value = widget.project.fps.toDouble();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surfaceHigh,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Frame rate',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${value.round()} fps',
                style: const TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: AppColors.wineBright,
                ),
              ),
              Slider(
                value: value.clamp(1, 24).toDouble(),
                min: 1,
                max: 24,
                divisions: 23,
                label: '${value.round()}',
                onChanged: (v) {
                  setDialogState(() => value = v);
                  _controller.setFps(v.round());
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onMenu(String value) async {
    if (value == 'rename') {
      await _renameProject();
    } else if (value == 'gallery') {
      await _saveToGallery();
    } else if (value == 'share') {
      await _sharePng(spritesheet: false);
    } else if (value == 'sheet') {
      await _sharePng(spritesheet: true);
    } else if (value == 'fps') {
      await _showFpsDialog();
    }
  }

  Future<void> _showAddFrameOptions() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Wrap(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                'Add frame',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.add_photo_alternate_outlined),
              title: const Text('Insert blank frame after'),
              onTap: () => Navigator.of(sheetContext).pop('blank'),
            ),
            ListTile(
              leading: const Icon(Icons.control_point_duplicate_rounded),
              title: const Text('Duplicate current frame'),
              onTap: () => Navigator.of(sheetContext).pop('duplicate'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    _controller.addFrame(duplicate: action == 'duplicate');
  }

  Future<void> _showFrameActions(int index) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Wrap(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                'Frame ${index + 1} of ${widget.project.frameIds.length}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.control_point_duplicate_rounded),
              title: const Text('Duplicate frame'),
              onTap: () => Navigator.of(sheetContext).pop('duplicate'),
            ),
            ListTile(
              leading: const Icon(Icons.add_photo_alternate_outlined),
              title: const Text('Insert blank frame after'),
              onTap: () => Navigator.of(sheetContext).pop('blank'),
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.wineBright,
              ),
              title: const Text(
                'Delete frame',
                style: TextStyle(color: AppColors.wineBright),
              ),
              onTap: () => Navigator.of(sheetContext).pop('delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'duplicate') {
      _controller.selectFrame(index);
      _controller.addFrame(duplicate: true);
    } else if (action == 'blank') {
      _controller.selectFrame(index);
      _controller.addFrame(duplicate: false);
    } else if (action == 'delete') {
      _controller.deleteFrame(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            return Column(
              children: [
                _topBar(context),
                Expanded(
                  child: Stack(
                    children: [
                      const Positioned.fill(child: _EditorBackdrop()),
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(56, 6, 8, 6),
                          child: RepaintBoundary(
                            child: CanvasView(
                              controller: _controller,
                              viewport: _viewport,
                            ),
                          ),
                        ),
                      ),
                      _toolRail(),
                      _zoomPill(),
                    ],
                  ),
                ),
                _frameStrip(),
                _bottomBar(context),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final project = widget.project;
    final frames = project.frameIds.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _renameProject,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    project.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                  Text(
                    '${project.width}×${project.height} · $frames ${frames == 1 ? 'frame' : 'frames'} · ${project.fps} fps',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontFamily: 'JetBrainsMono',
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Undo',
            icon: const Icon(Icons.undo_rounded),
            onPressed: _controller.canUndo ? _controller.undo : null,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Redo',
            icon: const Icon(Icons.redo_rounded),
            onPressed: _controller.canRedo ? _controller.redo : null,
          ),
          PopupMenuButton<String>(
            tooltip: 'Project menu',
            padding: EdgeInsets.zero,
            color: AppColors.surfaceTop,
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: _onMenu,
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'rename',
                height: 40,
                child: _MenuRow(icon: Icons.edit_rounded, label: 'Rename'),
              ),
              PopupMenuItem<String>(
                value: 'gallery',
                height: 40,
                child: _MenuRow(
                  icon: Icons.save_alt_rounded,
                  label: 'Save to gallery',
                ),
              ),
              PopupMenuItem<String>(
                value: 'share',
                height: 40,
                child: _MenuRow(icon: Icons.share_rounded, label: 'Share PNG'),
              ),
              PopupMenuItem<String>(
                value: 'sheet',
                height: 40,
                child: _MenuRow(
                  icon: Icons.photo_library_outlined,
                  label: 'Share spritesheet',
                ),
              ),
              PopupMenuItem<String>(
                value: 'fps',
                height: 40,
                child: _MenuRow(icon: Icons.speed_rounded, label: 'Frame rate'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _toolRail() {
    const tools = <EditorTool>[
      EditorTool.pencil,
      EditorTool.eraser,
      EditorTool.bucket,
      EditorTool.line,
      EditorTool.rect,
      EditorTool.ellipse,
      EditorTool.eyedropper,
      EditorTool.pan,
    ];
    return Positioned(
      left: 6,
      top: 8,
      bottom: 8,
      child: Center(
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.outline),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final tool in tools)
                  _ToolButton(
                    tool: tool,
                    selected: _controller.tool == tool,
                    controller: _controller,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _zoomPill() {
    return Positioned(
      top: 10,
      right: 14,
      child: ListenableBuilder(
        listenable: _viewport,
        builder: (context, _) {
          final vp = _viewport;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Text(
                  '${(vp.zoom * 100).round()}%',
                  style: const TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11,
                    color: AppColors.text,
                  ),
                ),
              ),
              if (!vp.isDefault) ...[
                const SizedBox(width: 6),
                Material(
                  color: AppColors.surface.withValues(alpha: 0.88),
                  shape: const CircleBorder(
                    side: BorderSide(color: AppColors.outline),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: vp.reset,
                    child: const Padding(
                      padding: EdgeInsets.all(7),
                      child: Icon(
                        Icons.fit_screen_rounded,
                        size: 17,
                        color: AppColors.rose,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _frameStrip() {
    final project = widget.project;
    final count = project.frameIds.length;
    final current = _controller.frameIndex;
    return Container(
      height: 86,
      decoration: const BoxDecoration(
        color: AppColors.ink,
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _FrameTile(
                index: i,
                selected: i == current,
                playing: _controller.playing && i == current,
                onTap: () => _controller.selectFrame(i),
                onLongPress: () => _showFrameActions(i),
              ),
            ),
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.outline),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _showAddFrameOptions,
              child: const SizedBox(
                width: 54,
                child: Icon(Icons.add_rounded, color: AppColors.rose),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.ink,
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            _ColorButton(
              controller: _controller,
              onTap: () => showColorPickerSheet(context, _controller),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 6),
                child: Row(
                  children: [
                    _MiniButton(
                      icon: Icons.brush_rounded,
                      label: 'Size ${_controller.brushSize}',
                      tooltip: 'Brush size',
                      active: _controller.brushSize > 1,
                      onTap: _controller.cycleBrushSize,
                    ),
                    _MiniButton(
                      icon: Icons.flip_rounded,
                      label: 'Mirror',
                      tooltip: 'Mirror strokes',
                      active: _controller.mirrorX,
                      onTap: _controller.toggleMirror,
                    ),
                    _MiniButton(
                      icon: Icons.grid_on_rounded,
                      label: 'Grid',
                      tooltip: 'Pixel grid',
                      active: _controller.showGrid,
                      onTap: _controller.toggleGrid,
                    ),
                    _MiniButton(
                      icon: Icons.auto_awesome_motion_rounded,
                      label: 'Onion',
                      tooltip: 'Onion skin',
                      active: _controller.onionSkin,
                      onTap: _controller.toggleOnion,
                    ),
                    _MiniButton(
                      icon: Icons.layers_rounded,
                      label: 'Layers',
                      tooltip: 'Layers',
                      active: false,
                      onTap: () => showLayersSheet(context, _controller),
                    ),
                    _MiniButton(
                      icon: _controller.playing
                          ? Icons.stop_rounded
                          : Icons.play_arrow_rounded,
                      label: _controller.playing ? 'Stop' : 'Play',
                      tooltip: 'Preview animation',
                      active: _controller.playing,
                      onTap: _controller.togglePlayback,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.muted),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontSize: 13.5)),
      ],
    );
  }
}

class _EditorBackdrop extends StatelessWidget {
  const _EditorBackdrop();

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.12, -0.08),
                  radius: 0.95,
                  colors: [
                    Color(0xFF1D0D15),
                    AppColors.ink,
                    AppColors.ink,
                  ],
                  stops: [0.0, 0.52, 1.0],
                ),
              ),
            ),
            Center(
              child: OrbitalAura(size: 320, intensity: 0.5, ringsOnly: true),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.tool,
    required this.selected,
    required this.controller,
  });

  final EditorTool tool;
  final bool selected;
  final EditorController controller;

  IconData get _icon {
    switch (tool) {
      case EditorTool.pencil:
        return Icons.edit_rounded;
      case EditorTool.eraser:
        return Icons.auto_fix_normal_rounded;
      case EditorTool.bucket:
        return Icons.format_color_fill_rounded;
      case EditorTool.line:
        return Icons.trending_flat_rounded;
      case EditorTool.rect:
        return Icons.crop_square_rounded;
      case EditorTool.ellipse:
        return Icons.circle_outlined;
      case EditorTool.eyedropper:
        return Icons.colorize_rounded;
      case EditorTool.pan:
        return Icons.pan_tool_alt_rounded;
    }
  }

  String get _label {
    switch (tool) {
      case EditorTool.pencil:
        return 'Pencil';
      case EditorTool.eraser:
        return 'Eraser';
      case EditorTool.bucket:
        return 'Fill bucket';
      case EditorTool.line:
        return 'Line';
      case EditorTool.rect:
        return 'Rectangle';
      case EditorTool.ellipse:
        return 'Ellipse';
      case EditorTool.eyedropper:
        return 'Eyedropper';
      case EditorTool.pan:
        return 'Pan';
    }
  }

  bool get _supportsFill =>
      tool == EditorTool.rect || tool == EditorTool.ellipse;

  String get _tooltip {
    if (!_supportsFill) return _label;
    final mode = controller.filledShapes ? 'filled' : 'outline';
    return '$_label ($mode) · long-press to switch';
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: _tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => controller.setTool(tool),
        onLongPress: _supportsFill ? controller.toggleFilled : null,
        child: Container(
          width: 38,
          height: 38,
          margin: const EdgeInsets.symmetric(vertical: 1),
          decoration: BoxDecoration(
            color: selected ? AppColors.wine : Colors.transparent,
            shape: BoxShape.circle,
          ),
          child: Icon(
            _icon,
            size: 19,
            color: selected ? Colors.white : AppColors.muted,
          ),
        ),
      ),
    );
  }
}

class _FrameTile extends StatelessWidget {
  const _FrameTile({
    required this.index,
    required this.selected,
    required this.playing,
    required this.onTap,
    required this.onLongPress,
  });

  final int index;
  final bool selected;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.wineDeep.withValues(alpha: 0.45)
          : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? AppColors.wine : AppColors.outline,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: SizedBox(
          width: 62,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${index + 1}',
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppColors.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                playing ? 'PLAYING' : 'FRAME',
                style: TextStyle(
                  fontSize: 8.5,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                  color: playing
                      ? AppColors.rose
                      : selected
                          ? AppColors.rose
                          : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorButton extends StatelessWidget {
  const _ColorButton({required this.controller, required this.onTap});

  final EditorController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = controller.color;
    return Tooltip(
      message: 'Color ${hexOf(color)}',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.wine, width: 2),
          ),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A22),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
            ),
            child: DecoratedBox(decoration: BoxDecoration(color: color)),
          ),
        ),
      ),
    );
  }
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: active
              ? AppColors.wineDeep.withValues(alpha: 0.55)
              : AppColors.surface,
          shape: StadiumBorder(
            side: BorderSide(
              color: active ? AppColors.wine : AppColors.outline,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 17,
                    color: active ? AppColors.rose : AppColors.text,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: active ? AppColors.rose : AppColors.text,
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
