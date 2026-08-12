import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../models/event.dart';
import '../services/favorites_notifier.dart';

const String baseUrl = 'http://3.27.216.9:8080';
class DetailScreen extends StatefulWidget {
  final Event event;
  const DetailScreen({super.key, required this.event});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late FavoritesNotifier _favoritesNotifier;
  late PageController _pageController;
  int _currentPage = 0;

  // Video controllers for videos currently displayed by the carousel.
  final Map<int, VideoPlayerController> _videoControllers = {};
  final Map<int, Future<void>> _videoInitializations = {};

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _favoritesNotifier = FavoritesNotifier.instance;

    _initializeVideo(0);
  }

  bool _isVideo(String url) {
    return url.toLowerCase().endsWith('.mp4');
  }

  void _initializeVideo(int index) {
    final urls = widget.event.mediaUrls;

    if (index < 0 || index >= urls.length) return;
    if (!_isVideo(urls[index])) return;
    if (_videoControllers.containsKey(index)) return;

    final controller = VideoPlayerController.networkUrl(
      Uri.parse(baseUrl + urls[index]),
    );

    _videoControllers[index] = controller;
    _videoInitializations[index] = controller.initialize();
  }

  void _disposeVideo(int index) {
    final controller = _videoControllers.remove(index);
    _videoInitializations.remove(index);
    controller?.dispose();
  }

  @override
  void dispose() {
    _pageController.dispose();
    for (final controller in _videoControllers.values) {
      controller.dispose();
    }
    _videoControllers.clear();
    _videoInitializations.clear();

    super.dispose();
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year} '
        '${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildMedia(int index, {bool fullScreen = false}) {
    final url = widget.event.mediaUrls[index];

    if (_isVideo(url)) {
      _initializeVideo(index);

      final controller = _videoControllers[index]!;
      final initialization = _videoInitializations[index]!;

      return FutureBuilder<void>(
        future: initialization,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return const Center(
              child: Icon(
                Icons.broken_image,
                size: 50,
              ),
            );
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (controller.value.isPlaying) {
                controller.pause();
              } else {
                controller.play();
              }

              setState(() {});
            },
            child: Center(
              child: AspectRatio(
                aspectRatio: controller.value.aspectRatio,
                child: VideoPlayer(controller),
              ),
            ),
          );
        },
      );
    }
    return Image.network(
      baseUrl + url,
      fit: fullScreen ? BoxFit.contain : BoxFit.cover,
      width: double.infinity,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.broken_image,
        size: 50,
      ),
    );
  }

  void _showFullMediaCarousel(int initialIndex) {
    final urls = widget.event.mediaUrls;

    showDialog(
      context: context,
      builder: (_) => Dialog(
        insetPadding: EdgeInsets.zero,
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            PageView.builder(
              controller: PageController(initialPage: initialIndex),
              itemCount: urls.length,
              onPageChanged: (index) {
                _initializeVideo(index);
              },
              itemBuilder: (ctx, index) {
                return InteractiveViewer(
                  child: _buildMedia(
                    index,
                    fullScreen: true,
                  ),
                );
              },
            ),
            // Close button
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 32),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaCarousel() {
    final urls = widget.event.mediaUrls;

    if (urls.isEmpty) {
      return Container(
        height: 220,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.grey.shade300,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: Icon(Icons.image, size: 80, color: Colors.grey),
        ),
      );
    }

    return SizedBox(
      height: 220,
      width: double.infinity,
      child: Stack(
        children: [
          // Swipeable image gallery
          PageView.builder(
            controller: _pageController,
            itemCount: urls.length,
            onPageChanged: (index) {
              // Pause the video we just left.
              final previousController =
              _videoControllers[_currentPage];

              previousController?.pause();

              setState(() {
                _currentPage = index;
              });
              // Prepare the new video if necessary
              _initializeVideo(index);
            },
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () {
                  final url = urls[index];

                  if (_isVideo(url)) {
                    final controller = _videoControllers[index];

                    if (controller == null) {
                      _initializeVideo(index);
                      return;
                    }

                    if (controller.value.isPlaying) {
                      controller.pause();
                    } else {
                      controller.play();
                    }

                    setState(() {});
                  } else {
                    _showFullMediaCarousel(index);
                  }
                },
                child: _buildMedia(index),
              );
            },
          ),
          if (urls.length > 1)
            Positioned(
              bottom: 8,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(urls.length, (index) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _currentPage == index
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.4),
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.event.location),
        actions: [
          IconButton(icon: Icon(Icons.map),
            onPressed: () async {
              final query = Uri.encodeComponent(widget.event.location);
              final url = Uri.parse("https://www.google.com/maps/search/?api=1&query=$query");
              if (await canLaunchUrl(url)) {
                await launchUrl(url);
              } else {
                throw 'Could not launch $url';
              }
            },
          ),
          IconButton(
            icon: Icon(
              _favoritesNotifier.isFavorite(widget.event.id)
                  ? Icons.favorite
                  : Icons.favorite_border,
              color: Colors.red,
            ),
            onPressed: () {
              _favoritesNotifier.toggleFavorite(widget.event.id);
              setState(() {});
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              Text(
                "${widget.event.location} Buffet",
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),
              _buildMediaCarousel(),

              const SizedBox(height: 24),

              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [

                      Text(
                        "Uploader: ${widget.event.uploader}",
                        style: TextStyle(fontSize: 16),
                      ),

                      SizedBox(height: 10),

                      Text(
                        "Time: ${_formatDateTime(widget.event.time)}",
                        style: TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                "Telegram Details",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              Card( //card styled, making more user-attractive maybe
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    widget.event.txt,
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}