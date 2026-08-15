import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/shared/widgets/app_confirm_dialog.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:custom_image_crop/custom_image_crop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import 'user_listings_page.dart';
import '../../../auth/domain/usecases/get_linked_providers_usecase.dart';
import '../../../auth/domain/usecases/link_provider_usecase.dart';
import '../../../auth/domain/usecases/unlink_provider_usecase.dart';
import '../../../auth/presentation/bloc/sessions/sessions_bloc.dart';
import '../../../auth/presentation/pages/linked_providers_page.dart';
import '../../../auth/presentation/pages/sessions_page.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../../core/utils/legal_links.dart';
import '../../../map/data/services/location_service.dart';
import '../../../map/data/services/map_preference_service.dart';
import '../../data/local/deal_history_store.dart';
import '../../../jobs/domain/usecases/get_job_details_usecase.dart';
import '../../../jobs/domain/usecases/get_job_deal_reviews_usecase.dart';
import '../../../currency/presentation/cubit/currency_cubit.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/image_picker_widget.dart';
import '../../../../shared/widgets/uz_phone_input.dart';
import '../../../../shared/services/listing_lifecycle_api.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../jobs/presentation/pages/job_details_page.dart';
import '../../../market/presentation/pages/product_details_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // ── Settings keys (local only, not in server profile) ───────────────────
  static const String _memberSincePrefsKey = 'profile_member_since_iso';

  static const String _pushNotificationsKey = 'settings_push_notifications';
  static const String _chatNotificationsKey = 'settings_chat_notifications';
  static const String _jobAlertsKey = 'settings_job_alerts';
  static const String _marketAlertsKey = 'settings_market_alerts';
  static const String _servicesAlertsKey = 'settings_services_alerts';
  static const String _communityAlertsKey = 'settings_community_alerts';

  static const String _showOnlineStatusKey = 'settings_show_online_status';
  static const String _biometricLockKey = 'settings_biometric_lock';

  final AppSettingsService _appSettingsService = getIt<AppSettingsService>();
  final MapPreferenceService _mapPreferenceService =
      getIt<MapPreferenceService>();
  final LocationService _locationService = getIt<LocationService>();
  final ImagePicker _imagePicker = ImagePicker();
  final DealHistoryStore _dealHistoryStore = DealHistoryStore();

  DateTime? _memberSince;
  List<DealHistoryEntry> _dealHistoryEntries = const <DealHistoryEntry>[];
  bool _avatarUploading = false;

  bool _pushNotifications = true;
  bool _chatNotifications = true;
  bool _jobAlerts = true;
  bool _marketAlerts = true;
  bool _servicesAlerts = true;
  bool _communityAlerts = true;

  bool _showOnlineStatus = true;
  bool _biometricLock = false;

  @override
  void initState() {
    super.initState();
    _loadLocalSettings();
    _loadDealHistory();
    _mapPreferenceService.initialize();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _pickAndUploadAvatar() async {
    final files = await AppImagePicker.pickImages(
      context,
      picker: _imagePicker,
      remainingSlots: 1,
      imageQuality: 85,
      maxWidth: 1200,
    );
    if (files.isEmpty || !mounted) return;

    // Open crop screen — returns cropped bytes or null if cancelled
    final imageBytes = await files.first.readAsBytes();
    if (!mounted) return;
    // Open crop as overlay — background dims, no new screen
    final croppedBytes = await showGeneralDialog<Uint8List?>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      barrierLabel: '',
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (ctx, anim, _, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(anim), child: child),
      ),
      pageBuilder: (ctx, _, __) => _AvatarCropPage(imageBytes: imageBytes),
    );
    if (croppedBytes == null || !mounted) return;

    setState(() => _avatarUploading = true);
    try {
      final formData = FormData.fromMap({
        'avatar': MultipartFile.fromBytes(
          croppedBytes,
          filename: 'avatar.png',
          contentType: DioMediaType('image', 'png'),
        ),
      });
      final dio = getIt<DioClient>().dio;
      final response = await dio.post(ApiConstants.userProfileAvatar, data: formData);
      final data = response.data as Map<String, dynamic>;
      if (!mounted) return;
      final authBloc = context.read<AuthBloc>();
      final authState = authBloc.state;
      if (authState is AuthAuthenticated) {
        authBloc.add(ProfileUpdatedEvent(
          authState.user.copyWith(avatarUrl: data['avatar_url'] as String?),
        ));
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data as Map<String, dynamic>?)?['message'] as String?
          ?? 'Ошибка загрузки аватарки';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _avatarUploading = false);
    }
  }

  Future<void> _loadLocalSettings() async {
    final prefs = getIt<SharedPreferences>();

    // Prefer the real account creation date from the authenticated user.
    // Fall back to the locally stored date only if createdAt is unavailable.
    final authState = context.read<AuthBloc>().state;
    final userCreatedAt = authState is AuthAuthenticated
        ? authState.user.createdAt
        : null;

    DateTime memberSince;
    if (userCreatedAt != null) {
      memberSince = userCreatedAt;
    } else {
      final memberSinceRaw = prefs.getString(_memberSincePrefsKey);
      if (memberSinceRaw == null || memberSinceRaw.isEmpty) {
        memberSince = DateTime.now();
        await prefs.setString(_memberSincePrefsKey, memberSince.toIso8601String());
      } else {
        memberSince = DateTime.tryParse(memberSinceRaw) ?? DateTime.now();
      }
    }

    if (!mounted) return;
    setState(() {
      _pushNotifications = prefs.getBool(_pushNotificationsKey) ?? true;
      _chatNotifications = prefs.getBool(_chatNotificationsKey) ?? true;
      _jobAlerts = prefs.getBool(_jobAlertsKey) ?? true;
      _marketAlerts = prefs.getBool(_marketAlertsKey) ?? true;
      _servicesAlerts = prefs.getBool(_servicesAlertsKey) ?? true;
      _communityAlerts = prefs.getBool(_communityAlertsKey) ?? true;

      _showOnlineStatus = prefs.getBool(_showOnlineStatusKey) ?? true;
      _biometricLock = prefs.getBool(_biometricLockKey) ?? false;
      _memberSince = memberSince;
    });
  }

  Future<void> _loadDealHistory() async {
    final entries = await _dealHistoryStore.loadEntries();
    if (!mounted) {
      return;
    }
    setState(() {
      _dealHistoryEntries = entries;
    });
  }

  Future<void> _saveProfileInfo(String name, String about) async {
    try {
      final dio = getIt<DioClient>().dio;
      final response = await dio.patch(
        ApiConstants.userProfile,
        data: {
          if (name.isNotEmpty) 'name': name,
          'about': about,
        },
      );
      if (!mounted) return;
      final updated = UserModel.fromJson(response.data as Map<String, dynamic>);
      context.read<AuthBloc>().add(ProfileUpdatedEvent(updated));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.profileSavedSnackbar)),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data as Map<String, dynamic>?)?['message'] as String?
          ?? 'Ошибка сохранения';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _updateBoolSetting(
    String key,
    bool value,
    ValueSetter<bool> apply,
  ) async {
    final prefs = getIt<SharedPreferences>();
    await prefs.setBool(key, value);
    if (!mounted) {
      return;
    }
    setState(() {
      apply(value);
    });
  }

  Future<void> _logout() async {
    final l10n = AppLocalizations.of(context)!;
    final shouldLogout = await AppConfirmDialog.show(
      context: context,
      icon: Icons.logout_rounded,
      title: l10n.profileLogoutDialogTitle,
      body: l10n.profileLogoutConfirm,
      cancelLabel: l10n.commonCancel,
      confirmLabel: l10n.profileLogoutButton,
    );

    if (!shouldLogout || !mounted) return;

    context.read<AuthBloc>().add(LogoutRequested());
  }

  Future<void> _deleteAccount() async {
    final l10n = AppLocalizations.of(context)!;

    // Step 1 — initial warning dialog
    final confirmed = await AppConfirmDialog.showDelete(
      context: context,
      icon: Icons.person_remove_outlined,
      title: l10n.profileDeleteAccountDialogTitle,
      body: l10n.profileDeleteAccountConfirm,
      cancelLabel: l10n.commonCancel,
      confirmLabel: l10n.profileDeleteAccountButton,
    );
    if (!confirmed || !mounted) return;

    // Step 2 — reason + OTP sheet
    final authState = context.read<AuthBloc>().state;
    final phone = authState is AuthAuthenticated ? authState.user.phone : null;
    if (phone == null || phone.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.deleteAccountPhoneRequired)),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _DeleteAccountSheet(
        phone: phone,
        onDelete: (code, reason, detail) async {
          await getIt<AuthRepository>().deleteAccount(
            code: code,
            reason: reason,
            reasonDetail: detail,
          );
          if (sheetContext.mounted) {
            Navigator.of(sheetContext).pop();
          }
          if (mounted) {
            context.read<AuthBloc>().add(SetUnauthenticatedEvent());
          }
        },
      ),
    );
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    await _appSettingsService.setThemeMode(mode);
  }

  Future<void> _setLanguage(String languageCode) async {
    await _appSettingsService.setLanguageCode(languageCode);
  }

  String _mapProviderModeLabel(SchematicMapProvider provider, AppLocalizations l10n) {
    switch (provider) {
      case SchematicMapProvider.yandex:
        return l10n.profileMapYandex;
      case SchematicMapProvider.google:
        return l10n.profileMapGoogle;
      case SchematicMapProvider.auto:
        return l10n.mapProviderAuto;
    }
  }

  String _languageLabel(String code, AppLocalizations l10n) {
    switch (code) {
      case 'en':
        return l10n.profileLangEnglish;
      case 'uz':
        return l10n.profileLangUzbek;
      case 'ru':
      default:
        return l10n.profileLangRussian;
    }
  }

  String _resolveSecurityValue(AuthState state, AppLocalizations l10n) {
    if (state is! AuthAuthenticated) return '';
    final phone = state.user.phone;
    final email = state.user.email;
    if (phone != null && phone.isNotEmpty) return _maskPhone(phone);
    if (email != null && email.isNotEmpty) return _maskEmail(email);
    return '';
  }

  static String _maskPhone(String phone) {
    if (phone.length < 6) return phone;
    final visible = phone.substring(phone.length - 4);
    return '••• $visible';
  }

  static String _maskEmail(String email) {
    final at = email.indexOf('@');
    if (at <= 1) return email;
    return '${email[0]}•••${email.substring(at)}';
  }

  String _themeLabel(ThemeMode mode, AppLocalizations l10n) {
    return mode == ThemeMode.dark ? l10n.profileThemeDark : l10n.profileThemeLight;
  }

  String _memberSinceLabel(AppLocalizations l10n) {
    final since = _memberSince;
    if (since == null) {
      return l10n.profileMemberSinceHoursOnly(1);
    }

    final now = DateTime.now();
    int totalMonths = (now.year - since.year) * 12 + (now.month - since.month);
    if (now.day < since.day) {
      totalMonths -= 1;
    }
    if (totalMonths < 0) {
      totalMonths = 0;
    }

    if (totalMonths >= 12) {
      final years = totalMonths ~/ 12;
      final months = totalMonths % 12;
      return l10n.profileMemberSince(years, months);
    }

    if (totalMonths > 0) {
      return l10n.profileMemberSinceMonthsOnly(totalMonths);
    }

    final diff = now.difference(since);
    if (diff.inDays > 0) {
      return l10n.profileMemberSinceDaysOnly(diff.inDays);
    }

    final hours = diff.inHours > 0 ? diff.inHours : 1;
    return l10n.profileMemberSinceHoursOnly(hours);
  }

  Future<void> _openInfoPage(String title, String message) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SimpleInfoPage(title: title, message: message),
      ),
    );
  }

  Future<void> _openProfileInfoPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: context.read<AuthBloc>(),
          child: _ProfileInfoSettingsPage(
            onAvatarTap: _pickAndUploadAvatar,
            avatarUploading: _avatarUploading,
            onSave: _saveProfileInfo,
          ),
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openNotificationsListPage() async {
    await context.push('/notifications');
  }

  Future<void> _openNotificationsPage() async {
    final l10n = AppLocalizations.of(context)!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ToggleSettingsPage(
          title: l10n.settingsNotificationsTitle,
          items: [
            _ToggleSettingItem(
              title: l10n.settingsPushNotifications,
              initialValue: _pushNotifications,
              onChanged: (value) => _updateBoolSetting(
                _pushNotificationsKey,
                value,
                (v) => _pushNotifications = v,
              ),
            ),
            _ToggleSettingItem(
              title: l10n.settingsChatNotifications,
              initialValue: _chatNotifications,
              onChanged: (value) => _updateBoolSetting(
                _chatNotificationsKey,
                value,
                (v) => _chatNotifications = v,
              ),
            ),
            _ToggleSettingItem(
              title: l10n.settingsJobNotifications,
              initialValue: _jobAlerts,
              onChanged: (value) => _updateBoolSetting(
                _jobAlertsKey,
                value,
                (v) => _jobAlerts = v,
              ),
            ),
            _ToggleSettingItem(
              title: l10n.settingsMarketNotifications,
              initialValue: _marketAlerts,
              onChanged: (value) => _updateBoolSetting(
                _marketAlertsKey,
                value,
                (v) => _marketAlerts = v,
              ),
            ),
            _ToggleSettingItem(
              title: l10n.settingsServicesNotifications,
              initialValue: _servicesAlerts,
              onChanged: (value) => _updateBoolSetting(
                _servicesAlertsKey,
                value,
                (v) => _servicesAlerts = v,
              ),
            ),
            _ToggleSettingItem(
              title: l10n.settingsCommunityNotifications,
              initialValue: _communityAlerts,
              onChanged: (value) => _updateBoolSetting(
                _communityAlertsKey,
                value,
                (v) => _communityAlerts = v,
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openAgentPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _AgentSettingsPage(),
      ),
    );
  }

  Future<void> _openPrivacyPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _PrivacySettingsPage(),
      ),
    );
    // Sync local cached value from updated AuthBloc state
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated && mounted) {
      setState(() {
        _showOnlineStatus = authState.user.showOnlineStatus;
      });
    }
  }

  Future<void> _openLanguagePage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _LanguageSettingsPage(),
      ),
    );
    setState(() {}); // refresh language label in settings list
  }

  Future<void> _updateCurrency(String currency) async {
    await context.read<CurrencyCubit>().changeCurrency(currency);
    if (!mounted) return;

    final currencyCubitState = context.read<CurrencyCubit>().state;
    if (currencyCubitState is CurrencyCubitSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.settingsCurrencyUpdated)),
      );
    } else if (currencyCubitState is CurrencyCubitError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(currencyCubitState.message)),
      );
    }
  }

  Future<void> _openCurrencyPage() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return;
    final currentCurrency = authState.user.currency;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SingleChoicePage<String>(
          title: AppLocalizations.of(context)!.settingsCurrencyTitle,
          current: currentCurrency,
          options: const ['USD', 'UZS', 'RUB'],
          labelOf: (currency) {
            switch (currency) {
              case 'USD':
                return 'USD (\$)';
              case 'UZS':
                return 'UZS (so\'m)';
              case 'RUB':
                return 'RUB (₽)';
              default:
                return currency;
            }
          },
          onSelected: _updateCurrency,
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openThemePage() async {
    final l10n = AppLocalizations.of(context)!;
    final selected = _appSettingsService.themeMode == ThemeMode.dark
        ? ThemeMode.dark
        : ThemeMode.light;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SingleChoicePage<ThemeMode>(
          title: l10n.settingsThemeTitle,
          current: selected,
          options: const [ThemeMode.light, ThemeMode.dark],
          labelOf: (mode) => _themeLabel(mode, l10n),
          onSelected: _setThemeMode,
        ),
      ),
    );
  }

  Future<void> _openMapProviderPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _MapProviderSettingsPage(),
      ),
    );
    setState(() {}); // refresh display value in settings list
  }

  Future<void> _openOptimizationPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _OptimizationSettingsPage(),
      ),
    );
    setState(() {});
  }

  Future<void> _openSecurityPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: context.read<AuthBloc>(),
          child: _SecuritySettingsPage(
            initialBiometricLock: _biometricLock,
            onBiometricChanged: (value) => _updateBoolSetting(
              _biometricLockKey,
              value,
              (v) => _biometricLock = v,
            ),
          ),
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  void _openDealDetails(DealHistoryEntry entry) {
    if (entry.dealType == 'job' && entry.jobId != null) {
      context.push(RouteNames.getJobDetailsPath(entry.jobId!));
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.profileDealDetailsJobsOnly),
      ),
    );
  }

  Future<void> _openOrderHistoryPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _OrderHistoryPage(
          entries: _dealHistoryEntries,
          onOpenOrder: _openDealDetails,
        ),
      ),
    );
  }

  Future<void> _openListingsPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const UserListingsPage(isOwner: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_appSettingsService, _mapPreferenceService]),
      builder: (context, _) {
        final l10n = AppLocalizations.of(context)!;
        final notificationsEnabled =
            _pushNotifications ||
            _chatNotifications ||
            _jobAlerts ||
            _marketAlerts ||
            _servicesAlerts ||
            _communityAlerts;

        return Scaffold(
          backgroundColor: const Color(0xFFF1F5FA),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BlocBuilder<AuthBloc, AuthState>(
                    builder: (context, state) {
                      final user = state is AuthAuthenticated ? state.user : null;
                      return _ProfileHeader(
                        avatarUrl: user?.avatarUrl,
                        userName: user?.name ?? l10n.profileDefaultUsername,
                        memberBadge: _memberSinceLabel(l10n),
                        about: user?.about,
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  _ReviewStatsSection(),
                  const SizedBox(height: 16),
                  _TopActionButton(
                    icon: Icons.history_rounded,
                    title: l10n.profileOrderHistory,
                    value: _dealHistoryEntries.isEmpty
                        ? l10n.commonEmpty
                        : '${_dealHistoryEntries.length}',
                    onTap: _openOrderHistoryPage,
                  ),
                  const SizedBox(height: 10),
                  _TopActionButton(
                    icon: Icons.storefront_outlined,
                    title: l10n.profileListings,
                    onTap: _openListingsPage,
                  ),
                  const SizedBox(height: 14),
                  BlocBuilder<AuthBloc, AuthState>(
                    builder: (context, state) => _SettingsGroupCard(
                      title: l10n.profileSectionAccount,
                      rows: [
                        _SettingsRowData(
                          icon: Icons.person_outline,
                          title: l10n.profilePersonalInfo,
                          value: state is AuthAuthenticated
                              ? state.user.name
                              : l10n.profileDefaultUsername,
                          onTap: _openProfileInfoPage,
                        ),
                        _SettingsRowData(
                          icon: Icons.security_outlined,
                          title: l10n.securityTitle,
                          value: _resolveSecurityValue(state, l10n),
                          onTap: _openSecurityPage,
                        ),
                        _SettingsRowData(
                          icon: Icons.lock_outline,
                          title: l10n.profilePrivacy,
                          onTap: _openPrivacyPage,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SettingsGroupCard(
                    title: l10n.profileProfessional,
                    rows: [
                      _SettingsRowData(
                        icon: Icons.badge_outlined,
                        title: l10n.profileAgentSectionTitle,
                        onTap: _openAgentPage,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  BlocBuilder<AuthBloc, AuthState>(
                    builder: (context, state) {
                      final userCurrency = state is AuthAuthenticated ? state.user.currency : 'UZS';
                      return _SettingsGroupCard(
                        title: l10n.profileSectionPreferences,
                        rows: [
                          _SettingsRowData(
                            icon: Icons.language,
                            title: l10n.settingsLanguageTitle,
                            value: _languageLabel(_appSettingsService.languageCode, l10n),
                            onTap: _openLanguagePage,
                          ),
                          _SettingsRowData(
                            icon: Icons.monetization_on_outlined,
                            title: l10n.settingsCurrencyTitle,
                            value: userCurrency,
                            onTap: _openCurrencyPage,
                          ),
                          _SettingsRowData(
                            icon: Icons.notifications_none,
                            title: l10n.settingsNotificationsTitle,
                            value: notificationsEnabled ? l10n.commonOn : l10n.commonOff,
                            onTap: _openNotificationsPage,
                          ),
                          _SettingsRowData(
                            icon: Icons.tune_rounded,
                            title: l10n.profileSectionOptimization,
                            onTap: _openOptimizationPage,
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _SettingsGroupCard(
                    title: l10n.profileSectionSupport,
                    rows: [
                      _SettingsRowData(
                        icon: Icons.devices_outlined,
                        title: l10n.profileDeviceSessions,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BlocProvider(
                              create: (_) => getIt<SessionsBloc>()
                                ..add(const SessionsLoadRequested()),
                              child: const SessionsPage(),
                            ),
                          ),
                        ),
                      ),
                      _SettingsRowData(
                        icon: Icons.privacy_tip_outlined,
                        title: l10n.profileLegalPrivacy,
                        onTap: () => LegalLinks.openPrivacyPolicy(),
                      ),
                      _SettingsRowData(
                        icon: Icons.description_outlined,
                        title: l10n.profileLegalTerms,
                        onTap: () => LegalLinks.openTermsOfService(),
                      ),
                      _SettingsRowData(
                        icon: Icons.logout,
                        title: l10n.profileLogoutMenuItem,
                        onTap: _logout,
                      ),
                      _SettingsRowData(
                        icon: Icons.delete_forever_outlined,
                        title: l10n.profileDeleteAccount,
                        onTap: _deleteAccount,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final String? avatarUrl;
  final String userName;
  final String memberBadge;
  final String? about;

  const _ProfileHeader({
    required this.avatarUrl,
    required this.userName,
    required this.memberBadge,
    this.about,
  });

  @override
  Widget build(BuildContext context) {
    Widget avatar;
    if (avatarUrl != null && avatarUrl!.isNotEmpty) {
      final resolvedUrl = ApiConstants.resolveMediaUrl(avatarUrl!);
      avatar = CachedNetworkImage(
        key: ValueKey(resolvedUrl),
        imageUrl: resolvedUrl,
        imageBuilder: (context, imageProvider) => CircleAvatar(
          radius: 52,
          backgroundImage: imageProvider,
        ),
        placeholder: (context, url) => const CircleAvatar(
          radius: 52,
          backgroundColor: Color(0xFF2E6DA4),
          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
        ),
        errorWidget: (context, url, error) => const CircleAvatar(
          radius: 52,
          backgroundColor: Color(0xFF2E6DA4),
          child: Icon(Icons.person_outline, size: 44, color: Colors.white),
        ),
      );
    } else {
      avatar = const CircleAvatar(
        radius: 52,
        backgroundColor: Color(0xFF2E6DA4),
        child: Icon(Icons.person_outline, size: 44, color: Colors.white),
      );
    }

    return Column(
      children: [
        Center(child: avatar),
        const SizedBox(height: 14),
        Text(
          userName,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AdaptiveFonts.soraLike(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1E3552),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFF2E6DA4).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFD8E2ED)),
          ),
          child: Text(
            memberBadge,
            style: AdaptiveFonts.soraLike(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF2E6DA4),
            ),
          ),
        ),
        if (about != null && about!.isNotEmpty) ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              about!,
              textAlign: TextAlign.center,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF7A8EA4),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ReviewStatsSection extends StatefulWidget {
  const _ReviewStatsSection();

  @override
  State<_ReviewStatsSection> createState() => _ReviewStatsSectionState();
}

class _ReviewStatsSectionState extends State<_ReviewStatsSection> {
  Map<String, dynamic>? _stats;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final resp = await getIt<DioClient>().dio.get(
        ApiConstants.userProfileReviewStats,
      );
      if (mounted) {
        setState(() {
          _stats = Map<String, dynamic>.from(resp.data as Map);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  double? _avg(String key) {
    final v = (_stats?[key] as Map?)?['avg_rating'];
    if (v == null) return null;
    return (v as num).toDouble();
  }

  int _count(String key) {
    final v = (_stats?[key] as Map?)?['count'];
    if (v == null) return 0;
    return (v as num).toInt();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isNarrow = width < 410;

        return GridView.count(
          crossAxisCount: 2,
          childAspectRatio: isNarrow ? 1.18 : 1.65,
          mainAxisSpacing: 7,
          crossAxisSpacing: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _ReviewStatsCard(
              title: l10n.settingsJobNotifications,
              category: 'job',
              accentColor: const Color(0xFF2E6DA4),
              avgRating: _loading ? null : _avg('job'),
              completedCount: _count('job'),
              targetCount: 200,
              detailsSuffix: l10n.profileCompletedDealsSuffix,
              isLoading: _loading,
            ),
            _ReviewStatsCard(
              title: l10n.settingsMarketNotifications,
              category: 'market',
              accentColor: const Color(0xFF2DB589),
              avgRating: _loading ? null : _avg('market'),
              completedCount: _count('market'),
              targetCount: 200,
              detailsSuffix: l10n.profileCompletedDealsSuffix,
              isLoading: _loading,
            ),
            _ReviewStatsCard(
              title: l10n.settingsServicesNotifications,
              category: 'service',
              accentColor: const Color(0xFFE3A22E),
              avgRating: _loading ? null : _avg('service'),
              completedCount: _count('service'),
              targetCount: 200,
              detailsSuffix: l10n.profileCompletedDealsSuffix,
              isLoading: _loading,
            ),
            _ReviewStatsCard(
              title: l10n.profileCommunitySection,
              category: 'community',
              accentColor: const Color(0xFFE26B47),
              avgRating: _loading ? null : _avg('community'),
              completedCount: _count('community'),
              targetCount: 200,
              detailsSuffix: l10n.profileJoinedEventsSuffix,
              isLoading: _loading,
            ),
          ],
        );
      },
    );
  }
}

class _ReviewStatsCard extends StatelessWidget {
  final String title;
  final String category;
  final Color accentColor;
  final double? avgRating;
  final int completedCount;
  final int targetCount;
  final String detailsSuffix;
  final bool isLoading;

  const _ReviewStatsCard({
    required this.title,
    required this.category,
    required this.accentColor,
    required this.avgRating,
    required this.completedCount,
    required this.targetCount,
    required this.detailsSuffix,
    this.isLoading = false,
  });

  double get _progress {
    if (targetCount <= 0) {
      return 0;
    }
    final value = completedCount / targetCount;
    return value.clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 175;

        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push(RouteNames.getProfileCategoryReviewsPath(category)),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD8E2ED)),
              ),
              padding: EdgeInsets.fromLTRB(
                isCompact ? 8 : 10,
                isCompact ? 6 : 5,
                isCompact ? 8 : 10,
                isCompact ? 6 : 5,
              ),
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    margin: EdgeInsets.only(top: isCompact ? 4 : 5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentColor,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: isCompact ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: AdaptiveFonts.soraLike(
                        fontSize: isCompact ? 12 : 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF7A8EA4),
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.only(left: isCompact ? 4 : 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: isCompact ? 3 : 5),
                    Row(
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: isCompact ? 14 : 16,
                          color: isLoading || avgRating == null
                              ? const Color(0xFFD8E2ED)
                              : const Color(0xFF2E6DA4),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isLoading
                              ? '—'
                              : avgRating != null
                                  ? avgRating!.toStringAsFixed(1)
                                  : '—',
                          style: AdaptiveFonts.soraLike(
                            fontSize: isCompact ? 26 : 31,
                            fontWeight: FontWeight.w700,
                            color: isLoading || avgRating == null
                                ? const Color(0xFFD8E2ED)
                                : const Color(0xFF1E3552),
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: isCompact ? 3 : 4),
                    Padding(
                      padding: EdgeInsets.only(right: isCompact ? 4 : 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: _progress,
                          minHeight: isCompact ? 3 : 4,
                          backgroundColor: const Color(0xFFD8E2ED),
                          valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                        ),
                      ),
                    ),
                    SizedBox(height: isCompact ? 3 : 4),
                    Text(
                      '$completedCount $detailsSuffix',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AdaptiveFonts.soraLike(
                        fontSize: isCompact ? 10 : 11,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF7A8EA4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
          ),
        );
      },
    );
  }
}

class _TopActionButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? value;
  final Future<void> Function() onTap;

  const _TopActionButton({
    required this.icon,
    required this.title,
    required this.onTap,
    this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD8E2ED)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: _SettingsRow(
        row: _SettingsRowData(
          icon: icon,
          title: title,
          value: value,
          onTap: onTap,
        ),
      ),
    );
  }
}

class _OrderHistoryPage extends StatefulWidget {
  final List<DealHistoryEntry> entries;
  final ValueChanged<DealHistoryEntry> onOpenOrder;

  const _OrderHistoryPage({required this.entries, required this.onOpenOrder});

  @override
  State<_OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _DeletedListingHistoryItem {
  const _DeletedListingHistoryItem({
    required this.type,
    required this.id,
    required this.title,
    required this.description,
    required this.createdAt,
  });

  final String type;
  final String id;
  final String title;
  final String description;
  final DateTime? createdAt;

  factory _DeletedListingHistoryItem.fromJson(Map<String, dynamic> json) {
    return _DeletedListingHistoryItem(
      type: (json['type'] as String? ?? '').toLowerCase(),
      id: '${json['id'] ?? ''}',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
    );
  }
}

class _OrderHistoryPageState extends State<_OrderHistoryPage> {
  final Map<String, _OrderHistoryResolvedData> _resolvedByKey =
      <String, _OrderHistoryResolvedData>{};
  String? _currentUserId;
  List<_DeletedListingHistoryItem> _deletedListings =
      const <_DeletedListingHistoryItem>[];
  bool _loadingDeleted = true;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      _currentUserId = authState.user.id.toString();
    }
    _loadResolvedDetails();
    _loadDeletedListings();
  }

  Future<void> _loadDeletedListings() async {
    try {
      final raw = await getIt<ListingLifecycleApi>().fetchMyListingHistory();
      if (!mounted) return;
      setState(() {
        _deletedListings = raw
            .map(_DeletedListingHistoryItem.fromJson)
            .toList(growable: false);
        _loadingDeleted = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingDeleted = false);
    }
  }

  void _openDeletedListing(_DeletedListingHistoryItem item) {
    final Widget? page = switch (item.type) {
      'job' => JobDetailsPage(jobId: item.id),
      'market' => ProductDetailsPage(productId: item.id),
      'service' => ServiceDetailsPage(serviceId: item.id),
      _ => null,
    };
    if (page == null) {
      if (item.type == 'note' ||
          item.type == 'request' ||
          item.type == 'event') {
        _showDeletedListingPreview(item);
      }
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  void _showDeletedListingPreview(_DeletedListingHistoryItem item) {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title.isEmpty ? l10n.profileDeletedListings : item.title,
                style: AdaptiveFonts.soraLike(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
              if (item.description.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  item.description,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 14,
                    color: const Color(0xFF7A8EA4),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                l10n.listingDeletedBadge,
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF7A838D),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _loadResolvedDetails() async {
    for (final entry in widget.entries) {
      if (entry.dealType != 'job' || entry.jobId == null) {
        continue;
      }

      try {
        final job = await getIt<GetJobDetailsUseCase>()(
          entry.jobId!.toString(),
        ).then((r) => r.fold((f) => throw f, (v) => v));
        final reviews = await getIt<GetJobDealReviewsUseCase>()(
          entry.dealId.toString(),
        ).then((r) => r.fold((_) => <Map<String, dynamic>>[], (v) => v));

        final matchedReview = _selectMatchingReview(entry, reviews);
        final resolved = _OrderHistoryResolvedData(
          title: job.title.trim(),
          description:
              (job.shortDescription.trim().isNotEmpty
                      ? job.shortDescription
                      : job.description)
                  .trim(),
          reviewerName: (matchedReview?['authorName'] ?? '').toString().trim(),
          rating:
              int.tryParse((matchedReview?['rating'] ?? '').toString()) ??
              entry.rating,
          comment:
              ((matchedReview?['body'] ?? '').toString().trim().isNotEmpty
                      ? (matchedReview?['body'] ?? '').toString()
                      : entry.reviewComment)
                  .trim(),
        );

        if (!mounted) {
          return;
        }

        setState(() {
          _resolvedByKey[entry.identityKey] = resolved;
        });
      } catch (_) {
        // Keep fallback local values when remote details are unavailable.
      }
    }
  }

  Map<String, dynamic>? _selectMatchingReview(
    DealHistoryEntry entry,
    List<Map<String, dynamic>> reviews,
  ) {
    if (reviews.isEmpty) {
      return null;
    }

    final expectedOppositeRole = switch ((entry.currentUserRole ?? '')
      .trim()
      .toLowerCase()) {
      'customer' => 'contractor',
      'contractor' => 'customer',
      _ => '',
    };

    if (expectedOppositeRole.isNotEmpty) {
      final byRole = reviews.firstWhere(
        (review) =>
            (review['authorRole'] ?? '').toString().trim().toLowerCase() ==
            expectedOppositeRole,
        orElse: () => const <String, dynamic>{},
      );
      if (byRole.isNotEmpty) {
        return byRole;
      }
    }

    final currentUserId = _currentUserId;
    if (currentUserId != null && currentUserId.isNotEmpty) {
      final opposite = reviews.firstWhere((review) {
        final authorId = (review['authorUserId'] ?? '').toString().trim();
        return authorId.isNotEmpty && authorId != currentUserId;
      }, orElse: () => const <String, dynamic>{});
      if (opposite.isNotEmpty) {
        return opposite;
      }
    }

    final localComment = entry.reviewComment.trim();
    final localRating = entry.rating;

    for (final review in reviews) {
      final reviewRating = int.tryParse((review['rating'] ?? '').toString());
      final reviewBody = (review['body'] ?? '').toString().trim();
      final ratingMatches =
          localRating != null &&
          reviewRating != null &&
          localRating == reviewRating;
      final commentMatches =
          localComment.isNotEmpty &&
          reviewBody.isNotEmpty &&
          localComment == reviewBody;

      if (ratingMatches || commentMatches) {
        return review;
      }
    }

    return reviews.first;
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    final currentUserName = authState is AuthAuthenticated
        ? authState.user.name
        : AppLocalizations.of(context)!.profileDefaultUsername;

    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5FA),
      appBar: AppBar(title: Text(l10n.profileOrderHistory)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _OrderHistorySection(
                entries: widget.entries,
                onOpenOrder: widget.onOpenOrder,
                resolvedByKey: _resolvedByKey,
                fallbackReviewerName: currentUserName,
              ),
              const SizedBox(height: 22),
              Text(
                l10n.profileDeletedListings,
                style: AdaptiveFonts.soraLike(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
              const SizedBox(height: 10),
              if (_loadingDeleted)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_deletedListings.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFD8E2ED)),
                  ),
                  child: Text(
                    l10n.profileDeletedListingsEmpty,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 14,
                      color: const Color(0xFF7A8EA4),
                    ),
                  ),
                )
              else
                for (final item in _deletedListings) ...[
                  _DeletedListingHistoryCard(
                    item: item,
                    onView: () => _openDeletedListing(item),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DeletedListingHistoryCard extends StatelessWidget {
  const _DeletedListingHistoryCard({
    required this.item,
    required this.onView,
  });

  final _DeletedListingHistoryItem item;
  final VoidCallback onView;

  String _typeLabel(AppLocalizations l10n) {
    return switch (item.type) {
      'job' => l10n.profileStatsJobs,
      'market' => l10n.profileStatsMarket,
      'service' => l10n.profileStatsServices,
      'note' => l10n.listingTypeNote,
      'request' => l10n.listingTypeRequest,
      'event' => l10n.listingTypeEvent,
      _ => item.type,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD8E2ED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FA),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _typeLabel(l10n),
                  style: AdaptiveFonts.soraLike(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                l10n.listingDeletedBadge,
                style: AdaptiveFonts.soraLike(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF7A838D),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.title.isEmpty ? l10n.profileDeletedListings : item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AdaptiveFonts.soraLike(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1E3552),
            ),
          ),
          if (item.description.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              item.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                color: const Color(0xFF7A8EA4),
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: OutlinedButton(
              onPressed: onView,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: Color(0xFFD8E2ED)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Text(
                l10n.profileViewListingOnly,
                style: AdaptiveFonts.almaraiLike(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderHistorySection extends StatelessWidget {
  final List<DealHistoryEntry> entries;
  final ValueChanged<DealHistoryEntry> onOpenOrder;
  final Map<String, _OrderHistoryResolvedData> resolvedByKey;
  final String fallbackReviewerName;

  const _OrderHistorySection({
    required this.entries,
    required this.onOpenOrder,
    required this.resolvedByKey,
    required this.fallbackReviewerName,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final visibleEntries = entries.take(12).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.profileOrderHistory,
          style: AdaptiveFonts.soraLike(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1E3552),
          ),
        ),
        const SizedBox(height: 10),
        if (visibleEntries.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD8E2ED)),
            ),
            child: Text(
              l10n.profileOrderHistoryEmpty,
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                color: const Color(0xFF7A8EA4),
              ),
            ),
          )
        else
          for (final entry in visibleEntries) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD8E2ED)),
              ),
              child: _OrderHistoryCard(
                entry: entry,
                onOpenOrder: onOpenOrder,
                resolvedData: resolvedByKey[entry.identityKey],
                fallbackReviewerName: fallbackReviewerName,
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _OrderHistoryCard extends StatelessWidget {
  final DealHistoryEntry entry;
  final ValueChanged<DealHistoryEntry> onOpenOrder;
  final _OrderHistoryResolvedData? resolvedData;
  final String fallbackReviewerName;

  const _OrderHistoryCard({
    required this.entry,
    required this.onOpenOrder,
    required this.resolvedData,
    required this.fallbackReviewerName,
  });

  String _statusLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    switch (entry.status) {
      case 'completed':
      case 'auto_completed':
        return l10n.profileStatusCompleted;
      case 'cancelled':
        return l10n.profileStatusCancelled;
      case 'conflict':
        return l10n.profileStatusConflict;
      case 'one_side_confirmed':
        return l10n.profileStatusOneSideConfirmed;
      default:
        return entry.status;
    }
  }

  Color _statusColor() {
    switch (entry.status) {
      case 'completed':
      case 'auto_completed':
        return const Color(0xFF2E7D62);
      case 'cancelled':
      case 'conflict':
        return const Color(0xFFB6453A);
      default:
        return const Color(0xFF64748B);
    }
  }

  String _formattedDate() {
    final date = entry.updatedAt;
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day.$month.$year $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final resolvedTitle = resolvedData?.title.trim();
    final resolvedDescription = resolvedData?.description.trim();
    final orderId = entry.jobId ?? entry.dealId;
    final title = (resolvedTitle != null && resolvedTitle.isNotEmpty)
        ? resolvedTitle
        : l10n.profileOrderNumber(orderId);
    final description =
        (resolvedDescription != null && resolvedDescription.isNotEmpty)
        ? resolvedDescription
        : '';

    final rating = resolvedData?.rating ?? entry.rating;
    final reviewStars = rating == null
        ? ''
        : ('?' * rating + '?' * (5 - rating));
    final reviewerName = (resolvedData?.reviewerName.trim().isNotEmpty ?? false)
        ? resolvedData!.reviewerName.trim()
        : fallbackReviewerName;
    final reviewComment = (resolvedData?.comment.trim().isNotEmpty ?? false)
        ? resolvedData!.comment.trim()
        : entry.reviewComment.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onOpenOrder(entry),
            child: Ink(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD8E2ED)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1E3552),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _statusColor().withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _statusLabel(context),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _statusColor(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (description.isNotEmpty) ...[
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 13,
                        color: const Color(0xFF7A8EA4),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _formattedDate(),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 12,
                            color: const Color(0xFF7A8EA4),
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: const Color(0xFF7A8EA4),
                        size: 18,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (rating != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFD8E2ED)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.profileReviewUser(reviewerName),
                        style: AdaptiveFonts.soraLike(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E3552),
                        ),
                      ),
                    ),
                    Text(
                      reviewStars,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF2F6EA9),
                      ),
                    ),
                  ],
                ),
                if (reviewComment.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    reviewComment,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 13,
                      color: const Color(0xFF7A8EA4),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _OrderHistoryResolvedData {
  final String title;
  final String description;
  final String reviewerName;
  final int? rating;
  final String comment;

  const _OrderHistoryResolvedData({
    required this.title,
    required this.description,
    required this.reviewerName,
    required this.rating,
    required this.comment,
  });
}

class _SettingsGroupCard extends StatelessWidget {
  final String? title;
  final List<_SettingsRowData> rows;

  const _SettingsGroupCard({this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD8E2ED)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        children: [
          if (title != null) ...[
            Text(
              title!,
              style: AdaptiveFonts.soraLike(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF7A8EA4),
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (int i = 0; i < rows.length; i++) ...[
            _SettingsRow(row: rows[i]),
            if (i != rows.length - 1)
              const Divider(
                height: 1,
                thickness: 0.8,
                color: Color(0xFFD8E2ED),
              ),
          ],
        ],
      ),
    );
  }
}

class _SettingsRowData {
  final IconData icon;
  final String title;
  final String? value;
  final Widget? trailing;
  final Future<void> Function()? onTap;

  const _SettingsRowData({
    required this.icon,
    required this.title,
    required this.onTap,
    this.value,
    this.trailing,
  });
}

class _SettingsRow extends StatelessWidget {
  final _SettingsRowData row;

  const _SettingsRow({required this.row});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: row.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF2E6DA4).withValues(alpha: 0.10),
              ),
              child: Icon(row.icon, size: 20, color: const Color(0xFF2E6DA4)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                row.title,
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
            if (row.trailing != null) ...[
              row.trailing!,
            ] else ...[
              if (row.value != null && row.value!.isNotEmpty) ...[
                Text(
                  row.value!,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF7A8EA4),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              const Icon(Icons.chevron_right_rounded, color: Color(0xFFD8E2ED), size: 20),
            ],
          ],
        ),
      ),
    );
  }
}

class _SecuritySettingsPage extends StatefulWidget {
  final bool initialBiometricLock;
  final Future<void> Function(bool) onBiometricChanged;

  const _SecuritySettingsPage({
    required this.initialBiometricLock,
    required this.onBiometricChanged,
  });

  @override
  State<_SecuritySettingsPage> createState() => _SecuritySettingsPageState();
}

class _SecuritySettingsPageState extends State<_SecuritySettingsPage> {
  late bool _biometricLock;

  // Linked social providers — loaded once when the page opens.
  bool _providersLoading = true;
  bool _hasGoogle = false;
  bool _hasApple  = false;
  String? _googleDisplayName;
  String? _appleDisplayName;

  @override
  void initState() {
    super.initState();
    _biometricLock = widget.initialBiometricLock;
    _loadLinkedProviders();
  }

  Future<void> _loadLinkedProviders() async {
    try {
      final providers = await getIt<GetLinkedProvidersUseCase>()();
      if (!mounted) return;
      setState(() {
        for (final p in providers) {
          final id     = p['provider'] as String;
          final linked = p['linked']   as bool? ?? false;
          final name   = p['display_name'] as String?;
          if (id == 'google') { _hasGoogle = linked; _googleDisplayName = name; }
          if (id == 'apple')  { _hasApple  = linked; _appleDisplayName  = name; }
        }
        _providersLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _providersLoading = false);
    }
  }

  Future<void> _openLinkedProviders() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LinkedProvidersPage(
          getLinkedProviders: getIt<GetLinkedProvidersUseCase>(),
          linkProvider: getIt<LinkProviderUseCase>(),
          unlinkProvider: getIt<UnlinkProviderUseCase>(),
        ),
      ),
    );
    // Refresh linked state after returning from the page.
    _loadLinkedProviders();
  }

  static String _maskPhone(String phone) {
    if (phone.length < 6) return phone;
    return '${phone.substring(0, 3)} •••• ${phone.substring(phone.length - 4)}';
  }

  static String _maskEmail(String email) {
    final at = email.indexOf('@');
    if (at <= 1) return email;
    return '${email[0]}•••${email.substring(at)}';
  }

  void _showComingSoon(BuildContext context, AppLocalizations l10n) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.contactsComingSoon,
            style: AdaptiveFonts.soraLike(fontSize: 14, color: Colors.white)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _onUserUpdated(BuildContext ctx, User updated) {
    ctx.read<AuthBloc>().add(ProfileUpdatedEvent(updated));
    setState(() {});
  }

  void _showChangePhone(BuildContext ctx) async {
    final authBloc = ctx.read<AuthBloc>();
    final updated = await Navigator.of(ctx).push<User>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: authBloc,
          child: const _ChangePhonePage(),
        ),
      ),
    );
    if (updated != null && ctx.mounted) {
      _onUserUpdated(ctx, updated);
      final l10n = AppLocalizations.of(ctx)!;
      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
        content: Text(l10n.securityPhoneChanged,
            style: AdaptiveFonts.soraLike(fontSize: 13)),
        backgroundColor: _kSecSuccess,
        behavior: SnackBarBehavior.fixed,
      ));
    }
  }

  void _showChangeEmail(BuildContext ctx) async {
    final authBloc = ctx.read<AuthBloc>();
    final updated = await Navigator.of(ctx).push<User>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: authBloc,
          child: const _ChangeEmailPage(),
        ),
      ),
    );
    if (updated != null && ctx.mounted) {
      _onUserUpdated(ctx, updated);
      final l10n = AppLocalizations.of(ctx)!;
      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
        content: Text(l10n.securityEmailChanged,
            style: AdaptiveFonts.soraLike(fontSize: 13)),
        backgroundColor: _kSecSuccess,
        behavior: SnackBarBehavior.fixed,
      ));
    }
  }

  void _showChangePassword(BuildContext ctx, String? phone) {
    if (phone == null || phone.isEmpty) {
      _showComingSoon(ctx, AppLocalizations.of(ctx)!);
      return;
    }
    Navigator.of(ctx).push(
      MaterialPageRoute(
        builder: (_) => _ChangePasswordPage(phone: phone),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _SettingsPageScaffold(
      title: l10n.securityTitle,
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          final user = state is AuthAuthenticated ? state.user : null;
          final phone = user?.phone;
          final email = user?.email;
          final hasPhone = phone != null && phone.isNotEmpty;
          final hasEmail = email != null && email.isNotEmpty;
          final bool hasGoogle = _hasGoogle;
          final bool hasApple  = _hasApple;
          final bool hasPassword = hasPhone;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Phone ─────────────────────────────────────────────
              Text(l10n.contactsPhoneLabel,
                  style: AdaptiveFonts.soraLike(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4))),
              const SizedBox(height: 6),
              _ContactField(
                leading: const Icon(Icons.phone_outlined, size: 20),
                value: hasPhone ? _maskPhone(phone) : null,
                isLinked: hasPhone,
                notLinkedLabel: l10n.contactsNotLinked,
                actionLabel: hasPhone ? l10n.contactsChangeButton : l10n.contactsLinkButton,
                onTap: () => _showChangePhone(context),
              ),
              const SizedBox(height: 12),

              // ── Email ──────────────────────────────────────────────
              Text(l10n.contactsEmailLabel,
                  style: AdaptiveFonts.soraLike(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4))),
              const SizedBox(height: 6),
              _ContactField(
                leading: const Icon(Icons.email_outlined, size: 20),
                value: hasEmail ? _maskEmail(email) : null,
                isLinked: hasEmail,
                notLinkedLabel: l10n.contactsNotLinked,
                actionLabel: hasEmail ? l10n.contactsChangeButton : l10n.contactsLinkButton,
                onTap: () => _showChangeEmail(context),
              ),
              const SizedBox(height: 20),

              // ── Sign in with ───────────────────────────────────────
              Text(l10n.contactsSignInSection,
                  style: AdaptiveFonts.soraLike(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4), letterSpacing: 0.6)),
              const SizedBox(height: 8),
              _ContactField(
                leading: Image.asset('assets/logos/GoogleG_FullColor_RGB.png', width: 22, height: 22),
                value: hasGoogle ? (_googleDisplayName ?? 'Google') : 'Google',
                isLinked: hasGoogle,
                notLinkedLabel: l10n.contactsNotLinked,
                actionLabel: hasGoogle ? l10n.contactsChangeButton : l10n.contactsLinkButton,
                loading: _providersLoading,
                onTap: _openLinkedProviders,
              ),
              const SizedBox(height: 10),
              _ContactField(
                leading: SvgPicture.asset('assets/logos/apple.svg', width: 22, height: 22),
                value: hasApple ? (_appleDisplayName ?? 'Apple') : 'Apple',
                isLinked: hasApple,
                notLinkedLabel: l10n.contactsNotLinked,
                actionLabel: hasApple ? l10n.contactsChangeButton : l10n.contactsLinkButton,
                loading: _providersLoading,
                onTap: _openLinkedProviders,
              ),
              const SizedBox(height: 20),

              // ── Password ───────────────────────────────────────────
              Text(l10n.contactsPasswordSection,
                  style: AdaptiveFonts.soraLike(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4), letterSpacing: 0.6)),
              const SizedBox(height: 8),
              _ContactField(
                leading: const Icon(Icons.lock_outline_rounded, size: 20),
                value: hasPassword ? '••••••••' : null,
                isLinked: hasPassword,
                notLinkedLabel: l10n.contactsPasswordNotSet,
                actionLabel: hasPassword ? l10n.contactsPasswordChange : l10n.contactsLinkButton,
                onTap: () => _showChangePassword(context, phone),
              ),
              const SizedBox(height: 20),

              // ── Device Security ────────────────────────────────────
              Text(l10n.securityDeviceSection,
                  style: AdaptiveFonts.soraLike(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4), letterSpacing: 0.6)),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5FA),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD8E2ED)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.fingerprint, size: 22, color: Color(0xFF7A8EA4)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l10n.settingsBiometricLock,
                              style: AdaptiveFonts.soraLike(fontSize: 14, fontWeight: FontWeight.w500, color: const Color(0xFF1E3552))),
                          Text(l10n.settingsBiometricComingSoon,
                              style: AdaptiveFonts.soraLike(fontSize: 12, color: const Color(0xFF7A8EA4))),
                        ],
                      ),
                    ),
                    Switch(
                      value: _biometricLock,
                      onChanged: (v) {
                        setState(() => _biometricLock = v);
                        widget.onBiometricChanged(v);
                      },
                      activeColor: const Color(0xFF2E6DA4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Info banner ────────────────────────────────────────
              _HintBanner(
                icon: Icons.info_outline_rounded,
                text: l10n.profileChangeContactsInfo,
                type: _HintType.info,
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─── Design tokens (shared by security pages) ──────────────────────────────
const _kSecBg      = Color(0xFFF1F5FA);
const _kSecCard    = Color(0xFFF7F9FC);
const _kSecBorder  = Color(0xFFD8E2ED);
const _kSecPrimary = Color(0xFF2E6DA4);
const _kSecPriDim  = Color(0xFF8AAFC8);
const _kSecHead    = Color(0xFF1E3552);
const _kSecSub     = Color(0xFF60778F);
const _kSecMeta    = Color(0xFF7A8EA4);
const _kSecError   = Color(0xFFEF4444);
const _kSecSuccess = Color(0xFF27AE60);

InputDecoration _secFd({
  required String label,
  String? hint,
  Widget? prefix,
  Widget? suffix,
}) =>
    InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefix,
      suffixIcon: suffix,
      filled: true,
      fillColor: _kSecCard,
      labelStyle: AdaptiveFonts.soraLike(fontSize: 13, color: _kSecMeta),
      hintStyle: AdaptiveFonts.soraLike(fontSize: 14, color: _kSecMeta),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _kSecBorder)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _kSecBorder)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _kSecPrimary, width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );

