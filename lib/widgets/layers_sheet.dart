import 'package:material_ui/material_ui.dart';

import '../editor_controller.dart';
import '../engine/pixel_ops.dart';
import '../theme.dart';
import 'dialogs.dart';

Future<void> showLayersSheet(BuildContext context, EditorController controller) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (context) => LayersSheet(controller: controller),
  );
}

class LayersSheet extends StatelessWidget {
  const LayersSheet({super.key, required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: AppColors.outline)),
        ),
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final project = controller.project;
              final active = controller.layerIndex;
              final layer = controller.activeLayer;
              return SingleChildScrollView(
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
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Layers',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: controller.addLayer,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add layer'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    for (var i = project.layers.length - 1; i >= 0; i--)
                      _LayerTile(
                        controller: controller,
                        index: i,
                        selected: i == active,
                      ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.outline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'SELECTED LAYER',
                            style: TextStyle(
                              fontSize: 10.5,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w600,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  layer.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.text,
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Move layer up',
                                icon: const Icon(
                                  Icons.arrow_upward_rounded,
                                  size: 19,
                                ),
                                onPressed: active < project.layers.length - 1
                                    ? () => controller.moveLayer(active, 1)
                                    : null,
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Move layer down',
                                icon: const Icon(
                                  Icons.arrow_downward_rounded,
                                  size: 19,
                                ),
                                onPressed: active > 0
                                    ? () => controller.moveLayer(active, -1)
                                    : null,
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              const SizedBox(
                                width: 58,
                                child: Text(
                                  'Opacity',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 3,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 7,
                                    ),
                                    overlayShape:
                                        const RoundSliderOverlayShape(
                                      overlayRadius: 14,
                                    ),
                                  ),
                                  child: Slider(
                                    value: layer.opacity.clamp(0.0, 1.0).toDouble(),
                                    onChanged: controller.setLayerOpacity,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 40,
                                child: Text(
                                  '${(layer.opacity * 100).round()}%',
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontFamily: 'JetBrainsMono',
                                    fontSize: 12,
                                    color: AppColors.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Blend mode',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final blend in BlendType.values)
                                ChoiceChip(
                                  label: Text(blend.label),
                                  selected: layer.blend == blend,
                                  onSelected: (_) =>
                                      controller.setLayerBlend(blend),
                                  selectedColor: AppColors.wine,
                                  backgroundColor: AppColors.surfaceTop,
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    color: layer.blend == blend
                                        ? Colors.white
                                        : AppColors.text,
                                    fontWeight: layer.blend == blend
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                  side: BorderSide(
                                    color: layer.blend == blend
                                        ? AppColors.wine
                                        : AppColors.outline,
                                  ),
                                  showCheckmark: false,
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LayerTile extends StatelessWidget {
  const _LayerTile({
    required this.controller,
    required this.index,
    required this.selected,
  });

  final EditorController controller;
  final int index;
  final bool selected;

  Future<void> _onAction(BuildContext context, String value) async {
    if (value == 'rename') {
      final layer = controller.project.layers[index];
      final name = await showRenameDialog(
        context,
        title: 'Rename layer',
        initial: layer.name,
      );
      if (name == null) return;
      controller.selectLayer(index);
      controller.renameLayer(name);
    } else if (value == 'duplicate') {
      controller.duplicateLayer(index);
    } else if (value == 'delete') {
      controller.deleteLayer(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final layer = controller.project.layers[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? AppColors.wineDeep.withValues(alpha: 0.3)
            : AppColors.surfaceHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? AppColors.wine : AppColors.outline,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => controller.selectLayer(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: layer.visible ? 'Hide layer' : 'Show layer',
                  icon: Icon(
                    layer.visible
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    size: 20,
                    color: layer.visible ? AppColors.text : AppColors.muted,
                  ),
                  onPressed: () => controller.toggleLayerVisible(index),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: layer.locked ? 'Unlock layer' : 'Lock layer',
                  icon: Icon(
                    layer.locked
                        ? Icons.lock_rounded
                        : Icons.lock_open_rounded,
                    size: 19,
                    color: layer.locked ? AppColors.rose : AppColors.muted,
                  ),
                  onPressed: () => controller.toggleLayerLocked(index),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        layer.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w400,
                          color: layer.visible ? AppColors.text : AppColors.muted,
                        ),
                      ),
                      Text(
                        '${layer.blend.label} · ${(layer.opacity * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Layer actions',
                  padding: EdgeInsets.zero,
                  color: AppColors.surfaceTop,
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    size: 20,
                    color: AppColors.muted,
                  ),
                  onSelected: (value) => _onAction(context, value),
                  itemBuilder: (context) => const [
                    PopupMenuItem<String>(
                      value: 'rename',
                      height: 40,
                      child: Text('Rename'),
                    ),
                    PopupMenuItem<String>(
                      value: 'duplicate',
                      height: 40,
                      child: Text('Duplicate'),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      height: 40,
                      child: Text(
                        'Delete',
                        style: TextStyle(color: AppColors.wineBright),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
