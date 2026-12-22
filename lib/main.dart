import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/models/player.dart';
import 'core/network/providers.dart';
import 'core/permissions/nearby_permissions.dart';

void main() {
  runApp(const PartyGamesApp());
}

class PartyGamesApp extends StatefulWidget {
  const PartyGamesApp({super.key});

  @override
  State<PartyGamesApp> createState() => _PartyGamesAppState();
}

class _PartyGamesAppState extends State<PartyGamesApp> {
  ThemeMode _themeMode = ThemeMode.system;

  // Chaque téléphone doit avoir un id UNIQUE, sinon l'hôte écrase son propre
  // joueur avec celui du client et la salle reste à 1 joueur.
  late final Player _me = () {
    final r = Random.secure();
    String hex() => r.nextInt(1 << 30).toRadixString(16);
    return Player(
      id: '${hex()}${hex()}',
      name: 'لاعب ${100 + r.nextInt(900)}',
      colorValue: 0xff6750a4,
    );
  }();

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        localPlayerProvider.overrideWithValue(_me),
      ],
      child: MaterialApp(
        title: 'ألعاب الجلسة',
        locale: const Locale('ar'),
        themeMode: _themeMode,
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: Colors.deepPurple,
          brightness: Brightness.light,
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
        home: LobbyPage(
          isDarkMode: _themeMode == ThemeMode.dark,
          onToggleTheme: _toggleTheme,
        ),
      ),
    );
  }
}

class LobbyPage extends ConsumerStatefulWidget {
  const LobbyPage(
      {required this.isDarkMode, required this.onToggleTheme, super.key});

  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  @override
  ConsumerState<LobbyPage> createState() => _LobbyPageState();
}

class _LobbyPageState extends ConsumerState<LobbyPage> {
  final _codeController = TextEditingController();
  bool _busy = false;
  String? _roomCode;
  String? _status;
  bool _isHost = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<bool> _ensureNearbyPermissions() async {
    if (await NearbyPermissions.granted()) return _checkGps();
    if (!mounted) return false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(PermissionTexts.title),
        content: const Text(
          '${PermissionTexts.location}\n\n${PermissionTexts.bluetooth}\n\n${PermissionTexts.wifi}',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('متابعة')),
        ],
      ),
    );
    if (accepted != true) return false;
    final ok = await NearbyPermissions.request();
    if (!ok) {
      final missing = await NearbyPermissions.missing();
      if (mounted) {
        setState(() => _status =
            'أذونات ناقصة: ${missing.join(', ')}. فعّلها من إعدادات التطبيق.');
      }
      return false;
    }
    return _checkGps();
  }

  Future<bool> _checkGps() async {
    if (await NearbyPermissions.locationServiceEnabled()) return true;
    if (mounted) setState(() => _status = PermissionTexts.locationServicesOff);
    return false;
  }

  Future<void> _createRoom() async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      if (!await _ensureNearbyPermissions()) return;
      final code = await ref.read(sessionProvider).createRoom();
      if (!mounted) return;
      setState(() {
        _roomCode = code;
        _isHost = true;
      });
    } catch (error) {
      if (mounted) setState(() => _status = 'تعذر إنشاء الجلسة: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinRoom() async {
    final code = _codeController.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(code)) {
      setState(() => _status = 'أدخل رمزًا من 4 أرقام.');
      return;
    }
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      if (!await _ensureNearbyPermissions()) return;
      await ref.read(sessionProvider).joinByCode(code);
      if (!mounted) return;
      setState(() {
        _roomCode = code;
        _isHost = false;
      });
    } catch (_) {
      if (mounted)
        setState(() => _status =
            'لم يتم العثور على هذه الجلسة. تأكد من الرمز وقرب الأجهزة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leaveRoom() async {
    await ref.read(sessionProvider).leave();
    if (!mounted) return;
    setState(() {
      _roomCode = null;
      _isHost = false;
      _status = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: _roomCode == null
            ? null
            : IconButton(
                onPressed: _leaveRoom,
                tooltip: 'العودة',
                icon: const Icon(Icons.arrow_back),
              ),
        title: const Text('ألعاب الجلسة'),
        actions: [
          IconButton(
            onPressed: widget.onToggleTheme,
            tooltip: widget.isDarkMode ? 'الوضع الفاتح' : 'الوضع الداكن',
            icon: Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: _roomCode == null
                ? _buildJoinCreate(context)
                : _buildRoom(context),
          ),
        ),
      ),
    );
  }

  Widget _buildJoinCreate(BuildContext context) {
    return Column(
      children: [
        Icon(Icons.groups_rounded,
            size: 72, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 16),
        Text('ابدأ لعبة جديدة',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('أنشئ جلسة واحصل على رمز من 4 أرقام، ثم شاركه مع أصدقائك.'),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _busy ? null : _createRoom,
            icon: const Icon(Icons.add_circle_outline),
            label: const Text('إنشاء لعبة جديدة'),
          ),
        ),
        const SizedBox(height: 28),
        const Divider(),
        const SizedBox(height: 20),
        Text('لديك رمز؟', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        TextField(
          controller: _codeController,
          keyboardType: TextInputType.number,
          maxLength: 4,
          textAlign: TextAlign.center,
          decoration: const InputDecoration(
            labelText: 'رمز الجلسة',
            hintText: '0000',
            border: OutlineInputBorder(),
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _joinRoom,
            icon: const Icon(Icons.login),
            label: const Text('الانضمام إلى اللعبة'),
          ),
        ),
        if (_busy) ...[
          const SizedBox(height: 20),
          const CircularProgressIndicator(),
        ],
        if (_status != null) ...[
          const SizedBox(height: 16),
          Text(_status!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
              textAlign: TextAlign.center),
        ],
      ],
    );
  }

  Widget _buildRoom(BuildContext context) {
    final players = ref.watch(rosterProvider).value ?? const [];
    return Column(
      children: [
        Icon(Icons.meeting_room_outlined,
            size: 72, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 16),
        Text(_isHost ? 'تم إنشاء اللعبة' : 'تم الانضمام إلى اللعبة',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('شارك هذا الرمز مع اللاعبين الآخرين:'),
        const SizedBox(height: 16),
        SelectableText(
          _roomCode!,
          style: Theme.of(context)
              .textTheme
              .displayMedium
              ?.copyWith(fontWeight: FontWeight.bold, letterSpacing: 8),
        ),
        const SizedBox(height: 20),
        Text('اللاعبون: ${players.length}/8'),
        const SizedBox(height: 8),
        ...players.map((player) => ListTile(
              leading: const Icon(Icons.person),
              title: Text(player.name),
              dense: true,
            )),
        const SizedBox(height: 12),
        if (_isHost)
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const BotGamePage()),
              ),
              icon: const Icon(Icons.smart_toy_outlined),
              label: const Text('اللعب مع البوتات'),
            ),
          )
        else
          const Text('بانتظار أن يبدأ المضيف اللعبة…',
              textAlign: TextAlign.center),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: _leaveRoom,
          icon: const Icon(Icons.exit_to_app),
          label: const Text('مغادرة الجلسة'),
        ),
      ],
    );
  }
}

