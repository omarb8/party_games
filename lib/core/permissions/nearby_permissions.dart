import 'dart:io' show Platform;

import 'package:permission_handler/permission_handler.dart';

/// Textes affichés avant les autorisations système Android Nearby.
class PermissionTexts {
  static const title = 'نحتاج بعض الأذونات';
  static const location =
      'الموقع: يطلبه أندرويد للبحث عن الأجهزة القريبة. لا نقوم بتتبع موقعك ولا نرسله لأي جهة.';
  static const bluetooth =
      'البلوتوث: للعثور على أصدقائك في نفس المكان والاتصال بهم دون إنترنت.';
  static const wifi =
      'الأجهزة القريبة (واي فاي): لنقل الرسائل والإجابات بين الهواتف بسرعة.';
  static const locationServicesOff =
      'الرجاء تشغيل خدمة الموقع (GPS) ثم المحاولة مرة أخرى.';
}

class NearbyPermissions {
  /// Obligatoires. NEARBY_WIFI_DEVICES n'existe qu'à partir d'Android 13 :
  /// on le demande mais on ne bloque pas dessus (sinon Android 12 et moins
  /// restent bloqués sans message).
  static List<Permission> get _required => !Platform.isAndroid
      ? const []
      : [
          Permission.bluetoothScan,
          Permission.bluetoothAdvertise,
          Permission.bluetoothConnect,
          Permission.locationWhenInUse,
        ];

  static Future<bool> request() async {
    if (!Platform.isAndroid) return true;
    await Permission.nearbyWifiDevices.request(); // optionnel
    await _required.request();
    return (await missing()).isEmpty;
  }

  static Future<bool> granted() async => (await missing()).isEmpty;

  /// Noms des permissions obligatoires encore refusées (pour l'affichage).
  static Future<List<String>> missing() async {
    final out = <String>[];
    for (final p in _required) {
      final s = await p.status;
      if (!(s.isGranted || s.isLimited)) out.add(p.toString().split('.').last);
    }
    return out;
  }

  /// Le GPS doit être allumé pour la découverte sur Android 11 et moins.
  static Future<bool> locationServiceEnabled() async {
    if (!Platform.isAndroid) return true;
    return Permission.locationWhenInUse.serviceStatus.isEnabled;
  }
}
