import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:libro/page/home/model.dart';

import '../../model/resource.dart' show Resource, ResourceItem;
import '../../util/helpers.dart' show getMimeIcon, getSourceIcon;
import './buttons.dart' show AudioControl;

class ResourceDialog extends StatefulWidget {
  final HomeViewModel model;
  final Resource resource;
  const new({super.key, required this.model, required this.resource});

  @override
  State<ResourceDialog> createState() => _ResourceDialogState();
}

class _ResourceDialogState extends State<ResourceDialog> {
  bool expandDescription = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(CupertinoIcons.back),
          onPressed: () {
            widget.model.load();
            Navigator.of(context).pop();
          },
        ),
        title: Text(widget.resource.author, overflow: TextOverflow.ellipsis),
        actions: [
          // download
          ListenableBuilder(
            listenable: widget.model,
            builder: (context, _) {
              return IconButton(
                onPressed: () =>
                    widget.model.downloading == widget.resource.resourceId
                    ? null
                    : widget.model.downloadMedia(widget.resource),
                icon: Icon(CupertinoIcons.cloud_download, size: 28),
              );
            },
          ),
          // delete
          IconButton(
            onPressed: () async {
              await widget.model.deleteResource(widget.resource);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
            icon: Icon(
              CupertinoIcons.delete,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(top: 8.0, left: 8.0, right: 8.0, bottom: 80.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          // spacing: 4,
          children: [
            // progress bar
            ListenableBuilder(
              listenable: widget.model,
              builder: (context, _) {
                return widget.model.downloading == widget.resource.resourceId
                    ? LinearProgressIndicator()
                    : SizedBox();
              },
            ),
            // banner
            Banner(
              title: widget.resource.title.split('-').first,
              subtitle: widget.resource.title.contains(' - ')
                  ? widget.resource.title.split('-').last
                  : null,
              image: widget.resource.image,
            ),
            // description
            widget.resource.description != null
                ? GestureDetector(
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(
                        widget.resource.description ?? '',
                        maxLines: expandDescription ? null : 3,
                        overflow: TextOverflow.fade,
                      ),
                    ),
                    onTap: () =>
                        setState(() => expandDescription = !expandDescription),
                  )
                : SizedBox(),
            // items
            ListenableBuilder(
              listenable: widget.model,
              builder: (context, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: widget.resource.items.map((e) {
                    return ItemTile(
                      item: e,
                      callback: () {
                        if (e.type?.primaryType == 'audio') {
                          widget.model.playResource(
                            widget.resource,
                            index: e.index,
                          );
                        }
                      },
                      playing:
                          widget.resource.resourceId ==
                              widget.model.currentResourceId &&
                          e.index == widget.model.currentItemIndex,
                      marked: e.index == widget.model.bookmarkItemIndex,
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
      floatingActionButton: AudioControl(model: widget.model),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

class Banner extends StatelessWidget {
  const Banner({
    super.key,
    required this.image,
    required this.title,
    this.subtitle,
  });
  final ImageProvider image;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: AlignmentDirectional.center,
      children: [
        // thumbnail
        ClipRRect(
          borderRadius: BorderRadius.circular(4.0),
          child: Image(
            image: image,
            // width: 200,
            width: double.maxFinite,
            height: 150,
            fit: BoxFit.cover,
            opacity: const AlwaysStoppedAnimation(0.4),
          ),
        ),
        // title
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            spacing: 8,
            children: [
              // main title
              Text(
                title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                      blurRadius: 12.0,
                      color: Colors.black,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
              // subtitle
              subtitle != null
                  ? Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            blurRadius: 12.0,
                            color: Colors.black,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    )
                  : SizedBox(),
            ],
          ),
        ),
      ],
    );
  }
}

class ItemTile extends StatelessWidget {
  const ItemTile({
    super.key,
    required this.item,
    this.callback,
    this.playing,
    this.marked,
  });
  final ResourceItem item;
  final VoidCallback? callback;
  final bool? playing;
  final bool? marked;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: playing == true ? Theme.of(context).colorScheme.onSecondary : null,
      child: ListTile(
        onTap: callback,
        visualDensity: VisualDensity.compact,
        selected: marked ?? false,
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 8.0,
          children: [
            Icon(
              getMimeIcon(item.type),
              color: Theme.of(context).colorScheme.tertiary,
            ),
            Expanded(child: Text(item.title, overflow: TextOverflow.ellipsis)),
          ],
        ),
        trailing: Icon(getSourceIcon(item.uri)),
      ),
    );
  }
}
