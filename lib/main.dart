import 'dart:convert';
import 'package:flutter/cupertino.dart' show CupertinoButton, CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'screens/add_recipe_screen.dart';
import 'screens/convert_screen.dart';
import 'screens/recipe_detail_screen.dart';
import 'splash_screen.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'utils/file_download.dart';
import 'utils/folders.dart';
import 'widgets/folder_tile.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  runApp(const CookbookApp());
}

class CookbookApp extends StatelessWidget {
  const CookbookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cookbook',
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: child!,
      ),
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5EFE6),
        colorScheme: const ColorScheme.light(
          primary: Color(0xFFC0503A),
          surface: Color(0xFFF5EFE6),
        ),
        fontFamily: 'Georgia',
        // iPhone-style slide and swipe-back on every platform, web included.
        pageTransitionsTheme: PageTransitionsTheme(builders: {
          for (final p in TargetPlatform.values)
            p: const CupertinoPageTransitionsBuilder(),
        }),
      ),
      home: const SplashScreen(home: HomeScreen()),
    );
  }
}

// ─── Data Model ────────────────────────────────────────────────────────────────

class RecipeIngredient {
  final String qty;
  final String name;
  final bool checked;

  const RecipeIngredient({
    required this.qty,
    required this.name,
    this.checked = false,
  });

  Map<String, dynamic> toJson() =>
      {'qty': qty, 'name': name, 'checked': checked};

  factory RecipeIngredient.fromJson(Map<String, dynamic> j) => RecipeIngredient(
        qty: j['qty'] as String,
        name: j['name'] as String,
        checked: j['checked'] as bool? ?? false,
      );
}

class Recipe {
  final String title;
  final List<String> tags;
  final String category;
  final String source;
  final String sourceUrl;
  final String emoji;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;

  const Recipe({
    required this.title,
    required this.tags,
    this.category = '',
    required this.source,
    this.sourceUrl = '',
    this.emoji = '🍽️',
    this.ingredients = const [],
    this.steps = const [],
  });

  int get ingredientCount => ingredients.length;

  Map<String, dynamic> toJson() => {
        'title': title,
        'tags': tags,
        'category': category,
        'source': source,
        'sourceUrl': sourceUrl,
        'emoji': emoji,
        'ingredients': ingredients.map((i) => i.toJson()).toList(),
        'steps': steps,
      };

  factory Recipe.fromJson(Map<String, dynamic> j) => Recipe(
        title: j['title'] as String,
        tags: List<String>.from(j['tags'] as List),
        category: j['category'] as String? ?? '',
        source: j['source'] as String? ?? 'Manual',
        sourceUrl: j['sourceUrl'] as String? ?? '',
        emoji: j['emoji'] as String? ?? '🍽️',
        ingredients: j['ingredients'] != null
            ? (j['ingredients'] as List)
                .map((i) => RecipeIngredient.fromJson(i as Map<String, dynamic>))
                .toList()
            : [],
        steps: j['steps'] != null ? List<String>.from(j['steps'] as List) : [],
      );
}

