import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/utils/legal_links.dart';
import '../bloc/auth_bloc.dart';
import '../widgets/social_account_choice_sheet.dart';

// ─── Design tokens ────────────────────────────────────────────────────────────
const _kBg      = Color(0xFFF1F5FA);
const _kCardBg  = Color(0xFFF7F9FC);
const _kBorder  = Color(0xFFD8E2ED);
const _kPrimary = Color(0xFF2E6DA4);
const _kTxtH    = Color(0xFF1E3552);
const _kTxtSub  = Color(0xFF60778F);
const _kTxtMeta = Color(0xFF7A8EA4);

class AuthWelcomePage extends StatelessWidget {
  const AuthWelcomePage({super.key, this.authSource});

  final String? authSource;

  String _routeWithSource(String route) {
    final source = authSource?.trim();
    if (source == null || source.isEmpty) return route;
    final sep = route.contains('?') ? '&' : '?';
    return '$route${sep}source=${Uri.encodeComponent(source)}';
  }

  void _handleSocialAccountNotFound(BuildContext context, SocialAccountNotFound state) {
    SocialAccountChoiceSheet.show(
      context,
      provider: state.provider,
      socialDisplayName: state.socialDisplayName,
      onCreateNew: () {
        final emailParam = (state.socialEmail?.isNotEmpty ?? false)
            ? '&social_email=${Uri.encodeComponent(state.socialEmail!)}'
            : '';
        context.go(
          _routeWithSource(
            '${RouteNames.profileRegister}?social_provider=${state.provider}$emailParam',
          ),
        );
      },
      onLinkExisting: () => context.go(
        _routeWithSource('${RouteNames.profileLogin}?social_provider=${state.provider}&mode=link'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final compact = MediaQuery.of(context).size.height < 740;

    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is SocialAccountNotFound) {
          _handleSocialAccountNotFound(context, state);
        } else if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AuthErrorMessage.of(context, state)),
              backgroundColor: const Color(0xFFEF4444),
            ),
          );
        }
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        buildWhen: (prev, curr) =>
            curr is AuthLoading ||
            curr is AuthUnauthenticated ||
            curr is AuthInitial ||
            // Hide the loading overlay when we leave the loading state
            // (e.g. AuthAuthenticated after social login).
            (prev is AuthLoading && curr is! AuthLoading),
        builder: (context, state) {
          final isLoading = state is AuthLoading;
          return Stack(
            children: [
              _buildScaffold(context, l10n, compact),
              if (isLoading)
                const Positioned.fill(
                  child: ColoredBox(
                    color: Color(0x55000000),
                    child: Center(child: CircularProgressIndicator(color: Colors.white)),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildScaffold(BuildContext context, AppLocalizations l10n, bool compact) {
    final h = compact ? 20.0 : 24.0;
    return Scaffold(
      backgroundColor: _kBg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: h),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(height: compact ? 20 : 40),
                              _buildHero(compact, l10n),
                              SizedBox(height: compact ? 20 : 30),
                              _buildSocialRow(context, compact, l10n),
                              SizedBox(height: compact ? 12 : 16),
                              _buildOrDivider(l10n),
                              SizedBox(height: compact ? 16 : 32),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(h, 0, h, 6),
                        child: _primaryBtn(
                          label: l10n.authSignInButton,
                          onPressed: () => context.go(_routeWithSource(RouteNames.profileLogin)),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(h, 0, h, 8),
                        child: _outlinedBtn(
                          label: l10n.authRegisterButton,
                          onPressed: () => context.go(_routeWithSource(RouteNames.profileRegister)),
                        ),
                      ),
                      _buildLegalFooter(context),
                      SizedBox(height: compact ? 6 : 10),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLegalFooter(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: const TextStyle(fontSize: 11, color: _kTxtMeta),
          children: [
            TextSpan(text: l10n.regStep4TermsPrefix),
            TextSpan(
              text: l10n.regStep4TermsLink,
              style: const TextStyle(color: _kPrimary, decoration: TextDecoration.underline),
              recognizer: TapGestureRecognizer()..onTap = LegalLinks.openTermsOfService,
            ),
            TextSpan(text: l10n.regStep4TermsAnd),
            TextSpan(
              text: l10n.regStep4PrivacyLink,
              style: const TextStyle(color: _kPrimary, decoration: TextDecoration.underline),
              recognizer: TapGestureRecognizer()..onTap = LegalLinks.openPrivacyPolicy,
            ),
          ],
        ),
      ),
    );
  }

  // ─── Hero ────────────────────────────────────────────────────────────────

  Widget _buildHero(bool compact, AppLocalizations l10n) {
    final size = compact ? 88.0 : 106.0;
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
                  color: _kPrimary.withOpacity(0.14),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              Icons.person_rounded,
              size: compact ? 44 : 52,
              color: _kPrimary,
            ),
          ),
        ),
        SizedBox(height: compact ? 18 : 24),
        Text(
          l10n.authWelcomeTitle,
          textAlign: TextAlign.center,
          style: AdaptiveFonts.soraLike(
            fontSize: compact ? 24 : 29,
            fontWeight: FontWeight.w700,
            color: _kTxtH,
            letterSpacing: -0.4,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.authWelcomeSubtitle,
          textAlign: TextAlign.center,
          style: AdaptiveFonts.imFellDwPicaLike(
            fontSize: compact ? 15 : 16,
            color: _kTxtSub,
            height: 1.6,
          ),
        ),
      ],
    );
  }

  // ─── Social buttons ───────────────────────────────────────────────────────

  Widget _buildSocialRow(BuildContext context, bool compact, AppLocalizations l10n) {
    return Column(
      children: [
        Text(
          l10n.authSignInWith,
          style: AdaptiveFonts.soraLike(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _kTxtMeta,
            letterSpacing: 0.4,
          ),
        ),
        SizedBox(height: compact ? 10 : 14),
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
    );
  }

  // ─── OR divider ───────────────────────────────────────────────────────────

  Widget _buildOrDivider(AppLocalizations l10n) {
    return Row(
      children: [
        const Expanded(child: Divider(color: _kBorder, thickness: 1)),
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
        const Expanded(child: Divider(color: _kBorder, thickness: 1)),
      ],
    );
  }
}

// ─── Buttons ──────────────────────────────────────────────────────────────────

Widget _primaryBtn({
  required String label,
  required VoidCallback onPressed,
}) =>
    SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _kPrimary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
        child: Text(
          label,
          style: AdaptiveFonts.soraLike(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );

Widget _outlinedBtn({
  required String label,
  required VoidCallback onPressed,
}) =>
    SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: _kPrimary,
          side: const BorderSide(color: _kPrimary, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Text(
          label,
          style: AdaptiveFonts.soraLike(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );

// ─── Social button widget ─────────────────────────────────────────────────────

class _SocialButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SocialButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 72,
        height: 50,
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
        child: Icon(icon, size: 26, color: _kPrimary),
      ),
    );
  }
}
