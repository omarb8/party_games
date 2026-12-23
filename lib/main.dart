import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/models/player.dart';
import 'core/network/message.dart';
import 'core/network/providers.dart';
import 'core/permissions/nearby_permissions.dart';

void main() => runApp(const PartyGamesApp());

class PartyGamesApp extends StatefulWidget {
  const PartyGamesApp({super.key});

  @override
  State<PartyGamesApp> createState() => _PartyGamesAppState();
}

class _PartyGamesAppState extends State<PartyGamesApp> {
  ThemeMode _themeMode = ThemeMode.system;
  late final Player _me = () {
    final random = Random.secure();
    String part() => random.nextInt(1 << 30).toRadixString(16);
    return Player(
      id: '${part()}${part()}',
      name: 'لاعب ${100 + random.nextInt(900)}',
      colorValue: 0xff6750a4,
    );
  }();

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [localPlayerProvider.overrideWithValue(_me)],
      child: MaterialApp(
        title: 'ألعاب الجلسة',
        locale: const Locale('ar'),
        themeMode: _themeMode,
        theme:
            ThemeData(useMaterial3: true, colorSchemeSeed: Colors.deepPurple),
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
          onToggleTheme: () => setState(() {
            _themeMode =
                _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
          }),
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
  final _chatController = TextEditingController();
  final _messages = <String>[];
  StreamSubscription<NetMessage>? _messageSub;
  bool _busy = false;
  bool _isHost = false;
  String? _roomCode;
  String? _status;
  String _selectedGame = 'bant_walad';

  @override
  void initState() {
    super.initState();
    _messageSub = ref.read(sessionProvider).messages.listen(_onMessage);
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    _codeController.dispose();
    _chatController.dispose();
    super.dispose();
  }

  void _onMessage(NetMessage message) {
    if (!mounted) return;
    if (message.type == MsgType.chat) {
      setState(() =>
          _messages.add('${message.from}: ${message.payload['text'] ?? ''}'));
    } else if (!_isHost &&
        message.type == MsgType.gameStart &&
        message.payload['game'] == 'bant_walad') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const BantWaladPage()),
      );
    }
  }

  Future<bool> _ensurePermissions() async {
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
      if (mounted)
        setState(() => _status = 'أذونات ناقصة: ${missing.join(', ')}');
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
      if (!await _ensurePermissions()) return;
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
      if (!await _ensurePermissions()) return;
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
      _messages.clear();
    });
  }

  void _sendChat() {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;
    ref.read(sessionProvider).send(MsgType.chat, {'text': text});
    _chatController.clear();
  }

  void _startGame() {
    if (!_isHost || _selectedGame != 'bant_walad') return;
    final session = ref.read(sessionProvider);
    session.broadcast(NetMessage.now(
        MsgType.gameStart, session.me.id, {'game': _selectedGame}));
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const BantWaladPage()));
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
                icon: const Icon(Icons.arrow_back)),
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
            constraints: const BoxConstraints(maxWidth: 460),
            child:
                _roomCode == null ? _buildHome(context) : _buildRoom(context),
          ),
        ),
      ),
    );
  }

  Widget _buildHome(BuildContext context) => Column(
        children: [
          Icon(Icons.groups_rounded,
              size: 72, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text('ابدأ لعبة جديدة',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text(
              'أنشئ جلسة واحصل على رمز من 4 أرقام، ثم شاركه مع أصدقائك.'),
          const SizedBox(height: 24),
          SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _createRoom,
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('إنشاء لعبة جديدة'),
              )),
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
                counterText: ''),
          ),
          const SizedBox(height: 12),
          SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _joinRoom,
                icon: const Icon(Icons.login),
                label: const Text('الانضمام إلى اللعبة'),
              )),
          if (_busy) ...[
            const SizedBox(height: 20),
            const CircularProgressIndicator()
          ],
          if (_status != null) ...[
            const SizedBox(height: 16),
            Text(_status!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
                textAlign: TextAlign.center),
          ],
        ],
      );

  Widget _buildRoom(BuildContext context) {
    final players = ref.watch(rosterProvider).value ?? const <Player>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.meeting_room_outlined,
            size: 64, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 12),
        Text(_isHost ? 'تم إنشاء اللعبة' : 'تم الانضمام إلى اللعبة',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('رمز الجلسة:', textAlign: TextAlign.center),
        SelectableText(_roomCode!,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .displaySmall
                ?.copyWith(fontWeight: FontWeight.bold, letterSpacing: 8)),
        const SizedBox(height: 12),
        Text('اللاعبون: ${players.length}/8'),
        ...players.map((player) => ListTile(
            leading: const Icon(Icons.person),
            title: Text(player.name),
            dense: true)),
        const Divider(height: 28),
        Text('الدردشة', style: Theme.of(context).textTheme.titleLarge),
        Container(
          height: 130,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(12)),
          child: _messages.isEmpty
              ? const Center(child: Text('اكتب رسالة للغرفة'))
              : ListView(children: _messages.map(Text.new).toList()),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: TextField(
                  controller: _chatController,
                  onSubmitted: (_) => _sendChat(),
                  decoration: const InputDecoration(
                      hintText: 'رسالتك', border: OutlineInputBorder()))),
          IconButton(onPressed: _sendChat, icon: const Icon(Icons.send)),
        ]),
        const Divider(height: 28),
        if (_isHost) ...[
          Text('اختيار اللعبة', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _selectedGame,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(value: 'bant_walad', child: Text('بنت ولد'))
            ],
            onChanged: (value) =>
                setState(() => _selectedGame = value ?? 'bant_walad'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
              onPressed: _startGame,
              icon: const Icon(Icons.play_arrow),
              label: const Text('بدء اللعبة')),
        ] else
          const Text('ينتظر اللاعبون اختيار اللعبة وبدءها من المضيف.',
              textAlign: TextAlign.center),
        TextButton.icon(
            onPressed: _leaveRoom,
            icon: const Icon(Icons.exit_to_app),
            label: const Text('مغادرة الجلسة')),
      ],
    );
  }
}

class BantWaladPage extends StatefulWidget {
  const BantWaladPage({super.key});

  @override
  State<BantWaladPage> createState() => _BantWaladPageState();
}

class _BantWaladPageState extends State<BantWaladPage> {
  static const categories = [
    'اسم بنت',
    'اسم ولد',
    'حيوان',
    'نبات',
    'جماد',
    'بلاد'
  ];
  final _answers = {
    for (final category in categories) category: TextEditingController()
  };
  bool _submitted = false;

  @override
  void dispose() {
    for (final controller in _answers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('بنت ولد'),
          leading: BackButton(onPressed: () => Navigator.pop(context))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('الحرف: م',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .displaySmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('اكتب كلمة تبدأ بالحرف م لكل فئة.',
              textAlign: TextAlign.center),
          const SizedBox(height: 20),
          ...categories.map((category) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                    controller: _answers[category],
                    decoration: InputDecoration(
                        labelText: category,
                        border: const OutlineInputBorder())),
              )),
          FilledButton.icon(
            onPressed: () => setState(() => _submitted = true),
            icon: const Icon(Icons.check),
            label: const Text('إرسال الإجابات'),
          ),
          if (_submitted)
            const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text('تم إرسال إجاباتك. بانتظار النتائج…',
                    textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}
