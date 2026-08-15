import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/shared/widgets/app_confirm_dialog.dart';

import '../../domain/usecases/get_linked_providers_usecase.dart';
import '../../domain/usecases/link_provider_usecase.dart';
import '../../domain/usecases/unlink_provider_usecase.dart';
import '../../data/services/social_auth_flow_service.dart';
import '../../../../app/di/injection.dart';
import '../../../../core/network/dio_client.dart';
import '../bloc/auth_bloc.dart';

// ─── Design tokens ────────────────────────────────────────────────────────────
const _kBg       = Color(0xFFF1F5FA);
const _kCardBg   = Color(0xFFF7F9FC);
const _kBorder   = Color(0xFFD8E2ED);
const _kPrimary  = Color(0xFF2E6DA4);
const _kTxtH     = Color(0xFF1E3552);
const _kTxtSub   = Color(0xFF60778F);
const _kTxtMeta  = Color(0xFF7A8EA4);
const _kError    = Color(0xFFEF4444);
const _kSuccess  = Color(0xFF27AE60);

// ─── Provider model ───────────────────────────────────────────────────────────

class _ProviderInfo {
  final String id;
  final bool linked;
  final String? displayName;

  const _ProviderInfo({
    required this.id,
    required this.linked,
    this.displayName,
  });

  String get label => id == 'apple' ? 'Apple' : 'Google';
}

// ─── Page ─────────────────────────────────────────────────────────────────────

class LinkedProvidersPage extends StatefulWidget {
  final GetLinkedProvidersUseCase getLinkedProviders;
  final LinkProviderUseCase linkProvider;
  final UnlinkProviderUseCase unlinkProvider;

  const LinkedProvidersPage({
    super.key,
    required this.getLinkedProviders,
    required this.linkProvider,
    required this.unlinkProvider,
  });

  @override
  State<LinkedProvidersPage> createState() => _LinkedProvidersPageState();
}