Widget _secPrimaryBtn({
  required String label,
  required VoidCallback? onPressed,
  bool loading = false,
}) {
  return SizedBox(
    width: double.infinity,
    height: 50,
    child: ElevatedButton(
      onPressed: loading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: _kSecPrimary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: _kSecPriDim,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 0,
      ),
      child: loading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white)))
          : Text(label,
              style: AdaptiveFonts.soraLike(
                  fontSize: 15, fontWeight: FontWeight.w600)),
    ),
  );
}

Widget _secPhoneTag({required String phone, required VoidCallback onBack}) {
  return Align(
    alignment: Alignment.centerLeft,
    child: GestureDetector(
      onTap: onBack,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: _kSecCard,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: _kSecBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.arrow_back_ios_new_rounded,
                size: 13, color: _kSecPrimary),
            const SizedBox(width: 6),
            Text(phone,
                style: AdaptiveFonts.soraLike(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _kSecPrimary)),
          ],
        ),
      ),
    ),
  );
}

Widget _secHero({
  required IconData icon,
  required String title,
  required String subtitle,
  bool compact = false,
}) {
  final size = compact ? 80.0 : 92.0;
  return Column(
    children: [
      Center(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE3EDF7), Color(0xFFCDDFF2)],
            ),
            shape: BoxShape.circle,
            border: Border.all(color: _kSecBorder, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _kSecPrimary.withOpacity(0.12),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(icon, size: compact ? 38 : 44, color: _kSecPrimary),
        ),
      ),
      SizedBox(height: compact ? 14 : 18),
      Text(
        title,
        textAlign: TextAlign.center,
        style: AdaptiveFonts.soraLike(
          fontSize: compact ? 22 : 26,
          fontWeight: FontWeight.w700,
          color: _kSecHead,
          letterSpacing: -0.3,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        subtitle,
        textAlign: TextAlign.center,
        style: AdaptiveFonts.soraLike(
            fontSize: compact ? 14 : 15, color: _kSecSub, height: 1.5),
      ),
    ],
  );
}

