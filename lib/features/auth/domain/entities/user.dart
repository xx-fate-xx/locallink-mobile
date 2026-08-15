/// Simple user entity for Auth feature
class User {
  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? avatarUrl;
  final String? about;
  final DateTime? nameChangedAt;
  final DateTime? createdAt;
  final String? telegram;
  final String? whatsapp;
  final String? instagram;
  final String? facebook;
  // privacy
  final bool privateProfile;
  final bool showOnlineStatus;
  final bool showLastSeen;
  final bool showAvatar;
  final bool limitNewUserMsgs;
  final int msgLimit;
  final bool allowListingCall;
  final String currency;

  User({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.avatarUrl,
    this.about,
    this.nameChangedAt,
    this.createdAt,
    this.telegram,
    this.whatsapp,
    this.instagram,
    this.facebook,
    this.privateProfile = false,
    this.showOnlineStatus = true,
    this.showLastSeen = true,
    this.showAvatar = true,
    this.limitNewUserMsgs = false,
    this.msgLimit = 5,
    this.allowListingCall = true,
    this.currency = 'UZS',
  });

  User copyWith({
    String? name,
    String? avatarUrl,
    String? about,
    DateTime? nameChangedAt,
    String? telegram,
    String? whatsapp,
    String? instagram,
    String? facebook,
    bool? privateProfile,
    bool? showOnlineStatus,
    bool? showLastSeen,
    bool? showAvatar,
    bool? limitNewUserMsgs,
    int? msgLimit,
    bool? allowListingCall,
    String? currency,
  }) {
    return User(
      id: id,
      name: name ?? this.name,
      email: email,
      phone: phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      about: about ?? this.about,
      nameChangedAt: nameChangedAt ?? this.nameChangedAt,
      createdAt: createdAt ?? this.createdAt,
      telegram: telegram ?? this.telegram,
      whatsapp: whatsapp ?? this.whatsapp,
      instagram: instagram ?? this.instagram,
      facebook: facebook ?? this.facebook,
      privateProfile: privateProfile ?? this.privateProfile,
      showOnlineStatus: showOnlineStatus ?? this.showOnlineStatus,
      showLastSeen: showLastSeen ?? this.showLastSeen,
      showAvatar: showAvatar ?? this.showAvatar,
      limitNewUserMsgs: limitNewUserMsgs ?? this.limitNewUserMsgs,
      msgLimit: msgLimit ?? this.msgLimit,
      allowListingCall: allowListingCall ?? this.allowListingCall,
      currency: currency ?? this.currency,
    );
  }
}

