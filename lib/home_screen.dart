import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'core/color_utils.dart';
import 'engine/exporter.dart';
import 'models/sprite_project.dart';
import 'services/library_controller.dart';
import 'services/platform_bridge.dart';
import 'theme.dart';
import 'widgets/dialogs.dart';
import 'widgets/new_project_dialog.dart';
import 'widgets/orbital_aura.dart';
import 'editor_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.library});

  final LibraryController library;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    widget.library.load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<int> get _defaultPalette =>
      palettePresets.first.colors.map((c) => c.toARGB32()).toList();

  List<SpriteProject> _visibleProjects(List<SpriteProject> all) {
    final q = _query.trim().toLowerCase();
    return all.where((p) {
      if (_filter == 'favorites' && !p.favorite) return false;
      if (_filter != 'all' && _filter != 'favorites' && p.category != _filter) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay = '${p.name} ${p.category} ${SpriteCategory.label(p.category)}'
            .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList(growable: false);
  }

  Future<void> _openProject(SpriteProject project) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorScreen(
          library: widget.library,
          project: project,
        ),
      ),
    );
  }

  Future<void> _newProject() async {
    final spec = await showNewProjectDialog(context);
    if (spec == null || !mounted) return;
    final project = widget.library.createProject(
      name: spec.name,
      width: spec.width,
      height: spec.height,
      category: spec.category,
      palette: spec.palette.colors.map((c) => c.toARGB32()).toList(),
    );
    await _openProject(project);
  }

  void _quickCreate(int size) {
    final project = widget.library.createProject(
      name: 'Untitled',
      width: size,
      height: size,
      category: 'other',
      palette: _defaultPalette,
    );
    _openProject(project);
  }

  Future<void> _shareProject(SpriteProject project) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final png = Exporter.framePng(project, 0);
      final fileName = '${Exporter.slugify(project.name)}.png';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(png, mimeType: 'image/png', name: fileName),
          ],
          fileNameOverrides: [fileName],
          text: '${project.name} — made with Sprite Forge',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the share sheet.')),
      );
    }
  }

  Future<void> _saveProjectToGallery(SpriteProject project) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final png = Exporter.framePng(project, 0);
      final fileName = '${Exporter.slugify(project.name)}.png';
      final uri = await PlatformBridge.saveToGallery(png, fileName);
      if (!mounted) return;
      if (uri == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Saving to the gallery is available in the Android app.'),
          ),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Saved to Pictures/SpriteForge as $fileName'),
          ),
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

  Future<void> _handleCardAction(SpriteProject project, String action) async {
    final library = widget.library;
    if (action == 'open') {
      await _openProject(project);
    } else if (action == 'rename') {
      final name = await showRenameDialog(
        context,
        title: 'Rename sprite',
        initial: project.name,
      );
      if (name != null) library.rename(project.id, name);
    } else if (action == 'duplicate') {
      final copy = library.duplicate(project.id);
      if (copy != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Duplicated as "${copy.name}".')),
        );
      }
    } else if (action == 'share') {
      await _shareProject(project);
    } else if (action == 'gallery') {
      await _saveProjectToGallery(project);
    } else if (action == 'delete') {
      final ok = await showConfirmDialog(
        context,
        title: 'Delete sprite?',
        message:
            '"${project.name}" and all of its layers and frames will be removed from this device.',
      );
      if (ok) await library.delete(project.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newProject,
        backgroundColor: AppColors.wine,
        foregroundColor: Colors.white,
        elevation: 2,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'New sprite',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: widget.library,
          builder: (context, _) {
            final all = widget.library.projects;
            final visible = _visibleProjects(all);
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _header(all.length)),
                SliverToBoxAdapter(child: _filters()),
                if (widget.library.loading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(color: AppColors.wine),
                    ),
                  )
                else if (visible.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyState(
                      libraryEmpty: all.isEmpty,
                      onCreate: _newProject,
                      onClear: () {
                        _searchCtrl.clear();
                        setState(() {
                          _query = '';
                          _filter = 'all';
                        });
                      },
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 112),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        mainAxisExtent: 202,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final project = visible[index];
                          return _ProjectCard(
                            project: project,
                            thumb: widget.library.thumbById(project.id),
                            onOpen: () => _openProject(project),
                            onFavorite: () =>
                                widget.library.toggleFavorite(project.id),
                            onMenu: (action) =>
                                _handleCardAction(project, action),
                          );
                        },
                        childCount: visible.length,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const OrbitalAura(size: 68),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sprite Forge',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: AppColors.text,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      count == 0
                          ? 'Pixel studio · layers, frames, spritesheets'
                          : '$count ${count == 1 ? 'sprite' : 'sprites'} in your library',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchCtrl,
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 14, color: AppColors.text),
            decoration: InputDecoration(
              hintText: 'Search sprites',
              hintStyle: const TextStyle(color: AppColors.muted),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.muted,
                size: 20,
              ),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.muted,
                      ),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
              filled: true,
              fillColor: AppColors.surface,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.outline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.outline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.wine, width: 1.4),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'QUICK START',
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final size in const [16, 32, 64, 128])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _QuickChip(
                      label: '$size × $size',
                      onTap: () => _quickCreate(size),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters() {
    final items = <List<String>>[
      ['all', 'All'],
      ['favorites', 'Favorites'],
      for (final category in SpriteCategory.all)
        [category, SpriteCategory.label(category)],
    ];
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        itemCount: items.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final key = items[index][0];
          final label = items[index][1];
          final selected = _filter == key;
          return Material(
            color: selected ? AppColors.wine : AppColors.surface,
            shape: StadiumBorder(
              side: BorderSide(
                color: selected ? AppColors.wine : AppColors.outline,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() => _filter = key),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13),
                child: Center(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? Colors.white : AppColors.muted,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: const StadiumBorder(side: BorderSide(color: AppColors.outline)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.rose,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.thumb,
    required this.onOpen,
    required this.onFavorite,
    required this.onMenu,
  });

  final SpriteProject project;
  final Uint8List? thumb;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;
  final ValueChanged<String> onMenu;

  void _showActions(BuildContext context) {
    showModalBottomSheet<String>(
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
                project.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_rounded),
              title: const Text('Rename'),
              onTap: () => Navigator.of(sheetContext).pop('rename'),
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Duplicate'),
              onTap: () => Navigator.of(sheetContext).pop('duplicate'),
            ),
            ListTile(
              leading: const Icon(Icons.share_rounded),
              title: const Text('Share PNG'),
              onTap: () => Navigator.of(sheetContext).pop('share'),
            ),
            ListTile(
              leading: const Icon(Icons.save_alt_rounded),
              title: const Text('Save to gallery'),
              onTap: () => Navigator.of(sheetContext).pop('gallery'),
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.wineBright,
              ),
              title: const Text(
                'Delete',
                style: TextStyle(color: AppColors.wineBright),
              ),
              onTap: () => Navigator.of(sheetContext).pop('delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ).then((action) {
      if (action != null) onMenu(action);
    });
  }

  @override
  Widget build(BuildContext context) {
    final frames = project.frameIds.length;
    final meta = '${SpriteCategory.label(project.category)} · ${project.width}×${project.height}'
        '${frames > 1 ? ' · ${frames}f' : ''}';
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        onLongPress: () => _showActions(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Thumb(project: project, thumb: thumb),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onFavorite,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            project.favorite
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 17,
                            color: project.favorite
                                ? AppColors.wineBright
                                : AppColors.text.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          project.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Sprite actions',
                    padding: EdgeInsets.zero,
                    color: AppColors.surfaceTop,
                    icon: const Icon(
                      Icons.more_vert_rounded,
                      size: 20,
                      color: AppColors.muted,
                    ),
                    onSelected: onMenu,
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
                        value: 'share',
                        height: 40,
                        child: Text('Share PNG'),
                      ),
                      PopupMenuItem<String>(
                        value: 'gallery',
                        height: 40,
                        child: Text('Save to gallery'),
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
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.project, required this.thumb});

  final SpriteProject project;
  final Uint8List? thumb;

  @override
  Widget build(BuildContext context) {
    final image = thumb;
    return DecoratedBox(
      decoration: const BoxDecoration(color: Color(0xFF101016)),
      child: image == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.grid_view_rounded,
                    size: 24,
                    color: AppColors.muted.withValues(alpha: 0.6),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${project.width} × ${project.height}',
                    style: const TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            )
          : Padding(
              padding: const EdgeInsets.all(10),
              child: Image.memory(
                image,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.none,
                gaplessPlayback: true,
                isAntiAlias: false,
              ),
            ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.libraryEmpty,
    required this.onCreate,
    required this.onClear,
  });

  final bool libraryEmpty;
  final VoidCallback onCreate;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 8, 32, 96),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            OrbitalAura(size: 168, intensity: libraryEmpty ? 1.0 : 0.6),
            const SizedBox(height: 14),
            Text(
              libraryEmpty ? 'Your canvas is waiting' : 'Nothing matches',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              libraryEmpty
                  ? 'Create your first sprite — sketch a character, item or tile frame by frame.'
                  : 'Try another filter or search term.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 18),
            if (libraryEmpty)
              FilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text(
                  'New sprite',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                label: const Text('Clear filters'),
              ),
          ],
        ),
      ),
    );
  }
}
