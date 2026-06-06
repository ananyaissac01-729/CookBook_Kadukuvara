import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5EFE6),
        colorScheme: const ColorScheme.light(
          primary: Color(0xFFC0503A),
          surface: Color(0xFFF5EFE6),
        ),
        fontFamily: 'Georgia',
      ),
      home: const HomeScreen(),
    );
  }
}

// ─── Data Models ──────────────────────────────────────────────────────────────

class Recipe {
  final String title;
  final List<String> tags;
  final int ingredientCount;
  final String source; // 'YouTube', 'Instagram', 'Screenshot', 'Manual'
  final String emoji;

  const Recipe({
    required this.title,
    required this.tags,
    required this.ingredientCount,
    required this.source,
    this.emoji = '🍽️',
  });
}

final _sampleRecipes = [
  const Recipe(
    title: 'Chicken Tikka Masala',
    tags: ['Chicken Tikka', 'Indian', 'Dinner'],
    ingredientCount: 9,
    source: 'YouTube',
    emoji: '🍛',
  ),
  const Recipe(
    title: 'Mango Lassi Smoothie',
    tags: ['Smoothie', 'Drinks', 'Indian'],
    ingredientCount: 5,
    source: 'Instagram',
    emoji: '🥭',
  ),
  const Recipe(
    title: 'Garlic Butter Pasta',
    tags: ['Pasta', 'Dinner', 'Quick'],
    ingredientCount: 7,
    source: 'Screenshot',
    emoji: '🍝',
  ),
  const Recipe(
    title: 'Avocado Toast',
    tags: ['Breakfast', 'Healthy', 'Quick'],
    ingredientCount: 4,
    source: 'Manual',
    emoji: '🥑',
  ),
];