// ─── Home Screen ───────────────────────────────────────────────────────────────

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {

  // ─── Backup / Restore ────────────────────────────────────────────

void _showBackupSheet() {
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFFFBF6EE),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: const Color(0xFFD4C9B8),
                borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 18),
        const Text('Backup & Restore',
            style: TextStyle(
                fontSize: 18,
                fontFamily: 'Georgia',
                fontWeight: FontWeight.bold,
                color: Color(0xFF1C1008))),
        const SizedBox(height: 6),
        Text('${_recipes.length} recipe${_recipes.length == 1 ? '' : 's'} in your cookbook',
            style: const TextStyle(
                fontSize: 12,
                fontFamily: 'Georgia',
                color: Color(0xFF9E8E7A))),
        const SizedBox(height: 20),
        GestureDetector(
          onTap: () {
            Navigator.pop(context);
            _exportRecipes();
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: const Color(0xFFC0503A),
                borderRadius: BorderRadius.circular(14)),
            child: const Row(children: [
              Icon(Icons.ios_share_rounded, color: Colors.white, size: 20),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Export Recipes',
                        style: TextStyle(
                            fontSize: 15,
                            fontFamily: 'Georgia',
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    SizedBox(height: 2),
                    Text('Save a backup file (email, Files, iCloud…)',
                        style: TextStyle(
                            fontSize: 11,
                            fontFamily: 'Georgia',
                            color: Colors.white70)),
                  ],
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: () {
            Navigator.pop(context);
            _importRecipes();
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: const Color(0xFFEDE5D8),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD4C9B8))),
            child: const Row(children: [
              Icon(Icons.file_download_outlined,
                  color: Color(0xFF4A3728), size: 20),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Import Recipes',
                        style: TextStyle(
                            fontSize: 15,
                            fontFamily: 'Georgia',
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1C1008))),
                    SizedBox(height: 2),
                    Text('Restore from a backup file',
                        style: TextStyle(
                            fontSize: 11,
                            fontFamily: 'Georgia',
                            color: Color(0xFF6B4F35))),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ]),
    ),
  );
}

Future<void> _exportRecipes() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey) ?? '[]';

    final stamp = DateTime.now()
        .toIso8601String()
        .split('.')
        .first
        .replaceAll(':', '-');
    final fileName = 'cookbook_backup_$stamp.json';

    if (kIsWeb) {
      // Browsers have no temp folder or share sheet, so download the file.
      downloadTextFile(fileName, raw);
      return;
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(raw);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json')],
      subject: 'Cookbook Backup',
      text:
          'My cookbook backup — ${_recipes.length} recipes (${DateTime.now().toString().split('.').first})',
    );
  } catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Export failed: $e',
            style: const TextStyle(fontFamily: 'Georgia')),
        backgroundColor: const Color(0xFFC0503A),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

