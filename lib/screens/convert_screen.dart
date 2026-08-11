import 'package:flutter/material.dart';

class ConvertScreen extends StatelessWidget {
  const ConvertScreen({super.key});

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
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                children: [
                  _Section(
                    title: 'Liquid Volume',
                    emoji: '🥛',
                    rows: const [
                      ['8 fl. oz',  '1 C',   '240 ml',   '¼ qt'],
                      ['16 fl. oz', '2 C',   '480 ml',   '½ qt'],
                      ['32 fl. oz', '4 C',   '950 ml',   '1 qt'],
                      ['128 fl. oz','16 C',  '3785 ml',  '4 qt'],
                    ],
                    headers: const ['fl. oz', 'Cups', 'ml', 'qt'],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Dry Weight',
                    emoji: '⚖️',
                    rows: const [
                      ['3 tsp',  '1 tbsp',  '½ oz',  '1/16 C'],
                      ['6 tsp',  '2 tbsp',  '1 oz',  '1/8 C'],
                      ['12 tsp', '4 tbsp',  '2 oz',  '1/4 C'],
                      ['24 tsp', '8 tbsp',  '4 oz',  '1/2 C'],
                      ['36 tsp', '12 tbsp', '6 oz',  '3/4 C'],
                      ['48 tsp', '16 tbsp', '8 oz',  '1 C'],
                    ],
                    headers: const ['tsp', 'tbsp', 'oz', 'Cups'],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Oven Temperature',
                    emoji: '🌡️',
                    rows: const [
                      ['280°F', '120°C'],
                      ['300°F', '150°C'],
                      ['320°F', '160°C'],
                      ['350°F', '180°C'],
                      ['375°F', '190°C'],
                      ['400°F', '205°C'],
                      ['425°F', '220°C'],
                      ['450°F', '230°C'],
                    ],
                    headers: const ['Fahrenheit', 'Celsius'],
                  ),
                  const SizedBox(height: 16),
                  _AbbreviationsCard(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFEDE5D8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.arrow_back_ios_new_rounded,
                  size: 16, color: Color(0xFF4A3728)),
            ),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('KITCHEN',
                  style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 2.5,
                      color: const Color(0xFFC0503A).withOpacity(0.8))),
              const Text('Conversions',
                  style: TextStyle(
                      fontSize: 32,
                      fontFamily: 'Georgia',
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1C1008),
                      height: 1.0,
                      letterSpacing: -1)),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Section card with table ───────────────────────────────────────────────────

class _Section extends StatelessWidget {
  final String title;
  final String emoji;
  final List<List<String>> rows;
  final List<String> headers;

  const _Section({
    required this.title,
    required this.emoji,
    required this.rows,
    required this.headers,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFBF6EE),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD4C9B8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Text(title,
                    style: const TextStyle(
                        fontSize: 16,
                        fontFamily: 'Georgia',
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1C1008))),
              ],
            ),
          ),
          // Header row
          Container(
            color: const Color(0xFFF0E6D3),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: headers
                  .map((h) => Expanded(
                        child: Text(h,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 11,
                                fontFamily: 'Georgia',
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                                color: Color(0xFF6B4F35))),
                      ))
                  .toList(),
            ),
          ),
          // Data rows
          ...rows.asMap().entries.map((entry) {
            final i = entry.key;
            final row = entry.value;
            return Container(
              decoration: BoxDecoration(
                color: i.isEven
                    ? Colors.transparent
                    : const Color(0xFFF5EFE6).withOpacity(0.5),
                border: i < rows.length - 1
                    ? const Border(
                        bottom: BorderSide(color: Color(0xFFEDE5D8), width: 1))
                    : null,
                borderRadius: i == rows.length - 1
                    ? const BorderRadius.only(
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(20))
                    : null,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: row
                    .map((cell) => Expanded(
                          child: Text(cell,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Georgia',
                                  color: Color(0xFF2C1F0E))),
                        ))
                    .toList(),
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ── Abbreviations card ────────────────────────────────────────────────────────

class _AbbreviationsCard extends StatelessWidget {
  final _abbrevs = const [
    ('Cup',             'C'),
    ('Ounce',           'oz.'),
    ('Fluid ounce',     'fl. oz'),
    ('Tablespoon',      'Tbsp'),
    ('Teaspoon',        'tsp'),
    ('Gallon',          'gal'),
    ('Pound',           'lb.'),
    ('Pint',            'pt.'),
    ('Quart',           'qt'),
    ('Gram',            'g'),
    ('Kilogram',        'kg'),
    ('Milligram',       'mg'),
    ('Liter',           'L'),
    ('Milliliter',      'ml'),
    ('Degrees Celsius', '°C'),
  ];

  const _AbbreviationsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFBF6EE),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD4C9B8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Text('📝', style: TextStyle(fontSize: 20)),
                SizedBox(width: 10),
                Text('Abbreviations',
                    style: TextStyle(
                        fontSize: 16,
                        fontFamily: 'Georgia',
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1C1008))),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFEDE5D8)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _abbrevs
                  .map((a) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0E6D3),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: RichText(
                          text: TextSpan(
                            style: const TextStyle(fontFamily: 'Georgia'),
                            children: [
                              TextSpan(
                                  text: a.$1,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF4A3728))),
                              const TextSpan(text: '  '),
                              TextSpan(
                                  text: a.$2,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFC0503A))),
                            ],
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}