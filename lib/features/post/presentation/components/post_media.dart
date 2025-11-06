import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';

class PostMedia extends StatefulWidget {
  final String mediaType;
  final String mediaUrl;
  const PostMedia({super.key, required this.mediaType, required this.mediaUrl});

  @override
  State<PostMedia> createState() => _PostMediaState();
}

class _PostMediaState extends State<PostMedia> {
  VideoPlayerController? _v;
  ChewieController? _chewie;

  @override
  void initState() {
    super.initState();
    if (widget.mediaType == 'video' && widget.mediaUrl.isNotEmpty) {
      _v = VideoPlayerController.networkUrl(Uri.parse(widget.mediaUrl));
      _v!.initialize().then((_) {
        _chewie = ChewieController(videoPlayerController: _v!, autoPlay: false, looping: false);
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _v?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.mediaType) {
      case 'image':
        return CachedNetworkImage(
          imageUrl: widget.mediaUrl,
          height: 430,
          width: double.infinity,
          fit: BoxFit.cover,
        );
      case 'video':
        if (_chewie == null || !_v!.value.isInitialized) {
          return const SizedBox(height: 430, child: Center(child: CircularProgressIndicator()));
        }
        return SizedBox(height: 430, width: double.infinity, child: Chewie(controller: _chewie!));
      default:
        return const SizedBox.shrink();
    }
  }
}
