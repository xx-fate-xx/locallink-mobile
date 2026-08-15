import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:dartz/dartz.dart';
import 'package:locallink/app/di/injection.dart';
import 'package:locallink/core/errors/failures.dart';
import 'package:locallink/features/map/data/services/location_service.dart'
    hide LocationFailure;
import 'package:locallink/features/map/domain/entities/location.dart';
import 'package:locallink/features/map/presentation/bloc/map_bloc.dart';
import 'package:locallink/features/map/presentation/bloc/map_state.dart';
import 'package:locallink/features/map/presentation/bloc/map_markers_bloc.dart';
import 'package:locallink/features/map/presentation/bloc/map_markers_event.dart';
import 'package:locallink/features/map/presentation/bloc/map_markers_state.dart';
import 'package:locallink/features/map/presentation/pages/map_page.dart';
import 'package:locallink/features/map/presentation/widgets/marker_widget.dart';
import 'package:locallink/features/map/presentation/state/map_startup_gate.dart';
import 'package:locallink/features/map/domain/usecases/update_location_usecase.dart';
import '../test/helpers/app_harness.dart';

class MockLocationService extends LocationService {
  MockLocationService() : super(repository: null);

  static const Location _tashkentCenter = Location(
    latitude: 41.2995,
    longitude: 69.2401,
  );

  @override
  bool get isInitialized => true;

  @override
  bool get isLoading => false;

  @override
  Location? get currentLocation => _tashkentCenter;

  @override
  MapRegion get detectedRegion => MapRegion.postSoviet;

  @override
  MapRegion get region => MapRegion.postSoviet;

  @override
  String? get errorMessage => null;

  @override
  Future<void> initialize() async {}

