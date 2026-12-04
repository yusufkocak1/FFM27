import 'dart:math';

import '../model/club.dart';
import 'finance.dart';

enum Facility {
  training('training', 'Antrenman tesisi', 'Oyuncu gelişimi, yaşlı oyuncularda düşüşü yavaşlatır'),
  youth('youth', 'Altyapı akademisi', 'Sezon sonu gelen gençlerin sayısı ve kalitesi'),
  medical('medical', 'Sağlık merkezi', 'Sakatlık süreleri'),
  analysis('analysis', 'Analiz departmanı', 'Rakip raporunun ayrıntısı'),
  scouting('scouting', 'Gözlem ağı', 'Transferde oyuncu güçlerinin ne kadar net görüneceği');

  const Facility(this.key, this.displayName, this.effect);

  final String key;
  final String displayName;
  final String effect;

  static const maxLevel = 5;
}

enum StaffRole {
  coaches('coaches', 'Antrenör', Facility.training, 3000, 2, 8),
  goalkeepingCoaches('goalkeepingCoaches', 'Kaleci antrenörü', Facility.training, 2500, 1, 2),
  fitnessCoaches('fitnessCoaches', 'Kondisyoner', Facility.training, 2500, 1, 3),
  analysts('analysts', 'Analist', Facility.analysis, 2000, 0, 4),
  scouts('scouts', 'Gözlemci', Facility.scouting, 1800, 1, 8),
  physios('physios', 'Fizyoterapist', Facility.medical, 2200, 1, 4);

  const StaffRole(this.key, this.displayName, this.facility, this.weeklyWage, this.min, this.max);

  final String key;
  final String displayName;
  final Facility facility;
  final int weeklyWage;
  final int min;
  final int max;

  static const hiringFee = 4;
}

class FacilityProject {
  FacilityProject({required this.facility, required this.targetLevel, required this.weeksLeft, required this.cost});

  final Facility facility;
  final int targetLevel;
  int weeksLeft;
  final int cost;
}

abstract final class DevelopmentRules {
  static int upgradeCost(int targetLevel) => 800000 * targetLevel * targetLevel;

  static int upgradeWeeks(int targetLevel) => 6 * targetLevel;

  static int weeklyMaintenance(int level) => (2500 * pow(level, 1.5)).round();

  static int staffLimit(Club club, StaffRole role) {
    final level = club.facilities[role.facility.key] ?? 1;
    return max(role.min, (role.max * level / Facility.maxLevel).ceil());
  }

  static int level(Club club, Facility facility) => club.facilities[facility.key] ?? 1;

  static int staff(Club club, StaffRole role) => club.staff[role.key] ?? 0;

  static double injuryDurationFactor(Club club) => (1.25 -
          0.06 * level(club, Facility.medical) -
          0.04 * staff(club, StaffRole.physios) -
          0.02 * staff(club, StaffRole.fitnessCoaches))
      .clamp(0.55, 1.15);

  static double growthFactor(Club club, {required bool goalkeeper}) {
    final coaching = goalkeeper
        ? 0.1 * (staff(club, StaffRole.goalkeepingCoaches) - 1)
        : 0.03 * (staff(club, StaffRole.coaches) - 4);
    return (1 + 0.08 * (level(club, Facility.training) - 3) + coaching).clamp(0.7, 1.4);
  }

  static double declineFactor(Club club) =>
      (1 - 0.06 * (level(club, Facility.training) - 3) - 0.03 * (staff(club, StaffRole.fitnessCoaches) - 2))
          .clamp(0.7, 1.25);

  static double scoutingError(Club club) =>
      (2.6 - 0.4 * level(club, Facility.scouting) - 0.12 * staff(club, StaffRole.scouts)).clamp(0.2, 2.5);

  static int youthIntake(Club club, Random random) {
    final level = DevelopmentRules.level(club, Facility.youth);
    return 1 + random.nextInt(level + 1) ~/ 2 + (level >= 4 ? 1 : 0);
  }

  static int analysisDepth(Club club) => level(club, Facility.analysis) + staff(club, StaffRole.analysts) ~/ 2;
}

class ClubDevelopment {
  ClubDevelopment({required this.club, required this.finances});

  final Club club;
  final Finances finances;
  final List<FacilityProject> projects = [];

  FacilityProject? projectFor(Facility facility) {
    for (final p in projects) {
      if (p.facility == facility) return p;
    }
    return null;
  }

  String? upgradeBlocker(Facility facility) {
    final level = DevelopmentRules.level(club, facility);
    if (level >= Facility.maxLevel) return 'En üst seviyede';
    if (projectFor(facility) != null) return 'Yapım sürüyor';
    if (projects.length >= 2) return 'Aynı anda en çok 2 yapım';
    final cost = DevelopmentRules.upgradeCost(level + 1);
    if (finances.balance < cost) return 'Bütçe yetersiz';
    return null;
  }

  bool startUpgrade(Facility facility, int week) {
    if (upgradeBlocker(facility) != null) return false;
    final target = DevelopmentRules.level(club, facility) + 1;
    final cost = DevelopmentRules.upgradeCost(target);
    finances.record(week, LedgerKind.construction, cost, note: facility.displayName);
    projects.add(FacilityProject(
      facility: facility,
      targetLevel: target,
      weeksLeft: DevelopmentRules.upgradeWeeks(target),
      cost: cost,
    ));
    return true;
  }

  String? hireBlocker(StaffRole role) {
    if (DevelopmentRules.staff(club, role) >= DevelopmentRules.staffLimit(club, role)) {
      return '${role.facility.displayName} seviyesi daha fazlasına izin vermiyor';
    }
    if (finances.balance < role.weeklyWage * StaffRole.hiringFee) return 'Bütçe yetersiz';
    return null;
  }

  bool hire(StaffRole role, int week) {
    if (hireBlocker(role) != null) return false;
    club.staff[role.key] = DevelopmentRules.staff(club, role) + 1;
    finances.record(week, LedgerKind.staffWages, role.weeklyWage * StaffRole.hiringFee,
        note: '${role.displayName} imza');
    return true;
  }

  bool canFire(StaffRole role) => DevelopmentRules.staff(club, role) > role.min;

  bool fire(StaffRole role) {
    if (!canFire(role)) return false;
    club.staff[role.key] = DevelopmentRules.staff(club, role) - 1;
    return true;
  }

  int get weeklyStaffWages =>
      StaffRole.values.fold(0, (sum, r) => sum + DevelopmentRules.staff(club, r) * r.weeklyWage);

  int get weeklyMaintenance =>
      Facility.values.fold(0, (sum, f) => sum + DevelopmentRules.weeklyMaintenance(DevelopmentRules.level(club, f)));

  List<FacilityProject> advanceWeek(int week) {
    finances.record(week, LedgerKind.staffWages, weeklyStaffWages);
    finances.record(week, LedgerKind.maintenance, weeklyMaintenance);
    final finished = <FacilityProject>[];
    for (final project in projects) {
      project.weeksLeft--;
      if (project.weeksLeft <= 0) {
        club.facilities[project.facility.key] = project.targetLevel;
        finished.add(project);
      }
    }
    projects.removeWhere(finished.contains);
    return finished;
  }
}
