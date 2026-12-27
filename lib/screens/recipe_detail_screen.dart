import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/folders.dart';

class Ingredient {
  String qty;
  String name;
  bool checked;

  Ingredient({required this.qty, required this.name, this.checked = false});
}

class RecipeDetailScreen extends StatefulWidget {
  final String title;
  final List<Ingredient> ingredients;
  final List<String> steps;
  final File? image;
  final bool fromExtraction;
  final String category;

  const RecipeDetailScreen({
    super.key,
    required this.title,
    required this.ingredients,
    required this.steps,
    this.image,
    this.fromExtraction = false,
    this.category = '',
  });

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  int _activeStep = -1;
  late List<Ingredient> _ingredients;
  late List<String> _steps;
  late String _title;
  late String _storageTitle;
  late String _category;
  List<String> _existingCategories = [];
  bool _editingIngredients = false;
  bool _editingSteps = false;

  List<TextEditingController> _qtyCtrl = [];
  List<TextEditingController> _nameCtrl = [];
  List<TextEditingController> _stepCtrl = [];

  @override
  void initState() {
    super.initState();
    _title = widget.title;
    _storageTitle = widget.title;
    _category = widget.category;
    _ingredients = widget.ingredients
        .map((i) => Ingredient(qty: i.qty, name: i.name, checked: i.checked))
        .toList();
    _steps = List.from(widget.steps);
    _refreshExistingCategories();
  }

  @override
  void dispose() {
    for (final c in _qtyCtrl) c.dispose();
    for (final c in _nameCtrl) c.dispose();
    for (final c in _stepCtrl) c.dispose();
    super.dispose();
  }

