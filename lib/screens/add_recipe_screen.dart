import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'recipe_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_keys.dart';

/// A picked image: its path (used on mobile) and its bytes (used everywhere,
/// including web where there is no real file path).
class _Pic {
  final String path;
  final Uint8List bytes;
  const _Pic(this.path, this.bytes);
}

class AddRecipeScreen extends StatefulWidget {
  const AddRecipeScreen({super.key});

  @override
  State<AddRecipeScreen> createState() => _AddRecipeScreenState();
}

class _AddRecipeScreenState extends State<AddRecipeScreen> {
  // Groq's current vision model accepts at most 3 images per request.
  static const _maxImages = 3;

  // Web only: set at build time with
  //   --dart-define=WORKER_URL=https://... --dart-define=APP_PASSCODE=...
  static const _workerUrl = String.fromEnvironment('WORKER_URL');
  String _passcode = '';

Future<bool> _ensurePasscode() async {
  final prefs = await SharedPreferences.getInstance();
  _passcode = prefs.getString('app_passcode') ?? '';
  if (_passcode.isNotEmpty) return true;
  if (!mounted) return false;

  var typed = '';
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Enter passcode'),
      content: TextField(
        autofocus: true,
        obscureText: true,
        onChanged: (v) => typed = v,
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, typed),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  _passcode = result?.trim() ?? '';
  if (_passcode.isEmpty) return false;
  await prefs.setString('app_passcode', _passcode);
  return true;
}

  final List<_Pic> _images = [];
  final _urlCtrl = TextEditingController();
  bool _loading = false;
  String _status = '';
  final _picker = ImagePicker();

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  bool get _canExtract => _images.isNotEmpty || _urlCtrl.text.trim().isNotEmpty;

  // ── Image picking ─────────────────────────────────────────────────

