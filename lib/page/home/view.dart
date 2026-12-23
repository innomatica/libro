import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';

import '../../util/constants.dart';
import 'buttons.dart';
import './model.dart';
import './resource.dart';
import '../../util/widgets.dart' show ThumbnailImage;
import 'drawer.dart' show SideBar;

class HomeView extends StatelessWidget {
  final HomeViewModel model;
  const new({super.key, required this.model});

  @override
  Widget build(BuildContext context) {
    final selectedColor = Theme.of(context).colorScheme.onPrimaryContainer;
    final selectedTileColor = Theme.of(context).colorScheme.primaryContainer
        .withAlpha(150);
    return Scaffold(
      appBar: AppBar(
        title: Text(appName),
        actions: [SleepTimer(player: model.player)],
      ),
      body: ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          return ListView.builder(
            padding: EdgeInsets.only(
              top: 8.0,
              left: 8.0,
              right: 8.0,
              bottom: 80.0,
            ),
            itemCount: model.resourceCount,
            itemBuilder: (context, index) {
              final item = model.resources.elementAt(index);
              final currentItem = model.currentResourceId == item.resourceId;
              final subTitleStyle = TextStyle(
                color: Theme.of(context).colorScheme.secondary.withAlpha(150),
              );
              return ListTile(
                onLongPress: () => showDialog(
                  context: context,
                  fullscreenDialog: true,
                  builder: (context) =>
                      ResourceDialog(model: model, resource: item),
                ),
                onTap: () => model.playResource(item),
                leading: ThumbnailImage(item.image, width: 60, height: 60),
                title: Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(item.author, style: subTitleStyle),
                selected: currentItem,
                selectedColor: selectedColor,
                selectedTileColor: selectedTileColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          return model.processingState == ProcessingState.idle
              ? SourceSelector(servers: model.servers)
              : AudioControl(model: model);
        },
      ),
      drawer: SideBar(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}