  Future<void> _refreshExistingCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('recipes_v1');
    final list =
        (jsonDecode(raw ?? '[]') as List).cast<Map<String, dynamic>>();
    final s = <String>{};
    for (final r in list) {
      final c = (r['category'] as String?) ?? '';
      if (c.isNotEmpty) s.add(c);
    }
    final folders = await syncFolders(s);
    if (mounted) setState(() => _existingCategories = folders);
  }

  /// Saves edits back to SharedPreferences. Looks up by storage title.
  Future<void> _persistChanges() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('recipes_v1');
    if (raw == null) return;
    final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();

    final idx = list.indexWhere((r) => r['title'] == _storageTitle);
    if (idx < 0) return;

    list[idx] = {
      ...list[idx],
      'title': _title,
      'category': _category,
      'ingredients': _ingredients
          .map((i) => {'qty': i.qty, 'name': i.name, 'checked': i.checked})
          .toList(),
      'steps': _steps,
    };

    await prefs.setString('recipes_v1', jsonEncode(list));
    _storageTitle = _title;
    await _refreshExistingCategories();
  }

  int get _checkedCount => _ingredients.where((i) => i.checked).length;

  // ── Title edit ────────────────────────────────────────────────────

  void _editTitle() {
    final ctrl = TextEditingController(text: _title);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFBF6EE),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Rename Recipe',
            style: TextStyle(
                fontFamily: 'Georgia',
                fontWeight: FontWeight.bold,
                color: Color(0xFF1C1008))),
        content: Container(
          decoration: BoxDecoration(
              color: const Color(0xFFEDE5D8),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD4C9B8))),
          child: TextField(
            controller: ctrl,
            autofocus: true,
            style: const TextStyle(
                fontSize: 15,
                fontFamily: 'Georgia',
                color: Color(0xFF2C1F0E)),
            decoration: const InputDecoration(
              hintText: 'Recipe name...',
              hintStyle: TextStyle(color: Color(0xFF9E8E7A)),
              border: InputBorder.none,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel',
                style: TextStyle(
                    fontFamily: 'Georgia', color: Color(0xFF9E8E7A))),
          ),
          GestureDetector(
            onTap: () {
              final newTitle = ctrl.text.trim();
              Navigator.pop(ctx);
              if (newTitle.isEmpty || newTitle == _title) return;
              setState(() => _title = newTitle);
              _persistChanges();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                  color: const Color(0xFFC0503A),
                  borderRadius: BorderRadius.circular(12)),
              child: const Text('Save',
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

  // ── Category edit ────────────────────────────────────────────────

  void _editCategory() async {
    await _refreshExistingCategories();
    if (!mounted) return;
    final ctrl = TextEditingController(text: _category);
    String temp = _category;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFBF6EE),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              24, 20, 24, MediaQuery.of(ctx).viewInsets.bottom + 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: const Color(0xFFD4C9B8),
                        borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 20),
              const Text('Choose folder',
                  style: TextStyle(
                      fontSize: 20,
                      fontFamily: 'Georgia',
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1C1008))),
              const SizedBox(height: 16),
              if (_existingCategories.isNotEmpty) ...[
                const Text('Your folders',
                    style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.5,
                        color: Color(0xFF9E8E7A))),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _categoryChip('None', temp.isEmpty, () {
                      setSheet(() {
                        temp = '';
                        ctrl.clear();
                      });
                    }),
                    ..._existingCategories.map((c) =>
                        _categoryChip(c, temp == c, () {
                          setSheet(() {
                            temp = c;
                            ctrl.text = c;
                          });
                        })),
                  ],
                ),
                const SizedBox(height: 18),
              ],
              const Text('Or type a new one',
                  style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.5,
                      color: Color(0xFF9E8E7A))),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                    color: const Color(0xFFEDE5D8),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFD4C9B8))),
                child: TextField(
                  controller: ctrl,
                  onChanged: (v) => setSheet(() => temp = v.trim()),
                  style: const TextStyle(
                      fontSize: 15,
                      fontFamily: 'Georgia',
                      color: Color(0xFF2C1F0E)),
                  decoration: const InputDecoration(
                      hintText: 'e.g. Indian, Italian, Dessert...',
                      hintStyle: TextStyle(color: Color(0xFF9E8E7A)),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14)),
                ),
              ),
              const SizedBox(height: 22),
              GestureDetector(
                onTap: () async {
                  Navigator.pop(ctx);
                  setState(() => _category = temp.trim());
                  await _persistChanges();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          _category.isEmpty
                              ? 'Removed from folder'
                              : 'Saved to "$_category"',
                          style: const TextStyle(fontFamily: 'Georgia')),
                      backgroundColor: const Color(0xFF4A7C59),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                },
                child: Container(
                  width: double.infinity,
                  height: 52,
                  decoration: BoxDecoration(
                      color: const Color(0xFFC0503A),
                      borderRadius: BorderRadius.circular(16)),
                  alignment: Alignment.center,
                  child: const Text('Save folder',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontFamily: 'Georgia',
                          fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
            color:
                selected ? const Color(0xFFC0503A) : const Color(0xFFEDE5D8),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: selected
                    ? const Color(0xFFC0503A)
                    : const Color(0xFFD4C9B8))),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                fontFamily: 'Georgia',
                fontWeight: FontWeight.w500,
                color: selected ? Colors.white : const Color(0xFF4A3728))),
      ),
    );
  }

  // ── Ingredient edits ──────────────────────────────────────────────

  void _startEditIngredients() {
    _qtyCtrl =
        _ingredients.map((i) => TextEditingController(text: i.qty)).toList();
    _nameCtrl =
        _ingredients.map((i) => TextEditingController(text: i.name)).toList();
    setState(() => _editingIngredients = true);
  }

  void _saveIngredientEdits() {
    for (int i = 0; i < _ingredients.length; i++) {
      _ingredients[i].qty = _qtyCtrl[i].text.trim();
      _ingredients[i].name = _nameCtrl[i].text.trim();
    }
    _ingredients.removeWhere((i) => i.name.trim().isEmpty);
    for (final c in _qtyCtrl) c.dispose();
    for (final c in _nameCtrl) c.dispose();
    _qtyCtrl = [];
    _nameCtrl = [];
    setState(() => _editingIngredients = false);
    _persistChanges();
  }

  void _startEditSteps() {
    _stepCtrl = _steps.map((s) => TextEditingController(text: s)).toList();
    setState(() => _editingSteps = true);
  }

  void _saveStepEdits() {
    _steps = _stepCtrl
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    for (final c in _stepCtrl) c.dispose();
    _stepCtrl = [];
    setState(() => _editingSteps = false);
    _persistChanges();
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5EFE6),
      body: CustomScrollView(
        slivers: [
          _buildAppBar(context),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // With a photo, the title is drawn over the photo in the
                  // app bar. Without one, it lives here so it is never clipped.
                  if (widget.image == null) ...[
                    const SizedBox(height: 4),
                    Text(_title,
                        style: const TextStyle(
                            fontSize: 26,
                            fontFamily: 'Georgia',
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1C1008),
                            height: 1.2)),
                  ],
                  const SizedBox(height: 20),
                  _buildCategoryChip(),
                  const SizedBox(height: 20),
                  _buildIngredientsSection(),
                  const SizedBox(height: 32),
                  _buildStepsSection(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip() {
    final hasCat = _category.isNotEmpty;
    return GestureDetector(
      onTap: _editCategory,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: hasCat
              ? const Color(0xFFC0503A).withOpacity(0.10)
              : const Color(0xFFEDE5D8),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: hasCat
                  ? const Color(0xFFC0503A).withOpacity(0.4)
                  : const Color(0xFFD4C9B8)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(hasCat ? Icons.folder_rounded : Icons.folder_outlined,
                size: 16,
                color: hasCat
                    ? const Color(0xFFC0503A)
                    : const Color(0xFF9E8E7A)),
            const SizedBox(width: 8),
            Text(hasCat ? _category : 'Add to folder',
                style: TextStyle(
                    fontSize: 13,
                    fontFamily: 'Georgia',
                    fontWeight: FontWeight.bold,
                    color: hasCat
                        ? const Color(0xFFC0503A)
                        : const Color(0xFF6B4F35))),
            const SizedBox(width: 6),
            Icon(Icons.edit_outlined,
                size: 13,
                color: hasCat
                    ? const Color(0xFFC0503A)
                    : const Color(0xFF9E8E7A)),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return SliverAppBar(
      // No photo: a plain pinned bar (the title is shown in the page body).
      expandedHeight: widget.image != null ? 260 : null,
      pinned: true,
      backgroundColor: const Color(0xFFF5EFE6),
      elevation: 0,
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            decoration: BoxDecoration(
                color: const Color(0xFFEDE5D8).withOpacity(0.9),
                borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.arrow_back_ios_new_rounded,
                size: 16, color: Color(0xFF4A3728)),
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: GestureDetector(
            onTap: _editTitle,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: const Color(0xFFEDE5D8).withOpacity(0.9),
                  borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.edit_outlined,
                  size: 18, color: Color(0xFF4A3728)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: GestureDetector(
            onTap: _resetChecks,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: const Color(0xFFEDE5D8).withOpacity(0.9),
                  borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.restart_alt_rounded,
                  size: 20, color: Color(0xFF4A3728)),
            ),
          ),
        ),
      ],
      flexibleSpace: widget.image != null
          ? FlexibleSpaceBar(
              background: Stack(fit: StackFit.expand, children: [
                Image.file(widget.image!, fit: BoxFit.cover),
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xFFF5EFE6)],
                      stops: [0.5, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 16,
                  left: 20,
                  right: 20,
                  child: Text(_title,
                      style: const TextStyle(
                          fontSize: 26,
                          fontFamily: 'Georgia',
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1C1008),
                          height: 1.2)),
                ),
              ]),
            )
          : null,
    );
  }

  // ── Ingredients ───────────────────────────────────────────────────

  Widget _buildIngredientsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Text('Ingredients',
              style: TextStyle(
                  fontSize: 20,
                  fontFamily: 'Georgia',
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1C1008))),
          const Spacer(),
          if (!_editingIngredients) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: _ingredients.isNotEmpty &&
                          _checkedCount == _ingredients.length
                      ? const Color(0xFF4A7C59).withOpacity(0.15)
                      : const Color(0xFFF0E6D3),
                  borderRadius: BorderRadius.circular(20)),
              child: Text('$_checkedCount / ${_ingredients.length}',
                  style: TextStyle(
                      fontSize: 13,
                      fontFamily: 'Georgia',
                      fontWeight: FontWeight.bold,
                      color: _ingredients.isNotEmpty &&
                              _checkedCount == _ingredients.length
                          ? const Color(0xFF4A7C59)
                          : const Color(0xFF6B4F35))),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _startEditIngredients,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: const Color(0xFFEDE5D8),
                    borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.edit_outlined,
                    size: 16, color: Color(0xFF4A3728)),
              ),
            ),
          ] else
            GestureDetector(
              onTap: _saveIngredientEdits,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                    color: const Color(0xFFC0503A),
                    borderRadius: BorderRadius.circular(10)),
                child: const Text('Done',
                    style: TextStyle(
                        fontSize: 13,
                        fontFamily: 'Georgia',
                        color: Colors.white,
                        fontWeight: FontWeight.bold)),
              ),
            ),
        ]),
        const SizedBox(height: 4),
        if (!_editingIngredients)
          const Text('Tap to check off as you go',
              style: TextStyle(fontSize: 12, color: Color(0xFF9E8E7A))),
        const SizedBox(height: 12),
        if (_editingIngredients)
          _buildEditableIngredients()
        else
          _buildIngredientList(),
      ],
    );
  }

  Widget _buildIngredientList() {
    if (_ingredients.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: const Color(0xFFFBF6EE),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFD4C9B8))),
        child: const Center(
          child: Text('No ingredients yet. Tap the edit icon to add some.',
              style: TextStyle(
                  fontSize: 13,
                  fontFamily: 'Georgia',
                  color: Color(0xFF9E8E7A))),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
          color: const Color(0xFFFBF6EE),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFD4C9B8))),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _ingredients.length,
        separatorBuilder: (_, __) => const Divider(
            height: 1,
            color: Color(0xFFEDE5D8),
            indent: 16,
            endIndent: 16),
        itemBuilder: (_, i) => _IngredientRow(
          ingredient: _ingredients[i],
          onTap: () {
            setState(
                () => _ingredients[i].checked = !_ingredients[i].checked);
            _persistChanges();
          },
        ),
      ),
    );
  }

  Widget _buildEditableIngredients() {
    return Container(
      decoration: BoxDecoration(
          color: const Color(0xFFFBF6EE),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFD4C9B8))),
      child: Column(
        children: [
          ...List.generate(
              _ingredients.length,
              (i) => Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        child: Row(children: [
                          Expanded(
                            child: TextField(
                              controller: _nameCtrl[i],
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Georgia',
                                  color: Color(0xFF1C1008)),
                              decoration: const InputDecoration(
                                  hintText: 'Ingredient',
                                  hintStyle:
                                      TextStyle(color: Color(0xFF9E8E7A)),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding:
                                      EdgeInsets.symmetric(vertical: 8)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 90,
                            child: TextField(
                              controller: _qtyCtrl[i],
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontFamily: 'Georgia',
                                  color: Color(0xFF6B4F35)),
                              decoration: const InputDecoration(
                                  hintText: 'qty',
                                  hintStyle: TextStyle(
                                      color: Color(0xFF9E8E7A),
                                      fontSize: 12),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding:
                                      EdgeInsets.symmetric(vertical: 8)),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              _nameCtrl[i].dispose();
                              _qtyCtrl[i].dispose();
                              setState(() {
                                _ingredients.removeAt(i);
                                _nameCtrl.removeAt(i);
                                _qtyCtrl.removeAt(i);
                              });
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(Icons.remove_circle_outline_rounded,
                                  size: 18, color: Color(0xFFC0503A)),
                            ),
                          ),
                        ]),
                      ),
                      if (i < _ingredients.length - 1)
                        const Divider(
                            height: 1,
                            color: Color(0xFFEDE5D8),
                            indent: 12,
                            endIndent: 12),
                    ],
                  )),
          GestureDetector(
            onTap: () {
              _nameCtrl.add(TextEditingController());
              _qtyCtrl.add(TextEditingController());
              setState(() => _ingredients.add(Ingredient(qty: '', name: '')));
            },
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded,
                        color: Color(0xFFC0503A), size: 18),
                    SizedBox(width: 6),
                    Text('Add ingredient',
                        style: TextStyle(
                            fontSize: 14,
                            fontFamily: 'Georgia',
                            color: Color(0xFFC0503A),
                            fontWeight: FontWeight.bold)),
                  ]),
            ),
          ),
        ],
      ),
    );
  }

  // ── Steps ─────────────────────────────────────────────────────────

  Widget _buildStepsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Text('Steps',
              style: TextStyle(
                  fontSize: 20,
                  fontFamily: 'Georgia',
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1C1008))),
          const Spacer(),
          if (!_editingSteps)
            GestureDetector(
              onTap: _startEditSteps,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: const Color(0xFFEDE5D8),
                    borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.edit_outlined,
                    size: 16, color: Color(0xFF4A3728)),
              ),
            )
          else
            GestureDetector(
              onTap: _saveStepEdits,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                    color: const Color(0xFFC0503A),
                    borderRadius: BorderRadius.circular(10)),
                child: const Text('Done',
                    style: TextStyle(
                        fontSize: 13,
                        fontFamily: 'Georgia',
                        color: Colors.white,
                        fontWeight: FontWeight.bold)),
              ),
            ),
        ]),
        const SizedBox(height: 4),
        if (!_editingSteps)
          const Text('Tap a step to highlight it',
              style: TextStyle(fontSize: 12, color: Color(0xFF9E8E7A))),
        const SizedBox(height: 12),
        if (_editingSteps) _buildEditableSteps() else _buildStepList(),
      ],
    );
  }

  Widget _buildStepList() {
    if (_steps.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: const Color(0xFFFBF6EE),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFD4C9B8))),
        child: const Center(
          child: Text('No steps yet. Tap the edit icon to add some.',
              style: TextStyle(
                  fontSize: 13,
                  fontFamily: 'Georgia',
                  color: Color(0xFF9E8E7A))),
        ),
      );
    }
    return Column(
      children: List.generate(_steps.length, (i) {
        final active = _activeStep == i;
        return GestureDetector(
          onTap: () => setState(() => _activeStep = i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: active
                  ? const Color(0xFFFDF0EC)
                  : const Color(0xFFFBF6EE),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: active
                      ? const Color(0xFFC0503A)
                      : const Color(0xFFD4C9B8),
                  width: active ? 1.5 : 1),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                      color: active
                          ? const Color(0xFFC0503A)
                          : const Color(0xFFF0E6D3),
                      borderRadius: BorderRadius.circular(8)),
                  alignment: Alignment.center,
                  child: Text('${i + 1}',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Georgia',
                          color: active
                              ? Colors.white
                              : const Color(0xFF6B4F35))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(_steps[i],
                      style: TextStyle(
                          fontSize: 15,
                          fontFamily: 'Georgia',
                          height: 1.5,
                          color: active
                              ? const Color(0xFF1C1008)
                              : const Color(0xFF3A2A1A))),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildEditableSteps() {
    return Column(
      children: [
        ...List.generate(
            _steps.length,
            (i) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFBF6EE),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFD4C9B8))),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.all(12),
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                            color: const Color(0xFFF0E6D3),
                            borderRadius: BorderRadius.circular(8)),
                        alignment: Alignment.center,
                        child: Text('${i + 1}',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Georgia',
                                color: Color(0xFF6B4F35))),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _stepCtrl[i],
                          maxLines: null,
                          style: const TextStyle(
                              fontSize: 14,
                              fontFamily: 'Georgia',
                              color: Color(0xFF1C1008),
                              height: 1.5),
                          decoration: const InputDecoration(
                              hintText: 'Describe this step...',
                              hintStyle:
                                  TextStyle(color: Color(0xFF9E8E7A)),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                  vertical: 14, horizontal: 4)),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          _stepCtrl[i].dispose();
                          setState(() {
                            _steps.removeAt(i);
                            _stepCtrl.removeAt(i);
                          });
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(12),
                          child: Icon(Icons.remove_circle_outline_rounded,
                              size: 18, color: Color(0xFFC0503A)),
                        ),
                      ),
                    ],
                  ),
                )),
        GestureDetector(
          onTap: () {
            _stepCtrl.add(TextEditingController());
            setState(() => _steps.add(''));
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: const Color(0xFFFBF6EE),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFD4C9B8))),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, color: Color(0xFFC0503A), size: 18),
                SizedBox(width: 6),
                Text('Add step',
                    style: TextStyle(
                        fontSize: 14,
                        fontFamily: 'Georgia',
                        color: Color(0xFFC0503A),
                        fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _resetChecks() {
    setState(() {
      for (final i in _ingredients) i.checked = false;
      _activeStep = -1;
    });
    _persistChanges();
  }
}

// ── Ingredient Row ─────────────────────────────────────────────────────────────

class _IngredientRow extends StatelessWidget {
  final Ingredient ingredient;
  final VoidCallback onTap;

  const _IngredientRow({required this.ingredient, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: ingredient.checked
                  ? const Color(0xFFC0503A)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                  color: ingredient.checked
                      ? const Color(0xFFC0503A)
                      : const Color(0xFFD4C9B8),
                  width: 1.5),
            ),
            child: ingredient.checked
                ? const Icon(Icons.check_rounded,
                    size: 16, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              ingredient.name,
              style: TextStyle(
                  fontSize: 15,
                  fontFamily: 'Georgia',
                  color: ingredient.checked
                      ? const Color(0xFF9E8E7A)
                      : const Color(0xFF1C1008),
                  decoration: ingredient.checked
                      ? TextDecoration.lineThrough
                      : TextDecoration.none),
            ),
          ),
          if (ingredient.qty.isNotEmpty)
            Text(
              ingredient.qty,
              style: TextStyle(
                  fontSize: 14,
                  fontFamily: 'Georgia',
                  color: ingredient.checked
                      ? const Color(0xFF9E8E7A)
                      : const Color(0xFF6B4F35)),
            ),
        ]),
      ),
    );
  }
}