import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../shared/widgets/uz_phone_input.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../bloc/auth_bloc.dart';
import '../cubit/registration_cubit.dart';
import '../cubit/registration_state.dart';
import '../widgets/terms_acceptance_row.dart';

// ─── Design tokens ────────────────────────────────────────────────────────────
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
  String? error,
}) =>
    InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefix,
      suffixIcon: suffix,
      errorText: error,
      filled: true,
      fillColor: _kCardBg,
      labelStyle: AdaptiveFonts.soraLike(fontSize: 13, color: _kTxtMeta),
      hintStyle: AdaptiveFonts.soraLike(fontSize: 14, color: _kTxtMeta),
      errorStyle: AdaptiveFonts.soraLike(fontSize: 12, color: _kError),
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
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _kError),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _kError, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );

Widget _primaryBtn({
  required String label,
  required VoidCallback? onPressed,
  bool loading = false,
}) =>
    SizedBox(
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

// ─── Page ─────────────────────────────────────────────────────────────────────

class RegisterPage extends StatelessWidget {
  const RegisterPage({
    super.key,
    this.authSource,
    this.pendingSocialProvider,
    this.pendingSocialEmail,
  });
  final String? authSource;

  /// When set the given social provider ('google'|'apple') will be linked
  /// automatically at the end of registration.
  final String? pendingSocialProvider;

  /// Email pre-filled from the social provider (e.g. Google).
  final String? pendingSocialEmail;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => RegistrationCubit(getIt<AuthRepositoryImpl>()),
      child: _RegistrationView(
        pendingSocialProvider: pendingSocialProvider,
        pendingSocialEmail: pendingSocialEmail,
      ),
    );
  }
}

class _RegistrationView extends StatelessWidget {
  const _RegistrationView({this.pendingSocialProvider, this.pendingSocialEmail});
  final String? pendingSocialProvider;
  final String? pendingSocialEmail;

  static const int _totalSteps = 6;

  int _stepFromState(RegistrationState state) {
    if (state is RegistrationIdle)        return state.step;
    if (state is RegistrationLoading)     return state.step;
    if (state is RegistrationError)       return state.step;
    if (state is RegistrationOtpSent)     return 3;
    if (state is RegistrationOtpResent)   return 3;
    if (state is RegistrationOtpVerified) return 4;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return BlocConsumer<RegistrationCubit, RegistrationState>(
      listener: (context, state) {
        if (state is RegistrationCompleted) {
          context.read<AuthBloc>().add(RestoreAuthUserEvent(state.user));
          if (pendingSocialProvider != null && pendingSocialProvider!.isNotEmpty) {
            // Re-run OAuth and link the social provider that triggered registration.
            context.read<AuthBloc>().add(SocialLinkAfterAuthRequested(pendingSocialProvider!));
          }
          context.go(RouteNames.main);
        } else if (state is RegistrationError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message, style: AdaptiveFonts.soraLike(fontSize: 13)),
              backgroundColor: _kError,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              margin: const EdgeInsets.all(16),
              duration: const Duration(seconds: 4),
            ),
          );
        } else if (state is RegistrationOtpResent) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.authOtpCodeResent, style: AdaptiveFonts.soraLike(fontSize: 13)),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              margin: const EdgeInsets.all(16),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
      builder: (context, state) {
        final step    = _stepFromState(state);
        final loading = state is RegistrationLoading;

        return Scaffold(
          backgroundColor: _kBg,
          resizeToAvoidBottomInset: false,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: _kTxtH),
              onPressed: loading
                  ? null
                  : () {
                      if (step > 1) {
                        context.read<RegistrationCubit>().goBack();
                      } else {
                        context.go(RouteNames.profile);
                      }
                    },
            ),
            title: Text(
              l10n.regFlowTitle,
              style: AdaptiveFonts.soraLike(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _kTxtH,
              ),
            ),
            centerTitle: true,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(6),
              child: _StepProgressBar(step: step, total: _totalSteps),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (pendingSocialProvider != null && pendingSocialProvider!.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    color: const Color(0xFFE8F4FD),
                    child: Row(
                      children: [
                        if (pendingSocialProvider == 'apple')
                          SvgPicture.asset('assets/logos/apple.svg', width: 16, height: 16)
                        else
                          Image.asset('assets/logos/GoogleG_FullColor_RGB.png', width: 16, height: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'После регистрации ${pendingSocialProvider == 'apple' ? 'Apple' : 'Google'} будет привязан к аккаунту',
                            style: AdaptiveFonts.soraLike(
                              fontSize: 12,
                              color: const Color(0xFF2E6DA4),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.05, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(step),
                      child: _stepWidget(context, state),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _stepWidget(BuildContext context, RegistrationState state) {
    switch (_stepFromState(state)) {
      case 1:  return const _Step1Name();
      case 2:  return const _Step2Phone();
      case 3:  return const _Step3Otp();
      case 4:  return const _Step4Password();
      case 5:  return const _Step5AgentCode();
      case 6:  return _Step6Email(initialEmail: pendingSocialEmail);
      default: return const _Step1Name();
    }
  }
}

// ─── Progress bar ──────────────────────────────────────────────────────────────

class _StepProgressBar extends StatelessWidget {
  final int step;
  final int total;
  const _StepProgressBar({required this.step, required this.total});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: step / total,
          backgroundColor: _kBorder,
          valueColor: const AlwaysStoppedAnimation<Color>(_kPrimary),
          minHeight: 4,
        ),
      ),
    );
  }
}

