# party_games

Offline multiplayer party games (Flutter, Android first). 2–8 players, no internet.

## Setup
1. `flutter create --platforms=android,ios .` (generates android/ and ios/ around lib/)
2. `flutter pub get`
3. In `android/app/build.gradle` set `minSdkVersion 23`.
4. Add to `android/app/src/main/AndroidManifest.xml` (inside `<manifest>`):
```xml
<uses-permission android:name="android.permission.ACCESS_WIFI_STATE"/>
<uses-permission android:name="android.permission.CHANGE_WIFI_STATE"/>
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" android:maxSdkVersion="28"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.BLUETOOTH_ADVERTISE"/>
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
<uses-permission android:name="android.permission.BLUETOOTH_SCAN"/>
<uses-permission android:name="android.permission.NEARBY_WIFI_DEVICES" android:usesPermissionFlags="neverForLocation"/>
```
5. `flutter test` then run on 2+ physical Android devices (emulators can't do Nearby).

## Architecture
- `core/network`: `Transport` (interface) -> `NearbyTransport` (Android). `RoomSession` = host/client logic on top. Add iOS by implementing `Transport`.
- Host is source of truth: clients send to host, host validates and relays.
- Messages: `{type, from, payload, ts}` (see `message.dart` for per-type conventions). Keep each under ~32 KB.

## Add a game
1. Create `lib/games/<id>/<id>_game.dart` extending `Game`.
2. Add one line to `lib/games/registry.dart`.