Future<void> _importRecipes() async {
  try {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true, // browsers give bytes, not a file path
    );
    if (result == null) return;

    final picked = result.files.single;
    final String content;
    if (picked.bytes != null) {
      content = utf8.decode(picked.bytes!);
    } else if (picked.path != null) {
      content = await File(picked.path!).readAsString();
    } else {
      return;
    }

    // Validate
    late List<dynamic> imported;
    try {
      final decoded = jsonDecode(content);
      if (decoded is! List) throw 'Backup must be a JSON list';
      imported = decoded;
      // Try parsing to make sure structure is valid
      for (final r in imported) {
        Recipe.fromJson(r as Map<String, dynamic>);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Invalid backup file: $e',
              style: const TextStyle(fontFamily: 'Georgia')),
          backgroundColor: const Color(0xFFC0503A),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (!mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFBF6EE),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Import Backup',
            style: TextStyle(
                fontFamily: 'Georgia',
                fontWeight: FontWeight.bold,
                color: Color(0xFF1C1008))),
        content: Text(
            'Found ${imported.length} recipe${imported.length == 1 ? '' : 's'} in this backup.\n\n'
            'You currently have ${_recipes.length}.\n\n'
            'Merge keeps both. Replace deletes your current recipes.',
            style: const TextStyle(
                fontFamily: 'Georgia',
                fontSize: 14,
                color: Color(0xFF4A3728))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Cancel',
                style: TextStyle(
                    fontFamily: 'Georgia', color: Color(0xFF9E8E7A))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'merge'),
            child: const Text('Merge',
                style: TextStyle(
                    fontFamily: 'Georgia',
                    color: Color(0xFF4A7C59),
                    fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'replace'),
            child: const Text('Replace',
                style: TextStyle(
                    fontFamily: 'Georgia',
                    color: Color(0xFFC0503A),
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (choice == null) return;

    final prefs = await SharedPreferences.getInstance();
    String finalJson;

    if (choice == 'replace') {
      finalJson = jsonEncode(imported);
    } else {
      // merge: skip duplicates by title
      final existing = (jsonDecode(prefs.getString(_prefsKey) ?? '[]') as List)
          .cast<Map<String, dynamic>>();
      final titles = existing.map((r) => r['title']).toSet();
      final merged = [
        ...existing,
        ...imported
            .cast<Map<String, dynamic>>()
            .where((r) => !titles.contains(r['title'])),
      ];
      finalJson = jsonEncode(merged);
    }

    await prefs.setString(_prefsKey, finalJson);
    await _loadRecipes();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            choice == 'replace'
                ? 'Replaced with ${imported.length} recipes'
                : 'Imported successfully',
            style: const TextStyle(fontFamily: 'Georgia')),
        backgroundColor: const Color(0xFF4A7C59),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  } catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Import failed: $e',
            style: const TextStyle(fontFamily: 'Georgia')),
        backgroundColor: const Color(0xFFC0503A),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

  int _currentTab = 0;
  String _selectedTag = ''; // '' = folder grid, 'All' or a folder name
  final _searchCtrl = TextEditingController();
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;
  List<Recipe> _recipes = [];
  List<String> _allTags = ['All'];
  bool _loaded = false;

  static const _prefsKey = 'recipes_v1';

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _loadRecipes();
  }

  Future<void> _loadRecipes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw != null) {
      final list = jsonDecode(raw) as List;
      _recipes =
          list.map((e) => Recipe.fromJson(e as Map<String, dynamic>)).toList();
    }
    _allTags = ['All', ...await syncFolders(_recipes.map((r) => r.category))];
    if (!mounted) return;
    // If the open folder disappeared, go back to the folder grid
    if (_selectedTag.isNotEmpty && !_allTags.contains(_selectedTag)) {
      _selectedTag = '';
    }
    setState(() => _loaded = true);
    _fadeCtrl.forward();
  }

  Future<void> _saveRecipes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _prefsKey, jsonEncode(_recipes.map((r) => r.toJson()).toList()));
  }

  // ─── Folders ─────────────────────────────────────────────────────

  List<String> get _folders => _allTags.sublist(1);

  Future<String?> _createFolder() async {
    final name = await askFolderName(context);
    if (name == null) return null;
    final folders = await syncFolders([name]);
    if (!mounted) return null;
    setState(() => _allTags = ['All', ...folders]);
    return name;
  }

  /// Moves every recipe in [from] to [to] ('' means no folder).
  void _retag(String from, String to) {
    _recipes = _recipes
        .map((r) => r.category == from
            ? Recipe.fromJson({...r.toJson(), 'category': to})
            : r)
        .toList();
  }

  Future<void> _folderOptions(String folder) async {
    HapticFeedback.mediumImpact();
    const delete = 'Delete folder (keeps recipes)';
    final action = await pickAction(context, folder, ['Rename', delete],
        destructive: delete);
    if (action == null || !mounted) return;
    var newName = '';
    if (action == 'Rename') {
      final name = await askFolderName(context, initial: folder);
      if (name == null || !mounted) return;
      newName = name;
    }
    final folders = {..._folders}..remove(folder);
    if (newName.isNotEmpty) folders.add(newName);
    setState(() {
      _retag(folder, newName);
      _allTags = ['All', ...folders.toList()..sort()];
      if (_selectedTag == folder) {
        _selectedTag = newName;
      }
    });
    await saveFolders(_folders);
    await _saveRecipes();
  }

  Future<void> _moveRecipe(Recipe recipe) async {
    const none = 'No folder', create = 'New folder…';
    var target = await pickAction(context, 'Move "${recipe.title}" to',
        [..._folders, none, create]);
    if (target == null || !mounted) return;
    if (target == create) target = await _createFolder();
    if (target == null) return;
    final i = _recipes.indexOf(recipe);
    if (i < 0) return;
    setState(() => _recipes[i] = Recipe.fromJson(
        {...recipe.toJson(), 'category': target == none ? '' : target}));
    await _saveRecipes();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Recipe> get _filtered {
    final q = _searchCtrl.text.toLowerCase();
    return _recipes.where((r) {
      final matchFilter = _selectedTag.isEmpty ||
          _selectedTag == 'All' ||
          r.category == _selectedTag;
      final matchSearch = q.isEmpty ||
          r.title.toLowerCase().contains(q) ||
          r.category.toLowerCase().contains(q) ||
          r.tags.any((t) => t.toLowerCase().contains(q));
      return matchFilter && matchSearch;
    }).toList();
  }

  void _openRecipe(Recipe recipe) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('recipes_v1');
    Recipe fresh = recipe;
    if (raw != null) {
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      final found = list.firstWhere(
          (r) => r['title'] == recipe.title,
          orElse: () => <String, dynamic>{});
      if (found.isNotEmpty) {
        fresh = Recipe.fromJson(found);
      }
    }

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RecipeDetailScreen(
          title: fresh.title,
          ingredients: fresh.ingredients
              .map((i) =>
                  Ingredient(qty: i.qty, name: i.name, checked: i.checked))
              .toList(),
          steps: fresh.steps,
          category: fresh.category,
          fromExtraction: false,
        ),
      ),
    ).then((_) => _loadRecipes());
  }

  void _confirmDelete(Recipe recipe) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFFFBF6EE),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Recipe?',
            style: TextStyle(
                fontFamily: 'Georgia',
                fontWeight: FontWeight.bold,
                color: Color(0xFF1C1008))),
        content: Text('Are you sure you want to delete "${recipe.title}"?',
            style: const TextStyle(
                fontFamily: 'Georgia',
                fontSize: 14,
                color: Color(0xFF4A3728))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel',
                style: TextStyle(
                    fontFamily: 'Georgia', color: Color(0xFF9E8E7A))),
          ),
          GestureDetector(
            onTap: () async {
              final removed = recipe;
              setState(() {
                _recipes.remove(recipe);
              });
              await _saveRecipes();
              if (!mounted) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${removed.title} deleted',
                      style: const TextStyle(fontFamily: 'Georgia')),
                  backgroundColor: const Color(0xFF1C1008),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  action: SnackBarAction(
                    label: 'Undo',
                    textColor: const Color(0xFFC0503A),
                    onPressed: () async {
                      setState(() {
                        _recipes.add(removed);
                      });
                      await _saveRecipes();
                    },
                  ),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                  color: const Color(0xFFC0503A),
                  borderRadius: BorderRadius.circular(12)),
              child: const Text('Delete',
                  style: TextStyle(
                      fontFamily: 'Georgia',
                      color: Colors.white,
                      fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ));

    if (!_loaded) {
      return const Scaffold(
        backgroundColor: Color(0xFFF5EFE6),
        body: Center(
            child: CircularProgressIndicator(color: Color(0xFFC0503A))),
      );
    }

    final searching = _searchCtrl.text.isNotEmpty;
    final showGrid = _selectedTag.isEmpty && !searching;

    return PopScope(
      // The phone's back button closes the open folder first
      canPop: _selectedTag.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _selectedTag = '');
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF5EFE6),
        body: FadeTransition(
          opacity: _fadeAnim,
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                _buildSearchBar(),
                if (_selectedTag.isNotEmpty) _buildFolderBar(),
                const SizedBox(height: 4),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: KeyedSubtree(
                      key: ValueKey('$_selectedTag|$showGrid'),
                      child:
                          showGrid ? _buildFolderGrid() : _buildRecipeList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  Widget _buildHeader() {
  return Padding(
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('YOUR',
                  style: TextStyle(
                      fontSize: 11,
                      fontFamily: 'Georgia',
                      letterSpacing: 2.5,
                      color: const Color(0xFFC0503A).withOpacity(0.8),
                      fontWeight: FontWeight.w400)),
              const SizedBox(height: 2),
              const Text('Cookbook',
                  style: TextStyle(
                      fontSize: 42,
                      fontFamily: 'Georgia',
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1C1008),
                      height: 1.0,
                      letterSpacing: -1)),
              const SizedBox(height: 18),
            ],
          ),
        ),
        GestureDetector(
          onTap: _showBackupSheet,
          child: Container(
            width: 42,
            height: 42,
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEDE5D8),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.cloud_sync_outlined,
                size: 20, color: Color(0xFF4A3728)),
          ),
        ),
      ],
    ),
  );
}

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: const Color(0xFFEDE5D8),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFD4C9B8), width: 1),
        ),
        child: Row(children: [
          const SizedBox(width: 16),
          const Icon(Icons.search_rounded, color: Color(0xFF9E8E7A), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                  fontSize: 15,
                  color: Color(0xFF2C1F0E),
                  fontFamily: 'Georgia'),
              decoration: const InputDecoration(
                hintText: 'Search recipes...',
                hintStyle: TextStyle(
                    color: Color(0xFF9E8E7A),
                    fontSize: 15,
                    fontFamily: 'Georgia'),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          if (_searchCtrl.text.isNotEmpty)
            GestureDetector(
              onTap: () => setState(() => _searchCtrl.clear()),
              child: const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Icon(Icons.close_rounded,
                    color: Color(0xFF9E8E7A), size: 18),
              ),
            ),
        ]),
      ),
    );
  }

  /// Back button and name of the open folder.
  Widget _buildFolderBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 20, 0),
      child: Row(children: [
        IconButton(
          onPressed: () => setState(() => _selectedTag = ''),
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 18, color: Color(0xFFC0503A)),
        ),
        Expanded(
          child: Text(_selectedTag == 'All' ? 'All recipes' : _selectedTag,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 20,
                  fontFamily: 'Georgia',
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1C1008))),
        ),
      ]),
    );
  }

  Widget _buildFolderGrid() {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 14, 20, 12),
          sliver: SliverToBoxAdapter(
            child: Row(children: [
              Expanded(
                child: Text(
                    '${_folders.length} folder${_folders.length == 1 ? '' : 's'}',
                    style: const TextStyle(
                        fontSize: 14,
                        fontFamily: 'Georgia',
                        color: Color(0xFF6B4F35))),
              ),
              IconButton(
                onPressed: _createFolder,
                tooltip: 'New folder',
                style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFEDE5D8)),
                icon: const Icon(Icons.add_rounded, color: Color(0xFF4A3728)),
              ),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisSpacing: 22,
              crossAxisSpacing: 18,
              childAspectRatio: 1.12,
            ),
            delegate: SliverChildListDelegate([
              FolderTile(
                name: 'All recipes',
                color: const Color(0xFFD9735F),
                count: _recipes.length,
                emojis: _recipes.reversed.map((r) => r.emoji).take(3).toList(),
                onTap: () => setState(() => _selectedTag = 'All'),
              ),
              for (final folder in _folders) _folderTile(folder),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _folderTile(String folder) {
    final inside = _recipes.where((r) => r.category == folder).toList();
    return FolderTile(
      key: ValueKey(folder),
      name: folder,
      color: folderColor(folder),
      count: inside.length,
      emojis: inside.reversed.map((r) => r.emoji).take(3).toList(),
      onTap: () => setState(() => _selectedTag = folder),
      onOptions: () => _folderOptions(folder),
    );
  }

  Widget _buildRecipeList() {
    final recipes = _filtered;
        if (recipes.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('🍽️', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            Text(
              _recipes.isEmpty
                  ? 'No recipes yet\nTap + to add your first one!'
                  : _searchCtrl.text.isEmpty
                      ? 'This folder is empty\nHold a recipe in All recipes to move it here'
                      : 'No recipes found',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 16,
                  fontFamily: 'Georgia',
                  color: Color(0xFF9E8E7A),
                  height: 1.6),
            ),
          ]),
        ),
      );
    }
    return ListView.separated(
      physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics()),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      itemCount: recipes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, i) => _RecipeCard(
        key: ValueKey(recipes[i].title),
        onMove: () => _moveRecipe(recipes[i]),
        recipe: recipes[i],
        index: i,
        onTap: () => _openRecipe(recipes[i]),
        onDelete: () => _confirmDelete(recipes[i]),
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF5EFE6),
        border: Border(top: BorderSide(color: Color(0xFFD4C9B8), width: 1)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 4),
        child: SizedBox(
          height: 72,
          child: Row(children: [
            _NavItem(
              icon: Icons.menu_book_rounded,
              label: 'Recipes',
              active: _currentTab == 0,
              onTap: () => setState(() {
                _currentTab = 0;
                _selectedTag = '';
                _searchCtrl.clear();
              }),
            ),
            _NavAddButton(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AddRecipeScreen()),
                );
                _loadRecipes();
              },
            ),
            _NavItem(
              icon: Icons.swap_horiz_rounded,
              label: 'Convert',
              active: _currentTab == 2,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ConvertScreen()),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ─── Recipe Card ───────────────────────────────────────────────────────────────

