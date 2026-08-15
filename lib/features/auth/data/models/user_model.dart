import '../../domain/entities/user.dart';

class UserModel extends User {
  UserModel({
    required int id,
    required String name,
    String? email,
    String? phone,
    String? avatarUrl,
    String? about,
    DateTime? nameChangedAt,
    DateTime? createdAt,
    String? telegram,
    String? whatsapp,
    String? instagram,
    String? facebook,
    bool privateProfile = false,
    bool showOnlineStatus = true,
    bool showLastSeen = true,
    bool showAvatar = true,
    bool limitNewUserMsgs = false,
    int msgLimit = 5,
    bool allowListingCall = true,
    String currency = 'UZS',
  }) : super(
          id: id,
          name: name,
          email: email,
          phone: phone,
          avatarUrl: avatarUrl,
          about: about,
          nameChangedAt: nameChangedAt,
          createdAt: createdAt,
          telegram: telegram,
          whatsapp: whatsapp,
          instagram: instagram,
          facebook: facebook,
          privateProfile: privateProfile,
          showOnlineStatus: showOnlineStatus,
          showLastSeen: showLastSeen,
          showAvatar: showAvatar,
          limitNewUserMsgs: limitNewUserMsgs,
          msgLimit: msgLimit,
          allowListingCall: allowListingCall,
          currency: currency,
        );

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as int,
      name: json['name'] as String,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      about: json['about'] as String?,
      nameChangedAt: json['name_changed_at'] != null
          ? DateTime.tryParse(json['name_changed_at'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      telegram: json['telegram'] as String?,
      whatsapp: json['whatsapp'] as String?,
      instagram: json['instagram'] as String?,
      facebook: json['facebook'] as String?,
      privateProfile: (json['private_profile'] as bool?) ?? false,
      showOnlineStatus: (json['show_online_status'] as bool?) ?? true,
      showLastSeen: (json['show_last_seen'] as bool?) ?? true,
      showAvatar: (json['show_avatar'] as bool?) ?? true,
      limitNewUserMsgs: (json['limit_new_user_msgs'] as bool?) ?? false,
      msgLimit: (json['msg_limit'] as int?) ?? 5,
      allowListingCall: (json['allow_listing_call'] as bool?) ?? true,
      currency: (json['currency'] as String?) ?? 'UZS',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (email != null) 'email': email,
        if (phone != null) 'phone': phone,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
        if (about != null) 'about': about,
        if (nameChangedAt != null)
          'name_changed_at': nameChangedAt!.toIso8601String(),
        if (telegram != null) 'telegram': telegram,
        if (whatsapp != null) 'whatsapp': whatsapp,
        if (instagram != null) 'instagram': instagram,
        if (facebook != null) 'facebook': facebook,
        'private_profile': privateProfile,
        'show_online_status': showOnlineStatus,
        'show_last_seen': showLastSeen,
        'show_avatar': showAvatar,
        'limit_new_user_msgs': limitNewUserMsgs,
        'msg_limit': msgLimit,
        'allow_listing_call': allowListingCall,
        'currency': currency,
      };
}

