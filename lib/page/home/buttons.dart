import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:go_router/go_router.dart' show GoRouterHelper;

import '../../model/webdav.dart';
import '../../util/constants.dart' show archiveUrl, librivoxUrl;
import '../../util/helpers.dart' show getSourceIcon, secsToHhMmSs;
import 'model.dart';

class SourceSelector extends StatelessWidget {
  final List<WebDavServer> _servers;
  const new({super.key, required this._servers});

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      alignmentOffset: Offset(-20.0, 20.0),
      menuChildren: <Widget>[
        // internet archive
        MenuItemButton(
          child: Row(
            spacing: 8.0,
            children: [Icon(getSourceIcon('archive.org')), Text('archive.org')],
          ),
          onPressed: () => context.push(
            Uri(
              path: "/web_browser",
              queryParameters: {'url': archiveUrl},
            ).toString(),
          ),
        ),
        // librivox
        MenuItemButton(
          child: Row(
            spacing: 8.0,
            children: [
              Icon(getSourceIcon('librivox.org')),
              Text('librivox.org'),
            ],
          ),
          onPressed: () => context.push(
            Uri(
              path: "/web_browser",
              queryParameters: {'url': librivoxUrl},
            ).toString(),
          ),
        ),
        // webdav servers
        ..._servers.map(
          (e) => MenuItemButton(
            child: Row(
              spacing: 8.0,
              children: [
                Icon(getSourceIcon(e.auth.method.name)),
                Text(e.title),
              ],
            ),
            onPressed: () => context.push(
              Uri(
                path: "/dav_browser",
                queryParameters: {'serverId': e.id.toString()},
              ).toString(),
            ),
          ),
        ),
        // register new webdav server
        MenuItemButton(
          child: Row(
            spacing: 8.0,
            children: [Icon(getSourceIcon('new')), Text('add WebDAV')],
          ),
          onPressed: () => context.push(
            Uri(
              path: "/dav_settings",
              queryParameters: {'server': librivoxUrl},
            ).toString(),
          ),
        ),
      ],
      builder: (context, controller, child) {
        return IconButton.filledTonal(
          onPressed: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
          icon: Icon(Icons.add),
          iconSize: 24,
          style: IconButton.styleFrom(
            fixedSize: const Size(56, 56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            backgroundColor: Theme.of(context).colorScheme.primaryContainer
                .withAlpha(100),
            foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        );
      },
    );
  }
}

class AudioControl extends StatefulWidget {
  final HomeViewModel model;
  const new({super.key, required this.model});
  @override
  State<AudioControl> createState() => _AudioControlState();
}

class _AudioControlState extends State<AudioControl> {
  bool _showSlider = false;
  Timer? _timer;
  double sliderPos = 0;
  bool sliderChg = false;

  @override
  void initState() {
    super.initState();
  }

  void showSlider() {
    setState(() {
      _showSlider = true;
      startTimer();
    });
  }

  void startTimer() {
    _timer = Timer(
      const Duration(seconds: 3),
      () => setState(() => _showSlider = false),
    );
  }

  void cancelTimer() {
    _timer?.cancel();
  }