class _RecipeCard extends StatefulWidget {
  final Recipe recipe;
  final int index;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  final VoidCallback onMove;

  const _RecipeCard({
    super.key,
    required this.onMove,
    required this.recipe,
    required this.index,
    required this.onTap,
    required this.onDelete,
  });

  @override
  State<_RecipeCard> createState() => _RecipeCardState();
}

class _RecipeCardState extends State<_RecipeCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _slideCtrl;
  late Animation<Offset> _slideAnim;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _slideCtrl = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 250 + widget.index.clamp(0, 6) * 40));
    _slideAnim =
        Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
            CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOut));
    _fadeAnim = CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOut);
    _slideCtrl.forward();
  }

  @override
  void dispose() {
    _slideCtrl.dispose();
    super.dispose();
  }

  Color get _sourceColor => switch (widget.recipe.source) {
        'YouTube' => const Color(0xFFCC0000),
        'Instagram' => const Color(0xFFC13584),
        'Screenshot' => const Color(0xFF4A7C59),
        _ => const Color(0xFF9E8E7A),
      };

  IconData get _sourceIcon => switch (widget.recipe.source) {
        'YouTube' => Icons.play_circle_outline_rounded,
        'Instagram' => Icons.camera_alt_outlined,
        'Screenshot' => Icons.photo_outlined,
        _ => Icons.edit_outlined,
      };

  Future<void> _openSource() async {
    final url = widget.recipe.sourceUrl;
    if (url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched =
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't open the link")),
      );
    }
  }

  void _showOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFFBF6EE),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: const Color(0xFFD4C9B8),
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          Text(widget.recipe.title,
              style: const TextStyle(
                  fontSize: 16,
                  fontFamily: 'Georgia',
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1C1008))),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () {
              Navigator.pop(context);
              widget.onTap();
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: const Color(0xFFEDE5D8),
                  borderRadius: BorderRadius.circular(14)),
              child: const Row(children: [
                Icon(Icons.visibility_outlined,
                    color: Color(0xFF4A3728), size: 20),
                SizedBox(width: 14),
                Text('View Recipe',
                    style: TextStyle(
                        fontSize: 15,
                        fontFamily: 'Georgia',
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1C1008))),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          CupertinoButton(
            onPressed: () {
              Navigator.pop(context);
              widget.onMove();
            },
            child: const Text('Move to folder',
                style: TextStyle(
                    fontFamily: 'Georgia',
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFC0503A))),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () {
              Navigator.pop(context);
              widget.onDelete();
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: const Color(0xFFFFF0EE),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFFCCBB))),
              child: const Row(children: [
                Icon(Icons.delete_outline_rounded,
                    color: Color(0xFFC0503A), size: 20),
                SizedBox(width: 14),
                Text('Delete Recipe',
                    style: TextStyle(
                        fontSize: 15,
                        fontFamily: 'Georgia',
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFC0503A))),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: GestureDetector(
          onTap: widget.onTap,
          onLongPress: _showOptions,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFFBF6EE),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD4C9B8), width: 1),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(widget.recipe.emoji,
                        style: const TextStyle(fontSize: 28)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.recipe.title,
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontFamily: 'Georgia',
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1C1008),
                                  height: 1.2)),
                          if (widget.recipe.category.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(widget.recipe.category,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontFamily: 'Georgia',
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFFC0503A))),
                          ],
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: _showOptions,
                      child: const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Icon(Icons.more_vert_rounded,
                            color: Color(0xFF9E8E7A), size: 20),
                      ),
                    ),
                  ]),
                  if (widget.recipe.tags.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: widget.recipe.tags
                          .map((tag) => Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                    color: const Color(0xFFF0E6D3),
                                    borderRadius: BorderRadius.circular(20)),
                                child: Text(tag,
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontFamily: 'Georgia',
                                        color: Color(0xFF6B4F35),
                                        fontWeight: FontWeight.w500)),
                              ))
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(children: [
                    const Icon(Icons.egg_alt_outlined,
                        size: 14, color: Color(0xFF9E8E7A)),
                    const SizedBox(width: 4),
                    Text('${widget.recipe.ingredientCount} ingredients',
                        style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'Georgia',
                            color: Color(0xFF9E8E7A))),
                    const Spacer(),
                    GestureDetector(
                      onTap: widget.recipe.sourceUrl.isNotEmpty
                          ? _openSource
                          : null,
                      behavior: HitTestBehavior.opaque,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_sourceIcon, size: 14, color: _sourceColor),
                          const SizedBox(width: 4),
                          Text(widget.recipe.source,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontFamily: 'Georgia',
                                  color: _sourceColor,
                                  fontWeight: FontWeight.w500,
                                  decoration:
                                      widget.recipe.sourceUrl.isNotEmpty
                                          ? TextDecoration.underline
                                          : TextDecoration.none)),
                        ],
                      ),
                    ),
                  ]),
                ]),
          ),
        ),
      ),
    );
  }
}