// ─── Home Screen ───────────────────────────────────────────────────────────────

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  int _currentTab = 0;
  String _selectedTag = 'All';
  final _searchCtrl = TextEditingController();
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  final _allTags = ['All', 'Chicken Tikka', 'Indian', 'Dinner', 'Smoothie', 'Pasta', 'Breakfast'];

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Recipe> get _filtered {
    final q = _searchCtrl.text.toLowerCase();
    return _sampleRecipes.where((r) {
      final matchTag = _selectedTag == 'All' || r.tags.contains(_selectedTag);
      final matchSearch = q.isEmpty || r.title.toLowerCase().contains(q) || r.tags.any((t) => t.toLowerCase().contains(q));
      return matchTag && matchSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ));

    return Scaffold(
      backgroundColor: const Color(0xFFF5EFE6),
      body: FadeTransition(
        opacity: _fadeAnim,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              _buildSearchBar(),
              _buildTagChips(),
              const SizedBox(height: 4),
              Expanded(child: _buildRecipeList()),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'YOUR',
            style: TextStyle(
              fontSize: 11,
              fontFamily: 'Georgia',
              letterSpacing: 2.5,
              color: const Color(0xFFC0503A).withOpacity(0.8),
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Cookbook',
            style: TextStyle(
              fontSize: 42,
              fontFamily: 'Georgia',
              fontWeight: FontWeight.bold,
              color: Color(0xFF1C1008),
              height: 1.0,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }

  // ── Search Bar ────────────────────────────────────────────────────────────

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
        child: Row(
          children: [
            const SizedBox(width: 16),
            Icon(Icons.search_rounded, color: const Color(0xFF9E8E7A), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(
                  fontSize: 15,
                  color: Color(0xFF2C1F0E),
                  fontFamily: 'Georgia',
                ),
                decoration: const InputDecoration(
                  hintText: 'Search recipes...',
                  hintStyle: TextStyle(
                    color: Color(0xFF9E8E7A),
                    fontSize: 15,
                    fontFamily: 'Georgia',
                  ),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (_searchCtrl.text.isNotEmpty)
              GestureDetector(
                onTap: () => setState(() => _searchCtrl.clear()),
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Icon(Icons.close_rounded, color: const Color(0xFF9E8E7A), size: 18),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── Tag Chips ─────────────────────────────────────────────────────────────

  Widget _buildTagChips() {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: _allTags.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (ctx, i) {
            final tag = _allTags[i];
            final active = tag == _selectedTag;
            return GestureDetector(
              onTap: () => setState(() => _selectedTag = tag),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFC0503A) : const Color(0xFFEDE5D8),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: active ? const Color(0xFFC0503A) : const Color(0xFFD4C9B8),
                    width: 1,
                  ),
                ),
                child: Text(
                  tag,
                  style: TextStyle(
                    fontSize: 13,
                    fontFamily: 'Georgia',
                    fontWeight: FontWeight.w500,
                    color: active ? Colors.white : const Color(0xFF4A3728),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Recipe List ───────────────────────────────────────────────────────────

  Widget _buildRecipeList() {
    final recipes = _filtered;
    if (recipes.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🍽️', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            Text(
              'No recipes found',
              style: TextStyle(
                fontSize: 16,
                fontFamily: 'Georgia',
                color: const Color(0xFF9E8E7A),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      itemCount: recipes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, i) => _RecipeCard(recipe: recipes[i], index: i),
    );
  }

  // ── Bottom Nav ────────────────────────────────────────────────────────────

  Widget _buildBottomNav() {
    return Container(
      height: 80,
      decoration: BoxDecoration(
        color: const Color(0xFFF5EFE6),
        border: Border(top: BorderSide(color: const Color(0xFFD4C9B8), width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            _NavItem(
              icon: Icons.menu_book_rounded,
              label: 'Recipes',
              active: _currentTab == 0,
              onTap: () => setState(() => _currentTab = 0),
            ),
            _NavAddButton(onTap: () {}),
            _NavItem(
              icon: Icons.swap_horiz_rounded,
              label: 'Convert',
              active: _currentTab == 2,
              onTap: () => setState(() => _currentTab = 2),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Recipe Card ───────────────────────────────────────────────────────────────

class _RecipeCard extends StatefulWidget {
  final Recipe recipe;
  final int index;

  const _RecipeCard({required this.recipe, required this.index});

  @override
  State<_RecipeCard> createState() => _RecipeCardState();
}

class _RecipeCardState extends State<_RecipeCard> with SingleTickerProviderStateMixin {
  late AnimationController _slideCtrl;
  late Animation<Offset> _slideAnim;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _slideCtrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 350 + widget.index * 60),
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero)
        .animate(CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOut));
    _fadeAnim = CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOut);
    _slideCtrl.forward();
  }

  @override
  void dispose() {
    _slideCtrl.dispose();
    super.dispose();
  }

  Color get _sourceColor {
    return switch (widget.recipe.source) {
      'YouTube' => const Color(0xFFCC0000),
      'Instagram' => const Color(0xFFC13584),
      'Screenshot' => const Color(0xFF4A7C59),
      _ => const Color(0xFF9E8E7A),
    };
  }

  IconData get _sourceIcon {
    return switch (widget.recipe.source) {
      'YouTube' => Icons.play_circle_outline_rounded,
      'Instagram' => Icons.camera_alt_outlined,
      'Screenshot' => Icons.photo_outlined,
      _ => Icons.edit_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: GestureDetector(
          onTap: () {},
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
                Row(
                  children: [
                    Text(widget.recipe.emoji, style: const TextStyle(fontSize: 28)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.recipe.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontFamily: 'Georgia',
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1C1008),
                          height: 1.2,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: const Color(0xFF9E8E7A), size: 22),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.recipe.tags
                      .map((tag) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0E6D3),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              tag,
                              style: const TextStyle(
                                fontSize: 11,
                                fontFamily: 'Georgia',
                                color: Color(0xFF6B4F35),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.egg_alt_outlined, size: 14, color: const Color(0xFF9E8E7A)),
                    const SizedBox(width: 4),
                    Text(
                      '${widget.recipe.ingredientCount} ingredients',
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'Georgia',
                        color: Color(0xFF9E8E7A),
                      ),
                    ),
                    const Spacer(),
                    Icon(_sourceIcon, size: 14, color: _sourceColor),
                    const SizedBox(width: 4),
                    Text(
                      widget.recipe.source,
                      style: TextStyle(
                        fontSize: 12,
                        fontFamily: 'Georgia',
                        color: _sourceColor,
                        fontWeight: FontWeight.w500,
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

// ─── Nav Components ────────────────────────────────────────────────────────────

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: active ? const Color(0xFFC0503A).withOpacity(0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 22,
                color: active ? const Color(0xFFC0503A) : const Color(0xFF9E8E7A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'Georgia',
                fontWeight: FontWeight.w500,
                color: active ? const Color(0xFFC0503A) : const Color(0xFF9E8E7A),
              ),
            ),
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
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFC0503A),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFC0503A).withOpacity(0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 26),
            ),
            const SizedBox(height: 2),
            const Text(
              'Add',
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'Georgia',
                fontWeight: FontWeight.w500,
                color: Color(0xFF9E8E7A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}