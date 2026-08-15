import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/device_id_service.dart';
import '../../features/chat/data/services/guest_support_service.dart';
import '../settings/app_settings_service.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/network_info.dart';
import '../../features/auth/data/datasources/auth_remote_datasource.dart';
import '../../features/auth/data/datasources/auth_local_datasource.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/login_usecase.dart';
import '../../features/auth/domain/usecases/register_usecase.dart';
import '../../features/auth/domain/usecases/logout_usecase.dart';
import '../../features/auth/domain/usecases/get_current_user_usecase.dart';
import '../../features/auth/domain/usecases/social_login_usecase.dart';
import '../../features/auth/domain/usecases/get_sessions_usecase.dart';
import '../../features/auth/domain/usecases/revoke_session_usecase.dart';
import '../../features/auth/domain/usecases/get_linked_providers_usecase.dart';
import '../../features/auth/domain/usecases/link_provider_usecase.dart';
import '../../features/auth/domain/usecases/unlink_provider_usecase.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/sessions/sessions_bloc.dart';
import '../../features/chat/data/datasources/chat_local_datasource.dart';
import '../../features/chat/data/datasources/chat_remote_datasource.dart';
import '../../features/chat/data/repositories/chat_repository_impl.dart';
import '../../features/chat/domain/repositories/chat_repository.dart';
import '../../features/chat/domain/usecases/archive_conversation_usecase.dart';
import '../../features/chat/domain/usecases/unarchive_conversation_usecase.dart';
import '../../features/chat/domain/usecases/request_access_for_archived_conversation_usecase.dart';
import '../../features/chat/domain/usecases/create_conversation_usecase.dart';
import '../../features/chat/domain/usecases/get_support_conversation_usecase.dart';
import '../../features/chat/domain/usecases/get_archived_conversations_usecase.dart';
import '../../features/chat/domain/usecases/get_conversations_usecase.dart';
import '../../features/chat/domain/usecases/get_messages_usecase.dart';
import '../../features/chat/domain/usecases/mark_conversation_as_read_usecase.dart';
import '../../features/chat/domain/usecases/retry_pending_messages_usecase.dart';
import '../../features/chat/domain/usecases/send_message_usecase.dart';
import '../../features/chat/presentation/bloc/archived_conversations/archived_conversations_bloc.dart';
import '../../features/chat/presentation/bloc/chat/chat_bloc.dart';
import '../../features/chat/presentation/bloc/conversations/conversations_bloc.dart';
import '../../features/chat/presentation/services/chat_presence_service.dart';
import '../../features/chat/presentation/services/chat_realtime_service.dart';
import '../../features/map/data/services/location_service.dart';
import '../../features/map/data/services/map_preference_service.dart';
import '../../features/map/domain/repositories/map_repository.dart';
import '../../features/map/data/repositories/map_repository_impl.dart';
import '../../features/map/data/datasources/map_remote_datasource.dart';
import '../../features/map/data/datasources/map_local_datasource.dart';
import '../../features/map/data/datasources/map_hive_datasource.dart';
import '../../features/map/data/datasources/geocoder_datasource.dart';
import '../../features/map/data/datasources/google_geocoder_datasource.dart';
import '../../features/map/data/datasources/yandex_suggest_datasource.dart';
import '../../features/map/data/datasources/nominatim_geocoder_datasource.dart';
import '../../features/map/data/datasources/resilient_geocoder_datasource.dart';
import '../../features/map/data/datasources/caching_geocoder_datasource.dart';
import '../../features/map/domain/services/geocoder_service.dart';
import '../../features/map/domain/usecases/get_map_markers_usecase.dart';
import '../../features/map/domain/usecases/update_location_usecase.dart';
import '../../features/map/domain/usecases/add_marker_usecase.dart';
import '../../features/map/presentation/bloc/map_bloc.dart';
import '../../features/map/presentation/bloc/map_markers_bloc.dart';
import '../../features/market/data/datasources/market_local_datasource.dart';
import '../../features/market/data/datasources/market_remote_datasource.dart';
import '../../features/market/data/repositories/market_repository_impl.dart';
import '../../features/market/domain/repositories/market_repository.dart';
import '../../features/market/domain/usecases/get_categories_usecase.dart';
import '../../features/market/domain/usecases/get_market_categories_version_usecase.dart';
import '../../features/market/domain/usecases/get_market_category_tree_usecase.dart';
import '../../features/market/domain/usecases/get_market_category_children_usecase.dart';
import '../../features/market/domain/usecases/get_market_leaf_categories_usecase.dart';
import '../../features/market/domain/usecases/get_product_details_usecase.dart';
import '../../features/market/domain/usecases/get_products_usecase.dart';
import '../../features/market/domain/usecases/get_similar_products_usecase.dart';
import '../../features/market/domain/usecases/apply_for_product_usecase.dart';
import '../../features/market/domain/usecases/get_product_interactions_usecase.dart';
import '../../features/market/domain/usecases/reply_to_product_interaction_usecase.dart';
import '../../features/market/domain/usecases/confirm_product_interaction_usecase.dart';
import '../../features/market/domain/usecases/reject_product_interaction_usecase.dart';
import '../../features/market/domain/usecases/start_market_deal_usecase.dart';
import '../../features/market/domain/usecases/confirm_market_deal_completion_usecase.dart';
import '../../features/market/domain/usecases/cancel_market_deal_usecase.dart';
import '../../features/market/domain/usecases/open_market_deal_conflict_usecase.dart';
import '../../features/market/domain/usecases/create_market_deal_review_usecase.dart';
import '../../features/market/domain/usecases/get_market_deal_reviews_usecase.dart';
import '../../features/market/domain/usecases/propose_market_deal_quantity_usecase.dart';
import '../../features/market/domain/usecases/confirm_market_deal_quantity_proposal_usecase.dart';
import '../../features/market/domain/usecases/reject_market_deal_quantity_proposal_usecase.dart';
import '../../features/market/domain/usecases/post_listing_usecase.dart';
import '../../features/market/domain/usecases/search_products_usecase.dart';
import '../../features/market/presentation/bloc/market_post_bloc.dart';
import '../../features/market/presentation/bloc/product_details_bloc.dart';
import '../../features/market/presentation/bloc/products_list_bloc.dart';
import '../../features/jobs/data/datasources/jobs_remote_datasource.dart';
import '../../features/jobs/data/repositories/jobs_repository_impl.dart';
import '../../features/jobs/domain/repositories/jobs_repository.dart';
import '../../features/jobs/domain/usecases/apply_for_job_usecase.dart';
import '../../features/jobs/domain/usecases/get_job_categories_version_usecase.dart';
import '../../features/jobs/domain/usecases/get_job_category_tree_usecase.dart';
import '../../features/jobs/domain/usecases/get_job_category_children_usecase.dart';
import '../../features/jobs/domain/usecases/get_job_category_path_usecase.dart';
import '../../features/jobs/domain/usecases/get_job_leaf_categories_usecase.dart';
import '../../features/jobs/domain/usecases/get_job_details_usecase.dart';
import '../../features/jobs/domain/usecases/get_job_interactions_usecase.dart';
import '../../features/jobs/domain/usecases/get_jobs_usecase.dart';
import '../../features/jobs/domain/usecases/get_similar_jobs_usecase.dart';
import '../../features/jobs/domain/usecases/get_job_deal_usecase.dart';
import '../../features/jobs/domain/usecases/start_job_deal_usecase.dart';
import '../../features/jobs/domain/usecases/confirm_job_deal_completion_usecase.dart';
import '../../features/jobs/domain/usecases/cancel_job_deal_usecase.dart';
import '../../features/jobs/domain/usecases/open_job_deal_conflict_usecase.dart';
import '../../features/jobs/domain/usecases/get_job_deal_reviews_usecase.dart';
import '../../features/jobs/domain/usecases/create_job_deal_review_usecase.dart';
import '../../features/jobs/domain/usecases/post_job_usecase.dart';
import '../../features/jobs/domain/usecases/suggest_job_categories_usecase.dart';
import '../../features/jobs/domain/usecases/suggest_job_skills_usecase.dart';
import '../../features/jobs/domain/usecases/update_job_usecase.dart';
import '../../features/jobs/domain/usecases/search_jobs_usecase.dart';
import '../../features/jobs/domain/usecases/reply_to_interaction_usecase.dart';
import '../../features/jobs/domain/usecases/confirm_contractor_usecase.dart';
import '../../features/jobs/domain/usecases/reject_contractor_usecase.dart';
import '../../features/jobs/presentation/bloc/job_details/job_details_bloc.dart';
import '../../features/jobs/presentation/bloc/job_post/job_post_bloc.dart';
import '../../features/jobs/presentation/bloc/jobs_list/jobs_list_bloc.dart';
import '../../features/services/data/datasources/services_local_datasource.dart';
import '../../features/services/data/datasources/services_remote_datasource.dart';
import '../../features/services/data/repositories/services_repository_impl.dart';
import '../../features/services/domain/repositories/services_repository.dart';
import '../../features/services/domain/usecases/get_service_categories_usecase.dart';
import '../../features/services/domain/usecases/get_service_categories_version_usecase.dart';
import '../../features/services/domain/usecases/get_service_category_tree_usecase.dart';
import '../../features/services/domain/usecases/get_service_category_children_usecase.dart';
import '../../features/services/domain/usecases/get_service_leaf_categories_usecase.dart';
import '../../features/services/domain/usecases/get_service_details_usecase.dart';
import '../../features/services/domain/usecases/get_services_usecase.dart';
import '../../features/services/domain/usecases/get_similar_services_usecase.dart';
import '../../features/services/domain/usecases/apply_for_service_usecase.dart';
import '../../features/services/domain/usecases/get_service_interactions_usecase.dart';
import '../../features/services/domain/usecases/reply_to_service_interaction_usecase.dart';
import '../../features/services/domain/usecases/accept_service_interaction_usecase.dart';
import '../../features/services/domain/usecases/decline_service_interaction_usecase.dart';
import '../../features/services/domain/usecases/start_service_deal_usecase.dart';
import '../../features/services/domain/usecases/confirm_service_deal_completion_usecase.dart';
import '../../features/services/domain/usecases/cancel_service_deal_usecase.dart';
import '../../features/services/domain/usecases/open_service_deal_conflict_usecase.dart';
import '../../features/services/domain/usecases/create_service_deal_review_usecase.dart';
import '../../features/services/domain/usecases/get_service_deal_reviews_usecase.dart';
import '../../features/services/domain/usecases/post_service_usecase.dart';
import '../../features/services/domain/usecases/update_service_usecase.dart';
import '../../features/services/domain/usecases/search_services_usecase.dart';
import '../../features/services/presentation/bloc/service_details_bloc.dart';
import '../../features/services/presentation/bloc/service_post_bloc.dart';
import '../../features/services/presentation/bloc/services_list_bloc.dart';
import '../../features/notifications/data/datasources/notifications_local_datasource.dart';
import '../../features/notifications/data/datasources/notifications_remote_datasource.dart';
import '../../features/notifications/data/repositories/notifications_repository_impl.dart';
import '../../features/notifications/data/services/fcm_service.dart';
import '../../features/notifications/domain/usecases/mark_all_notifications_read_usecase.dart';
import '../../features/notifications/domain/usecases/get_notifications_usecase.dart';
import '../../features/notifications/domain/usecases/mark_notification_as_read_usecase.dart';
import '../../features/notifications/domain/usecases/subscribe_to_notifications_usecase.dart';
import '../../shared/services/ai_image_analysis_service.dart';
import '../../shared/bloc/ai_generator_cubit.dart';
import '../../shared/services/live_listing_manager.dart';
import '../../shared/services/listing_lifecycle_api.dart';
import '../../shared/services/picker_hierarchy_cache_service.dart';
import '../../features/currency/domain/repositories/currency_repository.dart';
import '../../features/currency/data/repositories/currency_repository_impl.dart';
import '../../features/currency/presentation/bloc/currency_bloc.dart';
import '../../features/currency/presentation/cubit/currency_cubit.dart';


