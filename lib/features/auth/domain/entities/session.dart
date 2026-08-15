class Session {
  final int id;
  final String? deviceName;
  final String? platform;
  final String? ipAddress;
  final String? city;
  final String? country;
  final DateTime? lastUsedAt;
  final DateTime? createdAt;
  final bool isCurrent;

  const Session({
    required this.id,
    this.deviceName,
    this.platform,
    this.ipAddress,
    this.city,
    this.country,
    this.lastUsedAt,
    this.createdAt,
    required this.isCurrent,
  });

  DateTime? get activityAt => lastUsedAt ?? createdAt;
}
