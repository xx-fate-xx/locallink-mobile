import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../shared/utils/adaptive_fonts.dart';
import '../../../../shared/widgets/app_confirm_dialog.dart';
import '../../domain/entities/session.dart';
import '../bloc/sessions/sessions_bloc.dart';

// Design tokens (LocalLink design system)
const _kBg = Color(0xFFF1F5FA);
const _kCard = Color(0xFFFFFFFF);
const _kBorder = Color(0xFFD8E2ED);
const _kPrimary = Color(0xFF2E6DA4);
const _kTxtH = Color(0xFF1E3552);
const _kTxtMeta = Color(0xFF7A8EA4);
const _kError = Color(0xFFEF4444);
const _kHintBg = Color(0xFFE8EDF3);

class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  @override
  void initState() {
    super.initState();
    context.read<SessionsBloc>().add(const SessionsLoadRequested());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kBg,
        elevation: 0,
        scrolledUnderElevation: 0,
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
                color: _kTxtH,
              ),
            ),
          ),
        ),
        title: Text(
          l10n.profileDeviceSessions,
          style: AdaptiveFonts.soraLike(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _kTxtH,
          ),
        ),
        centerTitle: true,
      ),
      body: BlocConsumer<SessionsBloc, SessionsState>(
        listener: (context, state) {
          if (state is SessionsError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message)),
            );
          }
        },
        builder: (context, state) {
          if (state is SessionsLoading || state is SessionsInitial) {
            return const Center(
              child: CircularProgressIndicator(color: _kPrimary),
            );
          }
          if (state is SessionsLoaded) {
            return _SessionsContent(
              sessions: state.sessions,
              onRevoke: (id) => _confirmRevokeOne(context, id),
              onRevokeOthers: () => _confirmRevokeOthers(context),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Future<void> _confirmRevokeOthers(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppConfirmDialog.showDelete(
      context: context,
      icon: Icons.devices_other_rounded,
      title: l10n.sessionsTerminateAllConfirmTitle,
      body: l10n.sessionsTerminateAllConfirmBody,
      cancelLabel: l10n.sessionsCancel,
      confirmLabel: l10n.sessionsTerminate,
    );
    if (confirmed && context.mounted) {
      context.read<SessionsBloc>().add(const SessionsRevokeOthersRequested());
    }
  }

  Future<void> _confirmRevokeOne(BuildContext context, int id) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppConfirmDialog.showDelete(
      context: context,
      icon: Icons.phonelink_erase_rounded,
      title: l10n.sessionsTerminateOneConfirmTitle,
      body: l10n.sessionsTerminateOneConfirmBody,
      cancelLabel: l10n.sessionsCancel,
      confirmLabel: l10n.sessionsTerminate,
    );
    if (confirmed && context.mounted) {
      context.read<SessionsBloc>().add(SessionRevokeRequested(id));
    }
  }
}

class _SessionsContent extends StatelessWidget {
  final List<Session> sessions;
  final ValueChanged<int> onRevoke;
  final VoidCallback onRevokeOthers;

  const _SessionsContent({
    required this.sessions,
    required this.onRevoke,
    required this.onRevokeOthers,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final current = sessions.where((s) => s.isCurrent).firstOrNull;
    final others = sessions.where((s) => !s.isCurrent).toList();
    final hasOthers = others.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _SectionLabel(text: l10n.sessionsThisDevice),
        const SizedBox(height: 8),
        _GroupCard(
          children: [
            if (current != null)
              _SessionTile(session: current, isCurrent: true)
            else
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l10n.sessionsUnknownDevice,
                  style: AdaptiveFonts.soraLike(fontSize: 14, color: _kTxtMeta),
                ),
              ),
            if (hasOthers) ...[
              const _GroupDivider(),
              _TerminateAllTile(onTap: onRevokeOthers),
            ],
          ],
        ),
        if (hasOthers) ...[
          const SizedBox(height: 8),
          _HintBar(text: l10n.sessionsTerminateAllOthersHint),
        ],
        const SizedBox(height: 20),
        _SectionLabel(text: l10n.sessionsActiveSessions),
        const SizedBox(height: 8),
        if (others.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Text(
              l10n.sessionsNoOtherSessions,
              style: AdaptiveFonts.soraLike(fontSize: 14, color: _kTxtMeta),
            ),
          )
        else
          _GroupCard(
            children: [
              for (int i = 0; i < others.length; i++) ...[
                _SessionTile(
                  session: others[i],
                  onRevoke: () => onRevoke(others[i].id),
                ),
                if (i != others.length - 1) const _GroupDivider(),
              ],
            ],
          ),
        const SizedBox(height: 20),
        _InfoBlock(text: l10n.sessionsInfoText),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: AdaptiveFonts.soraLike(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: _kPrimary,
        letterSpacing: 0.4,
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final List<Widget> children;

  const _GroupCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _GroupDivider extends StatelessWidget {
  const _GroupDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, thickness: 0.8, color: _kBorder);
  }
}

class _HintBar extends StatelessWidget {
  final String text;

  const _HintBar({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _kHintBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AdaptiveFonts.soraLike(fontSize: 13, color: _kTxtMeta),
      ),
    );
  }
}

