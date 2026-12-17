import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:libro/data/repository/resource.dart';
import 'package:logging/logging.dart';

import '../../model/resource.dart' show Resource;
import '../../model/webdav.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({required this._resourceRepo, required this._player}) {
    _init();
  }
  final ResourceRepository _resourceRepo;
  final AudioPlayer _player;

  final _logger = Logger("HomeViewModel");
  // final _player = AudioPlayer();
  String _error = '';
  String _downloading = '';

  StreamSubscription? _subPlayerState;
  // StreamSubscription? _subCurIdxState;
  StreamSubscription? _subErrorState;
  StreamSubscription? _subSequenceState;

  final _resources = <Resource>[];
  final _servers = <WebDavServer>[];

  AudioPlayer get player => _player;
  int get resourceCount => _resources.length;
  List<Resource> get resources => _resources;
  List<WebDavServer> get servers => _servers;

  int? get currentItemIndex => _player.currentIndex;
  String? get currentResourceId => _player.sequence.isNotEmpty
      ? (_player.sequence.elementAt(_player.currentIndex ?? 0).tag as MediaItem)
            .extras!['resourceId']
      : null;
  int get bookmarkItemIndex => 0;

  String get error => _error;
  String get downloading => _downloading;

  bool get playing => _player.playing;
  Duration? get duration => _player.duration;
  ProcessingState get processingState => _player.processingState;
  Stream<Duration> get positionStream => _player.positionStream;

  Future<void> _init() async {
    _subPlayerState = _player.playerStateStream.listen((event) async {
      _logger.fine('playing: ${event.playing}');
      _logger.fine('process: ${event.processingState}');
      if (event.playing) {
        switch (event.processingState) {
          case ProcessingState.idle:
            break;
          case ProcessingState.buffering:
            // 6. start seek
            await _saveBookmark();
            break;
          case ProcessingState.loading:
            break;
          case ProcessingState.ready:
            // 4. start playing
            // 7. end seek & start resume
            break;
          // 8. end of audio
          case ProcessingState.completed:
            await _handleCompleted();
            break;
        }
      } else {
        switch (event.processingState) {
          case ProcessingState.idle:
            // 1. initial state
            break;
          case ProcessingState.buffering:
            break;
          case ProcessingState.loading:
            // 2. loading source
            break;
          case ProcessingState.ready:
            // 3. source ready
            // 5. paused
            await _saveBookmark();
            break;
          case ProcessingState.completed:
            break;
        }
      }
    });
    // _subCurIdxState = _player.currentIndexStream.listen((event) {
    //   _logger.fine('currentIndex:$event');
    //   notifyListeners();
    // });
    _subErrorState = _player.errorStream.listen((event) {
      _logger.warning('just audio error: $event, ${event.message}');
    });
    _subSequenceState = _player.sequenceStateStream.listen((event) {
      _logger.fine('sequenceState:${event.currentIndex}');
      // _logger.fine('currentIndex:${event.currentIndex}');
      // _logger.fine('currentSource:${event.currentSource}');
      // event.effectiveSequence;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    super.dispose();
    _player.dispose();
    _subPlayerState?.cancel();
    // _subCurIdxState?.cancel();
    _subErrorState?.cancel();
    _subSequenceState?.cancel();
  }

  Future<void> load() async {
    _resources.clear();
    _resources.addAll(await _resourceRepo.getResources());
    // _logger.info('resources: $_resources');
    _servers.clear();
    _servers.addAll(await _resourceRepo.getServers());
    // _logger.info('servers: $_servers');
    notifyListeners();
  }

  Future deleteResource(Resource resource) async {
    try {
      // currently playing
      if (currentResourceId == resource.resourceId) {
        // stop player first
        await _player.stop();
      }
      await _resourceRepo.deleteResource(resource);
      _resources.removeWhere((e) => e.resourceId == resource.resourceId);
      notifyListeners();
    } on Exception catch (e) {
      _error = e.toString();
      _logger.warning(_error);
      notifyListeners();
    }
  }

  Future downloadMedia(Resource resource) async {
    try {
      _downloading = resource.resourceId;
      notifyListeners();
      await resource.downloadMedia();
      _downloading = '';
      load();
    } on Exception catch (e) {
      _error = e.toString();
      _logger.warning(e.toString);
      _downloading = '';
      notifyListeners();
    }
  }

  Future playResource(Resource resource, {int? index}) async {
    // THIS IS NOT RELIABLE
    //
    // // if a resource is being played at the moment
    // if (_player.playing) {
    //   // save its bookmark first
    //   await _saveBookmark();
    // }

    // currently playing the same resource
    if (currentResourceId == resource.resourceId) {
      // current playing the same item
      if (currentItemIndex == index) {
        // toggle play and pause
        _player.playing ? await _player.pause() : await _player.play();
      } else {
        // different item on the same resource selected
        await _player.seek(Duration.zero, index: index);
        await _player.play();
      }
    } else {
      // new resource selected
      await _player.stop();
      final sources = await resource.getAudioSource();
      await _player.setAudioSources(sources);
      // specific item was selected
      if (index != null) {
        // set initial index
        await _player.seek(Duration.zero, index: index);
      } else {
        // item not selected but resouce has bookmark
        if (resource.bookmark != null) {
          // apply bookmark
          await _player.seek(
            Duration(seconds: resource.bookmark!.position),
            index: resource.bookmark!.index,
          );
        }
      }
      await _player.play();
    }
  }

  Future seek(Duration duration) async => await _player.seek(duration);
  Future seekToStart() async => await _player.seek(Duration.zero);
  Future seekToEnd() async => await _player.seek(_player.duration);
  Future forward(int seconds) async =>
      await _player.seek(_player.position + Duration(seconds: seconds));
  Future playPause() async =>
      _player.playing ? await _player.pause() : await _player.play();
  Future stop() async => await _player.stop();

  Future _saveBookmark() async {
    try {
      final resource = _resources.firstWhere(
        (e) => e.resourceId == currentResourceId,
      );
      if (_player.currentIndex != null) {
        await resource.updateBookmark(
          _player.currentIndex!,
          _player.position.inSeconds,
        );
      }
    } catch (e) {
      _logger.warning('failed to save boomark: $e');
    }
  }

  Future _handleCompleted() async {}
}
