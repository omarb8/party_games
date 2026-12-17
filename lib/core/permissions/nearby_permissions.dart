import 'package:nearby_connections/nearby_connections.dart';

/// Arabic explanations shown BEFORE the system dialogs.
class PermissionTexts {
  static const title = 'نحتاج بعض الأذونات';
  static const location =
      'الموقع: يطلبه أندرويد للبحث عن الأجهزة القريبة. لا نقوم بتتبع موقعك ولا نرسله لأي جهة.';
  static const bluetooth =
      'البلوتوث: للعثور على أصدقائك في نفس المكان والاتصال بهم دون إنترنت.';
  static const wifi =
      'الأجهزة القريبة (واي فاي): لنقل الرسائل والإجابات بين الهواتف بسرعة.';
  static const locationServicesOff = 'الرجاء تشغيل خدمة الموقع (GPS) ثم المحاولة مرة أخرى.';
}

class NearbyPermissions {
  /// Call after showing [PermissionTexts] in a dialog. Returns true if all granted.
  static Future<bool> request() async {
    final n = Nearby();
    final results = <bool>[
      await n.askLocationPermission(),
      await n.askBluetoothPermission(),
      await n.askNearbyWifiDevicesPermission(),
    ];
    if (results.contains(false)) return false;
    return n.enableLocationServices();
  }

  static Future<bool> granted() async {
    final n = Nearby();
    return await n.checkLocationPermission() &&
        await n.checkBluetoothPermission() &&
        await n.checkNearbyWifiDevicesPermission();
  }
}
