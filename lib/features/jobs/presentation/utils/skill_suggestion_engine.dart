class _SkillRule {
  final List<String> keywords;
  final List<String> skills;
  final int weight;

  const _SkillRule({
    required this.keywords,
    required this.skills,
    this.weight = 1,
  });
}

class SkillSuggestionEngine {
  static const List<_SkillRule> _rules = [
    _SkillRule(
      keywords: ['electric', 'electricity', 'socket', 'розетк', 'электрик'],
      skills: ['electrician', 'wiring', 'socket repair'],
      weight: 3,
    ),
    _SkillRule(
      keywords: ['plumb', 'pipe', 'water', 'сантех', 'труба'],
      skills: ['plumber', 'pipe repair', 'leak fixing'],
      weight: 3,
    ),
    _SkillRule(
      keywords: ['washing machine', 'washer', 'стираль'],
      skills: ['appliance installation', 'plumber'],
      weight: 3,
    ),
    _SkillRule(
      keywords: ['install', 'installation', 'монтаж', 'установ'],
      skills: ['installation', 'tool handling'],
      weight: 2,
    ),
    _SkillRule(
      keywords: ['repair', 'fix', 'ремонт', 'почин'],
      skills: ['diagnostics', 'tool handling'],
      weight: 2,
    ),
    _SkillRule(
      keywords: ['paint', 'painting', 'краск', 'покраск'],
      skills: ['painting', 'surface prep'],
      weight: 2,
    ),
    _SkillRule(
      keywords: ['clean', 'cleaning', 'уборк', 'мойк'],
      skills: ['cleaning', 'housekeeping'],
      weight: 2,
    ),
    _SkillRule(
      keywords: ['delivery', 'courier', 'достав', 'курьер'],
      skills: ['driving', 'route planning'],
      weight: 2,
    ),
    _SkillRule(
      keywords: ['move', 'moving', 'loader', 'груз', 'переезд'],
      skills: ['manual labor', 'loading/unloading'],
      weight: 2,
    ),
  ];

  List<String> suggestSkills({
    required String title,
    required String shortDescription,
    required String detailedDescription,
    int maxCount = 10,
  }) {
    final text = _normalize('$title $shortDescription $detailedDescription');
    final scores = <String, int>{};

    for (final rule in _rules) {
      var matchedCount = 0;
      for (final keyword in rule.keywords) {
        if (text.contains(keyword)) {
          matchedCount++;
        }
      }

      if (matchedCount == 0) {
        continue;
      }

      final delta = matchedCount * rule.weight;
      for (final skill in rule.skills) {
        scores[skill] = (scores[skill] ?? 0) + delta;
      }
    }

    final result = scores.entries.toList()
      ..sort((a, b) {
        final scoreCompare = b.value.compareTo(a.value);
        if (scoreCompare != 0) {
          return scoreCompare;
        }

        return a.key.compareTo(b.key);
      });

    return result.take(maxCount).map((entry) => entry.key).toList();
  }

  String _normalize(String value) {
    final lower = value.toLowerCase();
    final replaced = lower.replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ');
    return replaced.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