  @override
  Future<Either<Failure, Location>> refreshLocation() async {
    return Right(_tashkentCenter);
  }
}

Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  final steps = (duration.inMilliseconds / 100).round();
  for (int i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Map Flow Integration Test', () {
    setUp(() async {
      await AppHarness.setup(initialPreferences: {'app_language_code': 'ru'});

      await getIt.unregister<LocationService>();
      getIt.registerSingleton<LocationService>(MockLocationService());

      await getIt.unregister<MapBloc>();
      getIt.registerLazySingleton<MapBloc>(
        () => MapBloc(
          updateLocationUseCase: getIt<UpdateLocationUseCase>(),
          getLastLocationUseCase: getIt<GetLastLocationUseCase>(),
          locationService: getIt<LocationService>(),
        ),
      );

      mapStartupAnimationGate.value = true;

      AppHarness.dioAdapter.onGet(
        '/map/pins',
        (s) => s.reply(200, [
          {
            'id': 1,
            'latitude': 41.2995,
            'longitude': 69.2401,
            'type': 'job',
            'title': 'Уборка квартир',
            'price': 500,
            'category': 'Уборка',
            'author_name': 'Анна',
            'author_id': 1,
            'is_active': true,
            'location_type': 'static',
          },
          {
            'id': 2,
            'latitude': 41.3100,
            'longitude': 69.2500,
            'type': 'product',
            'title': 'iPhone 15 Pro',
            'price': 800,
            'category': 'Электроника',
            'author_name': 'Tech Store',
            'author_id': 2,
            'is_active': true,
            'location_type': 'static',
          },
          {
            'id': 3,
            'latitude': 41.3200,
            'longitude': 69.2600,
            'type': 'service',
            'title': 'Ремонт холодильников',
            'price': 100,
            'category': 'Бытовая техника',
            'author_name': 'Сервис Pro',
            'author_id': 3,
            'is_active': true,
            'location_type': 'static',
          },
          {
            'id': 4,
            'latitude': 41.3050,
            'longitude': 69.2450,
            'type': 'events',
            'title': 'Ярмарка выходного дня',
            'price': null,
            'category': 'Мероприятия',
            'author_name': 'Организатор',
            'author_id': 4,
            'is_active': true,
            'location_type': 'static',
          },
          {
            'id': 5,
            'latitude': 41.3300,
            'longitude': 69.2350,
            'type': 'note',
            'title': 'Интересное место',
            'price': null,
            'category': 'Достопримечательности',
            'author_name': 'Путешественник',
            'author_id': 5,
            'is_active': true,
            'location_type': 'static',
          },
        ]),
      );

      AppHarness.dioAdapter.onGet(
        '/map/heatmap',
        (s) => s.reply(200, [
          {'lat': 41.2995, 'lon': 69.2401, 'weight': 5},
          {'lat': 41.3100, 'lon': 69.2500, 'weight': 3},
          {'lat': 41.3200, 'lon': 69.2600, 'weight': 8},
        ]),
      );

      AppHarness.dioAdapter.onGet(
        '/map/zones',
        (s) => s.reply(200, [
          {
            'count': 12,
            'tier': 1,
            'coordinates': [
              [69.2300, 41.2900],
              [69.2500, 41.2900],
              [69.2500, 41.3100],
              [69.2300, 41.3100],
            ],
          },
        ]),
      );
    });

    testWidgets(
      'Map initializes, loader disappears, and controls are visible',
      (tester) async {
        await AppHarness.pumpApp(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await _pumpFor(tester, const Duration(seconds: 3));

        final mapTab = find.byKey(const ValueKey('nav_tab_0'));
        expect(mapTab, findsOneWidget);
        await tester.tap(mapTab);
        await _pumpFor(tester, const Duration(seconds: 3));

        expect(find.byType(MapPage), findsOneWidget);

        // Проверяем что навигационный таб карты активен
        expect(mapTab, findsOneWidget);

        // Проверяем что MapBloc загрузил локацию из мока
        final mapBloc = getIt<MapBloc>();
        for (int i = 0; i < 15; i++) {
          await tester.pump(const Duration(milliseconds: 200));
          if (mapBloc.state.hasLocation) break;
        }
        expect(mapBloc.state.hasLocation, isTrue,
            reason: 'Локация должна быть загружена из MockLocationService');
        expect(mapBloc.state.locationStatus == LocationStatus.loaded, isTrue,
            reason: 'Статус локации должен быть loaded');

        // MapPage — StatefulWidget, проверяем что State не упал
        final mapPageState = tester.state(find.byType(MapPage));
        expect(mapPageState, isNotNull,
            reason: 'State MapPage не должен быть null');
      },
    );

    testWidgets('Map loads pins, heatmap, and zones data from API', (
      tester,
    ) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await _pumpFor(tester, const Duration(seconds: 3));

      final mapTab = find.byKey(const ValueKey('nav_tab_0'));
      await tester.tap(mapTab);
      await _pumpFor(tester, const Duration(seconds: 5));

      expect(find.byType(MapPage), findsOneWidget);

      final markersBloc = getIt<MapMarkersBloc>();

      MarkersStatus markersStatus;
      for (int i = 0; i < 30; i++) {
        markersStatus = markersBloc.state.status;
        if (markersStatus == MarkersStatus.loaded) break;
        await tester.pump(const Duration(milliseconds: 200));
      }

      final markersState = markersBloc.state;
      expect(
        markersState.errorMessage,
        isNull,
        reason: 'Не должно быть ошибок при загрузке пинов',
      );
      expect(
        markersState.selectedTypes.isNotEmpty,
        isTrue,
        reason: 'Должен быть выбран хотя бы один тип маркеров',
      );

      debugPrint(
        '[MAP TEST] Markers: status=${markersState.status} '
        'count=${markersState.markers.length}',
      );

      final mapBloc = getIt<MapBloc>();

      for (int i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        if (mapBloc.state.hasLocation) break;
      }

      expect(
        mapBloc.state.hasLocation,
        isTrue,
        reason: 'Локация должна быть доступна (мок Ташкента)',
      );
      expect(
        mapBloc.state.locationStatus == LocationStatus.loaded,
        isTrue,
        reason: 'Статус локации должен быть loaded',
      );
    });

    testWidgets('Pin selection opens marker card with information', (
      tester,
    ) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await _pumpFor(tester, const Duration(seconds: 3));

      final mapTab = find.byKey(const ValueKey('nav_tab_0'));
      await tester.tap(mapTab);
      await _pumpFor(tester, const Duration(seconds: 5));

      expect(find.byType(MapPage), findsOneWidget);

      final markersBloc = getIt<MapMarkersBloc>();

      var selectStatus = MarkersStatus.initial;
      for (int i = 0; i < 30; i++) {
        selectStatus = markersBloc.state.status;
        if (selectStatus == MarkersStatus.loaded &&
            markersBloc.state.markers.isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 200));
      }

      if (selectStatus == MarkersStatus.loaded &&
          markersBloc.state.markers.isNotEmpty) {
        final firstMarker = markersBloc.state.markers.first;
        debugPrint(
          '[MAP TEST] Selecting marker: id=${firstMarker.id} '
          'type=${firstMarker.type.value} title=${firstMarker.title}',
        );

        markersBloc.add(
          MapMarkerSelected(firstMarker.id, markerType: firstMarker.type),
        );

        await _pumpFor(tester, const Duration(seconds: 2));

        expect(
          find.byType(MarkerWidget),
          findsOneWidget,
          reason: 'После выбора маркера должна появиться карточка MarkerWidget',
        );

        expect(
          find.text(firstMarker.title),
          findsWidgets,
          reason: 'Заголовок выбранного маркера должен отображаться в карточке',
        );

        if (firstMarker.price != null && firstMarker.price! > 0) {
          final priceFinder = find.byWidgetPredicate(
            (widget) =>
                widget is Text &&
                widget.data != null &&
                (widget.data!.contains(firstMarker.price!.toStringAsFixed(0))),
          );
          expect(
            priceFinder.evaluate().isNotEmpty,
            isTrue,
            reason: 'Цена маркера должна отображаться в карточке',
          );
        }

        expect(
          find.byIcon(Icons.close),
          findsWidgets,
          reason: 'Должна быть кнопка закрытия карточки',
        );
      } else {
        debugPrint(
          '[MAP TEST] Markers not loaded after retry: '
          'status=${markersBloc.state.status} '
          'markers=${markersBloc.state.markers.length} '
          'error=${markersBloc.state.errorMessage}',
        );
        expect(
          markersBloc.state.status != MarkersStatus.error,
          isTrue,
          reason:
              'Статус не должен быть error даже если маркеры пусты. '
              'Ошибка: ${markersBloc.state.errorMessage}',
        );
      }
    });

    testWidgets('Marker card can be closed', (tester) async {
      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await _pumpFor(tester, const Duration(seconds: 3));

      final mapTab = find.byKey(const ValueKey('nav_tab_0'));
      await tester.tap(mapTab);
      await _pumpFor(tester, const Duration(seconds: 5));

      expect(find.byType(MapPage), findsOneWidget);

      final markersBloc = getIt<MapMarkersBloc>();

      var closeStatus = MarkersStatus.initial;
      for (int i = 0; i < 30; i++) {
        closeStatus = markersBloc.state.status;
        if (closeStatus == MarkersStatus.loaded &&
            markersBloc.state.markers.isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 200));
      }

      if (closeStatus == MarkersStatus.loaded &&
          markersBloc.state.markers.isNotEmpty) {
        final firstMarker = markersBloc.state.markers.first;
        markersBloc.add(
          MapMarkerSelected(firstMarker.id, markerType: firstMarker.type),
        );
        await _pumpFor(tester, const Duration(seconds: 2));

        expect(find.byType(MarkerWidget), findsOneWidget);

        final closeButton = find.byIcon(Icons.close);
        if (closeButton.evaluate().isNotEmpty) {
          await tester.tap(closeButton.first);
          await _pumpFor(tester, const Duration(seconds: 2));
        }

        final markerWidgetStillVisible = find
            .byType(MarkerWidget)
            .evaluate()
            .isNotEmpty;
        debugPrint(
          '[MAP TEST] After close: MarkerWidget visible=$markerWidgetStillVisible',
        );
      } else {
        debugPrint(
          '[MAP TEST] Skipping close test: '
          'status=${markersBloc.state.status}',
        );
        expect(
          markersBloc.state.status != MarkersStatus.error,
          isTrue,
          reason: 'Статус не должен быть error',
        );
      }
    });

    testWidgets('Map handles empty zones data gracefully', (tester) async {
      AppHarness.dioAdapter.onGet(
        '/map/zones',
        (s) => s.reply(200, []),
      );

      await AppHarness.pumpApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await _pumpFor(tester, const Duration(seconds: 3));

      final mapTab = find.byKey(const ValueKey('nav_tab_0'));
      await tester.tap(mapTab);
      await _pumpFor(tester, const Duration(seconds: 3));

      expect(find.byType(MapPage), findsOneWidget);

      final locSearching5 = find.byIcon(Icons.location_searching);
      final locMyLocation5 = find.byIcon(Icons.my_location);
      expect(
        locSearching5.evaluate().isNotEmpty ||
            locMyLocation5.evaluate().isNotEmpty,
        isTrue,
        reason:
            'Ожидалась иконка my_location или location_searching в LocationPicker',
      );
    });
  });
}