// ─── Nav ───────────────────────────────────────────────────────────────────────

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _NavItem(
      {required this.icon,
      required this.label,
      required this.active,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: active
                    ? const Color(0xFFC0503A).withOpacity(0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon,
                  size: 22,
                  color: active
                      ? const Color(0xFFC0503A)
                      : const Color(0xFF9E8E7A)),
            ),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    fontFamily: 'Georgia',
                    fontWeight: FontWeight.w500,
                    color: active
                        ? const Color(0xFFC0503A)
                        : const Color(0xFF9E8E7A))),
          ],
        ),
      ),
    );
  }
}

class _NavAddButton extends StatelessWidget {
  final VoidCallback onTap;
  const _NavAddButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFD4604A), Color(0xFFC0503A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFFC0503A).withOpacity(0.45),
                      blurRadius: 14,
                      offset: const Offset(0, 4)),
                  BoxShadow(
                      color: const Color(0xFFC0503A).withOpacity(0.2),
                      blurRadius: 6,
                      offset: const Offset(0, 1)),
                ],
              ),
              child: const Icon(Icons.add_rounded,
                  color: Colors.white, size: 24),
            ),
            const SizedBox(height: 2),
            const Text('Add',
                style: TextStyle(
                    fontSize: 11,
                    fontFamily: 'Georgia',
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF9E8E7A))),
          ],
        ),
      ),
    );
  }
}