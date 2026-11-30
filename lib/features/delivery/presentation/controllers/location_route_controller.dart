import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/storage/web_storage.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../orders/domain/entities/order_entity.dart';

class RouteStop {
  const RouteStop({
    required this.order,
    required this.stopNumber,
    required this.distanceFromOriginKm,
    required this.legDistanceKm,
    required this.cumulativeDistanceKm,
  });

  final OrderEntity order;
  final int stopNumber;
  final double distanceFromOriginKm;
  final double legDistanceKm;
  final double cumulativeDistanceKm;
}

class DeliveryRoutePlan {
  const DeliveryRoutePlan({
    required this.stops,
    required this.ordersWithoutGps,
    required this.totalTravelKm,
    required this.originLat,
    required this.originLng,
    required this.originLabel,
  });

  final List<RouteStop> stops;
  final List<OrderEntity> ordersWithoutGps;
  final double totalTravelKm;
  final double? originLat;
  final double? originLng;
  final String originLabel;
}

class LocationRouteController extends GetxController {
  LocationRouteController({this.autoFetchGps = true});

  final bool autoFetchGps;

  final currentGpsLat = RxnDouble();
  final currentGpsLng = RxnDouble();
  final isLocating = false.obs;
  final locationError = RxnString();

  final customStartLat = RxnDouble();
  final customStartLng = RxnDouble();
  final customStartLabel = 'Current GPS Location'.obs;
  final useCustomStart = false.obs;

  bool get hasOrigin => activeOriginLat != null && activeOriginLng != null;

  double? get activeOriginLat => useCustomStart.value
      ? customStartLat.value
      : (currentGpsLat.value ?? customStartLat.value);

  double? get activeOriginLng => useCustomStart.value
      ? customStartLng.value
      : (currentGpsLng.value ?? customStartLng.value);

  String get activeOriginLabel {
    if (useCustomStart.value &&
        customStartLat.value != null &&
        customStartLng.value != null) {
      return customStartLabel.value;
    }
    if (currentGpsLat.value != null && currentGpsLng.value != null) {
      return 'Current GPS (${currentGpsLat.value!.toStringAsFixed(4)}, ${currentGpsLng.value!.toStringAsFixed(4)})';
    }
    if (customStartLat.value != null && customStartLng.value != null) {
      return customStartLabel.value;
    }
    return 'Location not set';
  }

  @override
  void onInit() {
    super.onInit();
    _loadSavedStartLocation();
    if (autoFetchGps) {
      fetchCurrentLocation();
    }
  }

  void _loadSavedStartLocation() {
    try {
      final raw = readLocalStorage(AppConstants.startLocationStorageKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final lat = (decoded['lat'] as num?)?.toDouble();
        final lng = (decoded['lng'] as num?)?.toDouble();
        final label = decoded['label']?.toString() ?? 'Custom Start';
        final useCustom = decoded['useCustom'] == true;
        if (lat != null && lng != null) {
          customStartLat.value = lat;
          customStartLng.value = lng;
          customStartLabel.value = label;
          useCustomStart.value = useCustom;
        }
      }
    } catch (e, st) {
      AppLogger.error('LocationRoute.loadSavedStart', e, st);
    }
  }

  void _persistStartLocation() {
    try {
      if (customStartLat.value == null || customStartLng.value == null) {
        clearLocalStorage(AppConstants.startLocationStorageKey);
        return;
      }
      writeLocalStorage(
        AppConstants.startLocationStorageKey,
        jsonEncode({
          'lat': customStartLat.value,
          'lng': customStartLng.value,
          'label': customStartLabel.value,
          'useCustom': useCustomStart.value,
        }),
      );
    } catch (e, st) {
      AppLogger.error('LocationRoute.persistStart', e, st);
    }
  }