final getIt = GetIt.instance;

/// Инициализация Dependency Injection
///
/// Вызывается в main() перед запуском приложения
@InjectableInit()
Future<void> configureDependencies() async {
  // ═══════════════════════════════════════════════════════════════
  //                     EXTERNAL DEPENDENCIES
  // ═══════════════════════════════════════════════════════════════

  // SharedPreferences (для локального хранилища)
  final sharedPreferences = await SharedPreferences.getInstance();
  getIt.registerLazySingleton<SharedPreferences>(() => sharedPreferences);
  getIt.registerLazySingleton<PickerHierarchyCacheService>(
    () => PickerHierarchyCacheService(getIt<SharedPreferences>()),
  );

  // Connectivity (для проверки интернета)
  getIt.registerLazySingleton<Connectivity>(() => Connectivity());

  // ═══════════════════════════════════════════════════════════════
  //                         CORE MODULES
  // ═══════════════════════════════════════════════════════════════

  // DioClient (HTTP client)
  getIt.registerLazySingleton<DioClient>(() => DioClient());

  // App settings (theme/language)
  getIt.registerSingleton<AppSettingsService>(
    AppSettingsService(
      prefs: getIt<SharedPreferences>(),
      dioClient: getIt<DioClient>(),
    ),
  );

  // Currency modules
  getIt.registerLazySingleton<CurrencyRepository>(
    () => CurrencyRepositoryImpl(
      getIt<DioClient>(),
      getIt<SharedPreferences>(),
    ),
  );
  getIt.registerLazySingleton<CurrencyBloc>(
    () => CurrencyBloc(
      getIt<CurrencyRepository>(),
      getIt<AuthBloc>(),
    ),
  );
  getIt.registerFactory<CurrencyCubit>(
    () => CurrencyCubit(
      getIt<DioClient>(),
      getIt<AuthBloc>(),
      getIt<CurrencyBloc>(),
    ),
  );

  // NetworkInfo (проверка интернета)
  getIt.registerLazySingleton<NetworkInfo>(
    () => NetworkInfo(getIt<Connectivity>()),
  );

  // AI Image Analysis Service
  getIt.registerLazySingleton<AiImageAnalysisService>(
    () => BackendAiImageAnalysisService(getIt<DioClient>()),
  );

  // AI Generator Cubit
  getIt.registerFactory<AiGeneratorCubit>(
    () => AiGeneratorCubit(getIt<AiImageAnalysisService>()),
  );

  // Live listing GPS push manager
  getIt.registerLazySingleton<LiveListingManager>(
    () => LiveListingManager(dioClient: getIt<DioClient>()),
  );

  getIt.registerLazySingleton<ListingLifecycleApi>(
    () => ListingLifecycleApi(dioClient: getIt<DioClient>()),
  );

  // Auth local datasource
  getIt.registerLazySingleton<AuthLocalDataSource>(
    () => AuthLocalDataSource(getIt<SharedPreferences>()),
  );

  // Auth remote datasource (now uses Dio directly)
  getIt.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSource(getIt<DioClient>()),
  );

  // Auth repository implementation
  getIt.registerLazySingleton<AuthRepositoryImpl>(
    () => AuthRepositoryImpl(
      remote: getIt<AuthRemoteDataSource>(),
      local: getIt<AuthLocalDataSource>(),
      dioClient: getIt<DioClient>(),
    ),
  );

  // Auth repository abstract interface (для UseCase-ов)
  getIt.registerLazySingleton<AuthRepository>(
    () => getIt<AuthRepositoryImpl>(),
  );

  // Auth UseCases
  getIt.registerLazySingleton<LoginUseCase>(
    () => LoginUseCase(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<RegisterUseCase>(
    () => RegisterUseCase(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<LogoutUseCase>(
    () => LogoutUseCase(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<GetCurrentUserUseCase>(
    () => GetCurrentUserUseCase(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<SocialLoginUseCase>(
    () => SocialLoginUseCase(getIt<AuthRepository>()),
  );

  // Social linking — must be registered before AuthBloc (which depends on LinkProviderUseCase).
  getIt.registerLazySingleton<GetLinkedProvidersUseCase>(
    () => GetLinkedProvidersUseCase(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<LinkProviderUseCase>(
    () => LinkProviderUseCase(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<UnlinkProviderUseCase>(
    () => UnlinkProviderUseCase(getIt<AuthRepository>()),
  );

  // Auth BLoC (глобальный, для всего приложения)
  getIt.registerSingleton<AuthBloc>(
    AuthBloc(
      repository: getIt<AuthRepositoryImpl>(),
      loginUseCase: getIt<LoginUseCase>(),
      registerUseCase: getIt<RegisterUseCase>(),
      logoutUseCase: getIt<LogoutUseCase>(),
      getCurrentUserUseCase: getIt<GetCurrentUserUseCase>(),
      socialLoginUseCase: getIt<SocialLoginUseCase>(),
      linkProviderUseCase: getIt<LinkProviderUseCase>(),
    ),
  );

  // Wire up JWT refresh interceptor now that all deps are available
  getIt<DioClient>().setupRefreshInterceptor(
    local: getIt<AuthLocalDataSource>(),
    remote: getIt<AuthRemoteDataSource>(),
    onTokensRefreshed: (accessToken) {
      getIt<DioClient>().setAuthToken(accessToken);
    },
    onLogout: () {
      getIt<DioClient>().removeAuthToken();
      // Clear stale per-conversation newest-message cursors so the next login
      // doesn't incorrectly reject fresh messages as "regressive".
      ChatBloc.clearGlobalState();
      // Use SetUnauthenticatedEvent instead of LogoutRequested to avoid
      // triggering an additional API logout call (tokens are already invalidated).
      getIt<AuthBloc>().add(SetUnauthenticatedEvent());
    },
  );

  // Sessions
  getIt.registerLazySingleton<GetSessionsUseCase>(
    () => GetSessionsUseCase(getIt<AuthRepository>()),
  );
  getIt.registerLazySingleton<RevokeSessionUseCase>(
    () => RevokeSessionUseCase(getIt<AuthRepository>()),
  );
  getIt.registerFactory<SessionsBloc>(
    () => SessionsBloc(
      getSessions: getIt<GetSessionsUseCase>(),
      revokeSession: getIt<RevokeSessionUseCase>(),
      repo: getIt<AuthRepository>(),
    ),
  );

  // ═══════════════════════════════════════════════════════════════
  //                       MAP FEATURE
  // ═══════════════════════════════════════════════════════════════

  // Map Repository (если не зарегистрирован)
  if (!getIt.isRegistered<MapRepository>()) {
    // Keep map hive initialization lazy to avoid startup jank/ANR.
    final mapHive = MapHiveDataSource();
    getIt.registerLazySingleton<MapHiveDataSource>(() => mapHive);

    // Remote and local datasources
    getIt.registerLazySingleton<MapRemoteDataSource>(
      () => MapRemoteDataSource(getIt<DioClient>(), getIt<MapHiveDataSource>()),
    );
    getIt.registerLazySingleton<MapLocalDataSource>(
      () => MapLocalDataSource(getIt<SharedPreferences>()),
    );

    // Repository implementation with required named parameters
    getIt.registerLazySingleton<MapRepository>(
      () => MapRepositoryImpl(
        remoteDataSource: getIt<MapRemoteDataSource>(),
        localDataSource: getIt<MapLocalDataSource>(),
        networkInfo: getIt<NetworkInfo>(),
      ),
    );
  }

  // UseCases for Map feature
  getIt.registerLazySingleton<GetMapMarkersUseCase>(
    () => GetMapMarkersUseCase(getIt<MapRepository>()),
  );
  getIt.registerLazySingleton<UpdateLocationUseCase>(
    () => UpdateLocationUseCase(getIt<MapRepository>()),
  );
  getIt.registerLazySingleton<AddMarkerUseCase>(
    () => AddMarkerUseCase(getIt<MapRepository>()),
  );
  getIt.registerLazySingleton<GetLastLocationUseCase>(
    () => GetLastLocationUseCase(getIt<MapRepository>()),
  );

  // Geocoder datasource: Yandex Suggest (primary) + Google Autocomplete (fallback)
  // wrapped in a session-scoped caching layer.
  // CachingGeocoderDatasource deduplicates repeated suggest/resolve calls
  // (backspace, retap, re-open) without extra API quota.
  getIt.registerLazySingleton<GeocoderDatasource>(
    () => CachingGeocoderDatasource(
      ResilientGeocoderDatasource(
        primary: YandexSuggestDatasource(),
        fallback: GoogleGeocoderDatasource(),
        tertiary: NominatimGeocoderDatasource(),
      ),
    ),
  );

  // GeocoderService: application-service слой, оркестрирует search + ranking + resolve.
  // BLoC знает только об этом сервисе — не о датасорсах и не о кешировании.
  getIt.registerLazySingleton<GeocoderService>(
    () => GeocoderService(getIt<GeocoderDatasource>()),
  );

  // Map-related BLoCs
  getIt.registerLazySingleton<MapBloc>(
    () => MapBloc(
      updateLocationUseCase: getIt<UpdateLocationUseCase>(),
      getLastLocationUseCase: getIt<GetLastLocationUseCase>(),
      locationService: getIt<LocationService>(),
    ),
  );

  getIt.registerLazySingleton<MapMarkersBloc>(
    () => MapMarkersBloc(
      getMapMarkersUseCase: getIt<GetMapMarkersUseCase>(),
      mapRepository: getIt<MapRepository>(),
      geocoderService: getIt<GeocoderService>(),
    ),
  );

  // LocationService - глобальный сервис геолокации
  // Регистрируем как Singleton чтобы состояние сохранялось
  getIt.registerSingleton<LocationService>(
    LocationService(repository: getIt<MapRepository>()),
  );

  // MapPreferenceService - сервис для управления предпочтением карты
  getIt.registerSingleton<MapPreferenceService>(
    MapPreferenceService(localDataSource: getIt<MapLocalDataSource>()),
  );

  // RegionService - для обратной совместимости с MapContainer
  getIt.registerLazySingleton<RegionService>(
    () => RegionService(locationService: getIt<LocationService>()),
  );

  // ═══════════════════════════════════════════════════════════════
  //                    AUTO-GENERATED REGISTRATION
  // ═══════════════════════════════════════════════════════════════

  // После создания фич, здесь будет вызов auto-generated функции:
  // getIt.init();

  // Пока что регистрация вручную (позже заменится на @injectable аннотации)

  // ═══════════════════════════════════════════════════════════════
  //                      MARKET FEATURE
  // ═══════════════════════════════════════════════════════════════

  getIt.registerLazySingleton<MarketLocalDataSource>(
    () => MarketLocalDataSource(),
  );

  getIt.registerLazySingleton<MarketRemoteDataSource>(
    () => MarketRemoteDataSource(getIt<DioClient>()),
  );

  getIt.registerLazySingleton<MarketRepository>(
    () => MarketRepositoryImpl(
      remote: getIt<MarketRemoteDataSource>(),
      local: getIt<MarketLocalDataSource>(),
      networkInfo: getIt<NetworkInfo>(),
    ),
  );

  getIt.registerLazySingleton<GetCategoriesUseCase>(
    () => GetCategoriesUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<GetMarketCategoryTreeUseCase>(
    () => GetMarketCategoryTreeUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<GetMarketCategoriesVersionUseCase>(
    () => GetMarketCategoriesVersionUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<GetMarketCategoryChildrenUseCase>(
    () => GetMarketCategoryChildrenUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<GetMarketLeafCategoriesUseCase>(
    () => GetMarketLeafCategoriesUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<GetProductsUseCase>(
    () => GetProductsUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<SearchProductsUseCase>(
    () => SearchProductsUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<GetProductDetailsUseCase>(
    () => GetProductDetailsUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<PostListingUseCase>(
    () => PostListingUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<GetSimilarProductsUseCase>(
    () => GetSimilarProductsUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<ApplyForProductUseCase>(
    () => ApplyForProductUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<GetProductInteractionsUseCase>(
    () => GetProductInteractionsUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<ReplyToProductInteractionUseCase>(
    () => ReplyToProductInteractionUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<ConfirmProductInteractionUseCase>(
    () => ConfirmProductInteractionUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<RejectProductInteractionUseCase>(
    () => RejectProductInteractionUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<StartMarketDealUseCase>(
    () => StartMarketDealUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<ConfirmMarketDealCompletionUseCase>(
    () => ConfirmMarketDealCompletionUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<CancelMarketDealUseCase>(
    () => CancelMarketDealUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<OpenMarketDealConflictUseCase>(
    () => OpenMarketDealConflictUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<CreateMarketDealReviewUseCase>(
    () => CreateMarketDealReviewUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<GetMarketDealReviewsUseCase>(
    () => GetMarketDealReviewsUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<ProposeMarketDealQuantityUseCase>(
    () => ProposeMarketDealQuantityUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<ConfirmMarketDealQuantityProposalUseCase>(
    () => ConfirmMarketDealQuantityProposalUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<RejectMarketDealQuantityProposalUseCase>(
    () => RejectMarketDealQuantityProposalUseCase(getIt<MarketRepository>()),
  );

  getIt.registerLazySingleton<ProductsListBloc>(
    () => ProductsListBloc(
      getCategoriesUseCase: getIt<GetCategoriesUseCase>(),
      getProductsUseCase: getIt<GetProductsUseCase>(),
      searchProductsUseCase: getIt<SearchProductsUseCase>(),
    ),
  );

  getIt.registerFactory<ProductDetailsBloc>(
    () => ProductDetailsBloc(
      getProductDetailsUseCase: getIt<GetProductDetailsUseCase>(),
    ),
  );

  getIt.registerFactory<MarketPostBloc>(
    () => MarketPostBloc(postListingUseCase: getIt<PostListingUseCase>()),
  );

  // ═══════════════════════════════════════════════════════════════
  //                        JOBS FEATURE
  // ═══════════════════════════════════════════════════════════════

  getIt.registerLazySingleton<JobsRemoteDataSource>(
    () => JobsRemoteDataSource(getIt<DioClient>()),
  );

  getIt.registerLazySingleton<JobsRepository>(
    () => JobsRepositoryImpl(remote: getIt<JobsRemoteDataSource>()),
  );

  getIt.registerLazySingleton<GetJobsUseCase>(
    () => GetJobsUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<GetJobCategoryTreeUseCase>(
    () => GetJobCategoryTreeUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<GetJobCategoriesVersionUseCase>(
    () => GetJobCategoriesVersionUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<GetJobCategoryChildrenUseCase>(
    () => GetJobCategoryChildrenUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<GetJobCategoryPathUseCase>(
    () => GetJobCategoryPathUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<GetJobLeafCategoriesUseCase>(
    () => GetJobLeafCategoriesUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<GetJobDetailsUseCase>(
    () => GetJobDetailsUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<GetJobInteractionsUseCase>(
    () => GetJobInteractionsUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<PostJobUseCase>(
    () => PostJobUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<UpdateJobUseCase>(
    () => UpdateJobUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<SearchJobsUseCase>(
    () => SearchJobsUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<ApplyForJobUseCase>(
    () => ApplyForJobUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<ReplyToInteractionUseCase>(
    () => ReplyToInteractionUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<ConfirmContractorUseCase>(
    () => ConfirmContractorUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<RejectContractorUseCase>(
    () => RejectContractorUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<SuggestJobCategoriesUseCase>(
    () => SuggestJobCategoriesUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<SuggestJobSkillsUseCase>(
    () => SuggestJobSkillsUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<GetSimilarJobsUseCase>(
    () => GetSimilarJobsUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<GetJobDealUseCase>(
    () => GetJobDealUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<StartJobDealUseCase>(
    () => StartJobDealUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<ConfirmJobDealCompletionUseCase>(
    () => ConfirmJobDealCompletionUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<CancelJobDealUseCase>(
    () => CancelJobDealUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<OpenJobDealConflictUseCase>(
    () => OpenJobDealConflictUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<GetJobDealReviewsUseCase>(
    () => GetJobDealReviewsUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<CreateJobDealReviewUseCase>(
    () => CreateJobDealReviewUseCase(getIt<JobsRepository>()),
  );

  getIt.registerLazySingleton<JobsListBloc>(
    () => JobsListBloc(
      getJobsUseCase: getIt<GetJobsUseCase>(),
      searchJobsUseCase: getIt<SearchJobsUseCase>(),
    ),
  );

  getIt.registerFactory<JobDetailsBloc>(
    () => JobDetailsBloc(
      getJobDetailsUseCase: getIt<GetJobDetailsUseCase>(),
      applyForJobUseCase: getIt<ApplyForJobUseCase>(),
      getJobInteractionsUseCase: getIt<GetJobInteractionsUseCase>(),
      replyToInteractionUseCase: getIt<ReplyToInteractionUseCase>(),
      confirmContractorUseCase: getIt<ConfirmContractorUseCase>(),
      rejectContractorUseCase: getIt<RejectContractorUseCase>(),
    ),
  );

  getIt.registerFactory<JobPostBloc>(
    () => JobPostBloc(
      postJobUseCase: getIt<PostJobUseCase>(),
      updateJobUseCase: getIt<UpdateJobUseCase>(),
    ),
  );

  // ═══════════════════════════════════════════════════════════════
  //                      SERVICES FEATURE
  // ═══════════════════════════════════════════════════════════════

  getIt.registerLazySingleton<ServicesLocalDataSource>(
    () => ServicesLocalDataSource(),
  );

  getIt.registerLazySingleton<ServicesRemoteDataSource>(
    () => ServicesRemoteDataSource(getIt<DioClient>()),
  );

  getIt.registerLazySingleton<ServicesRepository>(
    () => ServicesRepositoryImpl(
      remote: getIt<ServicesRemoteDataSource>(),
      local: getIt<ServicesLocalDataSource>(),
      networkInfo: getIt<NetworkInfo>(),
    ),
  );

  getIt.registerLazySingleton<GetServiceCategoriesUseCase>(
    () => GetServiceCategoriesUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<GetServiceCategoryTreeUseCase>(
    () => GetServiceCategoryTreeUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<GetServiceCategoriesVersionUseCase>(
    () => GetServiceCategoriesVersionUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<GetServiceCategoryChildrenUseCase>(
    () => GetServiceCategoryChildrenUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<GetServiceLeafCategoriesUseCase>(
    () => GetServiceLeafCategoriesUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<GetServicesUseCase>(
    () => GetServicesUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<GetServiceDetailsUseCase>(
    () => GetServiceDetailsUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<PostServiceUseCase>(
    () => PostServiceUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<UpdateServiceUseCase>(
    () => UpdateServiceUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<SearchServicesUseCase>(
    () => SearchServicesUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<GetSimilarServicesUseCase>(
    () => GetSimilarServicesUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<ApplyForServiceUseCase>(
    () => ApplyForServiceUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<GetServiceInteractionsUseCase>(
    () => GetServiceInteractionsUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<ReplyToServiceInteractionUseCase>(
    () => ReplyToServiceInteractionUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<AcceptServiceInteractionUseCase>(
    () => AcceptServiceInteractionUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<DeclineServiceInteractionUseCase>(
    () => DeclineServiceInteractionUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<StartServiceDealUseCase>(
    () => StartServiceDealUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<ConfirmServiceDealCompletionUseCase>(
    () => ConfirmServiceDealCompletionUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<CancelServiceDealUseCase>(
    () => CancelServiceDealUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<OpenServiceDealConflictUseCase>(
    () => OpenServiceDealConflictUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<CreateServiceDealReviewUseCase>(
    () => CreateServiceDealReviewUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<GetServiceDealReviewsUseCase>(
    () => GetServiceDealReviewsUseCase(getIt<ServicesRepository>()),
  );

  getIt.registerLazySingleton<ServicesListBloc>(
    () => ServicesListBloc(
      getServiceCategoriesUseCase: getIt<GetServiceCategoriesUseCase>(),
      getServicesUseCase: getIt<GetServicesUseCase>(),
      searchServicesUseCase: getIt<SearchServicesUseCase>(),
    ),
  );

  getIt.registerFactory<ServiceDetailsBloc>(
    () => ServiceDetailsBloc(
      getServiceDetailsUseCase: getIt<GetServiceDetailsUseCase>(),
    ),
  );

  getIt.registerFactory<ServicePostBloc>(
    () => ServicePostBloc(
      postServiceUseCase: getIt<PostServiceUseCase>(),
      updateServiceUseCase: getIt<UpdateServiceUseCase>(),
    ),
  );

  // ═══════════════════════════════════════════════════════════════
  //                        CHAT FEATURE
  // ═══════════════════════════════════════════════════════════════

  getIt.registerLazySingleton<ChatLocalDataSource>(
    () => ChatLocalDataSourceImpl(),
  );

  getIt.registerLazySingleton<ChatRemoteDataSource>(
    () => ChatRemoteDataSourceImpl(getIt<DioClient>()),
  );

  getIt.registerLazySingleton<ChatRealtimeService>(
    () => ChatRealtimeService(getIt<DioClient>()),
  );

  getIt.registerLazySingleton<ChatPresenceService>(
    () => ChatPresenceService(getIt<DioClient>()),
  );

  getIt.registerLazySingleton<ChatRepository>(
    () => ChatRepositoryImpl(
      remote: getIt<ChatRemoteDataSource>(),
      local: getIt<ChatLocalDataSource>(),
    ),
  );

  getIt.registerLazySingleton<CreateConversationUseCase>(
    () => CreateConversationUseCase(getIt<ChatRepository>()),
  );
  getIt.registerLazySingleton<GetSupportConversationUseCase>(
    () => GetSupportConversationUseCase(getIt<ChatRepository>()),
  );

  getIt.registerLazySingleton<DeviceIdService>(
    () => DeviceIdService(getIt<SharedPreferences>()),
  );
  getIt.registerLazySingleton<GuestSupportService>(
    () => GuestSupportService(
      getIt<DioClient>(),
      getIt<SharedPreferences>(),
      getIt<DeviceIdService>(),
    ),
  );

  getIt.registerLazySingleton<GetConversationsUseCase>(
    () => GetConversationsUseCase(getIt<ChatRepository>()),
  );

  getIt.registerLazySingleton<GetMessagesUseCase>(
    () => GetMessagesUseCase(getIt<ChatRepository>()),
  );

  getIt.registerLazySingleton<SendMessageUseCase>(
    () => SendMessageUseCase(getIt<ChatRepository>()),
  );

  getIt.registerLazySingleton<MarkConversationAsReadUseCase>(
    () => MarkConversationAsReadUseCase(getIt<ChatRepository>()),
  );

  getIt.registerLazySingleton<RetryPendingMessagesUseCase>(
    () => RetryPendingMessagesUseCase(getIt<ChatRepository>()),
  );

  getIt.registerLazySingleton<GetArchivedConversationsUseCase>(
    () => GetArchivedConversationsUseCase(getIt<ChatRepository>()),
  );

  getIt.registerLazySingleton<ArchiveConversationUseCase>(
    () => ArchiveConversationUseCase(getIt<ChatRepository>()),
  );

  getIt.registerLazySingleton<UnarchiveConversationUseCase>(
    () => UnarchiveConversationUseCase(getIt<ChatRepository>()),
  );

  getIt.registerLazySingleton<RequestAccessForArchivedConversationUseCase>(
    () => RequestAccessForArchivedConversationUseCase(getIt<ChatRepository>()),
  );

  getIt.registerFactory<ConversationsBloc>(
    () => ConversationsBloc(
      getConversationsUseCase: getIt<GetConversationsUseCase>(),
    ),
  );

  getIt.registerFactory<ArchivedConversationsBloc>(
    () => ArchivedConversationsBloc(
      getArchivedConversationsUseCase: getIt<GetArchivedConversationsUseCase>(),
    ),
  );

  getIt.registerFactory<ChatBloc>(
    () => ChatBloc(
      getMessagesUseCase: getIt<GetMessagesUseCase>(),
      sendMessageUseCase: getIt<SendMessageUseCase>(),
      markConversationAsReadUseCase: getIt<MarkConversationAsReadUseCase>(),
      retryPendingMessagesUseCase: getIt<RetryPendingMessagesUseCase>(),
    ),
  );

  // ═══════════════════════════════════════════════════════════════
  //                    NOTIFICATIONS FEATURE
  // ═══════════════════════════════════════════════════════════════

  getIt.registerLazySingleton<NotificationsLocalDataSource>(
    () => NotificationsLocalDataSourceImpl(getIt<SharedPreferences>()),
  );

  getIt.registerLazySingleton<NotificationsRemoteDataSource>(
    () => NotificationsRemoteDataSourceImpl(getIt<DioClient>()),
  );

  getIt.registerLazySingleton<NotificationsRepositoryImpl>(
    () => NotificationsRepositoryImpl(
      remote: getIt<NotificationsRemoteDataSource>(),
      local: getIt<NotificationsLocalDataSource>(),
    ),
  );

  getIt.registerLazySingleton<GetNotificationsUseCase>(
    () => GetNotificationsUseCase(getIt<NotificationsRepositoryImpl>()),
  );

  getIt.registerLazySingleton<MarkNotificationAsReadUseCase>(
    () => MarkNotificationAsReadUseCase(getIt<NotificationsRepositoryImpl>()),
  );

  getIt.registerLazySingleton<MarkAllNotificationsReadUseCase>(
    () => MarkAllNotificationsReadUseCase(getIt<NotificationsRepositoryImpl>()),
  );

  getIt.registerLazySingleton<RegisterDeviceTokenUseCase>(
    () => RegisterDeviceTokenUseCase(getIt<NotificationsRepositoryImpl>()),
  );

  getIt.registerLazySingleton<UnregisterDeviceTokenUseCase>(
    () => UnregisterDeviceTokenUseCase(getIt<NotificationsRepositoryImpl>()),
  );

  getIt.registerSingleton<FcmService>(
    FcmService(getIt<NotificationsRepositoryImpl>(), getIt<AppSettingsService>()),
  );
}

/// Сбросить все зависимости (для тестов)
Future<void> resetDependencies() async {
  await getIt.reset();
}
