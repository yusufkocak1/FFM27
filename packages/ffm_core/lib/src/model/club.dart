class Manager {
  const Manager({required this.name, this.nationality});

  factory Manager.fromJson(Map<String, dynamic> json) =>
      Manager(name: json['name'] as String, nationality: json['nationality'] as String?);

  final String name;
  final String? nationality;
}

class Club {
  Club({
    required this.id,
    required this.name,
    required this.leagueId,
    required this.country,
    required this.reputation,
    required this.facilities,
    required this.staff,
    this.stadium,
    this.capacity,
    this.city,
    this.manager,
  });

  factory Club.fromJson(Map<String, dynamic> json) => Club(
        id: json['id'] as String,
        name: json['name'] as String,
        leagueId: json['leagueId'] as String,
        country: json['country'] as String?,
        reputation: json['reputation'] as int,
        facilities: Map<String, int>.from(json['facilities'] as Map),
        staff: Map<String, int>.from(json['staff'] as Map),
        stadium: json['stadium'] as String?,
        capacity: json['capacity'] as int?,
        city: json['city'] as String?,
        manager: json['manager'] == null ? null : Manager.fromJson(json['manager'] as Map<String, dynamic>),
      );

  final String id;
  final String name;
  String leagueId;
  final String? country;
  int reputation;
  final Map<String, int> facilities;
  final Map<String, int> staff;
  final String? stadium;
  final int? capacity;
  final String? city;
  Manager? manager;

  @override
  String toString() => name;
}