class _InfoBlock extends StatelessWidget {
  final String text;

  const _InfoBlock({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kHintBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: AdaptiveFonts.soraLike(
          fontSize: 13,
          color: _kTxtMeta,
          height: 1.45,
        ),
      ),
    );
  }
}

class _TerminateAllTile extends StatelessWidget {
  final VoidCallback onTap;

  const _TerminateAllTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            const Icon(Icons.front_hand_outlined, color: _kError, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.sessionsTerminateAllOthers,
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _kError,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  final Session session;
  final bool isCurrent;
  final VoidCallback? onRevoke;

  const _SessionTile({
    required this.session,
    this.isCurrent = false,
    this.onRevoke,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final platform = _resolvePlatform(session);
    final deviceName = _resolveDeviceName(session, l10n);
    final location = _resolveLocation(session, l10n);
    final lastUsed = _formatLastUsed(session.activityAt, l10n);
    final iconData = _platformIcon(platform);
    final iconColor = _platformColor(platform);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconColor,
              ),
              child: Icon(iconData, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    deviceName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _kTxtH,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l10n.sessionsAppLine(_platformLabel(platform, l10n)),
                    style: AdaptiveFonts.soraLike(fontSize: 13, color: _kTxtMeta),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.sessionsLocationTime(location, lastUsed),
                    style: AdaptiveFonts.soraLike(fontSize: 13, color: _kTxtMeta),
                  ),
                ],
              ),
            ),
            if (!isCurrent && onRevoke != null) ...[
              const SizedBox(width: 8),
              Material(
                color: _kBg,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onRevoke,
                  child: const SizedBox(
                    width: 32,
                    height: 32,
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: _kTxtMeta,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _resolvePlatform(Session session) {
  if (session.platform != null && session.platform!.isNotEmpty) {
    return session.platform!.toLowerCase();
  }
  if (session.isCurrent) {
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.macOS => 'desktop',
      TargetPlatform.windows => 'desktop',
      TargetPlatform.linux => 'desktop',
      _ => 'desktop',
    };
  }
  return 'desktop';
}

String _resolveDeviceName(Session session, AppLocalizations l10n) {
  final name = session.deviceName?.trim();
  if (name != null && name.isNotEmpty) return name;

  if (session.isCurrent) {
    return _platformLabel(_resolvePlatform(session), l10n);
  }

  final platform = session.platform?.trim();
  if (platform != null && platform.isNotEmpty) {
    return _platformLabel(platform.toLowerCase(), l10n);
  }

  return l10n.sessionsUnknownDevice;
}

String _resolveLocation(Session session, AppLocalizations l10n) {
  final city = session.city?.trim();
  final country = session.country?.trim();

  if (city != null && city.isNotEmpty) {
    if (country != null && country.isNotEmpty) {
      return '$city, $country';
    }
    return city;
  }
  if (country != null && country.isNotEmpty) {
    return country;
  }

  final ip = session.ipAddress?.trim();
  if (ip != null && ip.isNotEmpty && _isPrivateIp(ip)) {
    return l10n.sessionsLocalNetwork;
  }

  return l10n.sessionsUnknownLocation;
}

bool _isPrivateIp(String ip) {
  if (ip == '127.0.0.1' || ip == '::1') return true;
  if (ip.startsWith('10.')) return true;
  if (ip.startsWith('192.168.')) return true;
  if (ip.startsWith('172.')) {
    final parts = ip.split('.');
    if (parts.length >= 2) {
      final second = int.tryParse(parts[1]);
      if (second != null && second >= 16 && second <= 31) return true;
    }
  }
  return false;
}

String _formatLastUsed(DateTime? dateTime, AppLocalizations l10n) {
  if (dateTime == null) return l10n.sessionsUnknownTime;

  final local = dateTime.toLocal();
  final now = DateTime.now();

  if (local.year == now.year &&
      local.month == now.month &&
      local.day == now.day) {
    return DateFormat.Hm().format(local);
  }

  if (now.difference(local).inDays < 7) {
    return DateFormat.E().format(local);
  }

  return DateFormat('d MMM yyyy').format(local);
}

String _platformLabel(String platform, AppLocalizations l10n) {
  switch (platform.toLowerCase()) {
    case 'android':
      return l10n.sessionsPlatformAndroid;
    case 'ios':
      return l10n.sessionsPlatformIos;
    case 'web':
      return l10n.sessionsPlatformWeb;
    default:
      return l10n.sessionsPlatformDesktop;
  }
}

IconData _platformIcon(String platform) {
  switch (platform.toLowerCase()) {
    case 'android':
      return Icons.phone_android_rounded;
    case 'ios':
      return Icons.phone_iphone_rounded;
    case 'web':
      return Icons.language_rounded;
    default:
      return Icons.computer_rounded;
  }
}

Color _platformColor(String platform) {
  switch (platform.toLowerCase()) {
    case 'android':
      return const Color(0xFF34A853);
    case 'ios':
      return const Color(0xFF8E8E93);
    case 'web':
      return const Color(0xFF2E6DA4);
    default:
      return const Color(0xFF3473B1);
  }
}
