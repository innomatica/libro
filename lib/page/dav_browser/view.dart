import 'package:go_router/go_router.dart' show GoRouterHelper;
import 'package:material_ui/material_ui.dart';

import 'model.dart';

class DavBrowserView extends StatelessWidget {
  final DavBrowserViewModel model;
  const new({super.key, required this.model});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => context.pop(),
        ),
        title: ListenableBuilder(
          listenable: model,
          builder: (context, _) {
            return Text(model.server?.title ?? 'server unknown');
          },
        ),
        actions: [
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
      body: ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          return ListView.builder(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: model.items.length,
            itemBuilder: (context, index) {
              final item = model.items.elementAt(index);

              return InkWell(onTap: () {}, child: Text(item.toString()));
            },
          );
        },
      ),
    );
  }
}