  Future<void> _pickImage(ImageSource source) async {
    if (_images.length >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You can add up to 3 pages per recipe.')),
      );
      return;
    }
    final picked = await _picker.pickImage(
        source: source, imageQuality: 60, maxWidth: 1024);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _images.add(_Pic(picked.path, bytes));
      _status = '';
    });
  }

  void _removeImage(int index) {
    setState(() => _images.removeAt(index));
  }

  String _extractVideoId(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return url;
    if (uri.host.contains('youtu.be')) return uri.pathSegments.first;
    return uri.queryParameters['v'] ?? url;
  }

  /// Detects a human-readable platform label from a URL.
  String _detectSourceLabel(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('instagram.com')) return 'Instagram';
    if (lower.contains('youtube.com') || lower.contains('youtu.be')) {
      return 'YouTube';
    }
    if (url.trim().isNotEmpty) return 'Website';
    return 'Screenshot';
  }

  // ── Main extract ──────────────────────────────────────────────────

  Future<void> _extract() async {
    if (!_canExtract) return;
    setState(() {
      _loading = true;
      _status = 'Starting extraction...';
    });

    try {
      Map<String, dynamic> recipe;

      // Same rule as before: images win if any were added, otherwise use the URL.
      final useUrl = _urlCtrl.text.trim().isNotEmpty && _images.isEmpty;

      if (kIsWeb) {
        // Website: keys must never be in the page, so go through the Worker.
        recipe = await _extractViaWorker(useUrl: useUrl);
      } else if (useUrl) {
        recipe = await _extractFromUrl(_urlCtrl.text.trim());
      } else {
        recipe = await _extractFromImages();
      }

      await _saveRecipe(recipe);

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => RecipeDetailScreen(
            title: recipe['title'] as String,
            ingredients: (recipe['ingredients'] as List)
                .map((i) => Ingredient(
                      qty: i['qty'] as String,
                      name: i['name'] as String,
                    ))
                .toList(),
            steps: (recipe['steps'] as List).cast<String>(),
            // dart:io File only exists on mobile; the web build shows no photo.
            image: (!kIsWeb && _images.isNotEmpty)
                ? File(_images.first.path)
                : null,
            fromExtraction: false,
          ),
        ),
      );
    } catch (e) {
      setState(() {
        _loading = false;
        _status = 'Error: ${e.toString()}';
      });
    }
  }

  // ── Web path: everything goes through the Cloudflare Worker ───────

  Future<Map<String, dynamic>> _extractViaWorker({required bool useUrl}) async {
    if (_workerUrl.isEmpty) {
      throw Exception('This web build has no WORKER_URL configured.');
    }

    setState(() => _status =
        useUrl ? 'Reading the link...' : 'Reading your photos...');
    if (!await _ensurePasscode()) {
      throw Exception('Passcode required');
    }

    final response = await http.post(
      Uri.parse('$_workerUrl/${useUrl ? 'url' : 'image'}'),
      headers: {
        'Content-Type': 'application/json',
        'X-App-Passcode': _passcode,
      },
      body: jsonEncode(
        useUrl
            ? {'url': _urlCtrl.text.trim()}
            : {'images': _imageDataUrls()},
      ),
    );

    if (response.statusCode == 401) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('app_passcode');
    }

    if (response.statusCode != 200) {
      String message = 'Server error ${response.statusCode}';
      try {
        final data = jsonDecode(response.body);
        if (data is Map && data['error'] is String) {
          message = data['error'] as String;
        }
      } catch (_) {}
      throw Exception(message);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  List<String> _imageDataUrls() => _images
      .map((p) => 'data:image/jpeg;base64,${base64Encode(p.bytes)}')
      .toList();

  // ── Mobile path: calls Groq and Supadata directly (unchanged) ─────

  Future<Map<String, dynamic>> _extractFromImages() async {
    final imageParts = <Map<String, dynamic>>[];
    for (int i = 0; i < _images.length; i++) {
      setState(() =>
          _status = 'Reading image ${i + 1} of ${_images.length}...');
      imageParts.add({
        'type': 'image_url',
        'image_url': {
          'url': 'data:image/jpeg;base64,${base64Encode(_images[i].bytes)}'
        },
      });
    }
    setState(() => _status = 'Extracting recipe...');
    imageParts.add({'type': 'text', 'text': _recipePrompt});
    return _callGroq(imageParts);
  }

  Future<Map<String, dynamic>> _extractFromUrl(String url) async {
    String transcript = '';

    setState(() => _status = 'Fetching transcript...');
    final transcriptRes = await http.get(
      Uri.parse(
          'https://api.supadata.ai/v1/youtube/transcript?url=${Uri.encodeComponent(url)}&text=true'),
      headers: {'x-api-key': ApiKeys.supadataKey},
    );
    if (transcriptRes.statusCode == 200) {
      final data = jsonDecode(transcriptRes.body);
      transcript = data['content'] as String? ?? '';
    }

    if (transcript.trim().isEmpty) {
      setState(() => _status = 'Checking video description...');
      final videoRes = await http.get(
        Uri.parse(
            'https://api.supadata.ai/v1/youtube/video?id=${_extractVideoId(url)}'),
        headers: {'x-api-key': ApiKeys.supadataKey},
      );
      if (videoRes.statusCode == 200) {
        final data = jsonDecode(videoRes.body);
        transcript = data['description'] as String? ?? '';
      }
    }

    if (transcript.trim().isEmpty) {
      setState(() => _status = 'Checking metadata...');
      final metaRes = await http.get(
        Uri.parse(
            'https://api.supadata.ai/v1/metadata?url=${Uri.encodeComponent(url)}'),
        headers: {'x-api-key': ApiKeys.supadataKey},
      );
      if (metaRes.statusCode == 200) {
        final data = jsonDecode(metaRes.body);
        transcript = data['description'] as String? ?? '';
      }
    }

    if (transcript.trim().isEmpty) {
      setState(() => _status = 'Reading webpage...');
      final webRes = await http.get(
        Uri.parse(
            'https://api.supadata.ai/v1/web/scrape?url=${Uri.encodeComponent(url)}'),
        headers: {'x-api-key': ApiKeys.supadataKey},
      );
      if (webRes.statusCode == 200) {
        final data = jsonDecode(webRes.body);
        transcript = data['content'] as String? ??
            data['text'] as String? ??
            '';
      }
    }

    if (transcript.trim().isEmpty) {
      throw Exception(
          'No recipe content found. Try a video with captions or a description containing the recipe.');
    }

    setState(() => _status = 'Extracting recipe from content...');
    return _callGroq([
      {
        'type': 'text',
        'text':
            'Here is content from a cooking video. $_recipePrompt\n\nCONTENT:\n$transcript'
      }
    ]);
  }

  static const _recipePrompt =
      '''Extract the recipe. Return ONLY valid JSON, no markdown:
{
  "title": "Recipe name",
  "ingredients": [{"qty": "2 cups", "name": "flour"}],
  "steps": ["Step one", "Step two"]
}
Rules: combine all content into one recipe, use "to taste" if qty missing, ignore unrelated text like timing/servings/descriptions.''';

  Future<Map<String, dynamic>> _callGroq(
      List<Map<String, dynamic>> parts) async {
    final response = await http.post(
      Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${ApiKeys.groqKey}',
      },
      body: jsonEncode({
        // Llama 4 Scout was shut down by Groq on 17 Jul 2026.
        'model': 'qwen/qwen3.8-27b',
        'messages': [
          {'role': 'user', 'content': parts}
        ],
        // Qwen may "think" before answering, so leave room for that plus the JSON.
        'max_tokens': 4000,
        'temperature': 0.1,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('AI error ${response.statusCode}: ${response.body}');
    }

    final data = jsonDecode(response.body);
    final text = (data['choices'][0]['message']['content'] as String?) ?? '';
    return _parseRecipeJson(text);
  }

  /// Pulls the recipe JSON out of the model's reply, ignoring any
  /// <think>...</think> block or markdown fences around it.
  Map<String, dynamic> _parseRecipeJson(String text) {
    final cleaned = text.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '');
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start == -1 || end <= start) {
      throw Exception('The AI reply did not contain a recipe. Try again.');
    }
    return jsonDecode(cleaned.substring(start, end + 1))
        as Map<String, dynamic>;
  }

  Future<void> _saveRecipe(Map<String, dynamic> recipe) async {
    final title = recipe['title'] as String;
    final ingredients = recipe['ingredients'] as List;
    final steps = recipe['steps'] as List;

    String emoji = '🍽️';
    final lower = title.toLowerCase();
    if (lower.contains('pasta') || lower.contains('noodle')) {
      emoji = '🍝';
    } else if (lower.contains('chicken')) {
      emoji = '🍗';
    } else if (lower.contains('salad')) {
      emoji = '🥗';
    } else if (lower.contains('soup') || lower.contains('curry')) {
      emoji = '🍲';
    } else if (lower.contains('cake') ||
        lower.contains('dessert') ||
        lower.contains('sweet')) {
      emoji = '🎂';
    } else if (lower.contains('pizza')) {
      emoji = '🍕';
    } else if (lower.contains('burger')) {
      emoji = '🍔';
    } else if (lower.contains('rice') || lower.contains('biryani')) {
      emoji = '🍚';
    } else if (lower.contains('fish') ||
        lower.contains('salmon') ||
        lower.contains('seafood')) {
      emoji = '🐟';
    } else if (lower.contains('egg')) {
      emoji = '🥚';
    } else if (lower.contains('smoothie') ||
        lower.contains('drink') ||
        lower.contains('juice')) {
      emoji = '🥤';
    } else if (lower.contains('bread') ||
        lower.contains('roti') ||
        lower.contains('chapati')) {
      emoji = '🍞';
    } else if (lower.contains('sandwich') || lower.contains('wrap')) {
      emoji = '🥪';
    } else if (lower.contains('dal') || lower.contains('lentil')) {
      emoji = '🫘';
    }

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('recipes_v1');
    final list = raw != null
        ? (jsonDecode(raw) as List).cast<Map<String, dynamic>>()
        : <Map<String, dynamic>>[];

    final url = _urlCtrl.text.trim();

    list.add({
      'title': title,
      'tags': <String>[],
      'category': '',
      'source': _detectSourceLabel(url),
      'sourceUrl': url,
      'emoji': emoji,
      'ingredients': ingredients,
      'steps': steps,
    });

    await prefs.setString('recipes_v1', jsonEncode(list));
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5EFE6),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            Expanded(
              child: _loading ? _buildLoading() : _buildContent(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFEDE5D8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: Color(0xFF4A3728),
              ),
            ),
          ),
          const SizedBox(width: 14),

          // Title block (flex so it never overflows)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ADD A',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 3,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFFC0503A).withOpacity(.9),
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Recipe',
                  style: TextStyle(
                    fontSize: 34,
                    height: 1.0,
                    fontFamily: 'Georgia',
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1C1008),
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),

          // Bowl image — fixed size, no overflow
          Image.asset(
            'assets/bowl_img.png',
            height: 64,
            width: 64,
            fit: BoxFit.contain,
          ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: Color(0xFFC0503A)),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(_status,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 15,
                    fontFamily: 'Georgia',
                    color: Color(0xFF9E8E7A))),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    final showAddTile = _images.length < _maxImages;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        // ── Image section ─────────────────────────────────────────
        const Text('FROM IMAGE',
            style: TextStyle(
                fontSize: 11, letterSpacing: 1.5, color: Color(0xFF9E8E7A))),
        const SizedBox(height: 10),

        if (_images.isNotEmpty) ...[
          SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _images.length + (showAddTile ? 1 : 0),
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (ctx, i) {
                if (showAddTile && i == _images.length) {
                  return GestureDetector(
                    onTap: _showPickerSheet,
                    child: Container(
                      width: 90,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBF6EE),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFD4C9B8)),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate_outlined,
                              size: 24, color: Color(0xFFC0503A)),
                          SizedBox(height: 4),
                          Text('Add page',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'Georgia',
                                  color: Color(0xFF9E8E7A))),
                        ],
                      ),
                    ),
                  );
                }
                return Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.memory(_images[i].bytes,
                        width: 90, height: 120, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 5,
                    right: 5,
                    child: GestureDetector(
                      onTap: () => _removeImage(i),
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                            color: Color(0xFF1C1008),
                            shape: BoxShape.circle),
                        child: const Icon(Icons.close_rounded,
                            size: 12, color: Colors.white),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 5,
                    left: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1C1008).withOpacity(0.55),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text('${i + 1}',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontFamily: 'Georgia',
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ]);
              },
            ),
          ),
        ] else ...[
          Row(children: [
            _SourceTile(
                icon: Icons.camera_alt_outlined,
                label: 'Camera',
                onTap: () => _pickImage(ImageSource.camera)),
            const SizedBox(width: 10),
            _SourceTile(
                icon: Icons.photo_library_outlined,
                label: 'Gallery',
                onTap: () => _pickImage(ImageSource.gallery)),
          ]),
        ],

        // ── Divider ───────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Row(children: [
            const Expanded(child: Divider(color: Color(0xFFD4C9B8))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text('OR',
                  style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.5,
                      color: const Color(0xFF9E8E7A).withOpacity(0.8),
                      fontFamily: 'Georgia')),
            ),
            const Expanded(child: Divider(color: Color(0xFFD4C9B8))),
          ]),
        ),

        // ── URL section ───────────────────────────────────────────
        const Text('FROM YOUTUBE / REELS',
            style: TextStyle(
                fontSize: 11, letterSpacing: 1.5, color: Color(0xFF9E8E7A))),
        const SizedBox(height: 10),

        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFBF6EE),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFD4C9B8)),
          ),
          child: TextField(
            controller: _urlCtrl,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(
                fontSize: 14,
                fontFamily: 'Georgia',
                color: Color(0xFF1C1008)),
            decoration: const InputDecoration(
              hintText: 'Paste YouTube or Instagram URL...',
              hintStyle: TextStyle(color: Color(0xFF9E8E7A), fontSize: 13),
              border: InputBorder.none,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              prefixIcon: Icon(Icons.link_rounded,
                  color: Color(0xFF9E8E7A), size: 20),
            ),
          ),
        ),

        // ── Error ─────────────────────────────────────────────────
        if (_status.isNotEmpty && _status.startsWith('Error')) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0EE),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFFCCBB)),
            ),
            child: Text(_status,
                style: const TextStyle(
                    fontSize: 13, color: Color(0xFFC0503A))),
          ),
        ],

        const SizedBox(height: 32),

        // ── Extract button ────────────────────────────────────────
        GestureDetector(
          onTap: _canExtract ? _extract : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: double.infinity,
            height: 54,
            decoration: BoxDecoration(
              color: _canExtract
                  ? const Color(0xFFC0503A)
                  : const Color(0xFFD4C9B8),
              borderRadius: BorderRadius.circular(16),
              boxShadow: _canExtract
                  ? [
                      BoxShadow(
                          color: const Color(0xFFC0503A).withOpacity(0.28),
                          blurRadius: 12,
                          offset: const Offset(0, 4))
                    ]
                  : [],
            ),
            alignment: Alignment.center,
            child: Text(
              _canExtract
                  ? 'Extract Recipe  ✦'
                  : 'Add an image or paste a URL',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontFamily: 'Georgia',
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.3),
            ),
          ),
        ),
      ],
    );
  }

  void _showPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFFBF6EE),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: const Color(0xFFD4C9B8),
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 20),
            const Text('Add Image',
                style: TextStyle(
                    fontSize: 17,
                    fontFamily: 'Georgia',
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1C1008))),
            const SizedBox(height: 20),
            _SheetOption(
              icon: Icons.camera_alt_outlined,
              label: 'Take a photo',
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            const SizedBox(height: 10),
            _SheetOption(
              icon: Icons.photo_library_outlined,
              label: 'Choose from gallery',
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ── Supporting widgets ─────────────────────────────────────────────────────────

class _SourceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SourceTile(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 60,
          decoration: BoxDecoration(
            color: const Color(0xFFFBF6EE),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFD4C9B8)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: const Color(0xFFC0503A)),
              const SizedBox(width: 8),
              Text(label,
                  style: const TextStyle(
                      fontSize: 14,
                      fontFamily: 'Georgia',
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1C1008))),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SheetOption(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFEDE5D8),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFFC0503A), size: 20),
            const SizedBox(width: 14),
            Text(label,
                style: const TextStyle(
                    fontSize: 15,
                    fontFamily: 'Georgia',
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1C1008))),
          ],
        ),
      ),
    );
  }
}