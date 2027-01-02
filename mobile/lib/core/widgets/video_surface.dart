import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../theme/app_colors.dart';

class VideoSurface extends StatefulWidget {
  const VideoSurface({
    super.key,
    this.stream,
    this.preview,
    this.mirror = false,
    this.onFirstFrame,
    this.early = false,
  });

  final Object? stream;
  final Widget? preview;
  final bool mirror;
  final VoidCallback? onFirstFrame;
  final bool early;

  @override
  State<VideoSurface> createState() => _VideoSurfaceState();
}

class _VideoSurfaceState extends State<VideoSurface> {
  RTCVideoRenderer? _renderer;
  var _ready = false;
  var _shown = false;

  MediaStream? get _media {
    final stream = widget.stream;
    return stream is MediaStream ? stream : null;
  }

  @override
  void initState() {
    super.initState();
    if (_media != null || widget.early) unawaited(_open());
  }

  Future<void> _open() async {
    final renderer = RTCVideoRenderer();
    _renderer = renderer;
    try {
      await renderer.initialize();
    } catch (_) {
      _renderer = null;
      return;
    }
    renderer.onFirstFrameRendered = _onFirstFrame;
    if (!mounted) {
      await renderer.dispose();
      return;
    }
    final media = _media;
    if (media != null) renderer.srcObject = media;
    setState(() => _ready = true);
  }

  void _onFirstFrame() {
    if (!mounted) return;
    widget.onFirstFrame?.call();
    if (!widget.early || _shown) return;
    setState(() => _shown = true);
  }

  @override
  void didUpdateWidget(VideoSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_media != null && _renderer == null) {
      unawaited(_open());
      return;
    }
    if (_ready && oldWidget.stream != widget.stream) {
      _renderer?.srcObject = _media;
      if (widget.early) _shown = false;
    }
  }

  @override
  void dispose() {
    final renderer = _renderer;
    if (renderer != null) {
      renderer.onFirstFrameRendered = null;
      unawaited(renderer.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(child: _picture(context));
  }

  Widget _picture(BuildContext context) {
    final sky = widget.early
        ? Theme.of(context).scaffoldBackgroundColor
        : AppColors.black;
    if (_media == null) {
      return widget.preview ?? ColoredBox(color: sky);
    }
    final renderer = _renderer;
    if (!_ready || renderer == null) {
      return ColoredBox(color: sky);
    }
    final view = RTCVideoView(
      renderer,
      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
      mirror: widget.mirror,
    );
    if (!widget.early) return view;
    final fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: sky),
        AnimatedOpacity(
          opacity: _shown ? 1 : 0,
          duration: fade,
          child: view,
        ),
      ],
    );
  }
}
