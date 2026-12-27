import 'package:material_ui/material_ui.dart';

import '../../models/provider_type.dart';

class PlatformAvatar extends StatelessWidget {
  const PlatformAvatar({
    super.key,
    required this.providerType,
    this.size = 28,
  });

  final ProviderType providerType;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: providerType.accentColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(
          color: providerType.accentColor.withValues(alpha: 0.45),
        ),
      ),
      child: Icon(
        providerType.icon,
        size: size * 0.58,
        color: providerType.accentColor,
      ),
    );
  }
}
