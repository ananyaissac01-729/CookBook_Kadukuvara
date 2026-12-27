import 'package:flutter/material.dart';

const _folderColors = [
  Color(0xFFF2B84B), // mustard
  Color(0xFF8DB596), // sage
  Color(0xFFE8896F), // coral
  Color(0xFF9DB4D0), // dusty blue
  Color(0xFFC9A9D1), // lilac
  Color(0xFFD9A066), // caramel
];

/// Same name always gets the same colour.
Color folderColor(String name) => _folderColors[
    name.codeUnits.fold<int>(0, (a, b) => a + b) % _folderColors.length];

/// A folder with up to three recipe cards peeking out of the top.
class FolderTile extends StatefulWidget {
  final String name;
  final Color color;
  final int count;
  final List<String> emojis;
  final VoidCallback onTap;
  final VoidCallback? onOptions;

  const FolderTile({
    super.key,
    required this.name,
    required this.color,
    required this.count,
    required this.emojis,
    required this.onTap,
    this.onOptions,
  });

  @override
  State<FolderTile> createState() => _FolderTileState();
}

class _FolderTileState extends State<FolderTile> {
  bool _pressed = false;

  void _press(bool value) => setState(() => _pressed = value);

  @override
  Widget build(BuildContext context) {
    final back = Color.lerp(widget.color, Colors.black, 0.12)!;
    final cards = widget.emojis.take(3).toList();

    return GestureDetector(
      onTap: widget.onTap,
      onLongPress: widget.onOptions,
      onTapDown: (_) => _press(true),
      onTapUp: (_) => _press(false),
      onTapCancel: () => _press(false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          final h = box.maxHeight;
          return Stack(children: [
            // Back of the folder
            Positioned(
              left: 0,
              right: 0,
              top: h * 0.22,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                    color: back, borderRadius: BorderRadius.circular(16)),
              ),
            ),
            // Recipe cards
            for (var i = 0; i < cards.length; i++)
              Positioned(
                left: w * (0.12 + i * 0.24),
                top: i == 1 ? 0 : h * 0.07,
                width: w * 0.30,
                height: h * 0.50,
                child: Transform.rotate(
                  angle: (i - 1) * 0.12,
                  child: Container(
                    alignment: Alignment.topCenter,
                    padding: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBF6EE),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFD4C9B8)),
                    ),
                    child:
                        Text(cards[i], style: const TextStyle(fontSize: 24)),
                  ),
                ),
              ),
            // Front of the folder
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: h * 0.57,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                decoration: BoxDecoration(
                    color: widget.color,
                    borderRadius: BorderRadius.circular(16)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontFamily: 'Georgia',
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1C1008))),
                          const SizedBox(height: 2),
                          Text(
                              '${widget.count} recipe${widget.count == 1 ? '' : 's'}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'Georgia',
                                  color: Color(0xFF4A3728))),
                        ],
                      ),
                    ),
                    if (widget.onOptions != null)
                      GestureDetector(
                        onTap: widget.onOptions,
                        behavior: HitTestBehavior.opaque,
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.more_horiz_rounded,
                              size: 20, color: Color(0xFF4A3728)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ]);
        }),
      ),
    );
  }
}