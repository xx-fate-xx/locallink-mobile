import '../../domain/entities/session.dart';

class SessionModel extends Session {
  const SessionModel({
    required super.id,
    super.deviceName,
    super.platform,
    super.ipAddress,
    super.city,
    super.country,
    super.lastUsedAt,
    super.createdAt,
    required super.isCurrent,
  });

  factory SessionModel.fromJson(Map<String, dynamic> json) => SessionModel(
        id:          json['id'] as int,
        deviceName:  json['device_name'] as String?,
        platform:    json['platform'] as String?,
        ipAddress:   json['ip_address'] as String?,
        city:        json['city'] as String?,
        country:     json['country'] as String?,
        lastUsedAt:  json['last_used_at'] != null
            ? DateTime.tryParse(json['last_used_at'] as String)
            : null,
        createdAt:   json['created_at'] != null
            ? DateTime.tryParse(json['created_at'] as String)
            : null,
        isCurrent:   (json['is_current'] as bool?) ?? false,
      );
}
