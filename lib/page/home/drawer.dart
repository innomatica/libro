import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart' show launchUrl;

import '../../util/constants.dart';

class SideBar extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final titleStyle = TextStyle(
      color: Theme.of(context).colorScheme.secondary,
    );
    final subtitleStyle = TextStyle(
      color: Theme.of(context).colorScheme.tertiary.withAlpha(150),
    );
    return Drawer(
      child: ListView(
        padding: .zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // app name
                Text(
                  appName,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                    fontSize: 32,
                    fontWeight: FontWeight.w300,
                  ),
                ),
                Text(
                  'free and open-source',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                    fontSize: 16,
                    // fontWeight: FontWeight.w600,
                  ),
                ),
                // app version
                Text(
                  appVersion,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          // source repository
          ListTile(
            visualDensity: VisualDensity.compact,
            title: Text('Source Repository', style: titleStyle),
            subtitle: Text(
              sourceRepository.replaceFirst('https://', ''),
              style: subtitleStyle,
            ),
            onTap: () => launchUrl(Uri.parse(sourceRepository)),
          ),
          // privacy policy
          ListTile(
            visualDensity: VisualDensity.compact,
            title: Text('Privacy Policy', style: titleStyle),
            subtitle: Text(
              privacyPolicy.replaceFirst('https://', ''),
              style: subtitleStyle,
            ),
            onTap: () => launchUrl(Uri.parse(privacyPolicy)),
          ),
          // privacy policy
          ListTile(
            visualDensity: VisualDensity.compact,
            title: Text('Play Store', style: titleStyle),
            subtitle: Text(appId, maxLines: 1, style: subtitleStyle),
            onTap: () => launchUrl(Uri.parse(playStore)),
          ),
          // developer website
          ListTile(
            visualDensity: VisualDensity.compact,
            title: Text('Developer Website', style: titleStyle),
            subtitle: Text(
              developerWebsite.replaceFirst('https://', ''),
              style: subtitleStyle,
            ),
            onTap: () => launchUrl(Uri.parse(developerWebsite)),
          ),
          // attributions
          ListTile(
            visualDensity: VisualDensity.compact,
            title: Text('Internet Archive', style: titleStyle),
            subtitle: Text('archive.org', style: subtitleStyle),
            onTap: () => launchUrl(Uri.parse(archiveUrl)),
          ),
          ListTile(
            visualDensity: VisualDensity.compact,
            title: Text('LibriVox', style: titleStyle),
            subtitle: Text('librovox.org', style: subtitleStyle),
            onTap: () => launchUrl(Uri.parse(librivoxUrl)),
          ),
          ListTile(
            visualDensity: VisualDensity.compact,
            title: Text('FlatIcon', style: titleStyle),
            subtitle: Text('flaticon.com', style: subtitleStyle),
            onTap: () => launchUrl(Uri.parse(flaticonUrl)),
          ),
        ],
      ),
    );
  }
}
