import 'package:flutter/material.dart';
import '../../../../../../core/constants/asset_constants.dart';

/// Splash Screen - показывается при загрузке приложения
/// Логика:
/// 0-1.2 сек: появляется логотип и название одновременно (fade-in + scale)
/// 1.2-2.2 сек: девиз со затуханием
/// 2.2-3.2 сек: индикатор загрузки
/// 3.2-4.5 сек: переход на следующий экран
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with TickerProviderStateMixin {
  late AnimationController _logoTitleController;
  late AnimationController _taglineController;
  late AnimationController _loaderController;
  
  late Animation<double> _logoTitleFade;
  late Animation<double> _logoTitleScale;
  late Animation<double> _taglineFade;
  late Animation<double> _loaderFade;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
  }

  /// Настройка последовательных анимаций
  void _setupAnimations() {
    // ═══════════════════════════════════════════════════════════════
    // 1. Логотип + Название (0-1200ms) - ОДНОВРЕМЕННО
    // ═══════════════════════════════════════════════════════════════
    _logoTitleController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _logoTitleFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoTitleController, curve: Curves.easeIn),
    );

    _logoTitleScale = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _logoTitleController, curve: Curves.easeOut),
    );

    _logoTitleController.forward();

    // ═══════════════════════════════════════════════════════════════
    // 2. Девиз (1200-2200ms)
    // ═══════════════════════════════════════════════════════════════
    _taglineController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _taglineFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _taglineController, curve: Curves.easeIn),
    );

    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) {
        _taglineController.forward();
      }
    });

    // ═══════════════════════════════════════════════════════════════
    // 3. Индикатор загрузки (2200-3200ms)
    // ═══════════════════════════════════════════════════════════════
    _loaderController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _loaderFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _loaderController, curve: Curves.easeIn),
    );

    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) {
        _loaderController.forward();
      }
    });
  }

  @override
  void dispose() {
    _logoTitleController.dispose();
    _taglineController.dispose();
    _loaderController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        color: Colors.white,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availableHeight = constraints.maxHeight;
              final isCompact = availableHeight < 700;
              final logoSize = isCompact ? 120.0 : 165.0;
              final titleSize = isCompact ? 30.0 : 38.0;
                final logoTitleShiftDown = isCompact
                  ? (availableHeight * 0.05).clamp(0.0, 28.0)
                  : availableHeight * 0.05;
              final contentShiftDown = isCompact
                  ? (availableHeight * 0.20).clamp(0.0, 96.0)
                  : availableHeight * 0.20;

              return Column(
                children: [
                  SizedBox(
                    height:
                        (isCompact ? 40.0 : availableHeight * 0.12) +
                        logoTitleShiftDown,
                  ),
                  FadeTransition(
                    opacity: _logoTitleFade,
                    child: ScaleTransition(
                      scale: _logoTitleScale,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            AssetConstants.logoSplash,
                            width: logoSize,
                            height: logoSize,
                            fit: BoxFit.contain,
                          ),
                          SizedBox(height: isCompact ? 8 : 12),
                          Text(
                            'LocalLink',
                            style: TextStyle(
                              color: Colors.black87,
                              fontSize: titleSize,
                              fontWeight: FontWeight.bold,
                              letterSpacing: isCompact ? 1.0 : 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    height:
                        (isCompact ? 24.0 : availableHeight * 0.10) +
                        contentShiftDown,
                  ),
                  FadeTransition(
                    opacity: _taglineFade,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Text(
                        // Brand tagline stays English in all locales.
                        'Connect locally. Everything is nearby',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: isCompact ? 14 : 15,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: isCompact ? 24 : 40),
                  FadeTransition(
                    opacity: _loaderFade,
                    child: const CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF3473B1),
                      ),
                      strokeWidth: 2.5,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(height: isCompact ? 16 : 24),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

