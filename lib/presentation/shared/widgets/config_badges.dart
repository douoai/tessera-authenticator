import 'package:flutter/material.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/presentation/theme/app_radii.dart';
import 'package:tessera_authenticator/presentation/theme/app_spacing.dart';

/// Non-default OTP configuration rendered as compact tags.
///
/// The default SHA1 / 6 digits / 30 s configuration is intentionally silent:
/// showing it on every card would be noise, not information.
class ConfigBadges extends StatelessWidget {
  /// Creates a badge row from already formatted [labels].
  const ConfigBadges({
    required this.labels,
    this.alignment = WrapAlignment.end,
    super.key,
  });

  /// Builds the labels that differ from Tessera's defaults.
  factory ConfigBadges.forConfig(
    OtpConfig config, {
    WrapAlignment alignment = WrapAlignment.end,
    Key? key,
  }) {
    return ConfigBadges(
      labels: labelsFor(config),
      alignment: alignment,
      key: key,
    );
  }

  /// Labels for the settings that differ from the defaults.
  static List<String> labelsFor(OtpConfig config) {
    return <String>[
      if (config.algorithm != OtpAlgorithm.sha1) config.algorithm.otpauthName,
      if (config.digits != OtpConfig.defaultDigits) '${config.digits}',
      if (config.period != OtpConfig.defaultPeriod) '${config.period}s',
    ];
  }

  /// Text of each badge.
  final List<String> labels;

  /// Horizontal alignment when the badges wrap.
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) {
      return const SizedBox.shrink();
    }
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Wrap(
      spacing: AppSpacing.xxs,
      runSpacing: AppSpacing.xxs,
      alignment: alignment,
      children: <Widget>[
        for (final String label in labels)
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: AppRadii.smallRadius,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
