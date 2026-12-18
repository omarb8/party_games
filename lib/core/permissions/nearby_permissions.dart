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

/// nearby_connections 4.3.0 déclenche les autorisations natives au démarrage
/// de la publicité/découverte. Cette classe centralise seulement l’explication
/// affichée à l’utilisateur avant l’appel natif.
class NearbyPermissions {
  static Future<bool> request() async => true;

  static Future<bool> granted() async => false;
}
