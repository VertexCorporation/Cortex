part of '../verify.dart';

// --- Animated Widgets (No changes needed) ---
class AnimatedDigit extends StatelessWidget {
  final String digit;
  final TextStyle? style;

  const AnimatedDigit({super.key, required this.digit, this.style});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: Text(digit, key: ValueKey<String>(digit), style: style),
    );
  }
}

class AnimatedTime extends StatelessWidget {
  final String time; // "HH:MM:SS"
  final TextStyle? style;

  const AnimatedTime({super.key, required this.time, this.style});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: time.split('').map((char) {
        return char.contains(RegExp(r'\d'))
            ? AnimatedDigit(digit: char, style: style)
            : Text(char, style: style);
      }).toList(),
    );
  }
}
