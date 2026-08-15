import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../l10n/app_localizations.dart';

/// Agent section shown on the Profile page.
///
/// States:
///   • loading   — initial fetch
///   • agent     — user is already an agent → shows stats
///   • pending   — application is under moderation
///   • rejected  — application rejected with reason → can reapply after 7 days
///   • none      — no application → shows "Apply" button
class AgentSection extends StatefulWidget {
  const AgentSection({super.key});

  @override
  State<AgentSection> createState() => _AgentSectionState();
}

enum _AgentSectionStatus { loading, agent, pending, rejected, none }

class _AgentSectionState extends State<AgentSection> {
  _AgentSectionStatus _status = _AgentSectionStatus.loading;
  _AgentData? _agentData;
  _ApplicationData? _applicationData;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _status = _AgentSectionStatus.loading);

    final dio = getIt<DioClient>().dio;

    try {
      // Check application status first
      final appResp = await dio.get<Map<String, dynamic>>(ApiConstants.agentApplication);
      final appData = appResp.data!;
      final isAgent = appData['is_agent'] as bool? ?? false;

      if (isAgent) {
        await _loadAgentStats(dio);
        return;
      }

      final rawStatus = appData['status'] as String?;

      if (rawStatus == null) {
        if (mounted) setState(() => _status = _AgentSectionStatus.none);
        return;
      }

      if (rawStatus == 'pending') {
        if (mounted) {
          setState(() {
            _status = _AgentSectionStatus.pending;
            _applicationData = _ApplicationData.fromJson(appData);
          });
        }
        return;
      }

      if (rawStatus == 'rejected') {
        if (mounted) {
          setState(() {
            _status = _AgentSectionStatus.rejected;
            _applicationData = _ApplicationData.fromJson(appData);
          });
        }
        return;
      }

      if (rawStatus == 'approved') {
        await _loadAgentStats(dio);
        return;
      }

      if (mounted) setState(() => _status = _AgentSectionStatus.none);
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.response?.statusCode == 403 || e.response?.statusCode == 404) {
        setState(() => _status = _AgentSectionStatus.none);
      } else {
        setState(() => _status = _AgentSectionStatus.none);
      }
    }
  }

  Future<void> _loadAgentStats(Dio dio) async {
    try {
      final results = await Future.wait([
        dio.get<Map<String, dynamic>>(ApiConstants.agentMe),
        dio.get<Map<String, dynamic>>(ApiConstants.agentStats),
      ]);

      final profile = results[0].data!;
      final stats   = results[1].data!;

      if (!mounted) return;
      setState(() {
        _agentData = _AgentData(
          agentCode:       profile['agent_code'] as String,
          activatedAt:     profile['activated_at'] as String?,
          invitedUsers:    stats['invited_users_count'] as int? ?? 0,
          serviceListings: stats['service_listings_count'] as int? ?? 0,
          payoutRate:      stats['payout_rate'] as int? ?? 0,
        );
        _status = _AgentSectionStatus.agent;
      });
    } on DioException {
      if (mounted) setState(() => _status = _AgentSectionStatus.none);
    }
  }

  Future<void> _submitApplication() async {
    if (_submitting) return;
    setState(() => _submitting = true);

    double? lat;
    double? lng;

    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
        ).timeout(const Duration(seconds: 5));
        lat = pos.latitude;
        lng = pos.longitude;
      } else {
        final requested = await Geolocator.requestPermission();
        if (requested == LocationPermission.always ||
            requested == LocationPermission.whileInUse) {
          final pos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
          ).timeout(const Duration(seconds: 5));
          lat = pos.latitude;
          lng = pos.longitude;
        }
      }
    } catch (_) {
      // Location is optional — proceed without it
    }

    final dio = getIt<DioClient>().dio;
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
        _status = _AgentSectionStatus.pending;
        _applicationData = _ApplicationData.fromJson(appData);
        _submitting = false;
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

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_status == _AgentSectionStatus.loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      );
    }

    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            l10n.profileAgentSectionTitle,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondaryLight,
              letterSpacing: 0.4,
            ),
          ),
        ),
        if (_status == _AgentSectionStatus.agent)   _buildAgentCard(l10n),
        if (_status == _AgentSectionStatus.pending)  _buildPendingCard(l10n),
        if (_status == _AgentSectionStatus.rejected) _buildRejectedCard(l10n),
        if (_status == _AgentSectionStatus.none)     _buildApplyCard(l10n),
      ],
    );
  }

  // ── Card builders ──────────────────────────────────────────────────

  Widget _buildAgentCard(AppLocalizations l10n) {
    final d = _agentData!;
    return _SectionCard(
      children: [
        _AgentRow(
          icon: Icons.badge_outlined,
          label: l10n.profileAgentIdLabel,
          value: d.agentCode,
          trailing: IconButton(
            icon: const Icon(Icons.copy_outlined, size: 18, color: AppColors.textTertiaryLight),
            tooltip: l10n.profileAgentCopyTooltip,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: d.agentCode));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(l10n.profileAgentCodeCopied),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1, indent: 56),
        _AgentRow(
          icon: Icons.group_outlined,
          label: l10n.profileAgentInvitedUsersLabel,
          value: '${d.invitedUsers}',
        ),
        const Divider(height: 1, indent: 56),
        _AgentRow(
          icon: Icons.home_repair_service_outlined,
          label: l10n.profileAgentServiceListingsLabel,
          value: '${d.serviceListings}',
        ),
        const Divider(height: 1, indent: 56),
        _AgentRow(
          icon: Icons.payments_outlined,
          label: l10n.profileAgentPayoutRateLabel,
          value: '${d.payoutRate} UZS',
          isLast: true,
        ),
      ],
    );
  }

  Widget _buildPendingCard(AppLocalizations l10n) {
    final submittedAt = _applicationData?.submittedAt;
    final dateStr = submittedAt != null
        ? DateFormat('dd.MM.yyyy').format(DateTime.tryParse(submittedAt) ?? DateTime.now())
        : null;

    return _SectionCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.hourglass_top_rounded, color: Colors.orange, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.profileAgentStatusPendingTitle,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimaryLight,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.profileAgentStatusPendingSubtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondaryLight,
                      ),
                    ),
                    if (dateStr != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        l10n.profileAgentStatusSubmittedAt(dateStr),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textTertiaryLight,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRejectedCard(AppLocalizations l10n) {
    final app = _applicationData;
    return _SectionCard(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.cancel_outlined, color: Colors.red, size: 24),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.profileAgentStatusRejectedTitle,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimaryLight,
                          ),
                        ),
                        if (app?.rejectionReason != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            l10n.profileAgentStatusRejectedReason(app!.rejectionReason!),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondaryLight,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _submitting ? null : _submitApplication,
                  child: _submitting
                      ? const SizedBox(
                          width: 16, height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.profileAgentStatusReapplyButton),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildApplyCard(AppLocalizations l10n) {
    return _SectionCard(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.work_outline_rounded, color: AppColors.primary, size: 24),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.profileAgentApplyTitle,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimaryLight,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.profileAgentApplySubtitle,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondaryLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submitting ? null : _submitApplication,
                  child: _submitting
                      ? const SizedBox(
                          width: 16, height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(l10n.profileAgentApplyButton),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Supporting widgets ─────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final List<Widget> children;
  const _SectionCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }
}

class _AgentRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final bool isLast;

  const _AgentRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, trailing != null ? 4 : 16, isLast ? 14 : 14),
      child: Row(
        children: [
          Icon(icon, size: 22, color: AppColors.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: AppColors.textPrimaryLight),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimaryLight,
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _AgentData {
  final String agentCode;
  final String? activatedAt;
  final int invitedUsers;
  final int serviceListings;
  final int payoutRate;

  const _AgentData({
    required this.agentCode,
    required this.activatedAt,
    required this.invitedUsers,
    required this.serviceListings,
    required this.payoutRate,
  });
}

class _ApplicationData {
  final String status;
  final String? rejectionReason;
  final String? submittedAt;

  const _ApplicationData({
    required this.status,
    this.rejectionReason,
    this.submittedAt,
  });

  factory _ApplicationData.fromJson(Map<String, dynamic> json) {
    return _ApplicationData(
      status:          json['status'] as String? ?? 'pending',
      rejectionReason: json['rejection_reason'] as String?,
      submittedAt:     json['submitted_at'] as String?,
    );
  }
}
