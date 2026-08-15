class JobCategorySuggestion {
  final String categoryId;
  final String name;
  final double score;
  final String reason;

  const JobCategorySuggestion({
    required this.categoryId,
    required this.name,
    required this.score,
    required this.reason,
  });
}
