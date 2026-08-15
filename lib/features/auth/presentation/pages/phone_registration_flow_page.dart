import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../bloc/auth_bloc.dart';
import '../cubit/registration_cubit.dart';
import '../cubit/registration_state.dart';
import '../widgets/terms_acceptance_row.dart';

/// Six-step phone registration flow:
///   1 → Name  2 → Phone  3 → OTP  4 → Password + Terms  5 → Agent code (optional)  6 → Email (optional)
class PhoneRegistrationFlowPage extends StatelessWidget {
  const PhoneRegistrationFlowPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => RegistrationCubit(getIt<AuthRepositoryImpl>()),
      child: const _RegistrationFlowView(),
    );
  }
}

class _RegistrationFlowView extends StatelessWidget {
  const _RegistrationFlowView();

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
          // Notify the global AuthBloc that a user has been authenticated
          context.read<AuthBloc>().add(RestoreAuthUserEvent(state.user));
          context.go(RouteNames.main);
        } else if (state is RegistrationError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: AppColors.error,
              duration: const Duration(seconds: 4),
            ),
          );
        } else if (state is RegistrationOtpResent) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.authOtpCodeResent),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
      builder: (context, state) {
        final step    = _stepFromState(state);
        final loading = state is RegistrationLoading;

        return Scaffold(
          backgroundColor: AppColors.backgroundLight,
          resizeToAvoidBottomInset: false,
          appBar: AppBar(
            backgroundColor: AppColors.backgroundLight,
            elevation: 0,
            leading: step > 1
                ? IconButton(
                    icon: const Icon(Icons.arrow_back, color: AppColors.textPrimaryLight),
                    onPressed: loading
                        ? null
                        : () {
                            if (step == 3 || step == 4) {
                              context.read<RegistrationCubit>().goBack();
                            } else {
                              context.read<RegistrationCubit>().goBack();
                            }
                          },
                  )
                : IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textPrimaryLight),
                    onPressed: () => context.pop(),
                  ),
            title: Text(
              l10n.regFlowTitle,
              style: const TextStyle(
                color: AppColors.textPrimaryLight,
                fontWeight: FontWeight.w600,
                fontSize: 18,
              ),
            ),
            centerTitle: true,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: _StepProgressBar(step: step, total: _totalSteps),
            ),
          ),
          body: SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.04, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: KeyedSubtree(
                key: ValueKey(step),
                child: _stepWidget(context, state),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _stepWidget(BuildContext context, RegistrationState state) {
    final step = _stepFromState(state);
    switch (step) {
      case 1: return const _Step1Name();
      case 2: return const _Step2Phone();
      case 3: return const _Step3Otp();
      case 4: return const _Step4Password();
      case 5: return const _Step5AgentCode();
      case 6: return const _Step6Email();
      default: return const _Step1Name();
    }
  }
}

// ─── Progress bar ─────────────────────────────────────────────────────────────

class _StepProgressBar extends StatelessWidget {
  final int step;
  final int total;

  const _StepProgressBar({required this.step, required this.total});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: LinearProgressIndicator(
          value: step / total,
          backgroundColor: AppColors.borderLight,
          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
          minHeight: 3,
        ),
      ),
    );
  }
}

// ─── Shared helpers ────────────────────────────────────────────────────────────

Widget _buildHeroIcon(IconData icon, {bool compact = false}) {
  return Center(
    child: Container(
      width: compact ? 72 : 84,
      height: compact ? 72 : 84,
      decoration: const BoxDecoration(
        color: AppColors.primaryLight,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: compact ? 36 : 44, color: AppColors.primary),
    ),
  );
}

Widget _buildTitle(String title, String subtitle, {bool compact = false}) {
  return Column(
    children: [
      Text(
        title,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: compact ? 22 : 26,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimaryLight,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        subtitle,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: compact ? 13 : 15,
          height: 1.4,
          color: AppColors.textSecondaryLight,
        ),
      ),
    ],
  );
}

Widget _buildPrimaryButton({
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
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
      child: loading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
    ),
  );
}

// ─── STEP 1: Name ──────────────────────────────────────────────────────────────

class _Step1Name extends StatefulWidget {
  const _Step1Name();

  @override
  State<_Step1Name> createState() => _Step1NameState();
}

