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
    this.onSize,
    this.onFirstFrame,
  });

  final Object? stream;
  final Widget? preview;
  final bool mirror;
  final void Function(int width, int height)? onSize;
  final VoidCallback? onFirstFrame;

  @override
  State<VideoSurface> createState() => _VideoSurfaceState();
}

class _VideoSurfaceState extends State<VideoSurface> {
  RTCVideoRenderer? _renderer;
  var _ready = false;

  MediaStream? get _media {
    final stream = widget.stream;
    return stream is MediaStream ? stream : null;
  }

  @override
  void initState() {
    super.initState();
    if (_media != null) unawaited(_open());
  }

  Future<void> _open() async {
    final renderer = RTCVideoRenderer();
    _renderer = renderer;
    await renderer.initialize();
    renderer.onResize = _onResize;
    renderer.onFirstFrameRendered = _onFirstFrame;
    if (!mounted) {
      await renderer.dispose();
      return;
    }
    renderer.srcObject = _media;
    setState(() => _ready = true);
    _onResize();
  }

  void _onFirstFrame() {
    widget.onFirstFrame?.call();
  }

  void _onResize() {
    final renderer = _renderer;
    if (renderer == null) return;
    final width = renderer.videoWidth;
    final height = renderer.videoHeight;
    if (width > 0 && height > 0) widget.onSize?.call(width, height);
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
      _renderer?.onFirstFrameRendered = _onFirstFrame;
    }
  }

  @override
  void dispose() {
    final renderer = _renderer;
    if (renderer != null) {
      renderer.onResize = null;
      renderer.onFirstFrameRendered = null;
      unawaited(renderer.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(child: _picture());
  }

  Widget _picture() {
    if (_media == null) {
      return widget.preview ?? const ColoredBox(color: AppColors.black);
    }
    final renderer = _renderer;
    if (!_ready || renderer == null) {
      return const ColoredBox(color: AppColors.black);
    }
    return RTCVideoView(
      renderer,
      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
      mirror: widget.mirror,
    );
  }
}
