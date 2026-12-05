import 'position.dart';

enum Foot { left, right }

class Player {
  Player({
    required this.id,
    required this.name,
    required this.birthDate,
    required this.nationality,
    required this.clubId,
    required this.positions,
    required this.foot,
    required this.value,
    required this.wage,
    required this.contractUntil,
    required this.attributes,
    this.youth = false,
    this.flanks = const {},
  });

  factory Player.fromJson(Map<String, dynamic> json) => Player(
        id: json['id'] as String,
        name: json['name'] as String,
        birthDate: DateTime.parse(json['birthDate'] as String),
        nationality: json['nationality'] as String?,
        clubId: json['clubId'] as String,
        positions: [for (final code in json['positions'] as List) Position.fromCode(code as String)],
        foot: json['foot'] == 'l' ? Foot.left : Foot.right,
        value: json['value'] as int,
        wage: json['wage'] as int,
        contractUntil: DateTime.parse(json['contractUntil'] as String),
        attributes: Map<String, int>.from(json['attributes'] as Map),
        youth: json['youth'] as bool? ?? false,
        flanks: _flanks(json['flank'] as String?),
      );

  final String id;
  final String name;
  final DateTime birthDate;
  final String? nationality;
  String clubId;
  final List<Position> positions;
  final Foot foot;
  int value;
  int wage;
  DateTime contractUntil;
  final Map<String, int> attributes;
  final bool youth;
  final Set<Flank> flanks;
  double condition = 100;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'birthDate': _date(birthDate),
        if (nationality != null) 'nationality': nationality,
        'clubId': clubId,
        'positions': [for (final p in positions) p.code],
        'foot': foot == Foot.left ? 'l' : 'r',
        'value': value,
        'wage': wage,
        'contractUntil': _date(contractUntil),
        'attributes': attributes,
        if (youth) 'youth': true,
        if (flanks.isNotEmpty) 'flank': flanks.length == 2 ? 'B' : flanks.first.code,
      };

  static Set<Flank> _flanks(String? code) => switch (code) {
        'L' => {Flank.left},
        'R' => {Flank.right},
        'B' => {Flank.left, Flank.right},
        _ => const {},
      };

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Position get primaryPosition => positions.first;

  bool get isGoalkeeper => primaryPosition.isGoalkeeper;

  int attribute(String key) => attributes[key] ?? 1;

  int ageOn(DateTime date) {
    var age = date.year - birthDate.year;
    if (date.month < birthDate.month || (date.month == birthDate.month && date.day < birthDate.day)) {
      age--;
    }
    return age;
  }

  @override
  String toString() => '$name (${primaryPosition.code})';
}