class BotGamePage extends StatefulWidget {
  const BotGamePage({super.key});

  @override
  State<BotGamePage> createState() => _BotGamePageState();
}

class _BotGamePageState extends State<BotGamePage> {
  Timer? _timer;
  int _seconds = 10;
  int _score = 0;
  int? _botScore;
  bool _started = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    setState(() {
      _seconds = 10;
      _score = 0;
      _botScore = null;
      _started = true;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_seconds <= 1) {
        _finish();
      } else {
        setState(() => _seconds--);
      }
    });
  }

  void _finish() {
    _timer?.cancel();
    setState(() {
      _seconds = 0;
      _botScore = 8 + Random().nextInt(15);
    });
  }

  @override
  Widget build(BuildContext context) {
    final finished = _botScore != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('تحدي السرعة'),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.smart_toy, size: 72),
              const SizedBox(height: 16),
              Text('اضغط أكبر عدد من المرات خلال 10 ثوانٍ',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 20),
              Text('الوقت: $_seconds',
                  style: Theme.of(context).textTheme.headlineSmall),
              Text('نقاطك: $_score',
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: !_started || finished
                    ? null
                    : () => setState(() => _score++),
                child: const Padding(
                  padding: EdgeInsets.all(22),
                  child: Text('اضغط هنا'),
                ),
              ),
              const SizedBox(height: 20),
              if (!_started || finished)
                FilledButton.icon(
                  onPressed: _start,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(finished ? 'جولة جديدة' : 'ابدأ اللعب'),
                ),
              if (finished) ...[
                const SizedBox(height: 16),
                Text('نقاط البوت: $_botScore'),
                Text(_score >= _botScore! ? 'فزت!' : 'البوت فاز هذه المرة!',
                    style: Theme.of(context).textTheme.titleLarge),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
