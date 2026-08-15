class JobApplicationModel {
  final String jobId;
  final String? message;
  final double? expectedPrice;
  final String? interactionType;
  final double? latitude;
  final double? longitude;

  const JobApplicationModel({
    required this.jobId,
    this.message,
    this.expectedPrice,
    this.interactionType,
    this.latitude,
    this.longitude,
  });

  Map<String, dynamic> toJson() {
    return {
      'jobId': jobId,
      'message': message,
      'expectedPrice': expectedPrice,
      'interactionType': interactionType,
      'latitude': latitude,
      'longitude': longitude,
    };
  }
}
