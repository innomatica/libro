import 'package:go_router/go_router.dart' show GoRouterHelper;
import 'package:material_ui/material_ui.dart';

import 'model.dart';

class DavBrowserView extends StatelessWidget {
  final DavBrowserViewModel model;
  const new({super.key, required this.model});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: () => context.pop(),
            ),
            title: Text(model.server?.title ?? '...loading'),
            actions: [
              IconButton(
                onPressed: model.canDownload
                    ? () => model.downloadMedia()
                    : null,
                icon: Icon(Icons.download_rounded),
              ),
              IconButton(
                onPressed: () => context.push(
                  Uri(
                    path: "/dav_settings",
                    queryParameters: {
                      'serverId': model.server?.id.toString() ?? '',
                    },
                  ).toString(),
                ),
                icon: Icon(Icons.settings_rounded),
              ),
            ],
          ),
          body: ListView.builder(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: model.items.length,
            itemBuilder: (context, index) {
              final item = model.items.elementAt(index);
              return item.type == DavBrowserItemType.root
                  ? SizedBox()
                  : InkWell(
                      onTap: () => model.onTapItem(item),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6.0,
                          horizontal: 8.0,
                        ),
                        child: Row(
                          spacing: 8.0,
                          children: [
                            Icon(model.getIcon(item)),
                            Expanded(
                              child: Text(
                                item.title,
                                style: TextStyle(
                                  fontSize: 16.0,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
            },
          ),
        );
      },
    );
  }
}
