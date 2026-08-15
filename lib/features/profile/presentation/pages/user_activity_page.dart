import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/utils/logger.dart';

/// Shows the current user's recent activity:
/// posted jobs, services, and market products.
class UserActivityPage extends StatefulWidget {
  const UserActivityPage({super.key});

  @override
  State<UserActivityPage> createState() => _UserActivityPageState();
}

class _UserActivityPageState extends State<UserActivityPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  List<Map<String, dynamic>> _jobs = [];
  List<Map<String, dynamic>> _services = [];
  List<Map<String, dynamic>> _products = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _loadActivity();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadActivity() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final dio = getIt<DioClient>().dio;

      // Try the /profile/activity endpoint first (if backend supports it)
      // otherwise fall back to individual my-listings endpoints
      bool usedActivityEndpoint = false;
      try {
        final resp = await dio.get(ApiConstants.myActivity);
        final data = resp.data;
        if (data is List) {
          final activities = data.cast<Map<String, dynamic>>();
          _jobs = activities.where((a) => a['type'] == 'job').toList();
          _services = activities.where((a) => a['type'] == 'service').toList();
          _products = activities.where((a) => a['type'] == 'market').toList();
          usedActivityEndpoint = true;
        } else if (data is Map && data['data'] is List) {
          final activities = (data['data'] as List).cast<Map<String, dynamic>>();
          _jobs = activities.where((a) => a['type'] == 'job').toList();
          _services = activities.where((a) => a['type'] == 'service').toList();
          _products = activities.where((a) => a['type'] == 'market').toList();
          usedActivityEndpoint = true;
        }
      } catch (_) {
        // Endpoint not available yet, fall back to individual endpoints
      }

      if (!usedActivityEndpoint) {
        final results = await Future.wait([
          _fetchListing(dio, ApiConstants.myJobs),
          _fetchListing(dio, ApiConstants.myServices),
          _fetchListing(dio, ApiConstants.myProducts),
        ]);
        _jobs = results[0];
        _services = results[1];
        _products = results[2];
      }

      if (mounted) setState(() => _loading = false);
    } catch (e, stack) {
      AppLogger.e('UserActivityPage: load failed', e, stack);
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<List<Map<String, dynamic>>> _fetchListing(dynamic dio, String endpoint) async {
    try {
      final resp = await dio.get(endpoint, queryParameters: {'per_page': 20});
      final body = resp.data;
      List raw;
      if (body is List) {
        raw = body;
      } else if (body is Map) {
        raw = (body['data'] as List?) ?? (body['items'] as List?) ?? [];
      } else {
        raw = [];
      }
      return raw.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      appBar: AppBar(
        title: const Text('Моя активность'),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(text: 'Работа (${_jobs.length})'),
            Tab(text: 'Услуги (${_services.length})'),
            Tab(text: 'Товары (${_products.length})'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : RefreshIndicator(
                  onRefresh: _loadActivity,
                  child: TabBarView(
                    controller: _tabs,
                    children: [
                      _buildList(_jobs, 'job'),
                      _buildList(_services, 'service'),
                      _buildList(_products, 'market'),
                    ],
                  ),
                ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> items, String type) {
    if (items.isEmpty) {
      return _buildEmpty(type);
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) => _buildItemCard(items[i], type),
    );
  }

  Widget _buildItemCard(Map<String, dynamic> item, String type) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.cardDark : AppColors.cardLight;
    final textPrimary = isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSecondary = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    final title = item['title'] as String? ?? '—';
    final id = item['id']?.toString() ?? '';
    final createdAt = item['created_at'] as String?;
    final status = item['status'] as String?;
    final price = item['price'];
    final currency = item['currency'] as String? ?? 'UZS';

    String? dateStr;
    if (createdAt != null) {
      final dt = DateTime.tryParse(createdAt);
      if (dt != null) dateStr = DateFormat('dd MMM yyyy', 'ru').format(dt.toLocal());
    }

    return InkWell(
      onTap: id.isNotEmpty ? () => _navigateTo(type, id) : null,
      borderRadius: BorderRadius.circular(12),
      child: Card(
        color: cardColor,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                        fontSize: 15,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (price != null) ...[
                          Text(
                            '$price $currency',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        if (dateStr != null)
                          Text(
                            dateStr,
                            style: TextStyle(fontSize: 12, color: textSecondary),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (status != null) ...[
                const SizedBox(width: 8),
                _buildStatusChip(status),
              ],
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, color: textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    final (color, label) = switch (status) {
      'active' || 'published' => (Colors.green, 'Активно'),
      'pending' => (Colors.orange, 'На рассмотр.'),
      'closed' || 'expired' => (Colors.grey, 'Закрыто'),
      'draft' => (Colors.blue, 'Черновик'),
      _ => (Colors.grey, status),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }

  void _navigateTo(String type, String id) {
    switch (type) {
      case 'job':
        context.push('/jobs/$id');
      case 'service':
        context.push('/services/$id');
      case 'market':
        context.push('/market/products/$id');
    }
  }

  Widget _buildEmpty(String type) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textSecondary = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    final (icon, label) = switch (type) {
      'job' => (Icons.work_outline, 'Нет опубликованных вакансий'),
      'service' => (Icons.build_outlined, 'Нет опубликованных услуг'),
      'market' => (Icons.storefront_outlined, 'Нет опубликованных товаров'),
      _ => (Icons.inbox_outlined, 'Нет активности'),
    };

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: textSecondary),
          const SizedBox(height: 16),
          Text(label, style: TextStyle(color: textSecondary, fontSize: 15)),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 16),
            const Text('Не удалось загрузить активность', textAlign: TextAlign.center),
            const SizedBox(height: 24),
            OutlinedButton(onPressed: _loadActivity, child: const Text('Повторить')),
          ],
        ),
      ),
    );
  }
}