// ─── Shared helpers ────────────────────────────────────────────────────────────

Widget _buildHeroIcon(IconData icon, {bool compact = false}) {
  final size = compact ? 72.0 : 84.0;
  return Center(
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
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Icon(icon, size: compact ? 34 : 40, color: _kPrimary),
    ),
  );
}

Widget _buildTitle(String title, String subtitle, {bool compact = false}) {
  return Column(
    children: [
      Text(
        title,
        textAlign: TextAlign.center,
        style: AdaptiveFonts.soraLike(
          fontSize: compact ? 21 : 24,
          fontWeight: FontWeight.w700,
          color: _kTxtH,
          letterSpacing: -0.3,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        subtitle,
        textAlign: TextAlign.center,
        style: AdaptiveFonts.imFellDwPicaLike(
          fontSize: compact ? 14 : 15,
          color: _kTxtSub,
          height: 1.5,
        ),
      ),
    ],
  );
}

// ─── Step 1: Name ──────────────────────────────────────────────────────────────

class _Step1Name extends StatefulWidget {
  const _Step1Name();
  @override
  State<_Step1Name> createState() => _Step1NameState();
}

class _Step1NameState extends State<_Step1Name> {
  final _ctrl  = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    final data = context.read<RegistrationCubit>().state;
    final name = (data is RegistrationIdle) ? data.data.name
        : (data is RegistrationError) ? data.data.name : '';
    if (name.isNotEmpty) {
      _ctrl.text = name;
      _ctrl.selection = TextSelection.collapsed(offset: name.length);
    }
  }

  @override
  void dispose() { _ctrl.dispose(); _focus.dispose(); super.dispose(); }

  bool get _valid => _ctrl.text.trim().length >= 2;

  void _next() {
    if (!_valid) return;
    context.read<RegistrationCubit>().validateName(_ctrl.text);
  }

  void _showRules(AppLocalizations l10n) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _kCardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.regStep1RulesTitle,
              style: AdaptiveFonts.soraLike(fontSize: 17, fontWeight: FontWeight.w700, color: _kTxtH),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.regStep1RulesBody,
              style: AdaptiveFonts.imFellDwPicaLike(fontSize: 15, color: _kTxtSub, height: 1.7),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n    = AppLocalizations.of(context)!;
    final c       = MediaQuery.of(context).size.height < 740;
    final loading = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final kb      = MediaQuery.viewInsetsOf(context).bottom;

    return Column(
      children: [
        Expanded(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(bottom: kb),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: c ? 20 : 24, vertical: c ? 16 : 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: c ? 12 : 20),
                  _buildHeroIcon(Icons.badge_outlined, compact: c),
                  SizedBox(height: c ? 16 : 22),
                  _buildTitle(l10n.regStep1Title, l10n.regStep1Subtitle, compact: c),
                  SizedBox(height: c ? 24 : 32),
                  TextField(
                    controller: _ctrl,
                    focusNode: _focus,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    style: AdaptiveFonts.soraLike(fontSize: 15, color: _kTxtH),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _next(),
                    decoration: _fd(
                      label: l10n.regStep1Label,
                      hint: l10n.regStep1Hint,
                      prefix: const Icon(Icons.person_outline_rounded, color: _kTxtMeta, size: 20),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.regStep1Helper,
                    style: AdaptiveFonts.imFellDwPicaLike(fontSize: 13, color: _kTxtMeta, height: 1.4),
                  ),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () => _showRules(l10n),
                    child: Text(
                      l10n.regStep1RulesButton,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 12,
                        color: _kPrimary,
                        decoration: TextDecoration.underline,
                        decorationColor: _kPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(c ? 20 : 24, 0, c ? 20 : 24, 12),
          child: _primaryBtn(label: l10n.regButtonNext, onPressed: _valid ? _next : null, loading: loading),
        ),
      ],
    );
  }
}

