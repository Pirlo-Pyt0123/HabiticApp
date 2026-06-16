import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationService extends ChangeNotifier {
  Position? currentPosition;
  bool isLoading = false;
  String? error;

  Future<bool> requestPermissions() async {
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    return perm == LocationPermission.always ||
        perm == LocationPermission.whileInUse;
  }

  Future<Position?> getCurrentPosition() async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      if (!await requestPermissions()) {
        error = 'Permiso de ubicación denegado';
        return null;
      }
      currentPosition = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      return currentPosition;
    } catch (e) {
      error = 'Error obteniendo ubicación: $e';
      debugPrint(error);
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Stream<Position> getPositionStream() => Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5, // metres between updates
        ),
      );
}