  // provides safe value for the slider position during media switching
  double safeSliderPos() =>
      widget.model.duration != null &&
          sliderPos < widget.model.duration!.inSeconds.toDouble()
      ? sliderPos
      : 0.0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) {
        final buttonColor = Theme.of(context).colorScheme.onPrimaryContainer;
        return widget.model.processingState == ProcessingState.idle
            ? SizedBox()
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer
                      .withAlpha(200),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: _showSlider
                    // slider
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // current position
                          // Text('start', style: TextStyle(fontSize: 12)),
                          StreamBuilder(
                            stream: widget.model.positionStream.distinct(
                              (prev, next) => prev.inSeconds == next.inSeconds,
                            ),
                            builder: (context, snapshot) => SizedBox(
                              width: 60,
                              child: Text(
                                secsToHhMmSs(snapshot.data?.inSeconds),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          // slider
                          SizedBox(
                            height: 52,
                            width: 220,
                            child: StreamBuilder(
                              stream: widget.model.positionStream.distinct(
                                (prev, next) =>
                                    prev.inSeconds == next.inSeconds,
                              ),
                              builder:
                                  (context, AsyncSnapshot<Duration> snapshot) {
                                    if (snapshot.hasData &&
                                        sliderChg == false) {
                                      sliderPos = snapshot.data!.inSeconds
                                          .toDouble();
                                    }
                                    return Slider(
                                      value: safeSliderPos(),
                                      max:
                                          widget.model.duration?.inSeconds
                                              .toDouble() ??
                                          100000.0,
                                      divisions:
                                          widget.model.duration?.inSeconds
                                              .toInt() ??
                                          100000,
                                      label: secsToHhMmSs(sliderPos.toInt()),
                                      onChanged: (value) {
                                        setState(() {});
                                        sliderPos = value;
                                      },
                                      onChangeStart: (value) {
                                        sliderChg = true;
                                        cancelTimer();
                                      },
                                      onChangeEnd: (value) {
                                        sliderChg = false;
                                        widget.model.seek(
                                          Duration(seconds: value.toInt()),
                                        );
                                        startTimer();
                                      },
                                    );
                                  },
                            ),
                          ),
                          // media size
                          SizedBox(
                            width: 60,
                            child: Text(
                              textAlign: TextAlign.right,
                              secsToHhMmSs(
                                widget.model.duration?.inSeconds ?? 3600,
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          // Text('end', style: TextStyle(fontSize: 12)),
                        ],
                      )
                    // audio buttons
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 0,
                        children: [
                          IconButton(
                            onPressed: () => widget.model.stop(),
                            icon: Icon(Icons.stop_rounded, color: buttonColor),
                          ),
                          IconButton(
                            onPressed: () => widget.model.seekToStart(),
                            icon: Icon(
                              Icons.skip_previous_rounded,
                              color: buttonColor,
                            ),
                          ),
                          IconButton(
                            onPressed: () => widget.model.forward(-30),
                            icon: Icon(Icons.replay_30_rounded),
                          ),
                          IconButton(
                            onPressed: () => widget.model.playPause(),
                            icon: widget.model.playing
                                ? Icon(Icons.pause_rounded, color: buttonColor)
                                : Icon(
                                    Icons.play_arrow_rounded,
                                    color: buttonColor,
                                  ),
                            iconSize: 36,
                          ),
                          IconButton(
                            onPressed: () => widget.model.forward(30),
                            icon: Icon(
                              Icons.forward_30_rounded,
                              color: buttonColor,
                            ),
                          ),
                          IconButton(
                            onPressed: () => widget.model.seekToEnd(),
                            icon: Icon(
                              Icons.skip_next_rounded,
                              color: buttonColor,
                            ),
                          ),
                          IconButton(
                            onPressed: showSlider,
                            icon: Icon(
                              Icons.more_vert_rounded,
                              color: buttonColor,
                            ),
                          ),
                        ],
                      ),
              );
      },
    );
  }
}

class SleepTimer extends StatefulWidget {
  final AudioPlayer player;
  const new({super.key, required this.player});

  @override
  State<SleepTimer> createState() => _SleepTimerState();
}

class _SleepTimerState extends State<SleepTimer> {
  Timer? _timer;
  int remaining = 0;
  bool _playing = false;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.player.playingStream.listen((event) {
      setState(() => _playing = event);
    });
  }

  void _handleTimer() {
    if (_timer?.isActive != true) {
      // start timer with default timeout
      remaining = 30;
      _timer = Timer.periodic(
        Duration(minutes: 1),
        (_) => setState(() {
          remaining = remaining - 1;
          if (remaining <= 0) {
            _timer?.cancel();
            widget.player.stop();
          }
        }),
      );
    } else {
      // adjust timeout
      if (remaining <= 30 && remaining > 20) {
        remaining = 20;
      } else if (remaining <= 20 && remaining > 10) {
        remaining = 10;
      } else if (remaining <= 10 && remaining > 5) {
        remaining = 5;
      } else {
        remaining = 0;
        _timer?.cancel();
        widget.player.stop();
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    super.dispose();
    _timer?.cancel();
    _sub?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _timer?.isActive == true ? Text("$remaining") : SizedBox(),
        IconButton(
          icon: Icon(CupertinoIcons.moon_circle),
          onPressed: _playing ? _handleTimer : null,
        ),
      ],
    );
  }
}
