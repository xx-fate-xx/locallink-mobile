class JobCategorySuggestionModel {
  final String categoryId;
  final String name;
  final double score;
  final String reason;

  const JobCategorySuggestionModel({
    required this.categoryId,
    required this.name,
    required this.score,
    required this.reason,
  });

  factory JobCategorySuggestionModel.fromJson(Map<String, dynamic> json) {
    return JobCategorySuggestionModel(
      categoryId: (json['categoryId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      score: (json['score'] as num?)?.toDouble() ?? 0,
      reason: (json['reason'] ?? '').toString(),
    );
  }
}