class _LinkedProvidersPageState extends State<LinkedProvidersPage> {
  bool _loading = true;
  List<_ProviderInfo> _providers = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final raw = await widget.getLinkedProviders();
      if (!mounted) return;
      setState(() {
        _providers = raw.map((p) => _ProviderInfo(
          id: p['provider'] as String,
          linked: p['linked'] as bool? ?? false,
          displayName: p['display_name'] as String?,
        )).toList();
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Не удалось загрузить список аккаунтов');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ─── Link ─────────────────────────────────────────────────────────────────

  Future<void> _linkProvider(_ProviderInfo info) async {
    // Already linked — offer to replace.
    if (info.linked) {
      await _showReplaceFlow(info);
      return;
    }

    setState(() => _loading = true);
    try {
      await widget.linkProvider(info.id);
      _showSnack('${info.label} успешно привязан', isError: false);
      await _load();
      // Refresh AuthBloc user.
      if (mounted) {
        context.read<AuthBloc>().add(CheckAuthEvent());
      }
    } on SocialAuthCancelledException {
      setState(() => _loading = false);
    } on DioException catch (e) {
      setState(() => _loading = false);
      if (e.response?.statusCode == 409) {
        // Backend says this social identity is already linked to a DIFFERENT account.
        final data = e.response?.data;
        final linkedTo = (data is Map) ? data['linked_to'] : null;
        final otherName = (linkedTo is Map) ? linkedTo['name'] as String? : null;
        if (mounted) await _showAlreadyLinkedOtherAccount(info, otherName);
      } else {
        _showSnack(_extractMessage(e), isError: true);
      }
    } catch (e) {
      setState(() => _loading = false);
      _showSnack(e.toString(), isError: true);
    }
  }

  // ─── Replace existing link (SMS confirmation) ─────────────────────────────

  Future<void> _showReplaceFlow(_ProviderInfo info) async {
    final confirmed = await _showReplaceDialog(info);
    if (confirmed != true || !mounted) return;

    // Send SMS OTP to verify the user's identity before replacing.
    final authState = context.read<AuthBloc>().state;
    final phone = authState is AuthAuthenticated ? authState.user.phone : null;
    if (phone == null || phone.isEmpty) {
      _showSnack('Не удалось получить номер телефона', isError: true);
      return;
    }

    final otpResult = await _showOtpSheet(phone);
    if (otpResult != true || !mounted) return;

    setState(() => _loading = true);
    try {
      // Unlink old, then link new.
      await widget.unlinkProvider(info.id);
      await widget.linkProvider(info.id);
      _showSnack('${info.label} успешно заменён', isError: false);
      await _load();
      if (mounted) context.read<AuthBloc>().add(CheckAuthEvent());
    } on SocialAuthCancelledException {
      setState(() => _loading = false);
    } catch (e) {
      setState(() => _loading = false);
      _showSnack(_extractMessage(e), isError: true);
    }
  }

  Future<bool?> _showReplaceDialog(_ProviderInfo info) {
    final body = info.displayName != null
        ? 'Сейчас привязан аккаунт «${info.displayName}».\n\nВы хотите отвязать его и привязать новый? Для подтверждения отправим SMS-код на ваш номер.'
        : 'Вы хотите отвязать текущий аккаунт ${info.label} и привязать новый?\n\nДля подтверждения отправим SMS-код на ваш номер телефона.';
    return AppConfirmDialog.show(
      context: context,
      icon: Icons.swap_horiz_rounded,
      title: 'Заменить ${info.label}?',
      body: body,
      cancelLabel: 'Отмена',
      confirmLabel: 'Получить код',
    );
  }

  Future<void> _showAlreadyLinkedOtherAccount(_ProviderInfo info, String? otherName) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF3CD),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.link_off_rounded, size: 32, color: Color(0xFFD97706)),
              ),
              const SizedBox(height: 16),
              Text(
                '${info.label} уже используется',
                textAlign: TextAlign.center,
                style: AdaptiveFonts.soraLike(fontSize: 17, fontWeight: FontWeight.w700, color: const Color(0xFF1E3552)),
              ),
              const SizedBox(height: 8),
              Text(
                otherName != null
                    ? 'Аккаунт ${info.label} ($otherName) уже привязан к другому профилю LocalLink. Отвяжите его от того профиля, чтобы добавить сюда.'
                    : 'Этот аккаунт ${info.label} уже привязан к другому профилю LocalLink.',
                textAlign: TextAlign.center,
                style: AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF60778F), height: 1.45),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _kPrimary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Понятно',
                      style: AdaptiveFonts.soraLike(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── OTP bottom sheet ─────────────────────────────────────────────────────

  Future<bool?> _showOtpSheet(String phone) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _OtpConfirmSheet(phone: phone),
    );
  }

  // ─── Unlink ───────────────────────────────────────────────────────────────

  Future<void> _unlinkProvider(_ProviderInfo info) async {
    final confirmed = await AppConfirmDialog.showDelete(
      context: context,
      icon: Icons.link_off_rounded,
      title: 'Отвязать ${info.label}?',
      body: 'После отвязки вы сможете входить только через телефон + пароль.',
      cancelLabel: 'Отмена',
      confirmLabel: 'Отвязать',
    );
    if (!confirmed) return;

    setState(() => _loading = true);
    try {
      await widget.unlinkProvider(info.id);
      _showSnack('${info.label} отвязан', isError: false);
      await _load();
      if (mounted) context.read<AuthBloc>().add(CheckAuthEvent());
    } catch (e) {
      setState(() => _loading = false);
      _showSnack(_extractMessage(e), isError: true);
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  void _showSnack(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: AdaptiveFonts.soraLike(fontSize: 13)),
        backgroundColor: isError ? _kError : _kSuccess,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  String _extractMessage(dynamic e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data.containsKey('message')) {
        return data['message'] as String? ?? e.message ?? e.toString();
      }
    }
    return e.toString();
  }

  Widget _providerIcon(String id, {double size = 28}) {
    if (id == 'apple') {
      return SvgPicture.asset('assets/logos/apple.svg', width: size, height: size);
    }
    return Image.asset('assets/logos/GoogleG_FullColor_RGB.png', width: size, height: size);
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: _kTxtH),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Привязанные аккаунты',
          style: AdaptiveFonts.soraLike(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _kTxtH,
          ),
        ),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : _buildList(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 48, color: _kTxtMeta),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center,
                style: AdaptiveFonts.soraLike(fontSize: 14, color: _kTxtSub)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text('Повторить', style: AdaptiveFonts.soraLike(fontSize: 14, fontWeight: FontWeight.w600)),
              style: ElevatedButton.styleFrom(
                backgroundColor: _kPrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        // ── Info banner ──────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F4FD),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFB8D9F2)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded, color: _kPrimary, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Привязанные аккаунты позволяют входить через Google или Apple. Войти через телефон + пароль можно всегда.',
                  style: AdaptiveFonts.soraLike(fontSize: 12, color: _kPrimary, height: 1.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // ── Provider cards ───────────────────────────────────────────
        ..._providers.map((p) => _buildProviderCard(p)),

        if (_providers.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'Нет доступных провайдеров',
                style: AdaptiveFonts.soraLike(fontSize: 14, color: _kTxtMeta),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProviderCard(_ProviderInfo info) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: info.linked ? const Color(0xFFB8D9F2) : _kBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // ── Icon ─────────────────────────────────────────────────
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: info.linked ? const Color(0xFFE8F4FD) : const Color(0xFFF1F5FA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kBorder),
            ),
            child: Center(child: _providerIcon(info.id, size: 24)),
          ),
          const SizedBox(width: 14),

          // ── Text ─────────────────────────────────────────────────
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  info.label,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _kTxtH,
                  ),
                ),
                const SizedBox(height: 3),
                if (info.linked && info.displayName != null)
                  Text(
                    info.displayName!,
                    style: AdaptiveFonts.soraLike(fontSize: 12, color: _kTxtSub),
                    overflow: TextOverflow.ellipsis,
                  )
                else
                  Text(
                    info.linked ? 'Привязан' : 'Не привязан',
                    style: AdaptiveFonts.soraLike(
                      fontSize: 12,
                      color: info.linked ? _kSuccess : _kTxtMeta,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // ── Action ───────────────────────────────────────────────
          if (info.linked) ...[
            // Change button
            TextButton(
              onPressed: () => _linkProvider(info),
              style: TextButton.styleFrom(
                foregroundColor: _kPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Изменить',
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _kPrimary,
                ),
              ),
            ),
            const SizedBox(width: 4),
            // Unlink button
            IconButton(
              onPressed: () => _unlinkProvider(info),
              icon: const Icon(Icons.link_off_rounded, size: 20, color: _kError),
              tooltip: 'Отвязать',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            ),
          ] else
            ElevatedButton(
              onPressed: () => _linkProvider(info),
              style: ElevatedButton.styleFrom(
                backgroundColor: _kPrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                'Привязать',
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── OTP confirmation bottom sheet ───────────────────────────────────────────

class _OtpConfirmSheet extends StatefulWidget {
  final String phone;
  const _OtpConfirmSheet({required this.phone});

  @override
  State<_OtpConfirmSheet> createState() => _OtpConfirmSheetState();
}

class _OtpConfirmSheetState extends State<_OtpConfirmSheet> {
  final _otpCtrl = TextEditingController();
  final _otpFocus = FocusNode();
  bool _sent = false;
  bool _loading = false;
  String? _error;

  static const int _cooldown = 60;
  int _secondsLeft = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _sendOtp();
  }

  @override
  void dispose() {
    _otpCtrl.dispose();
    _otpFocus.dispose();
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
    setState(() { _loading = true; _error = null; });
    try {
      await getIt<DioClient>().dio.post(
        '/auth/send-otp',
        data: {'phone': widget.phone, 'context': 'security'},
      );
      if (mounted) {
        setState(() { _sent = true; _loading = false; });
        _startTimer();
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) _otpFocus.requestFocus();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Не удалось отправить код';
          _loading = false;
        });
      }
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otpCtrl.text.trim();
    if (code.length != 6) return;
    setState(() { _loading = true; _error = null; });
    try {
      await getIt<DioClient>().dio.post(
        '/auth/verify-otp',
        data: {'phone': widget.phone, 'code': code, 'context': 'security'},
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Неверный код';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      decoration: const BoxDecoration(
        color: _kBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 16, 24, 32 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: _kBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFFE3EDF7),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.sms_outlined, color: _kPrimary, size: 26),
          ),
          const SizedBox(height: 14),
          Text(
            'Подтверждение',
            style: AdaptiveFonts.soraLike(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _kTxtH,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Отправили SMS с кодом на номер\n${widget.phone}',
            textAlign: TextAlign.center,
            style: AdaptiveFonts.soraLike(fontSize: 13, color: _kTxtSub, height: 1.5),
          ),
          const SizedBox(height: 20),
          if (_loading && !_sent)
            const CircularProgressIndicator()
          else ...[
            TextField(
              controller: _otpCtrl,
              focusNode: _otpFocus,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              textAlign: TextAlign.center,
              style: AdaptiveFonts.soraLike(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: _kTxtH,
                letterSpacing: 8,
              ),
              decoration: InputDecoration(
                hintText: '------',
                hintStyle: AdaptiveFonts.soraLike(
                  fontSize: 26,
                  color: _kBorder,
                  letterSpacing: 8,
                ),
                filled: true,
                fillColor: _kCardBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _kBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _kBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _kPrimary, width: 1.5),
                ),
                errorText: _error,
                errorStyle: AdaptiveFonts.soraLike(fontSize: 12, color: _kError),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              ),
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _verifyOtp(),
            ),
            const SizedBox(height: 8),
            // Resend
            if (_secondsLeft > 0)
              Text(
                'Повторная отправка через $_secondsLeft с',
                style: AdaptiveFonts.soraLike(fontSize: 12, color: _kTxtMeta),
              )
            else
              TextButton(
                onPressed: _loading ? null : _sendOtp,
                child: Text(
                  'Отправить код повторно',
                  style: AdaptiveFonts.soraLike(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _kPrimary,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: (_loading || _otpCtrl.text.length != 6) ? null : _verifyOtp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kPrimary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFF8AAFC8),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text(
                        'Подтвердить',
                        style: AdaptiveFonts.soraLike(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