// ─── Step 2: Phone ─────────────────────────────────────────────────────────────

class _Step2Phone extends StatefulWidget {
  const _Step2Phone();
  @override
  State<_Step2Phone> createState() => _Step2PhoneState();
}

class _Step2PhoneState extends State<_Step2Phone> {
  final _ctrl  = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    final state = context.read<RegistrationCubit>().state;
    final phone = (state is RegistrationIdle) ? state.data.phone
        : (state is RegistrationError) ? state.data.phone : '';
    if (phone.isNotEmpty) {
      final formatted = uzPhoneFromNormalized(phone);
      _ctrl.text = formatted;
      _ctrl.selection = TextSelection.collapsed(offset: formatted.length);
    }
  }

  @override
  void dispose() { _ctrl.dispose(); _focus.dispose(); super.dispose(); }

  bool get _valid =>
      _ctrl.text.replaceAll(RegExp(r'[^\d]'), '').length == 9;

  void _next() {
    if (!_valid) return;
    context.read<RegistrationCubit>().sendOtp(uzPhoneNormalize(_ctrl.text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n    = AppLocalizations.of(context)!;
    final c       = MediaQuery.of(context).size.height < 740;
    final loading = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final kb      = MediaQuery.viewInsetsOf(context).bottom;

    return Column(
      children: [
        Expanded(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(bottom: kb),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: c ? 20 : 24, vertical: c ? 16 : 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: c ? 12 : 20),
                  _buildHeroIcon(Icons.phone_android_rounded, compact: c),
                  SizedBox(height: c ? 16 : 22),
                  _buildTitle(l10n.regStep2Title, l10n.regStep2Subtitle, compact: c),
                  SizedBox(height: c ? 24 : 32),
                  UzPhoneField(
                    controller: _ctrl,
                    focusNode: _focus,
                    autofocus: true,
                    labelText: l10n.regStep2Label,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: _next,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.regStep2Helper,
                    style: AdaptiveFonts.imFellDwPicaLike(fontSize: 13, color: _kTxtMeta, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(c ? 20 : 24, 0, c ? 20 : 24, 12),
          child: _primaryBtn(label: l10n.authSendCodeButton, onPressed: _valid ? _next : null, loading: loading),
        ),
      ],
    );
  }
}

// ─── Step 3: OTP ───────────────────────────────────────────────────────────────

class _Step3Otp extends StatefulWidget {
  const _Step3Otp();
  @override
  State<_Step3Otp> createState() => _Step3OtpState();
}

class _Step3OtpState extends State<_Step3Otp> {
  final _ctrl  = TextEditingController();
  final _focus = FocusNode();
  static const int _cooldown = 60;
  int    _secondsLeft = _cooldown;
  Timer? _timer;

  @override
  void initState() { super.initState(); _startTimer(); }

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

  @override
  void dispose() { _ctrl.dispose(); _focus.dispose(); _timer?.cancel(); super.dispose(); }

  void _verify() {
    final code = _ctrl.text.trim();
    if (code.length != 6) return;
    context.read<RegistrationCubit>().verifyOtp(code);
  }

  void _resend() { context.read<RegistrationCubit>().resendOtp(); _startTimer(); }

  String _getPhone() {
    final s = context.read<RegistrationCubit>().state;
    if (s is RegistrationIdle)    return s.data.phone;
    if (s is RegistrationLoading) return s.data.phone;
    if (s is RegistrationError)   return s.data.phone;
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final l10n    = AppLocalizations.of(context)!;
    final c       = MediaQuery.of(context).size.height < 740;
    final loading = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final phone   = _getPhone();
    final kb      = MediaQuery.viewInsetsOf(context).bottom;

    return Column(
      children: [
        Expanded(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(bottom: kb),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: c ? 20 : 24, vertical: c ? 16 : 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: c ? 12 : 20),
                  _buildHeroIcon(Icons.sms_outlined, compact: c),
                  SizedBox(height: c ? 16 : 22),
                  _buildTitle(l10n.regStep3Title, l10n.regStep3Subtitle(phone), compact: c),
                  SizedBox(height: c ? 24 : 32),
                  TextField(
                    controller: _ctrl,
                    focusNode: _focus,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AdaptiveFonts.spaceMonoLike(
                      fontSize: c ? 20 : 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 8,
                      color: _kTxtH,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '••••••',
                      hintStyle: AdaptiveFonts.spaceMonoLike(
                        fontSize: c ? 18 : 20,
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
                    onChanged: (v) { setState(() {}); if (v.length == 6) _verify(); },
                  ),
                  const SizedBox(height: 8),
                  Center(child: _otpValidityText(l10n.authOtpValidity)),
                  const SizedBox(height: 14),
                  Center(
                    child: _secondsLeft > 0
                        ? Text(
                            l10n.authOtpResendCountdown(_secondsLeft),
                            style: AdaptiveFonts.soraLike(fontSize: 13, color: _kTxtMeta),
                          )
                        : TextButton(
                            onPressed: loading ? null : _resend,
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
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(c ? 20 : 24, 0, c ? 20 : 24, 12),
          child: _primaryBtn(
            label: l10n.authOtpConfirmButton,
            onPressed: _ctrl.text.length == 6 ? _verify : null,
            loading: loading,
          ),
        ),
      ],
    );
  }
}

// ─── Step 4: Password + Terms ──────────────────────────────────────────────────

class _Step4Password extends StatefulWidget {
  const _Step4Password();
  @override
  State<_Step4Password> createState() => _Step4PasswordState();
}

class _Step4PasswordState extends State<_Step4Password> {
  final _passCtrl    = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscurePass    = true;
  bool _obscureConfirm = true;
  bool _termsAccepted  = false;

  @override
  void dispose() { _passCtrl.dispose(); _confirmCtrl.dispose(); super.dispose(); }

  _PasswordStrength get _strength {
    final p = _passCtrl.text;
    if (p.length < 6) return _PasswordStrength.weak;
    final hasLetter  = RegExp(r'[A-Za-z]').hasMatch(p);
    final hasDigit   = RegExp(r'\d').hasMatch(p);
    final hasSpecial = RegExp(r'[^A-Za-z0-9]').hasMatch(p);
    if (p.length >= 10 && hasLetter && hasDigit && hasSpecial) return _PasswordStrength.strong;
    if (p.length >= 8 && hasLetter && hasDigit) return _PasswordStrength.medium;
    return _PasswordStrength.weak;
  }

  bool get _passwordsMatch =>
      _passCtrl.text == _confirmCtrl.text && _passCtrl.text.isNotEmpty;

  bool get _canProceed =>
      _passCtrl.text.length >= 8 &&
      RegExp(r'(?=.*[A-Za-z])(?=.*\d)').hasMatch(_passCtrl.text) &&
      _passwordsMatch &&
      _termsAccepted;

  void _next() {
    if (!_canProceed) return;
    context.read<RegistrationCubit>().savePassword(_passCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n    = AppLocalizations.of(context)!;
    final c       = MediaQuery.of(context).size.height < 740;
    final loading = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final kb      = MediaQuery.viewInsetsOf(context).bottom;

    return Column(
      children: [
        Expanded(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(bottom: kb),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: c ? 20 : 24, vertical: c ? 16 : 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: c ? 12 : 20),
                  _buildHeroIcon(Icons.lock_outline_rounded, compact: c),
                  SizedBox(height: c ? 16 : 22),
                  _buildTitle(l10n.regStep4Title, l10n.regStep4Subtitle, compact: c),
                  SizedBox(height: c ? 24 : 32),
                  TextField(
                    controller: _passCtrl,
                    obscureText: _obscurePass,
                    textInputAction: TextInputAction.next,
                    style: AdaptiveFonts.soraLike(fontSize: 15, color: _kTxtH),
                    onChanged: (_) => setState(() {}),
                    decoration: _fd(
                      label: l10n.regStep4PasswordLabel,
                      prefix: const Icon(Icons.lock_outline_rounded, color: _kTxtMeta, size: 20),
                      suffix: IconButton(
                        icon: Icon(
                          _obscurePass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          color: _kTxtMeta,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscurePass = !_obscurePass),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_passCtrl.text.isNotEmpty) ...[
                    _StrengthIndicator(strength: _strength, l10n: l10n),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: _confirmCtrl,
                    obscureText: _obscureConfirm,
                    textInputAction: TextInputAction.done,
                    style: AdaptiveFonts.soraLike(fontSize: 15, color: _kTxtH),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _next(),
                    decoration: _fd(
                      label: l10n.regStep4ConfirmLabel,
                      prefix: const Icon(Icons.lock_outline_rounded, color: _kTxtMeta, size: 20),
                      suffix: IconButton(
                        icon: Icon(
                          _obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          color: _kTxtMeta,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                      error: _confirmCtrl.text.isNotEmpty && !_passwordsMatch
                          ? l10n.authErrorPasswordsMismatch
                          : null,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TermsAcceptanceRow(
                    accepted: _termsAccepted,
                    onChanged: (v) => setState(() => _termsAccepted = v),
                    l10n: l10n,
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(c ? 20 : 24, 0, c ? 20 : 24, 12),
          child: _primaryBtn(label: l10n.regButtonNext, onPressed: _canProceed ? _next : null, loading: loading),
        ),
      ],
    );
  }
}

class _StrengthIndicator extends StatelessWidget {
  final _PasswordStrength strength;
  final AppLocalizations l10n;
  const _StrengthIndicator({required this.strength, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (strength) {
      _PasswordStrength.weak   => (_kError, l10n.regStep4StrengthWeak),
      _PasswordStrength.medium => (const Color(0xFFF59E0B), l10n.regStep4StrengthMedium),
      _PasswordStrength.strong => (const Color(0xFF10B981), l10n.regStep4StrengthStrong),
    };
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: switch (strength) {
                _PasswordStrength.weak   => 0.33,
                _PasswordStrength.medium => 0.66,
                _PasswordStrength.strong => 1.0,
              },
              backgroundColor: _kBorder,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 5,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: AdaptiveFonts.soraLike(fontSize: 12, color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

enum _PasswordStrength { weak, medium, strong }

// ─── Step 5: Agent code (optional) ──────────────────────────────────────────

class _Step5AgentCode extends StatefulWidget {
  const _Step5AgentCode();
  @override
  State<_Step5AgentCode> createState() => _Step5AgentCodeState();
}

class _Step5AgentCodeState extends State<_Step5AgentCode> {
  final _ctrl  = TextEditingController();

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  void _next({bool skip = false}) {
    context.read<RegistrationCubit>().submitAgentCode(
      skip ? '' : _ctrl.text.trim(),
      skip: skip,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n    = AppLocalizations.of(context)!;
    final c       = MediaQuery.of(context).size.height < 740;
    final state   = context.watch<RegistrationCubit>().state;
    final loading = state is RegistrationLoading;

    // Show inline error only for agent-code-specific errors on step 5
    final String? codeError = (state is RegistrationError && state.step == 5)
        ? l10n.regStep5AgentNotFound
        : null;

    final kb = MediaQuery.viewInsetsOf(context).bottom;

    return Column(
      children: [
        Expanded(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(bottom: kb),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: c ? 20 : 24, vertical: c ? 16 : 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: c ? 12 : 20),
                  _buildHeroIcon(Icons.card_membership_outlined, compact: c),
                  SizedBox(height: c ? 16 : 22),
                  _buildTitle(l10n.regStep5AgentTitle, l10n.regStep5AgentSubtitle, compact: c),
                  SizedBox(height: c ? 24 : 32),
                  TextField(
                    controller: _ctrl,
                    textInputAction: TextInputAction.done,
                    style: AdaptiveFonts.soraLike(fontSize: 15, color: _kTxtH),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _next(),
                    decoration: _fd(
                      label: l10n.regStep5AgentLabel,
                      hint: l10n.regStep5AgentHint,
                      prefix: const Icon(Icons.tag, color: _kTxtMeta, size: 20),
                      error: codeError,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.regStep5AgentHelper,
                    style: AdaptiveFonts.imFellDwPicaLike(fontSize: 13, color: _kTxtMeta, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(c ? 20 : 24, 0, c ? 20 : 24, 6),
          child: _primaryBtn(
            label: l10n.regButtonNext,
            onPressed: loading ? null : () => _next(),
            loading: loading,
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(c ? 20 : 24, 0, c ? 20 : 24, 12),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: loading ? null : () => _next(skip: true),
              style: OutlinedButton.styleFrom(
                foregroundColor: _kTxtSub,
                side: const BorderSide(color: _kBorder),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                l10n.regStep5AgentSkipButton,
                style: AdaptiveFonts.soraLike(fontSize: 14, fontWeight: FontWeight.w500, color: _kTxtSub),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Step 6: Email (optional) ──────────────────────────────────────────────────

class _Step6Email extends StatefulWidget {
  const _Step6Email({this.initialEmail});
  final String? initialEmail;
  @override
  State<_Step6Email> createState() => _Step6EmailState();
}

class _Step6EmailState extends State<_Step6Email> {
  late final _ctrl = TextEditingController(text: widget.initialEmail ?? '');
  bool _notifications = false;

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  bool get _emailValid {
    final e = _ctrl.text.trim();
    return e.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e);
  }

  void _complete({bool skip = false}) {
    if (!skip && !_emailValid) return;
    final cubit = context.read<RegistrationCubit>();
    cubit.complete(
      password:           cubit.state.pendingPassword,
      termsAccepted:      true,
      email:              skip ? null : (_ctrl.text.trim().isEmpty ? null : _ctrl.text.trim()),
      emailNotifications: _notifications,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n    = AppLocalizations.of(context)!;
    final c       = MediaQuery.of(context).size.height < 740;
    final loading = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final kb      = MediaQuery.viewInsetsOf(context).bottom;

    return Column(
      children: [
        Expanded(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(bottom: kb),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: c ? 20 : 24, vertical: c ? 16 : 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: c ? 12 : 20),
                  _buildHeroIcon(Icons.email_outlined, compact: c),
                  SizedBox(height: c ? 16 : 22),
                  _buildTitle(l10n.regStep5Title, l10n.regStep5Subtitle, compact: c),
                  SizedBox(height: c ? 24 : 32),
                  TextField(
                    controller: _ctrl,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    style: AdaptiveFonts.soraLike(fontSize: 15, color: _kTxtH),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _emailValid ? _complete() : null,
                    decoration: _fd(
                      label: l10n.regStep5Label,
                      hint: l10n.regStep5Hint,
                      prefix: const Icon(Icons.email_outlined, color: _kTxtMeta, size: 20),
                      error: !_emailValid ? l10n.authErrorInvalidEmail : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.regStep5Helper,
                    style: AdaptiveFonts.imFellDwPicaLike(fontSize: 13, color: _kTxtMeta, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  _NotificationsToggle(
                    value: _notifications,
                    label: l10n.regStep5NotificationsLabel,
                    onChanged: (v) => setState(() => _notifications = v),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(c ? 20 : 24, 0, c ? 20 : 24, 6),
          child: _primaryBtn(
            label: l10n.regStep5CompleteButton,
            onPressed: _emailValid ? () => _complete() : null,
            loading: loading,
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(c ? 20 : 24, 0, c ? 20 : 24, 12),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: loading ? null : () => _complete(skip: true),
              style: OutlinedButton.styleFrom(
                foregroundColor: _kTxtSub,
                side: const BorderSide(color: _kBorder),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                l10n.regStep5SkipButton,
                style: AdaptiveFonts.soraLike(fontSize: 14, fontWeight: FontWeight.w500, color: _kTxtSub),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NotificationsToggle extends StatelessWidget {
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;
  const _NotificationsToggle({required this.value, required this.label, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _kCardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _kBorder),
        ),
        child: Row(
          children: [
            Switch(
              value: value,
              activeColor: _kPrimary,
              onChanged: onChanged,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: AdaptiveFonts.imFellDwPicaLike(fontSize: 14, color: _kTxtSub, height: 1.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
