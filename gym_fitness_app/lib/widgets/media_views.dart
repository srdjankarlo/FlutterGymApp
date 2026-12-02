import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models/exercise_media_model.dart';

/// Shows one exercise photo or video. Videos play/pause on tap and pause
/// automatically when [active] becomes false (e.g. swiped away).
class ExerciseMediaView extends StatelessWidget {
  final ExerciseMediaModel media;
  final bool active;
  final BoxFit fit;
  final bool zoomable;

  const ExerciseMediaView({
    super.key,
    required this.media,
    this.active = true,
    this.fit = BoxFit.contain,
    this.zoomable = false,
  });

  @override
  Widget build(BuildContext context) {
    if (media.isVideo) {
      return VideoSlide(path: media.path, active: active);
    }
    final image = Image.file(
      File(media.path),
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stack) => const _MissingMedia(),
    );
    return zoomable ? InteractiveViewer(maxScale: 5, child: image) : image;
  }
}

class _MissingMedia extends StatelessWidget {
  const _MissingMedia();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined, size: 48, color: scheme.onSurfaceVariant),
          const SizedBox(height: 8),
          Text('File not found', style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class VideoSlide extends StatefulWidget {
  final String path;
  final bool active;

  const VideoSlide({super.key, required this.path, this.active = true});

  @override
  State<VideoSlide> createState() => _VideoSlideState();
}

class _VideoSlideState extends State<VideoSlide> {
  late final VideoPlayerController _controller;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.path));
    _controller.addListener(_onTick);
    _init();
  }

  Future<void> _init() async {
    try {
      await _controller.initialize();
      await _controller.setLooping(true);
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onTick() {
    // Rebuild so the play/pause icon follows the player state.
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant VideoSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active && _controller.value.isPlaying) _controller.pause();
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    if (!_ready) return;
    _controller.value.isPlaying ? _controller.pause() : _controller.play();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const _MissingMedia();
    if (!_ready) return const Center(child: CircularProgressIndicator());

    final playing = _controller.value.isPlaying;
    return GestureDetector(
      onTap: _toggle,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: _controller.value.aspectRatio,
              child: VideoPlayer(_controller),
            ),
          ),
          AnimatedOpacity(
            opacity: playing ? 0 : 1,
            duration: const Duration(milliseconds: 200),
            child: Container(
              decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
              padding: const EdgeInsets.all(12),
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 48),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: VideoProgressIndicator(
              _controller,
              allowScrubbing: true,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              colors: VideoProgressColors(
                playedColor: Theme.of(context).colorScheme.primary,
                bufferedColor: Colors.white38,
                backgroundColor: Colors.white24,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen swipeable viewer (pinch to zoom on photos).
class FullscreenMediaPage extends StatefulWidget {
  final List<ExerciseMediaModel> media;
  final int initialIndex;

  const FullscreenMediaPage({super.key, required this.media, this.initialIndex = 0});

  @override
  State<FullscreenMediaPage> createState() => _FullscreenMediaPageState();
}

class _FullscreenMediaPageState extends State<FullscreenMediaPage> {
  late final PageController _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1} / ${widget.media.length}'),
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: widget.media.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) => ExerciseMediaView(
          media: widget.media[i],
          active: i == _index,
          zoomable: true,
        ),
      ),
    );
  }
}