  Future<void> fetchCurrentLocation() async {
    isLocating.value = true;
    locationError.value = null;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception(
          'Location permission denied. Allow browser/device GPS or set a custom starting location.',
        );
      }
      final pos = await Geolocator.getCurrentPosition();
      currentGpsLat.value = pos.latitude;
      currentGpsLng.value = pos.longitude;
      AppLogger.info(
        'LocationRoute',
        'Current GPS: ${pos.latitude}, ${pos.longitude}',
      );
    } catch (e, st) {
      AppLogger.error('LocationRoute.fetchCurrentLocation', e, st);
      locationError.value = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isLocating.value = false;
    }
  }

  void setCustomStartLocation({
    required double lat,
    required double lng,
    required String label,
  }) {
    customStartLat.value = lat;
    customStartLng.value = lng;
    customStartLabel.value = label.trim().isNotEmpty ? label.trim() : 'Start';
    useCustomStart.value = true;
    _persistStartLocation();
  }

  Future<void> switchToCurrentGps() async {
    useCustomStart.value = false;
    _persistStartLocation();
    await fetchCurrentLocation();
  }

  void setTestGpsLocation(double lat, double lng) {
    currentGpsLat.value = lat;
    currentGpsLng.value = lng;
  }

  double distanceKmBetween(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2) / 1000.0;
  }

  double? distanceFromOriginKm(OrderEntity order) {
    final oLat = activeOriginLat;
    final oLng = activeOriginLng;
    if (oLat == null ||
        oLng == null ||
        order.latitude == null ||
        order.longitude == null) {
      return null;
    }
    return distanceKmBetween(oLat, oLng, order.latitude!, order.longitude!);
  }

  /// Greedy nearest-neighbor route from the active starting location.
  DeliveryRoutePlan buildRoutePlan(List<OrderEntity> candidates) {
    final withGps = <OrderEntity>[];
    final withoutGps = <OrderEntity>[];

    for (final o in candidates) {
      if (o.latitude != null && o.longitude != null) {
        withGps.add(o);
      } else {
        withoutGps.add(o);
      }
    }

    final oLat = activeOriginLat;
    final oLng = activeOriginLng;
    if (oLat == null || oLng == null) {
      return DeliveryRoutePlan(
        stops: [
          for (var i = 0; i < withGps.length; i++)
            RouteStop(
              order: withGps[i],
              stopNumber: i + 1,
              distanceFromOriginKm: 0,
              legDistanceKm: 0,
              cumulativeDistanceKm: 0,
            ),
        ],
        ordersWithoutGps: withoutGps,
        totalTravelKm: 0,
        originLat: null,
        originLng: null,
        originLabel: activeOriginLabel,
      );
    }

    final remaining = List<OrderEntity>.from(withGps);
    final stops = <RouteStop>[];
    var curLat = oLat;
    var curLng = oLng;
    var cumulativeKm = 0.0;

    while (remaining.isNotEmpty) {
      var bestIdx = 0;
      var bestLegKm = distanceKmBetween(
        curLat,
        curLng,
        remaining[0].latitude!,
        remaining[0].longitude!,
      );
      for (var i = 1; i < remaining.length; i++) {
        final d = distanceKmBetween(
          curLat,
          curLng,
          remaining[i].latitude!,
          remaining[i].longitude!,
        );
        if (d < bestLegKm) {
          bestLegKm = d;
          bestIdx = i;
        }
      }
      final nextOrder = remaining.removeAt(bestIdx);
      cumulativeKm += bestLegKm;
      final fromOriginKm = distanceKmBetween(
        oLat,
        oLng,
        nextOrder.latitude!,
        nextOrder.longitude!,
      );
      stops.add(
        RouteStop(
          order: nextOrder,
          stopNumber: stops.length + 1,
          distanceFromOriginKm: fromOriginKm,
          legDistanceKm: bestLegKm,
          cumulativeDistanceKm: cumulativeKm,
        ),
      );
      curLat = nextOrder.latitude!;
      curLng = nextOrder.longitude!;
    }

    return DeliveryRoutePlan(
      stops: stops,
      ordersWithoutGps: withoutGps,
      totalTravelKm: cumulativeKm,
      originLat: oLat,
      originLng: oLng,
      originLabel: activeOriginLabel,
    );
  }

  Uri? buildFullRouteMapsUri(DeliveryRoutePlan plan) {
    if (plan.stops.isEmpty) return null;
    final originStr = plan.originLat != null && plan.originLng != null
        ? '${plan.originLat},${plan.originLng}'
        : null;
    final last = plan.stops.last.order;
    final destinationStr = '${last.latitude},${last.longitude}';
    final waypoints = plan.stops
        .take(plan.stops.length - 1)
        .take(9)
        .map((s) => '${s.order.latitude},${s.order.longitude}')
        .join('|');

    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      if (originStr != null) 'origin': originStr,
      'destination': destinationStr,
      if (waypoints.isNotEmpty) 'waypoints': waypoints,
      'travelmode': 'driving',
    });
  }
}
