import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

const _logoIds = <String, String>{
  'Trabzonspor': 'trabzonspor',
  'Galatasaray': 'galatasaray',
  'Fenerbahçe': 'fenerbahce',
  'Beşiktaş': 'besiktas',
  'Başakşehir': 'basaksehir',
  'Konyaspor': 'konyaspor',
  'Kocaelispor': 'kocaelispor',
  'Çorum': 'corum',
  'Gaziantep': 'gaziantep',
  'Amed': 'amed',
  'Erzurumspor': 'erzurumspor',
  'Kasımpaşa': 'kasimpasa',
  'Gençlerbirliği': 'genclerbirligi',
  'Göztepe': 'goztepe',
  'Samsunspor': 'samsunspor',
  'Alanyaspor': 'alanyaspor',
  'Rizespor': 'rizespor',
  'Eyüpspor': 'eyupspor',
};

class ClubBadge extends StatelessWidget {
  const ClubBadge({super.key, required this.name, this.size = 52, this.highlight = false});

  final String name;
  final double size;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final words = name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final initials = words.length > 1 ? '${words[0][0]}${words[1][0]}' : name.substring(0, name.length.clamp(0, 2));
    final logo = _logoIds[name];
    if (logo != null) {
      return Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.1),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: highlight ? AppColors.green : AppColors.mintDeep, width: 2),
        ),
        child: Image.asset(
          'assets/logos/$logo.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => Center(child: Text(initials.toUpperCase())),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: highlight ? AppColors.green : AppColors.mint,
        border: Border.all(color: highlight ? AppColors.mintDeep : AppColors.mintDeep, width: 2),
      ),
      child: Text(
        initials.toUpperCase(),
        style: TextStyle(
          fontWeight: FontWeight.w900,
          fontSize: size * 0.34,
          color: highlight ? Colors.white : AppColors.forest,
        ),
      ),
    );
  }
}
