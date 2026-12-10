import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'language.dart';

/// App metadata and attribution, independent of GitHub sync.
class AppAbout extends StatefulWidget {
  const AppAbout({super.key});

  @override
  State<AppAbout> createState() => _AppAboutState();
}

class _AppAboutState extends State<AppAbout> {
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        tr.aboutTitle,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      FutureBuilder<PackageInfo>(
        future: _packageInfo,
        builder: (context, snapshot) {
          final version = snapshot.data?.version.trim() ?? '';
          final build = snapshot.data?.buildNumber.trim() ?? '';
          final label = version.isEmpty
              ? null
              : build.isEmpty
              ? version
              : tr.aboutVersionBuild(version, build);
          Future<void> copy() async {
            if (label == null) return;
            final messenger = ScaffoldMessenger.of(context);
            var message = tr.aboutVersionCopied;
            try {
              await Clipboard.setData(ClipboardData(text: 'FerroLog $label'));
            } on PlatformException {
              message = tr.aboutVersionCopyFailed;
            }
            if (messenger.mounted) {
              messenger.showSnackBar(SnackBar(content: Text(message)));
            }
          }

          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: Text(tr.aboutVersion),
            subtitle: Text(
              label ??
                  (snapshot.connectionState == ConnectionState.done
                      ? tr.aboutVersionUnavailable
                      : tr.aboutVersionLoading),
            ),
            trailing: label == null
                ? null
                : IconButton(
                    tooltip: tr.aboutVersionCopy,
                    onPressed: copy,
                    icon: const Icon(Icons.copy_outlined),
                  ),
            onTap: label == null ? null : copy,
          );
        },
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.description_outlined),
        title: Text(tr.aboutLicenses),
        trailing: const Icon(Icons.chevron_right),
        onTap: () =>
            showLicensePage(context: context, applicationName: 'FerroLog'),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.collections_bookmark_outlined),
        title: Text(tr.aboutSources),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const _SourcesPage())),
      ),
    ],
  );
}

class _SourcesPage extends StatelessWidget {
  const _SourcesPage();

  Future<void> _open(BuildContext context, String url) async {
    try {
      if (await launchUrl(Uri.parse(url))) return;
    } catch (_) {
      // The local attribution remains readable without a browser or connection.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr.aboutSourceOpenFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final sources = [
      ('wger.de', tr.aboutWger, 'https://wger.de/en/exercise/overview/'),
      (
        'free-exercise-db',
        tr.aboutFreeExercises,
        'https://github.com/yuhonas/free-exercise-db',
      ),
      (
        'react-native-body-highlighter',
        tr.aboutBodyShapes,
        'https://github.com/HichamELBSI/react-native-body-highlighter',
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(tr.aboutSources)),
      body: ListView(
        children: [
          for (final (name, note, url) in sources)
            ListTile(
              title: Text(name),
              subtitle: Text(note),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => _open(context, url),
            ),
        ],
      ),
    );
  }
}
