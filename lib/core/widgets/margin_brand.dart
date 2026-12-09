import 'package:material_ui/material_ui.dart';

class MarginBrand extends StatelessWidget {
  const MarginBrand({super.key, this.height = 32});

  final double height;

  @override
  Widget build(BuildContext context) {
    final suffix = Theme.of(context).brightness == Brightness.dark
        ? '_dark'
        : '';

    return Image.asset(
      'assets/branding/brand_lockup$suffix.png',
      height: height,
      semanticLabel: 'Margin',
      gaplessPlayback: true,
    );
  }
}