class _Step1NameState extends State<_Step1Name> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _valid => _ctrl.text.trim().length >= 2;

  void _next() {
    if (!_valid) return;
    context.read<RegistrationCubit>().validateName(_ctrl.text);
  }

  void _showRulesModal(AppLocalizations l10n) {
    showModalBottomSheet<void>(
      context: context,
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
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.regStep1RulesBody,
              style: const TextStyle(
                fontSize: 15,
                height: 1.7,
                color: AppColors.textSecondaryLight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n      = AppLocalizations.of(context)!;
    final isCompact = MediaQuery.of(context).size.height < 740;
    final loading   = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final kb        = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: kb),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 18 : 24,
          vertical: isCompact ? 16 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: isCompact ? 12 : 20),
            _buildHeroIcon(Icons.badge_outlined, compact: isCompact),
            SizedBox(height: isCompact ? 18 : 24),
            _buildTitle(l10n.regStep1Title, l10n.regStep1Subtitle, compact: isCompact),
            SizedBox(height: isCompact ? 24 : 32),
            TextField(
              controller: _ctrl,
              focusNode: _focus,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _next(),
              decoration: InputDecoration(
                labelText: l10n.regStep1Label,
                hintText: l10n.regStep1Hint,
                prefixIcon: const Icon(Icons.person_outline),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.regStep1Helper,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textTertiaryLight,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => _showRulesModal(l10n),
              child: Text(
                l10n.regStep1RulesButton,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            SizedBox(height: isCompact ? 24 : 32),
            _buildPrimaryButton(
              label: l10n.regButtonNext,
              onPressed: _valid ? _next : null,
              loading: loading,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── STEP 2: Phone ─────────────────────────────────────────────────────────────

class _Step2Phone extends StatefulWidget {
  const _Step2Phone();

  @override
  State<_Step2Phone> createState() => _Step2PhoneState();
}

class _Step2PhoneState extends State<_Step2Phone> {
  final _ctrl = TextEditingController(text: '+998');
  final _focus = FocusNode();

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Uzbekistan format: +998XXXXXXXXX (13 chars total, 9 digit suffix)
  bool get _valid => RegExp(r'^\+998\d{9}$').hasMatch(_ctrl.text.trim());

  void _next() {
    if (!_valid) return;
    context.read<RegistrationCubit>().sendOtp(_ctrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n      = AppLocalizations.of(context)!;
    final isCompact = MediaQuery.of(context).size.height < 740;
    final loading   = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final kb        = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: kb),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 18 : 24,
          vertical: isCompact ? 16 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: isCompact ? 12 : 20),
            _buildHeroIcon(Icons.phone_android, compact: isCompact),
            SizedBox(height: isCompact ? 18 : 24),
            _buildTitle(l10n.regStep2Title, l10n.regStep2Subtitle, compact: isCompact),
            SizedBox(height: isCompact ? 24 : 32),
            TextField(
              controller: _ctrl,
              focusNode: _focus,
              autofocus: true,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                // Only allow + and digits; enforce +998 prefix
                TextInputFormatter.withFunction((oldValue, newValue) {
                  final text = newValue.text;
                  if (!text.startsWith('+998')) {
                    return TextEditingValue(
                      text: '+998',
                      selection: const TextSelection.collapsed(offset: 4),
                    );
                  }
                  final suffix = text.substring(4);
                  if (!RegExp(r'^\d*$').hasMatch(suffix)) return oldValue;
                  if (text.length > 13) return oldValue;
                  return newValue;
                }),
              ],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _next(),
              decoration: InputDecoration(
                labelText: l10n.regStep2Label,
                hintText: l10n.regStep2Hint,
                prefixIcon: const Icon(Icons.phone_outlined),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.regStep2Helper,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textTertiaryLight,
                height: 1.4,
              ),
            ),
            SizedBox(height: isCompact ? 24 : 32),
            _buildPrimaryButton(
              label: l10n.authSendCodeButton,
              onPressed: _valid ? _next : null,
              loading: loading,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── STEP 3: OTP ───────────────────────────────────────────────────────────────

class _Step3Otp extends StatefulWidget {
  const _Step3Otp();

  @override
  State<_Step3Otp> createState() => _Step3OtpState();
}

class _Step3OtpState extends State<_Step3Otp> {
  final _ctrl  = TextEditingController();
  final _focus = FocusNode();

  static const int _cooldown = 60;
  int _secondsLeft = _cooldown;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = _cooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 1) {
        t.cancel();
        if (mounted) setState(() => _secondsLeft = 0);
      } else {
        if (mounted) setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _verify() {
    final code = _ctrl.text.trim();
    if (code.length != 6) return;
    context.read<RegistrationCubit>().verifyOtp(code);
  }

  void _resend() {
    context.read<RegistrationCubit>().resendOtp();
    _startTimer();
  }

  @override
  Widget build(BuildContext context) {
    final l10n      = AppLocalizations.of(context)!;
    final isCompact = MediaQuery.of(context).size.height < 740;
    final loading   = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final phone     = (context.watch<RegistrationCubit>().state as dynamic).data?.phone as String? ?? '';
    final kb        = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: kb),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 18 : 24,
          vertical: isCompact ? 16 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: isCompact ? 12 : 20),
            _buildHeroIcon(Icons.sms_outlined, compact: isCompact),
            SizedBox(height: isCompact ? 18 : 24),
            _buildTitle(
              l10n.regStep3Title,
              l10n.regStep3Subtitle(phone),
              compact: isCompact,
            ),
            SizedBox(height: isCompact ? 24 : 32),
            TextField(
              controller: _ctrl,
              focusNode: _focus,
              autofocus: true,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(
                fontSize: isCompact ? 28 : 32,
                fontWeight: FontWeight.w700,
                letterSpacing: 12,
                color: AppColors.textPrimaryLight,
              ),
              decoration: InputDecoration(
                counterText: '',
                hintText: '------',
                hintStyle: TextStyle(
                  fontSize: isCompact ? 28 : 32,
                  letterSpacing: 12,
                  color: AppColors.borderLight,
                  fontWeight: FontWeight.w700,
                ),
                border: const OutlineInputBorder(),
              ),
              onChanged: (v) {
                setState(() {});
                if (v.length == 6) _verify();
              },
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                l10n.authOtpValidity,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiaryLight,
                ),
              ),
            ),
            const SizedBox(height: 24),
            _buildPrimaryButton(
              label: l10n.authOtpConfirmButton,
              onPressed: _ctrl.text.length == 6 ? _verify : null,
              loading: loading,
            ),
            const SizedBox(height: 16),
            Center(
              child: _secondsLeft > 0
                  ? Text(
                      l10n.authOtpResendCountdown(_secondsLeft),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textTertiaryLight,
                      ),
                    )
                  : TextButton(
                      onPressed: loading ? null : _resend,
                      child: Text(
                        l10n.authOtpResendButton,
                        style: const TextStyle(color: AppColors.primary),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── STEP 4: Password + Terms ──────────────────────────────────────────────────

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
  void dispose() {
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  _PasswordStrength get _strength {
    final p = _passCtrl.text;
    if (p.length < 6) return _PasswordStrength.weak;
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(p);
    final hasDigit  = RegExp(r'\d').hasMatch(p);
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
    // savePassword stores the password in cubit state and advances to step 5
    context.read<RegistrationCubit>().savePassword(_passCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n      = AppLocalizations.of(context)!;
    final isCompact = MediaQuery.of(context).size.height < 740;
    final loading   = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final kb        = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: kb),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 18 : 24,
          vertical: isCompact ? 16 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: isCompact ? 12 : 20),
            _buildHeroIcon(Icons.lock_outline, compact: isCompact),
            SizedBox(height: isCompact ? 18 : 24),
            _buildTitle(l10n.regStep4Title, l10n.regStep4Subtitle, compact: isCompact),
            SizedBox(height: isCompact ? 24 : 32),

            // Password field
            TextField(
              controller: _passCtrl,
              obscureText: _obscurePass,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.regStep4PasswordLabel,
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscurePass ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscurePass = !_obscurePass),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Strength indicator
            if (_passCtrl.text.isNotEmpty) ...[
              _StrengthIndicator(strength: _strength, l10n: l10n),
              const SizedBox(height: 8),
            ],

            // Confirm password
            TextField(
              controller: _confirmCtrl,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _next(),
              decoration: InputDecoration(
                labelText: l10n.regStep4ConfirmLabel,
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                errorText: _confirmCtrl.text.isNotEmpty && !_passwordsMatch
                    ? l10n.authErrorPasswordsMismatch
                    : null,
                suffixIcon: IconButton(
                  icon: Icon(_obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Terms checkbox
            TermsAcceptanceRow(
              accepted: _termsAccepted,
              onChanged: (v) => setState(() => _termsAccepted = v),
              l10n: l10n,
            ),
            SizedBox(height: isCompact ? 24 : 32),

            _buildPrimaryButton(
              label: l10n.regButtonNext,
              onPressed: _canProceed ? _next : null,
              loading: loading,
            ),
          ],
        ),
      ),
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
      _PasswordStrength.weak   => (AppColors.error, l10n.regStep4StrengthWeak),
      _PasswordStrength.medium => (const Color(0xFFF59E0B), l10n.regStep4StrengthMedium),
      _PasswordStrength.strong => (const Color(0xFF10B981), l10n.regStep4StrengthStrong),
    };

    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: switch (strength) {
                _PasswordStrength.weak   => 0.33,
                _PasswordStrength.medium => 0.66,
                _PasswordStrength.strong => 1.0,
              },
              backgroundColor: AppColors.borderLight,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 4,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

enum _PasswordStrength { weak, medium, strong }

// ─── STEP 5: Agent Code (optional) ────────────────────────────────────────────

class _Step5AgentCode extends StatefulWidget {
  const _Step5AgentCode();

  @override
  State<_Step5AgentCode> createState() => _Step5AgentCodeState();
}

class _Step5AgentCodeState extends State<_Step5AgentCode> {
  final _ctrl  = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _next({bool skip = false}) {
    context.read<RegistrationCubit>().submitAgentCode(skip ? '' : _ctrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n      = AppLocalizations.of(context)!;
    final isCompact = MediaQuery.of(context).size.height < 740;
    final loading   = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final kb        = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: kb),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 18 : 24,
          vertical: isCompact ? 16 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: isCompact ? 12 : 20),
            _buildHeroIcon(Icons.card_membership_outlined, compact: isCompact),
            SizedBox(height: isCompact ? 18 : 24),
            _buildTitle(
              l10n.regStep5AgentTitle,
              l10n.regStep5AgentSubtitle,
              compact: isCompact,
            ),
            SizedBox(height: isCompact ? 24 : 32),
            TextField(
              controller: _ctrl,
              focusNode: _focus,
              autofocus: false,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _next(),
              decoration: InputDecoration(
                labelText: l10n.regStep5AgentLabel,
                hintText: l10n.regStep5AgentHint,
                prefixIcon: const Icon(Icons.tag),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.regStep5AgentHelper,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textTertiaryLight,
                height: 1.4,
              ),
            ),
            SizedBox(height: isCompact ? 24 : 32),
            _buildPrimaryButton(
              label: l10n.regButtonNext,
              onPressed: loading ? null : () => _next(),
              loading: loading,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton(
                onPressed: loading ? null : () => _next(skip: true),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondaryLight,
                  side: const BorderSide(color: AppColors.borderLight),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  l10n.regStep5AgentSkipButton,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── STEP 6: Email (optional) ──────────────────────────────────────────────────

class _Step6Email extends StatefulWidget {
  const _Step6Email();

  @override
  State<_Step6Email> createState() => _Step6EmailState();
}

class _Step6EmailState extends State<_Step6Email> {
  final _ctrl   = TextEditingController();
  bool _notifications = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  bool get _emailValid {
    final e = _ctrl.text.trim();
    return e.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e);
  }

  void _complete({bool skip = false}) {
    if (!skip && !_emailValid) return;
    final cubit = context.read<RegistrationCubit>();
    context.read<RegistrationCubit>().complete(
      password:           cubit.state.pendingPassword,
      termsAccepted:      true,
      email:              skip ? null : _ctrl.text.trim().isEmpty ? null : _ctrl.text.trim(),
      emailNotifications: _notifications,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n      = AppLocalizations.of(context)!;
    final isCompact = MediaQuery.of(context).size.height < 740;
    final loading   = context.watch<RegistrationCubit>().state is RegistrationLoading;
    final kb        = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: kb),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 18 : 24,
          vertical: isCompact ? 16 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: isCompact ? 12 : 20),
            _buildHeroIcon(Icons.email_outlined, compact: isCompact),
            SizedBox(height: isCompact ? 18 : 24),
            _buildTitle(l10n.regStep5Title, l10n.regStep5Subtitle, compact: isCompact),
            SizedBox(height: isCompact ? 24 : 32),

            TextField(
              controller: _ctrl,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofocus: false,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _emailValid ? _complete() : null,
              decoration: InputDecoration(
                labelText: l10n.regStep5Label,
                hintText: l10n.regStep5Hint,
                prefixIcon: const Icon(Icons.email_outlined),
                border: const OutlineInputBorder(),
                errorText: !_emailValid ? l10n.authErrorInvalidEmail : null,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.regStep5Helper,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textTertiaryLight,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),

            // Notifications toggle
            _NotificationsToggle(
              value: _notifications,
              label: l10n.regStep5NotificationsLabel,
              onChanged: (v) => setState(() => _notifications = v),
            ),
            SizedBox(height: isCompact ? 24 : 32),

            _buildPrimaryButton(
              label: l10n.regStep5CompleteButton,
              onPressed: _emailValid ? () => _complete() : null,
              loading: loading,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton(
                onPressed: loading ? null : () => _complete(skip: true),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondaryLight,
                  side: const BorderSide(color: AppColors.borderLight),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  l10n.regStep5SkipButton,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationsToggle extends StatelessWidget {
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  const _NotificationsToggle({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Row(
        children: [
          Switch(
            value: value,
            activeColor: AppColors.primary,
            onChanged: onChanged,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondaryLight,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
