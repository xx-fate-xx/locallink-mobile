import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/di/injection.dart';

class DealHistoryStore {
  static const String _storageKey = 'deal_history_entries_v1';

  Future<List<DealHistoryEntry>> loadEntries() async {
    final prefs = getIt<SharedPreferences>();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <DealHistoryEntry>[];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const <DealHistoryEntry>[];
      }

      final entries = decoded
          .whereType<Map>()
          .map(
            (item) =>
                DealHistoryEntry.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(growable: false);

      entries.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return entries;
    } catch (_) {
      return const <DealHistoryEntry>[];
    }
  }

  Future<void> upsertEntry(DealHistoryEntry entry) async {
    final prefs = getIt<SharedPreferences>();
    final current = await loadEntries();

    final byKey = <String, DealHistoryEntry>{
      for (final item in current) item.identityKey: item,
    };

    final existing = byKey[entry.identityKey];
    byKey[entry.identityKey] = existing == null ? entry : existing.merge(entry);

    final sorted = byKey.values.toList(growable: false)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    final encoded = jsonEncode(
      sorted.map((item) => item.toJson()).toList(growable: false),
    );
    await prefs.setString(_storageKey, encoded);
  }
}

class DealHistoryEntry {
  final String dealType;
  final int dealId;
  final int? jobId;
  final String status;
  final String? currentUserRole;
  final int? rating;
  final String reviewComment;
  final DateTime updatedAt;

  const DealHistoryEntry({
    required this.dealType,
    required this.dealId,
    required this.jobId,
    required this.status,
    required this.currentUserRole,
    required this.rating,
    required this.reviewComment,
    required this.updatedAt,
  });

  String get identityKey => '$dealType:$dealId';

  DealHistoryEntry merge(DealHistoryEntry incoming) {
    return DealHistoryEntry(
      dealType: incoming.dealType,
      dealId: incoming.dealId,
      jobId: incoming.jobId ?? jobId,
      status: incoming.status,
      currentUserRole: incoming.currentUserRole ?? currentUserRole,
      rating: incoming.rating ?? rating,
      reviewComment: incoming.reviewComment.isEmpty
          ? reviewComment
          : incoming.reviewComment,
      updatedAt: incoming.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'dealType': dealType,
      'dealId': dealId,
      'jobId': jobId,
      'status': status,
      'currentUserRole': currentUserRole,
      'rating': rating,
      'reviewComment': reviewComment,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory DealHistoryEntry.fromJson(Map<String, dynamic> json) {
    return DealHistoryEntry(
      dealType: (json['dealType'] ?? 'job').toString(),
      dealId: int.tryParse((json['dealId'] ?? '').toString()) ?? 0,
      jobId: int.tryParse((json['jobId'] ?? '').toString()),
      status: (json['status'] ?? '').toString(),
      currentUserRole: (json['currentUserRole'] ?? '').toString().trim().isEmpty
          ? null
          : (json['currentUserRole']).toString(),
      rating: int.tryParse((json['rating'] ?? '').toString()),
      reviewComment: (json['reviewComment'] ?? '').toString(),
      updatedAt:
          DateTime.tryParse((json['updatedAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}
