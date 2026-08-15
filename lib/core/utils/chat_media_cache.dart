import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// A long-lived cache manager for chat media (images, audio, video).
///
/// Uses a 7-day stale period so files are served from disk even if the
/// dev server is unreachable between sessions.  The stalePeriod overrides
/// any `Cache-Control: no-cache` / `max-age=0` headers the server may send.
class ChatMediaCacheManager extends CacheManager {
  static const _key = 'chatMediaCache';

  ChatMediaCacheManager._()
      : super(
          Config(
            _key,
            stalePeriod: const Duration(days: 7),
            maxNrOfCacheObjects: 1000,
          ),
        );

  static final ChatMediaCacheManager _instance = ChatMediaCacheManager._();

  static ChatMediaCacheManager get instance => _instance;
}
