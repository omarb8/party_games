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
  static List<Permission> get _required {
    if (const bool.fromEnvironment('dart.library.io')) {
      return [
        Permission.bluetoothAdvertise,
        Permission.bluetoothConnect,
        Permission.bluetoothScan,
        Permission.nearbyWifiDevices,
        Permission.locationWhenInUse,
      ];
    }
    return const [];
  }

  static Future<bool> request() async {
    final statuses = await _required.request();
    return statuses.values
        .every((status) => status.isGranted || status.isLimited);
  }

  static Future<bool> granted() async {
    if (_required.isEmpty) return false;
    final statuses =
        await Future.wait(_required.map((permission) => permission.status));
    return statuses.every((status) => status.isGranted || status.isLimited);
  }
}
