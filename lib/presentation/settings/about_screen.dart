import 'package:flutter/material.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/app_scope.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/app_logo.dart';

/// Version, privacy, and license information for Tessera.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final String version = AppScope.of(context).dependencies.appVersion;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 24, 16, 32),
          children: <Widget>[
            const Center(child: AppLogo(size: 72)),
            const SizedBox(height: 16),
            Text(
              l10n.appName,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${l10n.labelVersion} $version',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            _AboutParagraph(text: l10n.aboutBody),
            const SizedBox(height: 12),
            _AboutParagraph(
              title: l10n.aboutPrivacy,
              text: l10n.aboutPrivacyBody,
            ),
            const SizedBox(height: 12),
            _AboutParagraph(text: l10n.aboutRfc),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                key: const ValueKey<String>('about_licenses_tile'),
                leading: const Icon(Icons.description_outlined),
                title: Text(l10n.aboutLicenses),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  showLicensePage(
                    context: context,
                    applicationName: l10n.appName,
                    applicationVersion: version,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AboutParagraph extends StatelessWidget {
  const _AboutParagraph({required this.text, this.title});

  final String text;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? title = this.title;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (title != null) ...<Widget>[
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
