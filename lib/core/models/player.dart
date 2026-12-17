class Player {
  const Player({required this.id, required this.name, required this.colorValue});

  /// Stable random id generated once and stored in the local profile.
  final String id;
  final String name;
  final int colorValue; // ARGB

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'color': colorValue};

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: j['id'] as String,
        name: j['name'] as String,
        colorValue: j['color'] as int,
      );

  @override
  bool operator ==(Object o) => o is Player && o.id == id;
  @override
  int get hashCode => id.hashCode;
}
