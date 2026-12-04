class League {
  League({
    required this.id,
    required this.name,
    required this.country,
    required this.tier,
    required this.playable,
    required this.clubIds,
    this.pool = false,
  });

  factory League.fromJson(Map<String, dynamic> json) => League(
        id: json['id'] as String,
        name: json['name'] as String,
        country: json['country'] as String?,
        tier: json['tier'] as int,
        playable: json['playable'] as bool,
        clubIds: List<String>.from(json['clubIds'] as List),
        pool: json['pool'] as bool? ?? false,
      );

  final String id;
  final String name;
  final String? country;
  final int tier;
  bool playable;
  final List<String> clubIds;
  final bool pool;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'country': country,
        'tier': tier,
        'playable': playable,
        'clubIds': clubIds,
        if (pool) 'pool': true,
      };

  @override
  String toString() => name;
}
