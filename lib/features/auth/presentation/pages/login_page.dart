import 'dart:async';
import 'package:flutter/material.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import '../bloc/auth_bloc.dart';
import '../../../../app/router/route_names.dart';
import '../../../../shared/widgets/uz_phone_input.dart';
import '../widgets/social_account_choice_sheet.dart';

// ─── Design tokens (matches chat/conversations style) ─────────────────────────
const _kBg       = Color(0xFFF1F5FA);
const _kCardBg   = Color(0xFFF7F9FC);
const _kBorder   = Color(0xFFD8E2ED);
const _kPrimary  = Color(0xFF2E6DA4);
const _kPriDim   = Color(0xFF8AAFC8);
const _kTxtH     = Color(0xFF1E3552);
const _kTxtSub   = Color(0xFF60778F);
const _kTxtMeta  = Color(0xFF7A8EA4);
const _kError    = Color(0xFFEF4444);

InputDecoration _fd({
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
      fillColor: _kCardBg,
      labelStyle: AdaptiveFonts.soraLike(fontSize: 13, color: _kTxtMeta),
      hintStyle: AdaptiveFonts.soraLike(fontSize: 14, color: _kTxtMeta),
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );

// ─── Page ─────────────────────────────────────────────────────────────────────

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    this.authSource,
    /// When set, after successful login the given provider will be linked
    /// to the just-authenticated account.
    this.socialProvider,
    /// 'link' — login to link an existing account to a social provider.
    this.mode,
  });

  final String? authSource;
  final String? socialProvider;
  final String? mode;

  bool get isLinkMode =>
      mode == 'link' && socialProvider != null && socialProvider!.isNotEmpty;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _phoneCtrl     = TextEditingController();
  final _otpCtrl       = TextEditingController();
  final _passwordCtrl  = TextEditingController();
  final _phoneFocus    = FocusNode();
  final _otpFocus      = FocusNode();
  final _passwordFocus = FocusNode();

  bool   _otpSent        = false;
  bool   _passwordStep   = false;
  String _sentPhone      = '';
  bool   _obscurePassword = true;

  static const int _cooldown = 60;
  int    _secondsLeft = 0;
  Timer? _timer;

  String _routeWithSource(String route) {
    final source = widget.authSource?.trim();
    if (source == null || source.isEmpty) return route;
    final sep = route.contains('?') ? '&' : '?';
    return '$route${sep}source=${Uri.encodeComponent(source)}';
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneFocus.dispose();
    _otpFocus.dispose();
    _passwordFocus.dispose();
    _timer?.cancel();
    super.dispose();
  }

  bool get _phoneValid =>
      _phoneCtrl.text.replaceAll(RegExp(r'[^\d]'), '').length == 9;

  String get _normalizedPhone =>
      uzPhoneNormalize(_phoneCtrl.text);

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

  void _sendOtp() {
    if (!_phoneValid) return;
    _sentPhone = _normalizedPhone;
    context.read<AuthBloc>().add(PhoneSendOtpRequested(_sentPhone));
  }

  void _resendOtp() {
    _otpCtrl.clear();
    context.read<AuthBloc>().add(PhoneSendOtpRequested(_sentPhone));
    _startTimer();
  }

  void _verifyOtp() {
    final code = _otpCtrl.text.trim();
    if (code.length != 6) return;
    context.read<AuthBloc>().add(LoginOtpVerifyRequested(_sentPhone, code));
  }

  void _loginWithPassword() {
    final pw = _passwordCtrl.text.trim();
    if (pw.isEmpty) return;
    context.read<AuthBloc>().add(LoginWithPhoneRequested(_sentPhone, pw));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final compact = MediaQuery.of(context).size.height < 740;
    final hPad = compact ? 20.0 : 24.0;

    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final isLoading = state is AuthLoading;

        // Determine which action and label the bottom button should have
        final VoidCallback? primaryAction;
        final String primaryLabel;
        if (_passwordStep) {
          primaryLabel  = l10n.authSignInButton;
          primaryAction = (isLoading || _passwordCtrl.text.trim().isEmpty) ? null : _loginWithPassword;
        } else if (_otpSent) {
          primaryLabel  = l10n.authOtpConfirmButton;
          primaryAction = (isLoading || _otpCtrl.text.length != 6) ? null : _verifyOtp;
        } else {
          primaryLabel  = l10n.authSendCodeButton;
          primaryAction = (isLoading || !_phoneValid) ? null : _sendOtp;
        }

        return Scaffold(
          backgroundColor: _kBg,
          extendBodyBehindAppBar: true,
          resizeToAvoidBottomInset: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: _kTxtH),
              onPressed: () => context.go(RouteNames.profile),
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
              child: _primaryBtn(
                label: primaryLabel,
                onPressed: primaryAction,
                loading: isLoading,
              ),
            ),
          ),
          body: SafeArea(
            child: BlocListener<AuthBloc, AuthState>(
              listener: (context, state) {
                if (state is OtpSent) {
                  setState(() {
                    _sentPhone    = state.phone.isNotEmpty ? state.phone : _sentPhone;
                    _otpSent      = true;
                    _passwordStep = false;
                    _otpCtrl.clear();
                  });
                  _startTimer();
                  Future.delayed(const Duration(milliseconds: 100), () {
                    if (mounted) _otpFocus.requestFocus();
                  });
                } else if (state is OtpVerified) {
                  setState(() {
                    _passwordStep = true;
                    _passwordCtrl.clear();
                  });
                  Future.delayed(const Duration(milliseconds: 100), () {
                    if (mounted) _passwordFocus.requestFocus();
                  });
                } else if (state is AuthAuthenticated) {
                  if (widget.isLinkMode) {
                    // After login, link the pending social provider.
                    context.read<AuthBloc>().add(
                      SocialLinkAfterAuthRequested(widget.socialProvider!),
                    );
                  } else {
                    context.go(RouteNames.main);
                  }
                } else if (state is SocialLinkSuccess) {
                  // Social was linked — go to main.
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${_providerLabel(widget.socialProvider ?? '')} успешно привязан',
                        style: AdaptiveFonts.soraLike(fontSize: 13),
                      ),
                      backgroundColor: const Color(0xFF27AE60),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      margin: const EdgeInsets.all(16),
                    ),
                  );
                  context.go(RouteNames.main);
                } else if (state is SocialAccountNotFound) {
                  SocialAccountChoiceSheet.show(
                    context,
                    provider: state.provider,
                    socialDisplayName: state.socialDisplayName,
                    onCreateNew: () => context.go(
                      _routeWithSource('${RouteNames.profileRegister}?social_provider=${state.provider}'),
                    ),
                    onLinkExisting: () => context.go(
                      _routeWithSource('${RouteNames.profileLogin}?social_provider=${state.provider}&mode=link'),
                    ),
                  );
                } else if (state is AuthError) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AuthErrorMessage.of(context, state), style: AdaptiveFonts.soraLike(fontSize: 13)),
                      backgroundColor: _kError,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      margin: const EdgeInsets.all(16),
                      duration: const Duration(seconds: 4),
                    ),
                  );
                }
              },
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.symmetric(horizontal: hPad, vertical: compact ? 8 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Hero ──────────────────────────────────────────────
                    _buildHero(compact, l10n),
                    SizedBox(height: compact ? 20 : 28),

                    // ── Social ────────────────────────────────────────────
                    _buildSocialRow(compact, l10n),
                    SizedBox(height: compact ? 16 : 20),

                    // ── OR divider ────────────────────────────────────────
                    _buildOrDivider(l10n),
                    SizedBox(height: compact ? 16 : 20),

                    // ── Form steps ────────────────────────────────────────
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.05, 0),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: _passwordStep
                          ? _buildPasswordFields(context, l10n, compact)
                          : _otpSent
                              ? _buildOtpFields(context, l10n, compact)
                              : _buildPhoneFields(context, l10n, compact),
                    ),
                    SizedBox(height: compact ? 12 : 16),

                    // ── Register link (only on phone step) ───────────────
                    if (!_otpSent && !_passwordStep)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          l10n.authNoAccount,
                          style: AdaptiveFonts.imFellDwPicaLike(fontSize: 15, color: _kTxtSub),
                        ),
                        TextButton(
                          onPressed: () => context.go(_routeWithSource(RouteNames.profileRegister)),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            l10n.authRegisterLink,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _kPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ─── Hero section ─────────────────────────────────────────────────────────

  Widget _buildHero(bool compact, AppLocalizations l10n) {
    final size = compact ? 80.0 : 92.0;
    return Column(
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE3EDF7), Color(0xFFCDDFF2)],
            ),
            shape: BoxShape.circle,
            border: Border.all(color: _kBorder, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _kPrimary.withOpacity(0.12),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            Icons.person_rounded,
            size: compact ? 40 : 46,
            color: _kPrimary,
          ),
        ),
        SizedBox(height: compact ? 14 : 18),
        Text(
          l10n.authLoginWelcome,
          textAlign: TextAlign.center,
          style: AdaptiveFonts.soraLike(
            fontSize: compact ? 22 : 26,
            fontWeight: FontWeight.w700,
            color: _kTxtH,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.authLoginSubtitle,
          textAlign: TextAlign.center,
          style: AdaptiveFonts.imFellDwPicaLike(
            fontSize: compact ? 15 : 16,
            color: _kTxtSub,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // ─── Social buttons ───────────────────────────────────────────────────────

  String _providerLabel(String provider) =>
      provider == 'apple' ? 'Apple' : provider == 'google' ? 'Google' : provider;

  Widget _buildSocialRow(bool compact, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Link-mode banner ────────────────────────────────────────
        if (widget.isLinkMode) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F4FD),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFB8D9F2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.link_rounded, color: _kPrimary, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'После входа ${_providerLabel(widget.socialProvider!)} привяжется к вашему аккаунту',
                    style: AdaptiveFonts.soraLike(fontSize: 12, color: _kPrimary, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        // ── Social buttons (shown only when NOT in link mode) ────────
        if (!widget.isLinkMode) ...[
          Text(
            l10n.authSignInWith,
            textAlign: TextAlign.center,
            style: AdaptiveFonts.soraLike(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _kTxtMeta,
              letterSpacing: 0.4,
            ),
          ),
          SizedBox(height: compact ? 10 : 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SocialButton(
                icon: Icons.g_mobiledata_rounded,
                label: 'Google',
                onTap: () => context.read<AuthBloc>().add(SocialLoginRequested('google')),
              ),
              const SizedBox(width: 10),
              _SocialButton(
                icon: Icons.apple_rounded,
                label: 'Apple',
                onTap: () => context.read<AuthBloc>().add(SocialLoginRequested('apple')),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // ─── OR divider ───────────────────────────────────────────────────────────

  Widget _buildOrDivider(AppLocalizations l10n) {
    return Row(
      children: [
        const Expanded(
          child: Divider(color: _kBorder, thickness: 1),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            l10n.authOr,
            style: AdaptiveFonts.soraLike(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _kTxtMeta,
              letterSpacing: 1.4,
            ),
          ),
        ),
        const Expanded(
          child: Divider(color: _kBorder, thickness: 1),
        ),
      ],
    );
  }

  // ─── Phone step ───────────────────────────────────────────────────────────

  Widget _buildPhoneFields(BuildContext context, AppLocalizations l10n, bool compact) {
    return KeyedSubtree(
      key: const ValueKey('phone'),
      child: UzPhoneField(
        controller: _phoneCtrl,
        focusNode: _phoneFocus,
        autofocus: true,
        labelText: l10n.authPhoneLabel,
        onChanged: (_) => setState(() {}),
        onSubmitted: _sendOtp,
      ),
    );
  }

  // ─── OTP step ─────────────────────────────────────────────────────────────

  Widget _buildOtpFields(BuildContext context, AppLocalizations l10n, bool compact) {
    return KeyedSubtree(
      key: const ValueKey('otp'),
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          final isLoading = state is AuthLoading;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _phoneTag(
                phone: uzPhoneToDisplay(_sentPhone),
                isLoading: isLoading,
                onBack: () {
                  setState(() { _otpSent = false; _otpCtrl.clear(); });
                },
              ),
              SizedBox(height: compact ? 10 : 12),
              TextField(
                controller: _otpCtrl,
                focusNode: _otpFocus,
                autofocus: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: AdaptiveFonts.spaceMonoLike(
                  fontSize: compact ? 20 : 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 8,
                  color: _kTxtH,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '••••••',
                  hintStyle: AdaptiveFonts.spaceMonoLike(
                    fontSize: compact ? 18 : 20,
                    letterSpacing: 8,
                    color: _kBorder,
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
                  contentPadding: const EdgeInsets.symmetric(vertical: 18),
                ),
                onChanged: (v) {
                  setState(() {});
                  if (v.length == 6) _verifyOtp();
                },
              ),
              const SizedBox(height: 6),
              Center(child: _otpValidityText(l10n.authOtpValidity)),
              const SizedBox(height: 8),
              Center(
                child: _secondsLeft > 0
                    ? Text(
                        l10n.authOtpResendCountdown(_secondsLeft),
                        style: AdaptiveFonts.soraLike(fontSize: 13, color: _kTxtMeta),
                      )
                    : TextButton(
                        onPressed: isLoading ? null : _resendOtp,
                        child: Text(
                          l10n.authOtpResendButton,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _kPrimary,
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ─── Password step ────────────────────────────────────────────────────────

  Widget _buildPasswordFields(BuildContext context, AppLocalizations l10n, bool compact) {
    return KeyedSubtree(
      key: const ValueKey('password'),
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          final isLoading = state is AuthLoading;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _phoneTag(
                phone: uzPhoneToDisplay(_sentPhone),
                isLoading: isLoading,
                onBack: () {
                  setState(() {
                    _passwordStep = false;
                    _otpSent = false;
                    _otpCtrl.clear();
                    _passwordCtrl.clear();
                  });
                },
              ),
              SizedBox(height: compact ? 10 : 12),
              TextField(
                controller: _passwordCtrl,
                focusNode: _passwordFocus,
                autofocus: true,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                style: AdaptiveFonts.soraLike(fontSize: 15, color: _kTxtH),
                onSubmitted: (_) => _loginWithPassword(),
                onChanged: (_) => setState(() {}),
                decoration: _fd(
                  label: l10n.authPasswordLabel,
                  prefix: const Icon(Icons.lock_outline_rounded, color: _kTxtMeta, size: 20),
                  suffix: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: _kTxtMeta,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.go(RouteNames.profileForgotPassword),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    l10n.authForgotPassword,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _kPrimary,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ─── Phone tag (back chip) ────────────────────────────────────────────────

  Widget _phoneTag({
    required String phone,
    required bool isLoading,
    required VoidCallback onBack,
  }) {
    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        onTap: isLoading ? null : onBack,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: _kCardBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _kBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.arrow_back_ios_new_rounded, size: 13, color: _kPrimary),
              const SizedBox(width: 6),
              Text(
                phone,
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _kPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Primary button helper ────────────────────────────────────────────────

  Widget _primaryBtn({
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
          backgroundColor: _kPrimary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _kPriDim,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                label,
                style: AdaptiveFonts.soraLike(fontSize: 15, fontWeight: FontWeight.w600),
              ),
      ),
    );
  }
}

// ─── OTP validity text (digits in Sora bold) ─────────────────────────────────

Widget _otpValidityText(String text) {
  final spans = <InlineSpan>[];
  final regex = RegExp(r'\d+');
  int last = 0;
  for (final m in regex.allMatches(text)) {
    if (m.start > last) {
      spans.add(TextSpan(
        text: text.substring(last, m.start),
        style: AdaptiveFonts.imFellDwPicaLike(fontSize: 13, color: _kTxtMeta),
      ));
    }
    spans.add(TextSpan(
      text: m.group(0),
      style: AdaptiveFonts.soraLike(fontSize: 13, fontWeight: FontWeight.w700, color: _kTxtSub),
    ));
    last = m.end;
  }
  if (last < text.length) {
    spans.add(TextSpan(
      text: text.substring(last),
      style: AdaptiveFonts.imFellDwPicaLike(fontSize: 13, color: _kTxtMeta),
    ));
  }
  return RichText(text: TextSpan(children: spans));
}

// ─── Social button ────────────────────────────────────────────────────────────

class _SocialButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _SocialButton({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 72,
        height: 48,
        decoration: BoxDecoration(
          color: _kCardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _kBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, size: 26, color: const Color(0xFF2E6DA4)),
      ),
    );
  }
}
