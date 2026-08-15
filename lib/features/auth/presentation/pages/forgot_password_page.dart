import 'dart:async';
import 'package:flutter/material.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../../../../app/router/route_names.dart';
import '../../../../shared/widgets/uz_phone_input.dart';
import '../bloc/auth_bloc.dart';

// ─── Design tokens ─────────────────────────────────────────────────────────────
const _kBg      = Color(0xFFF1F5FA);
const _kCardBg  = Color(0xFFF7F9FC);
const _kBorder  = Color(0xFFD8E2ED);
const _kPrimary = Color(0xFF2E6DA4);
const _kPriDim  = Color(0xFF8AAFC8);
const _kTxtH    = Color(0xFF1E3552);
const _kTxtSub  = Color(0xFF60778F);
const _kTxtMeta = Color(0xFF7A8EA4);
const _kError   = Color(0xFFEF4444);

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

// ─── Page ──────────────────────────────────────────────────────────────────────

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _phoneCtrl  = TextEditingController();
  final _otpCtrl    = TextEditingController();
  final _pwCtrl     = TextEditingController();
  final _pw2Ctrl    = TextEditingController();
  final _phoneFocus = FocusNode();
  final _otpFocus   = FocusNode();
  final _pwFocus    = FocusNode();
  final _pw2Focus   = FocusNode();

  // 0 = phone, 1 = otp, 2 = new password
  int    _step      = 0;
  String _sentPhone = '';
  String _otpCode   = '';
  bool   _obscure1  = true;
  bool   _obscure2  = true;

  static const int _cooldown = 60;
  int    _secondsLeft = 0;
  Timer? _timer;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _pwCtrl.dispose();
    _pw2Ctrl.dispose();
    _phoneFocus.dispose();
    _otpFocus.dispose();
    _pwFocus.dispose();
    _pw2Focus.dispose();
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

  void _sendOtp() {
    if (!_phoneValid) return;
    _sentPhone = uzPhoneNormalize(_phoneCtrl.text);
    context.read<AuthBloc>().add(
      PhoneSendOtpRequested(_sentPhone, context: 'password_reset'),
    );
  }

  void _resendOtp() {
    _otpCtrl.clear();
    setState(() {});
    context.read<AuthBloc>().add(
      PhoneSendOtpRequested(_sentPhone, context: 'password_reset'),
    );
    // Timer starts only when OtpSent is received (see listener below)
  }

  void _verifyOtp() {
    if (_otpCtrl.text.length != 6) return;
    context.read<AuthBloc>().add(
      PeekOtpRequested(_sentPhone, _otpCtrl.text.trim()),
    );
  }

  void _resetPassword() {
    final pw  = _pwCtrl.text.trim();
    final pw2 = _pw2Ctrl.text.trim();
    final l10n = AppLocalizations.of(context)!;
    if (pw != pw2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.authErrorPasswordsMismatch,
              style: AdaptiveFonts.soraLike(fontSize: 13)),
          backgroundColor: _kError,
          behavior: SnackBarBehavior.fixed,
        ),
      );
      return;
    }
    context.read<AuthBloc>().add(
      ResetPasswordRequested(_sentPhone, _otpCode, pw),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n    = AppLocalizations.of(context)!;
    final compact = MediaQuery.of(context).size.height < 740;
    final hPad    = compact ? 20.0 : 24.0;

    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is OtpSent) {
          if (_step == 0) {
            setState(() { _step = 1; _otpCtrl.clear(); });
          }
          // Start/restart timer on every confirmed OtpSent (including resend)
          _startTimer();
          if (_step <= 1) {
            Future.delayed(const Duration(milliseconds: 100), () {
              if (mounted) _otpFocus.requestFocus();
            });
          }
        } else if (state is OtpPeeked) {
          _otpCode = state.code;
          setState(() { _step = 2; _pwCtrl.clear(); _pw2Ctrl.clear(); });
          Future.delayed(const Duration(milliseconds: 80), () {
            if (mounted) _pwFocus.requestFocus();
          });
        } else if (state is PasswordResetSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.authPasswordChangedSuccess,
                  style: AdaptiveFonts.soraLike(fontSize: 13)),
              backgroundColor: const Color(0xFF27AE60),
              behavior: SnackBarBehavior.fixed,
            ),
          );
          context.go(RouteNames.profileLogin);
        } else if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AuthErrorMessage.of(context, state), style: AdaptiveFonts.soraLike(fontSize: 13)),
              backgroundColor: _kError,
              behavior: SnackBarBehavior.fixed,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      },
      builder: (context, state) {
        final isLoading = state is AuthLoading;

        final String primaryLabel;
        final VoidCallback? primaryAction;
        if (_step == 0) {
          primaryLabel  = l10n.authSendCodeButton;
          primaryAction = (isLoading || !_phoneValid) ? null : _sendOtp;
        } else if (_step == 1) {
          primaryLabel  = l10n.authOtpConfirmButton;
          primaryAction = (isLoading || _otpCtrl.text.length != 6) ? null : _verifyOtp;
        } else {
          primaryLabel  = l10n.authResetPasswordButton;
          primaryAction = (isLoading ||
              _pwCtrl.text.trim().length < 8 ||
              _pw2Ctrl.text.trim().isEmpty)
              ? null
              : _resetPassword;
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
              onPressed: () {
                if (_step > 0) {
                  setState(() {
                    _step--;
                    if (_step == 0) { _otpCtrl.clear(); _sentPhone = ''; }
                    if (_step == 1) { _pwCtrl.clear(); _pw2Ctrl.clear(); _otpCode = ''; }
                  });
                } else {
                  context.go(RouteNames.profileLogin);
                }
              },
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
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: compact ? 8 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHero(compact, l10n),
                  SizedBox(height: compact ? 24 : 32),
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
                    child: _step == 0
                        ? _buildPhoneStep(l10n, compact)
                        : _step == 1
                            ? _buildOtpStep(l10n, compact, isLoading)
                            : _buildPasswordStep(l10n, compact),
                  ),
                  SizedBox(height: compact ? 12 : 16),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ─── Hero ──────────────────────────────────────────────────────────────────

  Widget _buildHero(bool compact, AppLocalizations l10n) {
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
              Icons.lock_reset_rounded,
              size: compact ? 38 : 44,
              color: _kPrimary,
            ),
          ),
        ),
        SizedBox(height: compact ? 14 : 18),
        Text(
          l10n.authForgotPasswordTitle,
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
          l10n.authForgotPasswordSubtitle,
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

  // ─── Step 0: Phone ─────────────────────────────────────────────────────────

  Widget _buildPhoneStep(AppLocalizations l10n, bool compact) {
    return KeyedSubtree(
      key: const ValueKey('fp-phone'),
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

  // ─── Step 1: OTP ───────────────────────────────────────────────────────────

  Widget _buildOtpStep(AppLocalizations l10n, bool compact, bool isLoading) {
    return KeyedSubtree(
      key: const ValueKey('fp-otp'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _phoneTag(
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
      ),
    );
  }

  // ─── Step 2: New password ──────────────────────────────────────────────────

  Widget _buildPasswordStep(AppLocalizations l10n, bool compact) {
    return KeyedSubtree(
      key: const ValueKey('fp-pw'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _phoneTag(
            phone: uzPhoneToDisplay(_sentPhone),
            onBack: () => setState(() {
              _step = 1;
              _pwCtrl.clear();
              _pw2Ctrl.clear();
              _otpCode = '';
            }),
          ),
          SizedBox(height: compact ? 10 : 12),
          TextField(
            controller: _pwCtrl,
            focusNode: _pwFocus,
            autofocus: true,
            obscureText: _obscure1,
            textInputAction: TextInputAction.next,
            style: AdaptiveFonts.soraLike(fontSize: 15, color: _kTxtH),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _pw2Focus.requestFocus(),
            decoration: _fd(
              label: l10n.authNewPasswordLabel,
              hint: l10n.authNewPasswordHint,
              prefix: const Icon(Icons.lock_outline_rounded, color: _kTxtMeta, size: 20),
              suffix: IconButton(
                icon: Icon(
                  _obscure1 ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: _kTxtMeta,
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
            style: AdaptiveFonts.soraLike(fontSize: 15, color: _kTxtH),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _resetPassword(),
            decoration: _fd(
              label: l10n.authConfirmNewPasswordLabel,
              prefix: const Icon(Icons.lock_outline_rounded, color: _kTxtMeta, size: 20),
              suffix: IconButton(
                icon: Icon(
                  _obscure2 ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: _kTxtMeta,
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

  // ─── Phone tag (back chip) ─────────────────────────────────────────────────

  Widget _phoneTag({required String phone, required VoidCallback onBack}) {
    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        onTap: onBack,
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

  // ─── Primary button ────────────────────────────────────────────────────────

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

// ─── OTP validity text (digits in Sora bold) ──────────────────────────────────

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
