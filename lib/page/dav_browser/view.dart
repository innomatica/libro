import 'package:go_router/go_router.dart' show GoRouterHelper;
import 'package:material_ui/material_ui.dart';

import 'model.dart';

class DavBrowserView extends StatefulWidget {
  final DavBrowserViewModel model;
  final int? serverId;
  const new({super.key, required this.model, required this.serverId});

  @override
  State<DavBrowserView> createState() => _DavBrowserViewState();
}

class _DavBrowserViewState extends State<DavBrowserView> {
  @override
  void initState() {
    super.initState();
    if (widget.serverId != null) {
      widget.model.load(widget.serverId);
    }
    widget.model.addListener(_showMessage);
  }

  void _showMessage() {
    if (widget.model.message.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(widget.model.message)));
    }
  }

  @override
  dispose() {
    widget.model.removeListener(_showMessage);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.serverId == null
        ? Center(child: Text('Server Data Error'))
        : ListenableBuilder(
            listenable: widget.model,
            builder: (context, _) {
              return Scaffold(
                appBar: AppBar(
                  leading: IconButton(
                    icon: Icon(Icons.arrow_back_ios_new_rounded),
                    onPressed: () => context.pop(),
                  ),
                  title: Text(widget.model.server?.title ?? '...loading'),
                  actions: [
                    // server settings page
                    IconButton(
                      onPressed: () => context.push(
                        Uri(
                          path: "/dav_settings",
                          queryParameters: {
                            'serverId':
                                widget.model.server?.id.toString() ?? '',
                          },
                        ).toString(),
                      ),
                      icon: Icon(Icons.settings_rounded),
                    ),
                  ],
                ),
                body: widget.model.loading
                    ? Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        itemCount: widget.model.items.length,
                        itemBuilder: (context, index) {
                          final item = widget.model.items.elementAt(index);
                          return item.type == DirectoryItemType.root
                              ? SizedBox()
                              : InkWell(
                                  onTap: () => widget.model.onTapItem(item),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6.0,
                                      horizontal: 8.0,
                                    ),
                                    child: Row(
                                      spacing: 8.0,
                                      children: [
                                        Icon(widget.model.getIcon(item)),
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
                floatingActionButton: widget.model.resourceReady
                    ? FloatingActionButton.extended(
                        onPressed: () {
                          widget.model.addResource();
                        },
                        label: Text('Add to collection'),
                      )
                    : null,
              );
            },
          );
  }
}