// ─── Change Phone page ──────────────────────────────────────────────────────

class _ChangePhonePage extends StatefulWidget {
  const _ChangePhonePage();

  @override
  State<_ChangePhonePage> createState() => _ChangePhonePageState();
}

class _ChangePhonePageState extends State<_ChangePhonePage> {
  static const _cooldown = 60;

  final _phoneCtrl  = TextEditingController();
  final _otpCtrl    = TextEditingController();
  final _phoneFocus = FocusNode();
  final _otpFocus   = FocusNode();

  int    _step       = 0;
  String _sentPhone  = '';
  bool   _loading    = false;
  int    _secondsLeft = 0;
  Timer? _timer;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _phoneFocus.dispose();
    _otpFocus.dispose();
    _timer?.cancel();
    super.dispose();
  }

  bool get _phoneValid =>
      _phoneCtrl.text.replaceAll(RegExp(r'[^\d]'), '').length == 9;

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = _cooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _sendOtp() async {
    if (_loading || !_phoneValid) return;
    setState(() => _loading = true);
    try {
      _sentPhone = uzPhoneNormalize(_phoneCtrl.text);
      await getIt<DioClient>().dio.post(
            ApiConstants.userProfilePhoneSendOtp,
            data: {'new_phone': _sentPhone},
          );
      if (!mounted) return;
      setState(() { _step = 1; _otpCtrl.clear(); _loading = false; });
      _startTimer();
      Future.delayed(const Duration(milliseconds: 100),
          () { if (mounted) _otpFocus.requestFocus(); });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final body = e.response?.data as Map<String, dynamic>?;
      final retryAfter = body?['retry_after'];
      if (retryAfter != null) {
        setState(() { _secondsLeft = (retryAfter as num).toInt(); _step = 1; });
        _startTimer();
        return;
      }
      _showErr(body?['message'] as String? ?? 'Ошибка');
    }
  }

  Future<void> _verify() async {
    if (_loading || _otpCtrl.text.length != 6) return;
    setState(() => _loading = true);
    try {
      final resp = await getIt<DioClient>().dio.post(
            ApiConstants.userProfilePhoneChange,
            data: {'new_phone': _sentPhone, 'code': _otpCtrl.text.trim()},
          );
      if (!mounted) return;
      final updated = UserModel.fromJson(resp.data as Map<String, dynamic>);
      Navigator.of(context).pop(updated);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showErr((e.response?.data as Map<String, dynamic>?)?['message'] as String? ?? 'Ошибка');
    }
  }

  void _showErr(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: AdaptiveFonts.soraLike(fontSize: 13)),
      backgroundColor: _kSecError,
      behavior: SnackBarBehavior.fixed,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n    = AppLocalizations.of(context)!;
    final compact = MediaQuery.of(context).size.height < 740;
    final hPad    = compact ? 20.0 : 24.0;

    final String btnLabel;
    final VoidCallback? btnAction;
    if (_step == 0) {
      btnLabel  = l10n.securitySendCode;
      btnAction = (_loading || !_phoneValid) ? null : _sendOtp;
    } else {
      btnLabel  = l10n.securityVerify;
      btnAction = (_loading || _otpCtrl.text.length != 6) ? null : _verify;
    }

    return Scaffold(
      backgroundColor: _kSecBg,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: _kSecHead),
          onPressed: () {
            if (_step > 0) {
              setState(() { _step = 0; _otpCtrl.clear(); });
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
          child: _secPrimaryBtn(
              label: btnLabel, onPressed: btnAction, loading: _loading),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.symmetric(
              horizontal: hPad, vertical: compact ? 8 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _secHero(
                icon: Icons.phone_outlined,
                title: l10n.securityChangePhone,
                subtitle: _step == 0
                    ? l10n.securityChangePhoneNew
                    : l10n.securityChangePhoneOtp(
                        uzPhoneToDisplay(_sentPhone)),
                compact: compact,
              ),
              SizedBox(height: compact ? 24 : 32),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                            begin: const Offset(0.05, 0), end: Offset.zero)
                        .animate(anim),
                    child: child,
                  ),
                ),
                child: _step == 0
                    ? _buildPhoneStep(l10n)
                    : _buildOtpStep(l10n, compact),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneStep(AppLocalizations l10n) {
    return KeyedSubtree(
      key: const ValueKey('cp-phone'),
      child: UzPhoneField(
        controller: _phoneCtrl,
        focusNode: _phoneFocus,
        autofocus: true,
        labelText: l10n.authPhoneLabel,
        onChanged: (_) => setState(() {}),
        onSubmitted: _phoneValid ? _sendOtp : null,
      ),
    );
  }

  Widget _buildOtpStep(AppLocalizations l10n, bool compact) {
    return KeyedSubtree(
      key: const ValueKey('cp-otp'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _secPhoneTag(
            phone: uzPhoneToDisplay(_sentPhone),
            onBack: () => setState(() { _step = 0; _otpCtrl.clear(); }),
          ),
          SizedBox(height: compact ? 10 : 12),
          TextField(
            controller: _otpCtrl,
            focusNode: _otpFocus,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AdaptiveFonts.spaceMonoLike(
              fontSize: compact ? 20 : 24,
              fontWeight: FontWeight.w700,
              letterSpacing: 8,
              color: _kSecHead,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: '••••••',
              hintStyle: AdaptiveFonts.spaceMonoLike(
                  fontSize: compact ? 18 : 20,
                  letterSpacing: 8,
                  color: _kSecBorder),
              filled: true,
              fillColor: _kSecCard,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _kSecBorder)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _kSecBorder)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      const BorderSide(color: _kSecPrimary, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(vertical: 18),
            ),
            onChanged: (v) {
              setState(() {});
              if (v.length == 6) _verify();
            },
          ),
          const SizedBox(height: 8),
          Center(
            child: _secondsLeft > 0
                ? Text(
                    l10n.securityResendIn(_secondsLeft),
                    style: AdaptiveFonts.soraLike(
                        fontSize: 13, color: _kSecMeta),
                  )
                : TextButton(
                    onPressed: _loading
                        ? null
                        : () { _otpCtrl.clear(); _sendOtp(); },
                    child: Text(
                      l10n.securityResendCode,
                      style: AdaptiveFonts.soraLike(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _kSecPrimary),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ─── Change Email page ──────────────────────────────────────────────────────

class _ChangeEmailPage extends StatefulWidget {
  const _ChangeEmailPage();

  @override
  State<_ChangeEmailPage> createState() => _ChangeEmailPageState();
}

class _ChangeEmailPageState extends State<_ChangeEmailPage> {
  static const _cooldown = 60;

  final _emailCtrl  = TextEditingController();
  final _otpCtrl    = TextEditingController();
  final _emailFocus = FocusNode();
  final _otpFocus   = FocusNode();

  int    _step       = 0;
  String _sentEmail  = '';
  bool   _loading    = false;
  int    _secondsLeft = 0;
  Timer? _timer;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _emailFocus.dispose();
    _otpFocus.dispose();
    _timer?.cancel();
    super.dispose();
  }

  bool get _emailValid {
    final v = _emailCtrl.text.trim();
    return v.contains('@') && v.contains('.');
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = _cooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _sendCode() async {
    if (_loading || !_emailValid) return;
    setState(() => _loading = true);
    try {
      _sentEmail = _emailCtrl.text.trim();
      await getIt<DioClient>().dio.post(
            ApiConstants.userProfileEmailSendVerify,
            data: {'email': _sentEmail},
          );
      if (!mounted) return;
      setState(() { _step = 1; _otpCtrl.clear(); _loading = false; });
      _startTimer();
      Future.delayed(const Duration(milliseconds: 100),
          () { if (mounted) _otpFocus.requestFocus(); });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final body = e.response?.data as Map<String, dynamic>?;
      final retryAfter = body?['retry_after'];
      if (retryAfter != null) {
        setState(() { _secondsLeft = (retryAfter as num).toInt(); _step = 1; });
        _startTimer();
        return;
      }
      _showErr(body?['message'] as String? ?? 'Ошибка');
    }
  }

  Future<void> _verify() async {
    if (_loading || _otpCtrl.text.length != 6) return;
    setState(() => _loading = true);
    try {
      final resp = await getIt<DioClient>().dio.post(
            ApiConstants.userProfileEmailVerify,
            data: {'email': _sentEmail, 'code': _otpCtrl.text.trim()},
          );
      if (!mounted) return;
      final updated = UserModel.fromJson(resp.data as Map<String, dynamic>);
      Navigator.of(context).pop(updated);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showErr((e.response?.data as Map<String, dynamic>?)?['message'] as String? ?? 'Ошибка');
    }
  }

  void _showErr(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: AdaptiveFonts.soraLike(fontSize: 13)),
      backgroundColor: _kSecError,
      behavior: SnackBarBehavior.fixed,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n    = AppLocalizations.of(context)!;
    final compact = MediaQuery.of(context).size.height < 740;
    final hPad    = compact ? 20.0 : 24.0;

    final String btnLabel;
    final VoidCallback? btnAction;
    if (_step == 0) {
      btnLabel  = l10n.securitySendCode;
      btnAction = (_loading || !_emailValid) ? null : _sendCode;
    } else {
      btnLabel  = l10n.securityVerify;
      btnAction = (_loading || _otpCtrl.text.length != 6) ? null : _verify;
    }

    return Scaffold(
      backgroundColor: _kSecBg,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: _kSecHead),
          onPressed: () {
            if (_step > 0) {
              setState(() { _step = 0; _otpCtrl.clear(); });
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
          child: _secPrimaryBtn(
              label: btnLabel, onPressed: btnAction, loading: _loading),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.symmetric(
              horizontal: hPad, vertical: compact ? 8 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _secHero(
                icon: Icons.email_outlined,
                title: l10n.securityChangeEmail,
                subtitle: _step == 0
                    ? l10n.securityChangeEmailNew
                    : l10n.securityEmailOtp(_sentEmail),
                compact: compact,
              ),
              SizedBox(height: compact ? 24 : 32),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                            begin: const Offset(0.05, 0), end: Offset.zero)
                        .animate(anim),
                    child: child,
                  ),
                ),
                child:
                    _step == 0 ? _buildEmailStep(l10n) : _buildOtpStep(l10n, compact),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmailStep(AppLocalizations l10n) {
    return KeyedSubtree(
      key: const ValueKey('ce-email'),
      child: TextField(
        controller: _emailCtrl,
        focusNode: _emailFocus,
        autofocus: true,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        textInputAction: TextInputAction.done,
        style: AdaptiveFonts.soraLike(fontSize: 15, color: _kSecHead),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) { if (_emailValid) _sendCode(); },
        decoration: _secFd(
          label: l10n.securityChangeEmailNew,
          hint: l10n.profileEmailHint,
          prefix: const Icon(Icons.email_outlined, color: _kSecMeta, size: 20),
        ),
      ),
    );
  }

  Widget _buildOtpStep(AppLocalizations l10n, bool compact) {
    return KeyedSubtree(
      key: const ValueKey('ce-otp'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _secPhoneTag(
            phone: _sentEmail,
            onBack: () => setState(() { _step = 0; _otpCtrl.clear(); }),
          ),
          SizedBox(height: compact ? 10 : 12),
          TextField(
            controller: _otpCtrl,
            focusNode: _otpFocus,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AdaptiveFonts.spaceMonoLike(
              fontSize: compact ? 20 : 24,
              fontWeight: FontWeight.w700,
              letterSpacing: 8,
              color: _kSecHead,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: '••••••',
              hintStyle: AdaptiveFonts.spaceMonoLike(
                  fontSize: compact ? 18 : 20,
                  letterSpacing: 8,
                  color: _kSecBorder),
              filled: true,
              fillColor: _kSecCard,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _kSecBorder)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _kSecBorder)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      const BorderSide(color: _kSecPrimary, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(vertical: 18),
            ),
            onChanged: (v) {
              setState(() {});
              if (v.length == 6) _verify();
            },
          ),
          const SizedBox(height: 8),
          Center(
            child: _secondsLeft > 0
                ? Text(
                    l10n.securityResendIn(_secondsLeft),
                    style: AdaptiveFonts.soraLike(
                        fontSize: 13, color: _kSecMeta),
                  )
                : TextButton(
                    onPressed: _loading
                        ? null
                        : () { _otpCtrl.clear(); setState(() => _step = 0); },
                    child: Text(
                      l10n.securityResendCode,
                      style: AdaptiveFonts.soraLike(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _kSecPrimary),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ─── Change Password page ───────────────────────────────────────────────────

class _ChangePasswordPage extends StatefulWidget {
  final String phone;
  const _ChangePasswordPage({required this.phone});

  @override
  State<_ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<_ChangePasswordPage> {
  static const _cooldown = 60;

  final _otpCtrl  = TextEditingController();
  final _pwCtrl   = TextEditingController();
  final _pw2Ctrl  = TextEditingController();
  final _otpFocus = FocusNode();
  final _pwFocus  = FocusNode();
  final _pw2Focus = FocusNode();

  int    _step       = 0;
  String _otpCode    = '';
  bool   _loading    = false;
  bool   _obscure1   = true;
  bool   _obscure2   = true;
  bool   _otpSent    = false;
  int    _secondsLeft = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sendOtp());
  }

  @override
  void dispose() {
    _otpCtrl.dispose();
    _pwCtrl.dispose();
    _pw2Ctrl.dispose();
    _otpFocus.dispose();
    _pwFocus.dispose();
    _pw2Focus.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = _cooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _sendOtp() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      await getIt<DioClient>().dio.post(ApiConstants.sendOtp, data: {
        'phone': widget.phone,
        'context': 'password_reset',
      });
      if (!mounted) return;
      setState(() { _otpSent = true; _loading = false; });
      _startTimer();
      Future.delayed(const Duration(milliseconds: 100),
          () { if (mounted) _otpFocus.requestFocus(); });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _otpSent = true; });
      final retryAfter =
          (e.response?.data as Map<String, dynamic>?)?['retry_after'];
      if (retryAfter != null) {
        setState(() => _secondsLeft = (retryAfter as num).toInt());
        _startTimer();
      }
    }
  }

  Future<void> _verifyOtp() async {
    if (_loading || _otpCtrl.text.length != 6) return;
    setState(() => _loading = true);
    try {
      await getIt<DioClient>().dio.post(ApiConstants.phonePeekOtp, data: {
        'phone': widget.phone,
        'code':  _otpCtrl.text.trim(),
      });
      if (!mounted) return;
      _otpCode = _otpCtrl.text.trim();
      setState(() { _step = 1; _loading = false; });
      Future.delayed(const Duration(milliseconds: 80),
          () { if (mounted) _pwFocus.requestFocus(); });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showErr((e.response?.data as Map<String, dynamic>?)?['message'] as String? ?? 'Ошибка');
    }
  }

  Future<void> _changePassword() async {
    final pw  = _pwCtrl.text.trim();
    final pw2 = _pw2Ctrl.text.trim();
    final l10n = AppLocalizations.of(context)!;
    if (pw != pw2) {
      _showErr(l10n.authErrorPasswordsMismatch);
      return;
    }
    if (pw.length < 8 || _loading) return;
    setState(() => _loading = true);
    try {
      await getIt<DioClient>().dio.post(ApiConstants.phoneResetPassword, data: {
        'phone':                 widget.phone,
        'code':                  _otpCode,
        'password':              pw,
        'password_confirmation': pw2,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(l10n.securityPasswordChanged,
            style: AdaptiveFonts.soraLike(fontSize: 13)),
        backgroundColor: _kSecSuccess,
        behavior: SnackBarBehavior.fixed,
      ));
      Navigator.of(context).pop();
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showErr((e.response?.data as Map<String, dynamic>?)?['message'] as String? ?? 'Ошибка');
    }
  }

  void _showErr(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: AdaptiveFonts.soraLike(fontSize: 13)),
      backgroundColor: _kSecError,
      behavior: SnackBarBehavior.fixed,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n    = AppLocalizations.of(context)!;
    final compact = MediaQuery.of(context).size.height < 740;
    final hPad    = compact ? 20.0 : 24.0;

    final String btnLabel;
    final VoidCallback? btnAction;
    if (_step == 0) {
      btnLabel  = l10n.securityVerify;
      btnAction =
          (_loading || _otpCtrl.text.length != 6) ? null : _verifyOtp;
    } else {
      btnLabel  = l10n.securitySave;
      btnAction = (_loading ||
              _pwCtrl.text.trim().length < 8 ||
              _pw2Ctrl.text.trim().isEmpty)
          ? null
          : _changePassword;
    }

    return Scaffold(
      backgroundColor: _kSecBg,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: _kSecHead),
          onPressed: () {
            if (_step > 0) {
              setState(() {
                _step = 0;
                _pwCtrl.clear();
                _pw2Ctrl.clear();
                _otpCode = '';
              });
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
          child: _secPrimaryBtn(
              label: btnLabel, onPressed: btnAction, loading: _loading),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.symmetric(
              horizontal: hPad, vertical: compact ? 8 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _secHero(
                icon: Icons.lock_reset_rounded,
                title: l10n.securityChangePassword,
                subtitle: _step == 0
                    ? l10n.securityPasswordOtp
                    : l10n.securityNewPassword,
                compact: compact,
              ),
              SizedBox(height: compact ? 24 : 32),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                            begin: const Offset(0.05, 0), end: Offset.zero)
                        .animate(anim),
                    child: child,
                  ),
                ),
                child: _step == 0
                    ? _buildOtpStep(l10n, compact)
                    : _buildPasswordStep(l10n, compact),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOtpStep(AppLocalizations l10n, bool compact) {
    return KeyedSubtree(
      key: const ValueKey('cpw-otp'),
      child: !_otpSent
          ? const Center(
              child: Padding(
                padding: EdgeInsets.only(top: 24),
                child: CircularProgressIndicator(color: _kSecPrimary),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _secPhoneTag(
                  phone: uzPhoneToDisplay(widget.phone),
                  onBack: () => Navigator.of(context).pop(),
                ),
                SizedBox(height: compact ? 10 : 12),
                TextField(
                  controller: _otpCtrl,
                  focusNode: _otpFocus,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AdaptiveFonts.spaceMonoLike(
                    fontSize: compact ? 20 : 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 8,
                    color: _kSecHead,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: '••••••',
                    hintStyle: AdaptiveFonts.spaceMonoLike(
                        fontSize: compact ? 18 : 20,
                        letterSpacing: 8,
                        color: _kSecBorder),
                    filled: true,
                    fillColor: _kSecCard,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: _kSecBorder)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: _kSecBorder)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                            color: _kSecPrimary, width: 1.5)),
                    contentPadding:
                        const EdgeInsets.symmetric(vertical: 18),
                  ),
                  onChanged: (v) {
                    setState(() {});
                    if (v.length == 6) _verifyOtp();
                  },
                ),
                const SizedBox(height: 8),
                Center(
                  child: _secondsLeft > 0
                      ? Text(
                          l10n.securityResendIn(_secondsLeft),
                          style: AdaptiveFonts.soraLike(
                              fontSize: 13, color: _kSecMeta),
                        )
                      : TextButton(
                          onPressed: _loading
                              ? null
                              : () { _otpCtrl.clear(); _sendOtp(); },
                          child: Text(
                            l10n.securityResendCode,
                            style: AdaptiveFonts.soraLike(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _kSecPrimary),
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildPasswordStep(AppLocalizations l10n, bool compact) {
    return KeyedSubtree(
      key: const ValueKey('cpw-pw'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _pwCtrl,
            focusNode: _pwFocus,
            obscureText: _obscure1,
            textInputAction: TextInputAction.next,
            style: AdaptiveFonts.soraLike(fontSize: 15, color: _kSecHead),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _pw2Focus.requestFocus(),
            decoration: _secFd(
              label: l10n.securityNewPassword,
              hint: '••••••••',
              prefix: const Icon(Icons.lock_outline_rounded,
                  color: _kSecMeta, size: 20),
              suffix: IconButton(
                icon: Icon(
                  _obscure1
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: _kSecMeta,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscure1 = !_obscure1),
              ),
            ),
          ),
          SizedBox(height: compact ? 10 : 12),
          TextField(
            controller: _pw2Ctrl,
            focusNode: _pw2Focus,
            obscureText: _obscure2,
            textInputAction: TextInputAction.done,
            style: AdaptiveFonts.soraLike(fontSize: 15, color: _kSecHead),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _changePassword(),
            decoration: _secFd(
              label: l10n.securityConfirmPassword,
              prefix: const Icon(Icons.lock_outline_rounded,
                  color: _kSecMeta, size: 20),
              suffix: IconButton(
                icon: Icon(
                  _obscure2
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: _kSecMeta,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscure2 = !_obscure2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Social network bottom sheet ──────────────────────────────────────────────

class _ChangePhoneSheet extends StatefulWidget {
  final void Function(User updatedUser) onSuccess;
  const _ChangePhoneSheet({required this.onSuccess});

  @override
  State<_ChangePhoneSheet> createState() => _ChangePhoneSheetState();
}

class _ChangePhoneSheetState extends State<_ChangePhoneSheet> {
  static const _cooldown = 60;

  final _phoneCtrl = TextEditingController();
  final _otpCtrl   = TextEditingController();
  int   _step      = 0; // 0=phone, 1=otp
  String _sentPhone = '';
  bool  _loading   = false;
  int   _secondsLeft = 0;
  Timer? _timer;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = _cooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      if (_secondsLeft <= 1) {
        t.cancel(); setState(() => _secondsLeft = 0);
      } else { setState(() => _secondsLeft--); }
    });
  }

  bool get _phoneValid => _phoneCtrl.text.replaceAll(RegExp(r'[^\d]'), '').length == 9;

  Future<void> _sendOtp() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final dio = getIt<DioClient>().dio;
      _sentPhone = uzPhoneNormalize(_phoneCtrl.text);
      await dio.post(ApiConstants.userProfilePhoneSendOtp, data: {'new_phone': _sentPhone});
      if (!mounted) return;
      setState(() { _step = 1; _otpCtrl.clear(); _loading = false; });
      _startTimer();
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final retryAfter = (e.response?.data as Map<String, dynamic>?)?['retry_after'];
      if (retryAfter != null) {
        setState(() { _secondsLeft = (retryAfter as num).toInt(); _step = 1; });
        _startTimer();
        return;
      }
      final msg = (e.response?.data as Map<String, dynamic>?)?['message'] as String? ?? 'Ошибка';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _verifyOtp() async {
    if (_loading || _otpCtrl.text.length != 6) return;
    setState(() => _loading = true);
    try {
      final dio = getIt<DioClient>().dio;
      final response = await dio.post(ApiConstants.userProfilePhoneChange, data: {
        'new_phone': _sentPhone,
        'code': _otpCtrl.text.trim(),
      });
      if (!mounted) return;
      final updated = UserModel.fromJson(response.data as Map<String, dynamic>);
      widget.onSuccess(updated);
      Navigator.of(context).pop();
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final msg = (e.response?.data as Map<String, dynamic>?)?['message'] as String? ?? 'Ошибка';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Container(
            width: 36, height: 4,
            decoration: BoxDecoration(color: const Color(0xFFD8E2ED), borderRadius: BorderRadius.circular(2)),
          )),
          const SizedBox(height: 16),
          Text(l10n.securityChangePhone,
              style: AdaptiveFonts.soraLike(fontSize: 17, fontWeight: FontWeight.w700, color: const Color(0xFF1E3552))),
          const SizedBox(height: 16),
          if (_step == 0) ...[
            Text(l10n.securityChangePhoneNew,
                style: AdaptiveFonts.soraLike(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4))),
            const SizedBox(height: 6),
            UzPhoneField(controller: _phoneCtrl, labelText: l10n.securityChangePhoneNew, onChanged: (_) => setState(() {})),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_phoneValid && !_loading) ? _sendOtp : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E6DA4),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l10n.securitySendCode, style: AdaptiveFonts.soraLike(fontSize: 15, color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
          ] else ...[
            Text(l10n.securityChangePhoneOtp(_sentPhone),
                style: AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF7A8EA4))),
            const SizedBox(height: 10),
            TextField(
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: AdaptiveFonts.soraLike(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 8),
              decoration: InputDecoration(
                counterText: '',
                filled: true, fillColor: const Color(0xFFF1F5FA),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5)),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(children: [
              TextButton(
                onPressed: _secondsLeft > 0 ? null : () {
                  _otpCtrl.clear(); _sendOtp();
                },
                child: Text(
                  _secondsLeft > 0 ? l10n.securityResendIn(_secondsLeft) : l10n.securityResendCode,
                  style: AdaptiveFonts.soraLike(fontSize: 13, color: _secondsLeft > 0 ? const Color(0xFF7A8EA4) : const Color(0xFF2E6DA4)),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_otpCtrl.text.length == 6 && !_loading) ? _verifyOtp : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E6DA4),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l10n.securityVerify, style: AdaptiveFonts.soraLike(fontSize: 15, color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Change Email bottom sheet ───────────────────────────────────────────────

class _ChangeEmailSheet extends StatefulWidget {
  final void Function(User updatedUser) onSuccess;
  const _ChangeEmailSheet({required this.onSuccess});

  @override
  State<_ChangeEmailSheet> createState() => _ChangeEmailSheetState();
}

class _ChangeEmailSheetState extends State<_ChangeEmailSheet> {
  static const _cooldown = 60;

  final _emailCtrl = TextEditingController();
  final _otpCtrl   = TextEditingController();
  int   _step      = 0; // 0=email, 1=code
  String _sentEmail = '';
  bool  _loading   = false;
  int   _secondsLeft = 0;
  Timer? _timer;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = _cooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      if (_secondsLeft <= 1) {
        t.cancel(); setState(() => _secondsLeft = 0);
      } else { setState(() => _secondsLeft--); }
    });
  }

  bool get _emailValid {
    final v = _emailCtrl.text.trim();
    return v.contains('@') && v.contains('.');
  }

  Future<void> _sendCode() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final dio = getIt<DioClient>().dio;
      _sentEmail = _emailCtrl.text.trim();
      await dio.post(ApiConstants.userProfileEmailSendVerify, data: {'email': _sentEmail});
      if (!mounted) return;
      setState(() { _step = 1; _otpCtrl.clear(); _loading = false; });
      _startTimer();
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final retryAfter = (e.response?.data as Map<String, dynamic>?)?['retry_after'];
      if (retryAfter != null) {
        setState(() { _secondsLeft = (retryAfter as num).toInt(); _step = 1; });
        _startTimer();
        return;
      }
      final msg = (e.response?.data as Map<String, dynamic>?)?['message'] as String? ?? 'Ошибка';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _verifyCode() async {
    if (_loading || _otpCtrl.text.length != 6) return;
    setState(() => _loading = true);
    try {
      final dio = getIt<DioClient>().dio;
      final response = await dio.post(ApiConstants.userProfileEmailVerify, data: {
        'email': _sentEmail,
        'code':  _otpCtrl.text.trim(),
      });
      if (!mounted) return;
      final updated = UserModel.fromJson(response.data as Map<String, dynamic>);
      widget.onSuccess(updated);
      Navigator.of(context).pop();
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final msg = (e.response?.data as Map<String, dynamic>?)?['message'] as String? ?? 'Ошибка';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Container(
            width: 36, height: 4,
            decoration: BoxDecoration(color: const Color(0xFFD8E2ED), borderRadius: BorderRadius.circular(2)),
          )),
          const SizedBox(height: 16),
          Text(l10n.securityChangeEmail,
              style: AdaptiveFonts.soraLike(fontSize: 17, fontWeight: FontWeight.w700, color: const Color(0xFF1E3552))),
          const SizedBox(height: 16),
          if (_step == 0) ...[
            Text(l10n.securityChangeEmailNew,
                style: AdaptiveFonts.soraLike(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4))),
            const SizedBox(height: 6),
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              style: AdaptiveFonts.soraLike(fontSize: 15, color: const Color(0xFF1E3552)),
              decoration: InputDecoration(
                hintText: l10n.profileEmailHint,
                prefixIcon: const Icon(Icons.email_outlined, size: 20, color: Color(0xFF7A8EA4)),
                filled: true, fillColor: const Color(0xFFF1F5FA),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_emailValid && !_loading) ? _sendCode : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E6DA4),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l10n.securitySendCode, style: AdaptiveFonts.soraLike(fontSize: 15, color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
          ] else ...[
            Text(l10n.securityEmailOtp(_sentEmail),
                style: AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF7A8EA4))),
            const SizedBox(height: 10),
            TextField(
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: AdaptiveFonts.soraLike(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 8),
              decoration: InputDecoration(
                counterText: '',
                filled: true, fillColor: const Color(0xFFF1F5FA),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5)),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(children: [
              TextButton(
                onPressed: _secondsLeft > 0 ? null : () {
                  _otpCtrl.clear(); setState(() => _step = 0);
                },
                child: Text(
                  _secondsLeft > 0 ? l10n.securityResendIn(_secondsLeft) : l10n.securityResendCode,
                  style: AdaptiveFonts.soraLike(fontSize: 13, color: _secondsLeft > 0 ? const Color(0xFF7A8EA4) : const Color(0xFF2E6DA4)),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_otpCtrl.text.length == 6 && !_loading) ? _verifyCode : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E6DA4),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l10n.securityVerify, style: AdaptiveFonts.soraLike(fontSize: 15, color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Change Password bottom sheet ───────────────────────────────────────────

class _ChangePasswordSheet extends StatefulWidget {
  final String phone;
  const _ChangePasswordSheet({required this.phone});

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  static const _cooldown = 60;

  final _otpCtrl  = TextEditingController();
  final _pwCtrl   = TextEditingController();
  final _pw2Ctrl  = TextEditingController();
  int   _step     = 0; // 0=otp, 1=new password
  String _otpCode = '';
  bool  _loading  = false;
  bool  _obscure1 = true;
  bool  _obscure2 = true;
  int   _secondsLeft = 0;
  Timer? _timer;
  bool  _otpSent  = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sendOtp());
  }

  @override
  void dispose() {
    _otpCtrl.dispose();
    _pwCtrl.dispose();
    _pw2Ctrl.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = _cooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      if (_secondsLeft <= 1) {
        t.cancel(); setState(() => _secondsLeft = 0);
      } else { setState(() => _secondsLeft--); }
    });
  }

  Future<void> _sendOtp() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final dio = getIt<DioClient>().dio;
      await dio.post(ApiConstants.sendOtp, data: {
        'phone': widget.phone,
        'context': 'password_reset',
      });
      if (!mounted) return;
      setState(() { _otpSent = true; _loading = false; });
      _startTimer();
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _otpSent = true; });
      final retryAfter = (e.response?.data as Map<String, dynamic>?)?['retry_after'];
      if (retryAfter != null) {
        setState(() => _secondsLeft = (retryAfter as num).toInt());
        _startTimer();
      }
    }
  }

  Future<void> _verifyOtp() async {
    if (_loading || _otpCtrl.text.length != 6) return;
    setState(() => _loading = true);
    try {
      final dio = getIt<DioClient>().dio;
      await dio.post(ApiConstants.phonePeekOtp, data: {
        'phone': widget.phone,
        'code':  _otpCtrl.text.trim(),
      });
      if (!mounted) return;
      _otpCode = _otpCtrl.text.trim();
      setState(() { _step = 1; _loading = false; });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final msg = (e.response?.data as Map<String, dynamic>?)?['message'] as String? ?? 'Ошибка';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _changePassword() async {
    final pw  = _pwCtrl.text.trim();
    final pw2 = _pw2Ctrl.text.trim();
    final l10n = AppLocalizations.of(context)!;
    if (pw != pw2) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.authErrorPasswordsMismatch)));
      return;
    }
    if (pw.length < 8) return;
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final dio = getIt<DioClient>().dio;
      await dio.post(ApiConstants.phoneResetPassword, data: {
        'phone':                 widget.phone,
        'code':                  _otpCode,
        'password':              pw,
        'password_confirmation': pw2,
      });
      if (!mounted) return;
      final l10n2 = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n2.securityPasswordChanged), backgroundColor: const Color(0xFF27AE60)),
      );
      Navigator.of(context).pop();
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final msg = (e.response?.data as Map<String, dynamic>?)?['message'] as String? ?? 'Ошибка';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Container(
            width: 36, height: 4,
            decoration: BoxDecoration(color: const Color(0xFFD8E2ED), borderRadius: BorderRadius.circular(2)),
          )),
          const SizedBox(height: 16),
          Text(l10n.securityChangePassword,
              style: AdaptiveFonts.soraLike(fontSize: 17, fontWeight: FontWeight.w700, color: const Color(0xFF1E3552))),
          const SizedBox(height: 16),
          if (_step == 0) ...[
            if (!_otpSent)
              const Center(child: CircularProgressIndicator(color: Color(0xFF2E6DA4)))
            else ...[
              Text(l10n.securityPasswordOtp,
                  style: AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF7A8EA4))),
              const SizedBox(height: 10),
              TextField(
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: AdaptiveFonts.soraLike(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 8),
                decoration: InputDecoration(
                  counterText: '',
                  filled: true, fillColor: const Color(0xFFF1F5FA),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5)),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              Row(children: [
                TextButton(
                  onPressed: _secondsLeft > 0 ? null : () { _otpCtrl.clear(); _sendOtp(); },
                  child: Text(
                    _secondsLeft > 0 ? l10n.securityResendIn(_secondsLeft) : l10n.securityResendCode,
                    style: AdaptiveFonts.soraLike(fontSize: 13, color: _secondsLeft > 0 ? const Color(0xFF7A8EA4) : const Color(0xFF2E6DA4)),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: (_otpCtrl.text.length == 6 && !_loading) ? _verifyOtp : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E6DA4),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _loading
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(l10n.securityVerify, style: AdaptiveFonts.soraLike(fontSize: 15, color: Colors.white, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ] else ...[
            Text(l10n.securityNewPassword,
                style: AdaptiveFonts.soraLike(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4))),
            const SizedBox(height: 6),
            TextField(
              controller: _pwCtrl,
              obscureText: _obscure1,
              style: AdaptiveFonts.soraLike(fontSize: 15),
              decoration: InputDecoration(
                filled: true, fillColor: const Color(0xFFF1F5FA),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                suffixIcon: IconButton(
                  icon: Icon(_obscure1 ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                  onPressed: () => setState(() => _obscure1 = !_obscure1),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Text(l10n.securityConfirmPassword,
                style: AdaptiveFonts.soraLike(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4))),
            const SizedBox(height: 6),
            TextField(
              controller: _pw2Ctrl,
              obscureText: _obscure2,
              style: AdaptiveFonts.soraLike(fontSize: 15),
              decoration: InputDecoration(
                filled: true, fillColor: const Color(0xFFF1F5FA),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                suffixIcon: IconButton(
                  icon: Icon(_obscure2 ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                  onPressed: () => setState(() => _obscure2 = !_obscure2),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_pwCtrl.text.trim().length >= 8 && _pw2Ctrl.text.trim().isNotEmpty && !_loading) ? _changePassword : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E6DA4),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l10n.securitySave, style: AdaptiveFonts.soraLike(fontSize: 15, color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Social network bottom sheet ──────────────────────────────────────────────

class _SocialEditSheet extends StatefulWidget {
  final String networkName;
  final Widget logo;
  final String hint;
  final String initialValue;
  final Future<void> Function(String) onSave;

  const _SocialEditSheet({
    required this.networkName,
    required this.logo,
    required this.hint,
    required this.initialValue,
    required this.onSave,
  });

  @override
  State<_SocialEditSheet> createState() => _SocialEditSheetState();
}

class _SocialEditSheetState extends State<_SocialEditSheet> {
  late final TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await widget.onSave(_controller.text.trim());
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _remove() async {
    setState(() => _saving = true);
    await widget.onSave('');
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD8E2ED),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          // Title row
          Row(
            children: [
              widget.logo,
              const SizedBox(width: 10),
              Text(
                widget.networkName,
                style: AdaptiveFonts.soraLike(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Text field
          TextField(
            controller: _controller,
            autofocus: true,
            style: AdaptiveFonts.soraLike(fontSize: 15, fontWeight: FontWeight.w500, color: const Color(0xFF1E3552)),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: AdaptiveFonts.soraLike(fontSize: 15, color: const Color(0xFF7A8EA4)),
              filled: true,
              fillColor: const Color(0xFFF1F5FA),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Buttons
          Row(
            children: [
              if (widget.initialValue.isNotEmpty) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : _remove,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFD32F2F),
                      side: const BorderSide(color: Color(0xFFD32F2F)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(l10n.contactsRemoveButton,
                        style: AdaptiveFonts.soraLike(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2E6DA4),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(l10n.commonSave,
                          style: AdaptiveFonts.soraLike(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BrandLogo extends StatelessWidget {
  final String letter;
  final Color color;
  final bool round;

  const _BrandLogo({required this.letter, required this.color, this.round = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1.5),
        borderRadius: BorderRadius.circular(round ? 10 : 5),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: AdaptiveFonts.soraLike(
          fontSize: letter.length == 1 ? 11 : 9,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _TelegramLogo extends StatelessWidget {
  const _TelegramLogo();

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/logos/telegram.svg',
      width: 22,
      height: 22,
      colorFilter: const ColorFilter.mode(Color(0xFF26A5E4), BlendMode.srcIn),
    );
  }
}

class _WhatsAppLogo extends StatelessWidget {
  const _WhatsAppLogo();

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/logos/Digital_Glyph_Green_RGB_2026.png', width: 22, height: 22);
  }
}

class _InstagramLogo extends StatelessWidget {
  const _InstagramLogo();

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/logos/Instagram_Glyph_Gradient.png', width: 22, height: 22);
  }
}

class _FacebookLogo extends StatelessWidget {
  const _FacebookLogo();

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/logos/Facebook_Logo_Primary.png', width: 22, height: 22);
  }
}

class _ContactField extends StatelessWidget {
  final Widget leading;
  final String? value;
  final bool isLinked;
  final String notLinkedLabel;
  final String actionLabel;
  final VoidCallback onTap;
  final bool loading;

  const _ContactField({
    required this.leading,
    required this.value,
    required this.isLinked,
    required this.notLinkedLabel,
    required this.actionLabel,
    required this.onTap,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorizedLeading = leading is Icon
        ? Icon(
            (leading as Icon).icon,
            size: (leading as Icon).size,
            color: isLinked ? const Color(0xFF2E6DA4) : const Color(0xFF7A8EA4),
          )
        : leading;

    return InkWell(
      onTap: loading ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD8E2ED)),
        ),
        child: Row(
          children: [
            colorizedLeading,
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isLinked ? value! : notLinkedLabel,
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: isLinked ? FontWeight.w500 : FontWeight.w400,
                  color: isLinked ? const Color(0xFF1E3552) : const Color(0xFF7A8EA4),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            if (loading)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF8AAFC8)),
              )
            else
              Text(
                actionLabel,
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF2E6DA4),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProfileInfoSettingsPage extends StatefulWidget {
  final Future<void> Function() onAvatarTap;
  final bool avatarUploading;
  final Future<void> Function(String name, String about) onSave;

  const _ProfileInfoSettingsPage({
    required this.onAvatarTap,
    required this.avatarUploading,
    required this.onSave,
  });

  @override
  State<_ProfileInfoSettingsPage> createState() =>
      _ProfileInfoSettingsPageState();
}

class _ProfileInfoSettingsPageState extends State<_ProfileInfoSettingsPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _aboutController;
  bool _isSaving = false;

  // ── Social contact links (synced with server via PATCH /user/profile) ──────
  static const _kTelegram = 'social_telegram';
  static const _kWhatsapp = 'social_whatsapp';
  static const _kInstagram = 'social_instagram';
  static const _kFacebook = 'social_facebook';

  Map<String, String> _socials = {
    _kTelegram: '',
    _kWhatsapp: '',
    _kInstagram: '',
    _kFacebook: '',
  };

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;
    _nameController = TextEditingController(text: user?.name ?? '');
    _aboutController = TextEditingController(text: user?.about ?? '');
    _loadSocials();
  }

  void _loadSocials() {
    final authState = context.read<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;
    setState(() {
      _socials = {
        _kTelegram: user?.telegram ?? '',
        _kWhatsapp: user?.whatsapp ?? '',
        _kInstagram: user?.instagram ?? '',
        _kFacebook: user?.facebook ?? '',
      };
    });
  }

  Future<void> _saveSocial(String key, String value) async {
    // Map local key constant → API field name
    const keyToField = {
      _kTelegram: 'telegram',
      _kWhatsapp: 'whatsapp',
      _kInstagram: 'instagram',
      _kFacebook: 'facebook',
    };
    final field = keyToField[key];
    if (field == null) return;

    try {
      final dio = getIt<DioClient>().dio;
      final response = await dio.patch(
        ApiConstants.userProfile,
        data: {field: value.isEmpty ? null : value},
      );
      if (!mounted) return;
      final updated = UserModel.fromJson(response.data as Map<String, dynamic>);
      context.read<AuthBloc>().add(ProfileUpdatedEvent(updated));
      setState(() {
        _socials = Map.from(_socials)..[key] = value;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data as Map<String, dynamic>?)?['message'] as String?
          ?? 'Ошибка сохранения';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  void _editSocial({
    required String key,
    required String networkName,
    required Widget logo,
    required String hint,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SocialEditSheet(
        networkName: networkName,
        logo: logo,
        hint: hint,
        initialValue: _socials[key] ?? '',
        onSave: (val) => _saveSocial(key, val),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _aboutController.dispose();
    super.dispose();
  }

  int? _daysLeft(DateTime? nameChangedAt) {
    if (nameChangedAt == null) return null;
    final diff = 7 - DateTime.now().difference(nameChangedAt).inDays;
    return diff > 0 ? diff : null;
  }

  void _showFullScreenAvatar(String? avatarUrl) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      barrierDismissible: true,
      builder: (dialogContext) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(dialogContext).pop(),
        child: Center(
          child: Hero(
            tag: 'profile_avatar',
            child: avatarUrl != null && avatarUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: ApiConstants.resolveMediaUrl(avatarUrl),
                    imageBuilder: (ctx, ip) => CircleAvatar(
                      radius: 140,
                      backgroundImage: ip,
                    ),
                    errorWidget: (ctx, url, e) => const CircleAvatar(
                      radius: 140,
                      backgroundColor: Color(0xFF2E6DA4),
                      child: Icon(Icons.person_outline, size: 120, color: Colors.white),
                    ),
                  )
                : const CircleAvatar(
                    radius: 140,
                    backgroundColor: Color(0xFF2E6DA4),
                    child: Icon(Icons.person_outline, size: 120, color: Colors.white),
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        final user = authState is AuthAuthenticated ? authState.user : null;
        final daysLeft = _daysLeft(user?.nameChangedAt);
        final nameEnabled = daysLeft == null;
        final String? avatarUrl = user?.avatarUrl;

        return _SettingsPageScaffold(
          title: l10n.profilePersonalInfo,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Avatar ───────────────────────────────────────────
              Center(
                child: widget.avatarUploading
                    ? const SizedBox(
                        width: 104,
                        height: 104,
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
                      )
                    : GestureDetector(
                        onTap: widget.onAvatarTap,
                        onLongPress: () => _showFullScreenAvatar(avatarUrl),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Hero(
                              tag: 'profile_avatar',
                              child: (avatarUrl != null && avatarUrl.isNotEmpty)
                                  ? CachedNetworkImage(
                                      key: ValueKey(ApiConstants.resolveMediaUrl(avatarUrl)),
                                      imageUrl: ApiConstants.resolveMediaUrl(avatarUrl),
                                      imageBuilder: (ctx, ip) => CircleAvatar(radius: 52, backgroundImage: ip),
                                      placeholder: (ctx, url) => const CircleAvatar(radius: 52, backgroundColor: Color(0xFF2E6DA4), child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
                                      errorWidget: (ctx, url, e) => const CircleAvatar(radius: 52, backgroundColor: Color(0xFF2E6DA4), child: Icon(Icons.person_outline, size: 48, color: Colors.white)),
                                    )
                                  : const CircleAvatar(radius: 52, backgroundColor: Color(0xFF2E6DA4), child: Icon(Icons.person_outline, size: 48, color: Colors.white)),
                            ),
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(color: const Color(0xFF2E6DA4), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2.5)),
                                child: const Icon(Icons.camera_alt_outlined, size: 17, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 16),

              // ── Display name ─────────────────────────────────────
              Text(l10n.profileDisplayNameLabel, style: AdaptiveFonts.soraLike(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4))),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                enabled: nameEnabled,
                style: AdaptiveFonts.soraLike(fontSize: 15, fontWeight: FontWeight.w500, color: nameEnabled ? const Color(0xFF1E3552) : const Color(0xFF8AAFC8)),
                decoration: InputDecoration(
                  hintText: l10n.profileDisplayNameLabel,
                  hintStyle: AdaptiveFonts.soraLike(fontSize: 14, color: const Color(0xFF7A8EA4)),
                  filled: true,
                  fillColor: const Color(0xFFF1F5FA),
                  suffixIcon: nameEnabled ? null : const Icon(Icons.lock_outline_rounded, size: 18, color: Color(0xFF7A8EA4)),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                  disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                ),
              ),

              // ── Name hint banner ─────────────────────────────────
              if (!nameEnabled) ...[
                const SizedBox(height: 8),
                _HintBanner(icon: Icons.lock_clock_outlined, text: l10n.profileNameLimitLocked(daysLeft!), type: _HintType.warning),
              ] else if (user?.nameChangedAt == null) ...[
                const SizedBox(height: 8),
                _HintBanner(icon: Icons.info_outline_rounded, text: l10n.profileNameLimitFirstTime, type: _HintType.info),
              ] else ...[
                const SizedBox(height: 8),
                _HintBanner(icon: Icons.check_circle_outline_rounded, text: l10n.profileNameLimitAvailable, type: _HintType.success),
              ],
              const SizedBox(height: 16),

              // ── About ────────────────────────────────────────────
              Text(l10n.profileAboutLabel, style: AdaptiveFonts.soraLike(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4))),
              const SizedBox(height: 6),
              TextField(
                controller: _aboutController,
                minLines: 3,
                maxLines: 6,
                maxLength: 500,
                style: AdaptiveFonts.soraLike(fontSize: 15, height: 1.5, color: const Color(0xFF1E3552)),
                decoration: InputDecoration(
                  hintText: l10n.profileAboutHint,
                  hintStyle: AdaptiveFonts.soraLike(fontSize: 14, color: const Color(0xFF7A8EA4)),
                  filled: true,
                  fillColor: const Color(0xFFF1F5FA),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  counterStyle: AdaptiveFonts.soraLike(fontSize: 11, color: const Color(0xFF7A8EA4)),
                ),
              ),
              const SizedBox(height: 20),

              // ── Save button ──────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSaving
                      ? null
                      : () async {
                          setState(() => _isSaving = true);
                          await widget.onSave(
                            nameEnabled ? _nameController.text.trim() : '',
                            _aboutController.text.trim(),
                          );
                          if (mounted) setState(() => _isSaving = false);
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E6DA4),
                    disabledBackgroundColor: const Color(0xFFB0C8E0),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isSaving
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text(l10n.commonSave, style: AdaptiveFonts.soraLike(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
              ),
              const SizedBox(height: 28),

              // ── Messengers & Social ───────────────────────────────
              Text(l10n.contactsMessengersSection,
                  style: AdaptiveFonts.soraLike(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF7A8EA4), letterSpacing: 0.6)),
              const SizedBox(height: 8),
              _ContactField(
                leading: const _TelegramLogo(),
                value: _socials[_kTelegram]!.isNotEmpty ? _socials[_kTelegram] : null,
                isLinked: _socials[_kTelegram]!.isNotEmpty,
                notLinkedLabel: l10n.contactsNotAdded,
                actionLabel: _socials[_kTelegram]!.isNotEmpty ? l10n.contactsChangeButton : l10n.contactsAddButton,
                onTap: () => _editSocial(key: _kTelegram, networkName: 'Telegram', logo: const _TelegramLogo(), hint: l10n.profileUsernameHint),
              ),
              const SizedBox(height: 10),
              _ContactField(
                leading: const _WhatsAppLogo(),
                value: _socials[_kWhatsapp]!.isNotEmpty ? _socials[_kWhatsapp] : null,
                isLinked: _socials[_kWhatsapp]!.isNotEmpty,
                notLinkedLabel: l10n.contactsNotAdded,
                actionLabel: _socials[_kWhatsapp]!.isNotEmpty ? l10n.contactsChangeButton : l10n.contactsAddButton,
                onTap: () => _editSocial(key: _kWhatsapp, networkName: 'WhatsApp', logo: const _WhatsAppLogo(), hint: '+998 90 123 45 67'),
              ),
              const SizedBox(height: 10),
              _ContactField(
                leading: const _InstagramLogo(),
                value: _socials[_kInstagram]!.isNotEmpty ? _socials[_kInstagram] : null,
                isLinked: _socials[_kInstagram]!.isNotEmpty,
                notLinkedLabel: l10n.contactsNotAdded,
                actionLabel: _socials[_kInstagram]!.isNotEmpty ? l10n.contactsChangeButton : l10n.contactsAddButton,
                onTap: () => _editSocial(key: _kInstagram, networkName: 'Instagram', logo: const _InstagramLogo(), hint: l10n.profileUsernameHint),
              ),
              const SizedBox(height: 10),
              _ContactField(
                leading: const _FacebookLogo(),
                value: _socials[_kFacebook]!.isNotEmpty ? _socials[_kFacebook] : null,
                isLinked: _socials[_kFacebook]!.isNotEmpty,
                notLinkedLabel: l10n.contactsNotAdded,
                actionLabel: _socials[_kFacebook]!.isNotEmpty ? l10n.contactsChangeButton : l10n.contactsAddButton,
                onTap: () => _editSocial(key: _kFacebook, networkName: 'Facebook', logo: const _FacebookLogo(), hint: l10n.profileFacebookHint),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  l10n.contactsSocialVisibleHint,
                  style: AdaptiveFonts.soraLike(fontSize: 12, fontWeight: FontWeight.w400, color: const Color(0xFF7A8EA4)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─── Hint Banner ─────────────────────────────────────────────────────────────

enum _HintType { info, warning, success }

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD8E2ED)),
      ),
      child: child,
    );
  }
}

class _HintBanner extends StatelessWidget {
  final IconData icon;
  final String text;
  final _HintType type;

  const _HintBanner({required this.icon, required this.text, required this.type});

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (type) {
      _HintType.warning => (const Color(0xFFFFF8E7), const Color(0xFFFFD54F), const Color(0xFF7A6000)),
      _HintType.info    => (const Color(0xFFEBF4FF), const Color(0xFFB3D9F7), const Color(0xFF1B6CA8)),
      _HintType.success => (const Color(0xFFEBF7F0), const Color(0xFFB0DDBF), const Color(0xFF276B3F)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AdaptiveFonts.soraLike(fontSize: 12, height: 1.45, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Avatar Crop Page ────────────────────────────────────────────────────────

class _AvatarCropPage extends StatefulWidget {
  final Uint8List imageBytes;
  const _AvatarCropPage({required this.imageBytes});

  @override
  State<_AvatarCropPage> createState() => _AvatarCropPageState();
}

class _AvatarCropPageState extends State<_AvatarCropPage> {
  final _cropController = CustomImageCropController();
  bool _isCropping = false;

  @override
  void dispose() {
    _cropController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() => _isCropping = true);
    try {
      final result = await _cropController.onCropImage();
      if (!mounted) return;
      if (result != null) {
        Navigator.of(context).pop(result.bytes);
      } else {
        Navigator.of(context).pop(null);
      }
    } finally {
      if (mounted) setState(() => _isCropping = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            // Top bar with gradient so text/buttons are readable
            Container(
              color: Colors.black54,
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).viewPadding.top,
              ),
              child: SizedBox(
                height: 56,
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => Navigator.of(context).pop(null),
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(Icons.close_rounded, color: Colors.white, size: 24),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Обрезать фото',
                        textAlign: TextAlign.center,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    _isCropping
                        ? const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 20),
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            ),
                          )
                        : GestureDetector(
                            onTap: _confirm,
                            child: Container(
                              margin: const EdgeInsets.only(right: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2E6DA4),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Готово',
                                style: AdaptiveFonts.soraLike(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                  ],
                ),
              ),
            ),
            // Crop area — fillVisibleWidth fills full width, no side gaps
            Expanded(
              child: CustomImageCrop(
                cropController: _cropController,
                image: MemoryImage(widget.imageBytes),
                shape: CustomCropShape.Circle,
                imageFit: CustomImageFit.fillVisibleWidth,
                backgroundColor: Colors.transparent,
                overlayColor: Colors.black54,
                outlineColor: Colors.white,
                drawPath: DottedCropPathPainter.drawPath,
                cropPercentage: 0.85,
                canRotate: false,
              ),
            ),
            // Bottom safe area
            Container(
              color: Colors.black54,
              height: MediaQuery.of(context).viewPadding.bottom,
            ),
          ],
        ),
      ),
    );
  }
}

class _CropToolButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _CropToolButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 26),
      ),
    );
  }
}

// ─── Optimization settings page ──────────────────────────────────────────────

class _OptimizationSettingsPage extends StatefulWidget {
  const _OptimizationSettingsPage();

  @override
  State<_OptimizationSettingsPage> createState() =>
      _OptimizationSettingsPageState();
}

class _OptimizationSettingsPageState extends State<_OptimizationSettingsPage> {
  final AppSettingsService _settings = getIt<AppSettingsService>();

  Widget _toggleRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required Future<void> Function(bool) onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD8E2ED)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF2E6DA4)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF1E3552),
                  ),
                ),
                Text(
                  subtitle,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 12,
                    color: const Color(0xFF7A8EA4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _PrivToggle(
            value: value,
            onChanged: (v) async {
              await onChanged(v);
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _SettingsPageScaffold(
      title: l10n.profileSectionOptimization,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _toggleRow(
            icon: Icons.map_outlined,
            title: l10n.settingsAlwaysSchematicMap,
            subtitle: l10n.settingsAlwaysSchematicMapSub,
            value: _settings.alwaysSchematicMap,
            onChanged: _settings.setAlwaysSchematicMap,
          ),
          const SizedBox(height: 8),
          _toggleRow(
            icon: Icons.layers_outlined,
            title: l10n.settingsSchematicMiniMaps,
            subtitle: l10n.settingsSchematicMiniMapsSub,
            value: _settings.schematicMiniMaps,
            onChanged: _settings.setSchematicMiniMaps,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ─── Map provider settings page ─────────────────────────────────────────────

class _MapProviderSettingsPage extends StatefulWidget {
  const _MapProviderSettingsPage();

  @override
  State<_MapProviderSettingsPage> createState() =>
      _MapProviderSettingsPageState();
}

class _MapProviderSettingsPageState extends State<_MapProviderSettingsPage> {
  final MapPreferenceService _prefs = getIt<MapPreferenceService>();

  SchematicMapProvider get _schematic => _prefs.schematicProvider;

  Future<void> _setSchematic(SchematicMapProvider provider) async {
    await _prefs.setSchematicProvider(provider);
    if (mounted) setState(() {});
  }

  Widget _radioTile({
    required String title,
    String? subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: const Color(0xFF2E6DA4)),
            const SizedBox(width: 12),
            Expanded(
              child: subtitle != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: AdaptiveFonts.soraLike(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF1E3552))),
                        Text(subtitle,
                            style: AdaptiveFonts.soraLike(
                                fontSize: 12,
                                color: const Color(0xFF7A8EA4))),
                      ],
                    )
                  : Text(title,
                      style: AdaptiveFonts.soraLike(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF1E3552))),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? const Color(0xFF2E6DA4)
                      : const Color(0xFFB0BEC5),
                  width: selected ? 6 : 2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _SettingsPageScaffold(
      title: l10n.settingsMapProviderTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Info: satellite/hybrid always Google
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F0F8),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 16, color: Color(0xFF2E6DA4)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.mapProviderCombinationHint,
                    style: AdaptiveFonts.soraLike(
                        fontSize: 12, color: const Color(0xFF2E6DA4)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _radioTile(
            title: l10n.mapProviderAuto,
            subtitle: l10n.mapProviderAutoSub,
            icon: Icons.gps_fixed_rounded,
            selected: _schematic == SchematicMapProvider.auto,
            onTap: () => _setSchematic(SchematicMapProvider.auto),
          ),
          const SizedBox(height: 8),
          _radioTile(
            title: l10n.profileMapYandex,
            subtitle: l10n.mapProviderSchematicYandexSub,
            icon: Icons.map_outlined,
            selected: _schematic == SchematicMapProvider.yandex,
            onTap: () => _setSchematic(SchematicMapProvider.yandex),
          ),
          const SizedBox(height: 8),
          _radioTile(
            title: l10n.profileMapGoogle,
            subtitle: l10n.mapProviderSchematicGoogleSub,
            icon: Icons.public_rounded,
            selected: _schematic == SchematicMapProvider.google,
            onTap: () => _setSchematic(SchematicMapProvider.google),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ─── Language settings page ─────────────────────────────────────────────────

class _LanguageSettingsPage extends StatefulWidget {
  const _LanguageSettingsPage();

  @override
  State<_LanguageSettingsPage> createState() => _LanguageSettingsPageState();
}

class _LanguageSettingsPageState extends State<_LanguageSettingsPage> {
  final AppSettingsService _settings = getIt<AppSettingsService>();

  String _languageLabel(String code, AppLocalizations l10n) {
    switch (code) {
      case 'ru':
        return l10n.profileLangRussian;
      case 'uz':
        return l10n.profileLangUzbek;
      default:
        return l10n.profileLangEnglish;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final autoTranslate = _settings.autoTranslateListings;
    return _SettingsPageScaffold(
      title: l10n.settingsLanguageTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Language picker ──────────────────────────────────────
          ...['ru', 'en', 'uz'].map((code) {
            final selected = _settings.languageCode == code;
            return RadioListTile<String>(
              value: code,
              groupValue: _settings.languageCode,
              title: Text(
                _languageLabel(code, l10n),
                style: AdaptiveFonts.soraLike(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
              onChanged: (value) async {
                if (value == null || selected) return;
                await _settings.setLanguageCode(value);
                if (mounted) setState(() {});
              },
            );
          }),
          const SizedBox(height: 16),
          // ── Translation ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              'TRANSLATION',
              style: AdaptiveFonts.soraLike(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF7A8EA4),
                letterSpacing: 0.6,
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              await _settings.setAutoTranslateListings(!autoTranslate);
              if (mounted) setState(() {});
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5FA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD8E2ED)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.translate_rounded,
                    size: 20,
                    color: Color(0xFF2E6DA4),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.settingsAutoTranslateListings,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF1E3552),
                          ),
                        ),
                        Text(
                          l10n.settingsAutoTranslateListingsSub,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 12,
                            color: const Color(0xFF7A8EA4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _PrivToggle(
                    value: autoTranslate,
                    onChanged: (v) async {
                      await _settings.setAutoTranslateListings(v);
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ─── Privacy settings page ──────────────────────────────────────────────────

enum _PrivacyAudience { everyone, followers, nobody }

class _PrivacySettingsPage extends StatefulWidget {
  const _PrivacySettingsPage();

  @override
  State<_PrivacySettingsPage> createState() => _PrivacySettingsPageState();
}

class _PrivacySettingsPageState extends State<_PrivacySettingsPage> {
  late bool _showOnlineStatus;
  late bool _showLastSeen;
  late bool _showAvatar;
  late int  _msgLimit;
  late bool _allowListingCall;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;
    _showOnlineStatus  = user?.showOnlineStatus  ?? true;
    _showLastSeen      = user?.showLastSeen      ?? true;
    _showAvatar        = user?.showAvatar        ?? true;
    _msgLimit          = user?.msgLimit          ?? 3;
    _allowListingCall  = user?.allowListingCall  ?? true;

    // Ensure limit_new_user_msgs is always enabled on the server side
    if (user != null && !user.limitNewUserMsgs) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _patchPrivacy({'limit_new_user_msgs': true, 'msg_limit': _msgLimit});
      });
    }
  }

  Future<void> _patchPrivacy(Map<String, dynamic> fields) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final dio = getIt<DioClient>().dio;
      final response = await dio.patch(
        ApiConstants.userProfilePrivacy,
        data: fields,
      );
      if (!mounted) return;
      final updated = UserModel.fromJson(
          Map<String, dynamic>.from(response.data as Map));
      context.read<AuthBloc>().add(ProfileUpdatedEvent(updated));
    } catch (_) {
      // Revert UI on failure
      if (!mounted) return;
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        final u = authState.user;
        setState(() {
          _showOnlineStatus  = u.showOnlineStatus;
          _showLastSeen      = u.showLastSeen;
          _showAvatar        = u.showAvatar;
          _msgLimit          = u.msgLimit;
          _allowListingCall  = u.allowListingCall;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _SettingsPageScaffold(
      title: l10n.settingsPrivacyTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Profile ──────────────────────────────────────────────
          _sectionLabel(l10n.privacyProfileSection),
          _privToggleRow(
            icon: Icons.circle_outlined,
            title: l10n.settingsShowOnlineStatus,
            value: _showOnlineStatus,
            onChanged: (v) {
              setState(() => _showOnlineStatus = v);
              _patchPrivacy({'show_online_status': v});
            },
          ),
          const SizedBox(height: 8),
          _privToggleRow(
            icon: Icons.access_time_rounded,
            title: l10n.privacyShowLastSeen,
            subtitle: l10n.privacyShowLastSeenSub,
            value: _showLastSeen,
            onChanged: (v) {
              setState(() => _showLastSeen = v);
              _patchPrivacy({'show_last_seen': v});
            },
          ),
          const SizedBox(height: 8),
          _privToggleRow(
            icon: Icons.account_circle_outlined,
            title: l10n.privacyShowAvatar,
            subtitle: l10n.privacyShowAvatarSub,
            value: _showAvatar,
            onChanged: (v) {
              setState(() => _showAvatar = v);
              _patchPrivacy({'show_avatar': v});
            },
          ),
          const SizedBox(height: 24),

          // ── Inbox Control ────────────────────────────────────────
          _sectionLabel(l10n.privacyMessagingSection),
          _privMsgLimitRow(l10n),
          const SizedBox(height: 8),
          _privMsgCountRow(l10n),
          const SizedBox(height: 24),

          // ── Listings ─────────────────────────────────────────────
          _sectionLabel('LISTINGS'),
          _privToggleRow(
            icon: Icons.call_outlined,
            title: l10n.privacyListingCallToggle,
            subtitle: l10n.privacyListingCallToggleSub,
            value: _allowListingCall,
            onChanged: (v) {
              setState(() => _allowListingCall = v);
              _patchPrivacy({'allow_listing_call': v});
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // ── helpers ──────────────────────────────────────────────────────

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        text,
        style: AdaptiveFonts.soraLike(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF7A8EA4),
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _privToggleRow({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    required void Function(bool) onChanged,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD8E2ED)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: const Color(0xFF2E6DA4)),
            const SizedBox(width: 12),
            Expanded(
              child: subtitle != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: AdaptiveFonts.soraLike(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF1E3552))),
                        Text(subtitle,
                            style: AdaptiveFonts.soraLike(
                                fontSize: 12, color: const Color(0xFF7A8EA4))),
                      ],
                    )
                  : Text(title,
                      style: AdaptiveFonts.soraLike(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF1E3552))),
            ),
            _PrivToggle(
              value: value,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }

  Widget _privMsgLimitRow(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD8E2ED)),
      ),
      child: Row(
        children: [
          const Icon(Icons.mark_chat_unread_outlined,
              size: 20, color: Color(0xFF2E6DA4)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(l10n.privacyMsgLimitToggle,
                          style: AdaptiveFonts.soraLike(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF1E3552))),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => showDialog(
                        context: context,
                        builder: (dialogCtx) => AlertDialog(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          title: Text(l10n.privacyMsgLimitToggle,
                              style: AdaptiveFonts.soraLike(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1E3552))),
                          content: Text(l10n.privacyMsgLimitHint,
                              style: AdaptiveFonts.soraLike(
                                  fontSize: 13,
                                  color: const Color(0xFF60778F))),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogCtx),
                              child: Text(l10n.commonOk,
                                  style: AdaptiveFonts.soraLike(
                                      color: const Color(0xFF2E6DA4),
                                      fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ),
                      child: const Icon(Icons.info_outline_rounded,
                          size: 16, color: Color(0xFF8AAFC8)),
                    ),
                  ],
                ),
                Text(l10n.privacyMsgLimitToggleSub,
                    style: AdaptiveFonts.soraLike(
                        fontSize: 12, color: const Color(0xFF7A8EA4))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _privMsgCountRow(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD8E2ED)),
      ),
      child: Row(
        children: [
          const Icon(Icons.tag_rounded, size: 20, color: Color(0xFF2E6DA4)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.privacyMsgLimitCount,
                    style: AdaptiveFonts.soraLike(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF1E3552))),
                Text(l10n.privacyMsgLimitCountSub,
                    style: AdaptiveFonts.soraLike(
                        fontSize: 12, color: const Color(0xFF7A8EA4))),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _msgStepBtn(
                icon: Icons.remove_rounded,
                onTap: _msgLimit > 1 ? () {
                  setState(() => _msgLimit--);
                  _patchPrivacy({'msg_limit': _msgLimit});
                } : null,
              ),
              SizedBox(
                width: 40,
                child: Text(
                  '$_msgLimit',
                  textAlign: TextAlign.center,
                  style: AdaptiveFonts.spaceMonoLike(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E3552)),
                ),
              ),
              _msgStepBtn(
                icon: Icons.add_rounded,
                onTap: _msgLimit < 99 ? () {
                  setState(() => _msgLimit++);
                  _patchPrivacy({'msg_limit': _msgLimit});
                } : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAudiencePicker({
    required BuildContext context,
    required _PrivacyAudience current,
    required void Function(_PrivacyAudience) onSelected,
    required AppLocalizations l10n,
  }) {
    final options = [
      (_PrivacyAudience.everyone, l10n.privacyOptEveryone, Icons.public_rounded),
      (_PrivacyAudience.followers, l10n.privacyOptFollowers, Icons.group_outlined),
      (_PrivacyAudience.nobody, l10n.privacyOptNobody, Icons.block_rounded),
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD8E2ED),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            ...options.map((opt) {
              final (audience, label, icon) = opt;
              final selected = audience == current;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  onSelected(audience);
                  Navigator.of(context).pop();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  child: Row(
                    children: [
                      Icon(icon,
                          size: 20,
                          color: selected
                              ? const Color(0xFF2E6DA4)
                              : const Color(0xFF7A8EA4)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 15,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected
                                ? const Color(0xFF1E3552)
                                : const Color(0xFF60778F),
                          ),
                        ),
                      ),
                      if (selected)
                        const Icon(Icons.check_rounded,
                            size: 20, color: Color(0xFF2E6DA4)),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _msgStepBtn({required IconData icon, VoidCallback? onTap}) {
    final active = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30, height: 30,
        decoration: BoxDecoration(
          color: active ? const Color(0xFFF1F5FA) : const Color(0xFFF7F9FC),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFD8E2ED)),
        ),
        child: Icon(icon, size: 18, color: active ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED)),
      ),
    );
  }
}

// ── Custom toggle switch ─────────────────────────────────────────────────────

class _PrivToggle extends StatelessWidget {
  final bool value;
  final void Function(bool) onChanged;

  const _PrivToggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeInOut,
        width: 44,
        height: 24,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: value ? const Color(0xFF2E6DA4) : const Color(0xFFCDD9E5),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Color(0x26000000),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleSettingItem {
  final String title;
  final String? subtitle;
  final bool initialValue;
  final Future<void> Function(bool value) onChanged;

  const _ToggleSettingItem({
    required this.title,
    required this.initialValue,
    required this.onChanged,
    this.subtitle,
  });
}

class _ToggleSettingsPage extends StatefulWidget {
  final String title;
  final List<_ToggleSettingItem> items;

  const _ToggleSettingsPage({required this.title, required this.items});

  @override
  State<_ToggleSettingsPage> createState() => _ToggleSettingsPageState();
}

class _ToggleSettingsPageState extends State<_ToggleSettingsPage> {
  late final List<bool> _values;

  @override
  void initState() {
    super.initState();
    _values = widget.items.map((item) => item.initialValue).toList();
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsPageScaffold(
      title: widget.title,
      child: Column(
        children: List.generate(widget.items.length, (index) {
          final item = widget.items[index];
          return SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _values[index],
            title: Text(
              item.title,
              style: AdaptiveFonts.soraLike(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
            subtitle: item.subtitle == null
                ? null
                : Text(
                    item.subtitle!,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 13,
                      color: const Color(0xFF7A8EA4),
                    ),
                  ),
            onChanged: (value) async {
              setState(() {
                _values[index] = value;
              });
              await item.onChanged(value);
            },
          );
        }),
      ),
    );
  }
}

class _SingleChoicePage<T> extends StatelessWidget {
  final String title;
  final T current;
  final List<T> options;
  final String Function(T value) labelOf;
  final Future<void> Function(T value) onSelected;

  const _SingleChoicePage({
    required this.title,
    required this.current,
    required this.options,
    required this.labelOf,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return _SettingsPageScaffold(
      title: title,
      child: Column(
        children: options.map((option) {
          return RadioListTile<T>(
            value: option,
            groupValue: current,
            title: Text(
              labelOf(option),
              style: AdaptiveFonts.soraLike(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
            onChanged: (value) async {
              if (value == null) {
                return;
              }
              await onSelected(value);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
          );
        }).toList(),
      ),
    );
  }
}

class _SimpleInfoPage extends StatelessWidget {
  final String title;
  final String message;

  const _SimpleInfoPage({required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return _SettingsPageScaffold(
      title: title,
      child: Text(
        message,
        style: AdaptiveFonts.soraLike(
          fontSize: 16,
          color: const Color(0xFF7A8EA4),
        ),
      ),
    );
  }
}

class _SettingsPageScaffold extends StatelessWidget {
  final String title;
  final Widget child;

  const _SettingsPageScaffold({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF1F5FA),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).pop(),
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 20,
                color: Color(0xFF1E3552),
              ),
            ),
          ),
        ),
        title: Text(
          title,
          style: AdaptiveFonts.soraLike(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1E3552),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: child,
        ),
      ),
    );
  }
}

// --- Agent settings page ------------------------------------------------------

class _AgentSettingsPage extends StatefulWidget {
  const _AgentSettingsPage();

  @override
  State<_AgentSettingsPage> createState() => _AgentSettingsPageState();
}

class _AgentSettingsPageState extends State<_AgentSettingsPage> {
  bool _loading = true;
  // 'none' | 'pending' | 'rejected' | 'agent'
  String _status = 'none';
  _AgentPageData? _data;
  String? _rejectionReason;
  String? _submittedAt;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final dio = getIt<DioClient>().dio;
    try {
      final appResp = await dio.get<Map<String, dynamic>>(ApiConstants.agentApplication);
      final appData = appResp.data!;
      final isAgent   = appData['is_agent'] as bool? ?? false;
      final rawStatus = appData['status'] as String?;

      if (!isAgent && rawStatus != 'approved') {
        if (!mounted) return;
        setState(() {
          _status       = rawStatus ?? 'none';
          _rejectionReason = appData['rejection_reason'] as String?;
          _submittedAt     = appData['submitted_at'] as String?;
          _loading = false;
        });
        return;
      }

      final results = await Future.wait([
        dio.get<Map<String, dynamic>>(ApiConstants.agentMe),
        dio.get<Map<String, dynamic>>(ApiConstants.agentStats),
        dio.get<Map<String, dynamic>>(ApiConstants.agentActivity),
      ]);
      final profile  = results[0].data!;
      final stats    = results[1].data!;
      final actData  = results[2].data!;
      final rawItems = actData['data'] as List<dynamic>? ?? [];
      if (!mounted) return;
      setState(() {
        _data = _AgentPageData(
          agentCode:       profile['agent_code'] as String,
          invitedUsers:    stats['invited_users_count'] as int? ?? 0,
          serviceListings: stats['service_listings_count'] as int? ?? 0,
          payoutRate:      stats['payout_rate'] as int? ?? 0,
          activities:      rawItems
              .whereType<Map<String, dynamic>>()
              .map(_AgentActivityItem.fromJson)
              .toList(),
        );
        _status  = 'agent';
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.response?.statusCode == 403 || e.response?.statusCode == 404) {
        setState(() { _status = 'none'; _loading = false; });
      } else {
        setState(() { _loading = false; });
      }
    }
  }

  Future<void> _submitApplication() async {
    if (_submitting) return;
    setState(() => _submitting = true);

    double? lat;
    double? lng;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm != LocationPermission.always && perm != LocationPermission.whileInUse) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.always || perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
        ).timeout(const Duration(seconds: 5));
        lat = pos.latitude;
        lng = pos.longitude;
      }
    } catch (_) {}

    final dio  = getIt<DioClient>().dio;
    final l10n = AppLocalizations.of(context)!;

    try {
      final resp = await dio.post<Map<String, dynamic>>(
        ApiConstants.agentApplication,
        data: {
          if (lat != null) 'latitude': lat,
          if (lng != null) 'longitude': lng,
        },
      );
      if (!mounted) return;
      final appData = resp.data!;
      setState(() {
        _status      = 'pending';
        _submittedAt = appData['submitted_at'] as String?;
        _submitting  = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.profileAgentApplySuccess)),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      final data = e.response?.data;
      String msg = l10n.profileAgentApplyErrorGeneric;
      if (data is Map) {
        final serverMsg = data['message'] as String? ?? '';
        if (serverMsg.contains('already') && serverMsg.contains('pending')) {
          msg = l10n.profileAgentApplyErrorAlreadyPending;
        } else if (serverMsg.contains('wait')) {
          final days = data['retry_after_days'] as int? ?? 7;
          msg = l10n.profileAgentApplyErrorRecentlyRejected(days);
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    Widget body;
    if (_loading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_status == 'agent' && _data != null) {
      return _AgentDashboardScaffold(data: _data!, l10n: l10n, onRefresh: _load);
    } else if (_status == 'pending') {
      final dateStr = _submittedAt != null
          ? DateFormat('dd.MM.yyyy').format(DateTime.tryParse(_submittedAt!) ?? DateTime.now())
          : null;
      body = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.hourglass_top_rounded, color: Colors.orange, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.profileAgentStatusPendingTitle,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E3552),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.profileAgentStatusPendingSubtitle,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 14,
                          color: const Color(0xFF7A8EA4),
                        ),
                      ),
                      if (dateStr != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          l10n.profileAgentStatusSubmittedAt(dateStr),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 13,
                            color: const Color(0xFF7A8EA4),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    } else if (_status == 'rejected') {
      body = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.cancel_outlined, color: Colors.red, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.profileAgentStatusRejectedTitle,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E3552),
                        ),
                      ),
                      if (_rejectionReason != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          l10n.profileAgentStatusRejectedReason(_rejectionReason!),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 14,
                            color: const Color(0xFF7A8EA4),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _submitting ? null : _submitApplication,
              child: _submitting
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(l10n.profileAgentStatusReapplyButton),
            ),
          ],
        ),
      );
    } else {
      // 'none' — no application yet
      body = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.work_outline_rounded, color: const Color(0xFF2E6DA4), size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.profileAgentApplyTitle,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E3552),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.profileAgentApplySubtitle,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 14,
                          color: const Color(0xFF7A8EA4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _submitting ? null : _submitApplication,
              child: _submitting
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(l10n.profileAgentApplyButton),
            ),
          ],
        ),
      );
    }

    return _SettingsPageScaffold(
      title: l10n.profileAgentSectionTitle,
      child: body,
    );
  }
}

class _AgentActivityItem {
  final String type; // user_registered | listing_created
  final int? amount;
  final DateTime createdAt;

  const _AgentActivityItem({required this.type, this.amount, required this.createdAt});

  factory _AgentActivityItem.fromJson(Map<String, dynamic> json) {
    return _AgentActivityItem(
      type:      json['type'] as String,
      amount:    json['amount'] as int?,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
}

class _AgentPageData {
  final String agentCode;
  final int invitedUsers;
  final int serviceListings;
  final int payoutRate;
  final List<_AgentActivityItem> activities;

  const _AgentPageData({
    required this.agentCode,
    required this.invitedUsers,
    required this.serviceListings,
    required this.payoutRate,
    this.activities = const [],
  });
}

class _AgentInfoContent extends StatelessWidget {
  final _AgentPageData data;
  final AppLocalizations l10n;

  const _AgentInfoContent({required this.data, required this.l10n});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

// ── Full-page dashboard shown when user IS an agent ─────────────────

class _AgentDashboardScaffold extends StatelessWidget {
  final _AgentPageData data;
  final AppLocalizations l10n;
  final VoidCallback onRefresh;

  const _AgentDashboardScaffold({
    required this.data,
    required this.l10n,
    required this.onRefresh,
  });

  static const _kGradientStart = Color(0xFF1A3F6F);
  static const _kGradientEnd   = Color(0xFF2E6DA4);
  static const _kCardBg        = Colors.white;
  static const _kSubText       = Color(0xFF7A8EA4);
  static const _kDivider       = Color(0xFFE8EFF7);

  @override
  Widget build(BuildContext context) {
    final totalEarnings = data.serviceListings * data.payoutRate;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5FA),
      body: CustomScrollView(
        slivers: [
          // ── Gradient app bar ──────────────────────────────────────
          SliverAppBar(
            expandedHeight: 260,
            pinned: true,
            backgroundColor: _kGradientStart,
            surfaceTintColor: Colors.transparent,
            leading: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.of(context).pop(),
                child: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: Colors.white),
              ),
            ),
            title: Text(
              lgo.profileAgentSectionTitle,
              style: AdaptiveFonts.soraLike(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_kGradientStart, _kGradientEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          lgo.profileAgentTotalEarnings,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.7),
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _formatNumber(totalEarnings),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        // 3 sub-stats
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(child: _StatPill(
                                label: lgo.profileAgentUsersLabel,
                                value: '${data.invitedUsers}',
                                color: const Color(0xFFE8F4FF),
                              )),
                              const SizedBox(width: 8),
                              Expanded(child: _StatPill(
                                label: lgo.profileAgentListingsLabel,
                                value: '${data.serviceListings}',
                                color: const Color(0xFFE8F4FF),
                              )),
                              const SizedBox(width: 8),
                              Expanded(child: _StatPill(
                                label: lgo.profileAgentRateLabel,
                                value: _formatNumber(data.payoutRate),
                                color: const Color(0xFFE8F4FF),
                              )),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Body content ──────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
              child: Column(
                children: [
                  // Action buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _ActionButton(
                        icon: Icons.copy_rounded,
                        label: lgo.profileAgentCopyCode,
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: data.agentCode));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(lgo.profileAgentCodeCopied),
                              duration: const Duration(seconds: 2)),
                          );
                        },
                      ),
                      _ActionButton(
                        icon: Icons.person_add_alt_1_rounded,
                        label: lgo.profileAgentShare,
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: data.agentCode));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(lgo.profileAgentCodeCopied),
                              duration: const Duration(seconds: 2)),
                          );
                        },
                      ),
                      _ActionButton(
                        icon: Icons.refresh_rounded,
                        label: lgo.profileAgentRateLabel,
                        onTap: onRefresh,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Agent code card
                  _InfoCard(
                    icon: Icons.badge_outlined,
                    label: lgo.profileAgentIdLabel,
                    value: data.agentCode,
                    trailing: Icon(Icons.copy_outlined, size: 18, color: _kSubText),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: data.agentCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(lgo.profileAgentCodeCopied),
                          duration: const Duration(seconds: 2)),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  // Activity feed
                  _ActivityFeed(activities: data.activities, l10n: lgo),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ignore: non_constant_identifier_names
  AppLocalizations get lgo => l10n;

  static String _formatNumber(int n) {
    if (n == 0) return '0';
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('\u00A0');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatPill({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AdaptiveFonts.soraLike(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AdaptiveFonts.soraLike(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.07),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(icon, size: 26, color: const Color(0xFF2E6DA4)),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: AdaptiveFonts.soraLike(
              fontSize: 12,
              color: const Color(0xFF7A8EA4),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool highlighted;

  const _InfoCard({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF2E6DA4).withValues(alpha: 0.10),
                ),
                child: Icon(icon, size: 20, color: const Color(0xFF2E6DA4)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 14,
                    color: const Color(0xFF1E3552),
                  ),
                ),
              ),
              Text(
                value,
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: highlighted ? const Color(0xFF2E6DA4) : const Color(0xFF1E3552),
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 4), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityFeed extends StatelessWidget {
  final List<_AgentActivityItem> activities;
  final AppLocalizations l10n;

  const _ActivityFeed({required this.activities, required this.l10n});

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return l10n.profileJustNow;
  }

  static String _formatAmount(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('\u00A0');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            l10n.profileAgentActivityTitle,
            style: AdaptiveFonts.soraLike(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1E3552),
            ),
          ),
        ),
        if (activities.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Icon(Icons.timeline_outlined, size: 36, color: const Color(0xFFB0C4D8)),
                const SizedBox(height: 10),
                Text(
                  l10n.profileAgentActivityEmpty,
                  textAlign: TextAlign.center,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 13,
                    color: const Color(0xFF7A8EA4),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: activities.length,
              separatorBuilder: (_, __) => const Divider(
                height: 1,
                indent: 56,
                thickness: 0.6,
                color: Color(0xFFE8EFF7),
              ),
              itemBuilder: (context, index) {
                final item = activities[index];
                final isListing = item.type == 'listing_created';
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isListing
                              ? const Color(0xFF27AE60).withValues(alpha: 0.12)
                              : const Color(0xFF2E6DA4).withValues(alpha: 0.10),
                        ),
                        child: Icon(
                          isListing ? Icons.attach_money_rounded : Icons.person_add_alt_1_rounded,
                          size: 18,
                          color: isListing ? const Color(0xFF27AE60) : const Color(0xFF2E6DA4),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isListing
                                  ? l10n.profileAgentActivityListingCreated
                                  : l10n.profileAgentActivityUserRegistered,
                              style: AdaptiveFonts.soraLike(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1E3552),
                              ),
                            ),
                            if (isListing && item.amount != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                l10n.profileAgentActivityEarned(_formatAmount(item.amount!)),
                                style: AdaptiveFonts.soraLike(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF27AE60),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _timeAgo(item.createdAt),
                        style: AdaptiveFonts.soraLike(
                          fontSize: 11,
                          color: const Color(0xFFB0C4D8),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _AgentStatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _AgentStatRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

// ─── Delete Account Sheet ─────────────────────────────────────────────────────

typedef _DeleteCallback = Future<void> Function(
  String code,
  String reason,
  String? detail,
);

class _DeleteAccountSheet extends StatefulWidget {
  final String phone;
  final _DeleteCallback onDelete;

  const _DeleteAccountSheet({required this.phone, required this.onDelete});

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  static const _cooldown = 60;

  // Steps: 0 = reason selection, 1 = OTP verification
  int _step = 0;

  // Reason step
  String? _selectedReason;
  final _customCtrl = TextEditingController();

  // OTP step
  final _otpCtrl = TextEditingController();
  bool _loading = false;
  bool _otpSent = false;
  String? _otpError;
  int _secondsLeft = 0;
  Timer? _timer;

  static const _reasons = [
    ('no_longer_needed',    Icons.check_circle_outline_rounded),
    ('privacy',             Icons.shield_outlined),
    ('switching_platform',  Icons.swap_horiz_rounded),
    ('notifications',       Icons.notifications_off_outlined),
    ('bad_experience',      Icons.sentiment_dissatisfied_outlined),
    ('other',               Icons.more_horiz_rounded),
  ];

  @override
  void dispose() {
    _customCtrl.dispose();
    _otpCtrl.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = _cooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      if (_secondsLeft <= 1) {
        t.cancel(); setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  String _reasonLabel(String key, AppLocalizations l10n) => switch (key) {
    'no_longer_needed'   => l10n.deleteAccountReasonNoLongerNeeded,
    'privacy'            => l10n.deleteAccountReasonPrivacy,
    'switching_platform' => l10n.deleteAccountReasonSwitching,
    'notifications'      => l10n.deleteAccountReasonNotifications,
    'bad_experience'     => l10n.deleteAccountReasonBadExperience,
    _                    => l10n.deleteAccountReasonOther,
  };

  Future<void> _goToOtp() async {
    if (_selectedReason == null) return;
    setState(() { _step = 1; _loading = true; _otpError = null; });
    await _sendOtp();
  }

  Future<void> _sendOtp() async {
    setState(() { _loading = true; _otpError = null; });
    try {
      await getIt<AuthRepository>().sendOtp(
        widget.phone,
        context: 'delete_account',
      );
      if (!mounted) return;
      setState(() { _otpSent = true; _loading = false; _otpCtrl.clear(); });
      _startTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final msg = _extractApiError(e) ??
          AppLocalizations.of(context)!.deleteAccountSmsFailed;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _confirmDelete() async {
    final code = _otpCtrl.text.trim();
    if (code.length != 6 || _loading) return;
    setState(() { _loading = true; _otpError = null; });
    try {
      // OTP is verified server-side inside DELETE /user/account.
      await widget.onDelete(
        code,
        _selectedReason!,
        _customCtrl.text.trim().isEmpty ? null : _customCtrl.text.trim(),
      );
      // Sheet is closed by onDelete on success; keep loading until then.
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _otpError = _extractApiError(e) ??
            AppLocalizations.of(context)!.deleteAccountOtpError;
      });
    }
  }

  String? _extractApiError(dynamic e) {
    try {
      final data = (e as dynamic).response?.data;
      if (data is Map) {
        final message = data['message'];
        if (message is String && message.isNotEmpty) return message;
        final errors = data['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) return first.first.toString();
          if (first is String) return first;
        }
      }
    } catch (_) {}
    return null;
  }

  // ── Masked phone display ───────────────────────────────────────────────────

  String _maskPhone(String? phone) {
    if (phone == null || phone.isEmpty) return '***';
    if (phone.length <= 4) return phone;
    final visible = phone.substring(phone.length - 2);
    final prefix = phone.substring(0, 4);
    return '$prefix *** ** $visible';
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: _step == 0 ? _buildReasonStep(l10n) : _buildOtpStep(l10n),
        ),
      ),
    );
  }

  // ── Step 0: Reason ─────────────────────────────────────────────────────────

  Widget _buildReasonStep(AppLocalizations l10n) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // drag handle
          Center(
            child: Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: const Color(0xFFD8E2ED),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Icon + title
          Row(
            children: [
              Container(
                width: 40, height: 40,
                decoration: const BoxDecoration(
                  color: Color(0xFFFBE9E7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.person_remove_outlined, size: 20, color: Color(0xFFB6453A)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.deleteAccountReasonTitle,
                      style: AdaptiveFonts.soraLike(fontSize: 17, fontWeight: FontWeight.w700, color: const Color(0xFF1E3552)),
                    ),
                    Text(
                      l10n.deleteAccountReasonSubtitle,
                      style: AdaptiveFonts.soraLike(fontSize: 12, color: const Color(0xFF7A8EA4)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Reason cards
          ..._reasons.map((r) {
            final (key, icon) = r;
            final selected = _selectedReason == key;
            return GestureDetector(
              onTap: () => setState(() => _selectedReason = key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFFEDF4FB) : const Color(0xFFF7F9FC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: selected ? const Color(0xFF2E6DA4) : const Color(0xFF7A8EA4)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _reasonLabel(key, l10n),
                        style: AdaptiveFonts.soraLike(
                          fontSize: 14,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                          color: selected ? const Color(0xFF1E3552) : const Color(0xFF60778F),
                        ),
                      ),
                    ),
                    AnimatedOpacity(
                      opacity: selected ? 1 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: const Icon(Icons.check_circle_rounded, size: 20, color: Color(0xFF2E6DA4)),
                    ),
                  ],
                ),
              ),
            );
          }),

          // Custom detail text field (always visible, becomes prominent for 'other')
          const SizedBox(height: 4),
          TextField(
            controller: _customCtrl,
            maxLines: 3,
            maxLength: 300,
            textInputAction: TextInputAction.done,
            style: AdaptiveFonts.soraLike(fontSize: 14, color: const Color(0xFF1E3552)),
            decoration: InputDecoration(
              hintText: l10n.deleteAccountCustomHint,
              hintStyle: AdaptiveFonts.soraLike(fontSize: 14, color: const Color(0xFFADBDCC)),
              filled: true,
              fillColor: const Color(0xFFF7F9FC),
              counterStyle: AdaptiveFonts.soraLike(fontSize: 11, color: const Color(0xFFADBDCC)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Continue button
          SizedBox(
            width: double.infinity,
            height: 50,
            child: AnimatedOpacity(
              opacity: _selectedReason != null ? 1.0 : 0.45,
              duration: const Duration(milliseconds: 160),
              child: GestureDetector(
                onTap: _selectedReason != null ? _goToOtp : null,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFB6453A),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: _loading
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(
                          l10n.deleteAccountContinue,
                          style: AdaptiveFonts.soraLike(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Step 1: OTP ────────────────────────────────────────────────────────────

  Widget _buildOtpStep(AppLocalizations l10n) {
    final maskedPhone = _maskPhone(widget.phone);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // drag handle
          Container(
            width: 40, height: 4,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              color: const Color(0xFFD8E2ED),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Back button
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: () => setState(() { _step = 0; _otpCtrl.clear(); _otpError = null; _timer?.cancel(); }),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: Color(0xFF2E6DA4)),
                  const SizedBox(width: 4),
                  Text(
                    l10n.commonBack,
                    style: AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF2E6DA4), fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Icon
          Container(
            width: 64, height: 64,
            decoration: const BoxDecoration(color: Color(0xFFFBE9E7), shape: BoxShape.circle),
            child: const Icon(Icons.sms_outlined, size: 30, color: Color(0xFFB6453A)),
          ),
          const SizedBox(height: 16),

          Text(
            l10n.deleteAccountOtpTitle,
            textAlign: TextAlign.center,
            style: AdaptiveFonts.soraLike(fontSize: 17, fontWeight: FontWeight.w700, color: const Color(0xFF1E3552)),
          ),
          const SizedBox(height: 6),
          Text(
            _otpSent ? l10n.deleteAccountOtpSubtitle(maskedPhone) : l10n.deleteAccountSending,
            textAlign: TextAlign.center,
            style: AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF60778F), height: 1.4),
          ),
          const SizedBox(height: 24),

          // OTP field
          TextField(
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            autofocus: true,
            enabled: _otpSent && !_loading,
            onChanged: (v) {
              setState(() => _otpError = null);
              if (v.length == 6) _confirmDelete();
            },
            style: AdaptiveFonts.spaceMonoLike(fontSize: 24, fontWeight: FontWeight.w700, color: const Color(0xFF1E3552), letterSpacing: 8),
            decoration: InputDecoration(
              counterText: '',
              hintText: '• • • • • •',
              hintStyle: AdaptiveFonts.soraLike(fontSize: 22, color: const Color(0xFFD8E2ED)),
              errorText: _otpError,
              filled: true,
              fillColor: const Color(0xFFF7F9FC),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8E2ED))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5)),
              errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFB6453A))),
            ),
          ),
          const SizedBox(height: 12),

          // Resend button
          GestureDetector(
            onTap: _secondsLeft == 0 && !_loading ? _sendOtp : null,
            child: Text(
              _secondsLeft > 0
                  ? l10n.deleteAccountOtpResend(_secondsLeft)
                  : l10n.deleteAccountOtpResendNow,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _secondsLeft > 0 ? const Color(0xFFADBDCC) : const Color(0xFF2E6DA4),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Confirm delete button
          SizedBox(
            width: double.infinity,
            height: 50,
            child: GestureDetector(
              onTap: _otpCtrl.text.length == 6 && !_loading ? _confirmDelete : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                decoration: BoxDecoration(
                  color: _otpCtrl.text.length == 6 && !_loading
                      ? const Color(0xFFB6453A)
                      : const Color(0xFFD8E2ED),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: _loading
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(
                        l10n.deleteAccountOtpConfirm,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _otpCtrl.text.length == 6 ? Colors.white : const Color(0xFF7A8EA4),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
