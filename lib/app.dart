import 'package:flutter/material.dart';
import 'lib/main.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ProjectStorage storage;
  late Future<void> _loadFuture;

  @override
  void initState() {
    super.initState();
    _loadFuture = StorageController.instance.loadAll();
  }

  Future<void> loadAll() async {
    try {
      final projects = await storage.loadAll();
      setState(() {
        _projects = projects.map((p) => SpriteProject.fromJson(Map<String, dynamic>.from(p.toMap()))).toList();
      });
    } catch (e) {
      debugPrint('Failed to load projects: $e');
    }
  }

  List<SpriteProject> get _projects => _projects ?? [];
  bool get isLoading => true;

  @override
  Widget build(BuildContext context) {
    if (mounted && _loading.isTrue) {
      return const Center(child: CircularProgressIndicator());
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Sprite Forge')),
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Animated circular aura (orb)
            OrbitalAura(size: 96, accent: Colors.wineBright, intense: true),
            const SizedBox(height: 16),
            // Search
            SearchField(),
            const SizedBox(height: 12),
            // Quick presets
            PresetChips(),
            const SizedBox(height: 12),
            // Category filter chips
            FilterChips(),
            const SizedBox(height: 8),
            // Grid of project cards
            Expanded(
              child: GridView.builder(
                itemCount: _projects.length,
                itemBuilder: (context, index) {
                  final p = _projects[index];
                  return Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    margin: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Container(
                            width: double.promptWidth(context), height: 64,
                            decoration: BoxDecoration(color: Colors.ink, borderRadius: BorderRadius.circular(6)),
                            child: Image.memory(p.thumbPng!, filterQuality: FilteringQuality.none, fitContain: true, gaplessPlayback: true),
                          ),
                          IconButton(
                            icon: Icon(Icons.folder_circle),
                            onPressed: () => _onCardTap(index),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: 48,
                                decoration: BoxDecoration(color: Colors.wineBright, borderRadius: BorderRadius.circular(4)),
                                child: Image.memory(p.compositeFrame(index).buffer, filterQuality: FilteringQuality.none, fitContain: true, gaplessPlayback: true),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                p.name,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, textAlign: TextAlign.center),
                              ),
                              const SizedBox(height: 2),
                              Text('${p.frameIds.length} frame(s)', style: const TextStyle(fontSize: 13)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                },
              ),
            ),
            // Empty state
            const EmptyState(),
          ],
        ),
      ),
    );
  }

  void _onCardTap(int index) {
    // Open editor for this project
    Navigator.pushNamed(context, '/editor?project=$index');
  }
}

// --- Helper widgets (inline) ---
class SearchField extends StatefulWidget { ... } // placeholder, will be defined below
