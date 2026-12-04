import 'package:material_ui/material_ui.dart';

class Stars extends StatelessWidget {
  const Stars({super.key, required this.value, this.size = 16});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            value >= i - 0.25 ? Icons.star : (value >= i - 0.75 ? Icons.star_half : Icons.star_border),
            size: size,
            color: color,
          ),
      ],
    );
  }
}

class RatingChip extends StatelessWidget {
  const RatingChip(this.rating, {super.key});

  final double rating;

  @override
  Widget build(BuildContext context) {
    final color = rating >= 15
        ? const Color(0xFF2E7D32)
        : rating >= 12.5
        ? const Color(0xFF558B2F)
        : rating >= 10
        ? const Color(0xFF9E9D24)
        : const Color(0xFF8D6E63);
    return Container(
      width: 40,
      padding: const EdgeInsets.symmetric(vertical: 3),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
      child: Text(
        rating.toStringAsFixed(1),
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFFFFFFF)),
      ),
    );
  }
}
