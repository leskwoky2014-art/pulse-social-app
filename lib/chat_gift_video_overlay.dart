import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

// -----------------------------------------------------------------------------
// 禮物短片播放覆蓋層 (chat_gift_video_overlay.dart)
// 無外框、透明底、4:5 比例、送/收禮小頭像疊加於影片上方、播完自動結束/下一則
// -----------------------------------------------------------------------------
class ChatGiftVideoOverlay extends StatefulWidget {
  final Map activeGiftData;
  final int remainingQueueCount;
  final VoidCallback onSkip;
  final VoidCallback? onCompleted;
  final Widget Function(String imagePath, String emoji, {double size})?
      artworkBuilder;

  const ChatGiftVideoOverlay({
    super.key,
    required this.activeGiftData,
    required this.remainingQueueCount,
    required this.onSkip,
    this.onCompleted,
    this.artworkBuilder,
  });

  @override
  State<ChatGiftVideoOverlay> createState() => _ChatGiftVideoOverlayState();
}

class _ChatGiftVideoOverlayState extends State<ChatGiftVideoOverlay> {
  VideoPlayerController? _videoController;
  bool _isVideoReady = false;
  bool _hasCompletedOnce = false;
  Timer? _fallbackEndTimer;

  String get _giftId => (widget.activeGiftData['id'] ?? '').toString();

  String _resolveGiftVideoAsset() {
    final directPath = (widget.activeGiftData['giftVideo'] ?? '').toString();
    if (directPath.isNotEmpty) {
      if (directPath.startsWith('assets/videos/')) {
        return directPath.replaceFirst(
          'assets/videos/',
          'assets/images/gift/',
        );
      }
      return directPath;
    }
    final giftName = (widget.activeGiftData['giftName'] ?? '').toString();
    if (giftName.contains('月卡')) {
      return 'assets/images/gift/monthly_card.mp4';
    }
    if (giftName.contains('廣告卡')) {
      return 'assets/images/gift/ad_promotion_card.mp4';
    }
    if (giftName.contains('奶茶')) {
      return 'assets/images/gift/milk_tea_card.mp4';
    }
    if (giftName.contains('外賣')) {
      return 'assets/images/gift/delivery_card.mp4';
    }
    if (giftName.contains('名錶')) {
      return 'assets/images/gift/luxury_watch_card.mp4';
    }
    if (giftName.contains('跑車') || giftName.contains('超跑')) {
      return 'assets/images/gift/supercar_card.mp4';
    }
    if (giftName.contains('手袋')) {
      return 'assets/images/gift/handbag_card.mp4';
    }
    return '';
  }

  @override
  void initState() {
    super.initState();
    _initGiftVideo();
  }

  @override
  void didUpdateWidget(covariant ChatGiftVideoOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = (oldWidget.activeGiftData['id'] ?? '').toString();
    final oldPath = (oldWidget.activeGiftData['giftVideo'] ?? '').toString();
    final newPath = (widget.activeGiftData['giftVideo'] ?? '').toString();
    if (oldId != _giftId || oldPath != newPath) {
      _cleanupPlayback();
      _initGiftVideo();
    }
  }

  void _finishCurrentGift() {
    if (_hasCompletedOnce) return;
    _hasCompletedOnce = true;
    _fallbackEndTimer?.cancel();
    try {
      if (widget.onCompleted != null) {
        widget.onCompleted!();
      } else {
        widget.onSkip();
      }
    } catch (_) {}
  }

  Future<void> _initGiftVideo() async {
    _hasCompletedOnce = false;
    _fallbackEndTimer?.cancel();
    if (mounted) setState(() => _isVideoReady = false);
    _fallbackEndTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) _finishCurrentGift();
    });

    final assetPath = _resolveGiftVideoAsset();
    if (assetPath.isEmpty) return;

    final controller = VideoPlayerController.asset(assetPath);
    _videoController = controller;
    try {
      await controller.initialize();
      await controller.setLooping(false);
      await controller.setVolume(0.0);
      controller.addListener(_onVideoTick);
      final dur = controller.value.duration;
      if (dur > Duration.zero) {
        _fallbackEndTimer?.cancel();
        _fallbackEndTimer = Timer(
          dur + const Duration(milliseconds: 250),
          () {
            if (mounted) _finishCurrentGift();
          },
        );
      }
      if (!mounted || _videoController != controller) return;
      setState(() => _isVideoReady = true);
      await controller.play();
    } catch (e) {
      debugPrint('禮物影片載入失敗 ($assetPath): $e');
      if (mounted && _videoController == controller) {
        setState(() => _isVideoReady = false);
      }
    }
  }

  void _onVideoTick() {
    final controller = _videoController;
    if (!mounted || controller == null || !controller.value.isInitialized) {
      return;
    }
    final pos = controller.value.position;
    final dur = controller.value.duration;
    if (dur > Duration.zero &&
        pos >= dur - const Duration(milliseconds: 120) &&
        !_hasCompletedOnce) {
      _finishCurrentGift();
    }
  }

  void _cleanupPlayback() {
    _fallbackEndTimer?.cancel();
    final controller = _videoController;
    _videoController = null;
    if (controller != null) {
      controller.removeListener(_onVideoTick);
      controller.dispose();
    }
  }

  @override
  void dispose() {
    _cleanupPlayback();
    super.dispose();
  }

  Widget _defaultArtwork(String imagePath, String emoji, {double size = 64}) {
    if (imagePath.isNotEmpty) {
      return Image.asset(
        imagePath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Text(
          emoji,
          style: TextStyle(fontSize: size * 0.72),
        ),
      );
    }
    return Text(emoji, style: TextStyle(fontSize: size * 0.72));
  }

  Widget _buildOverlayAvatar({
    required String avatarUrl,
    required Color fallbackBgColor,
    required Color fallbackIconColor,
  }) {
    final String cleanUrl = avatarUrl.trim();
    if (cleanUrl.isNotEmpty) {
      return Container(
        width: 22,
        height: 22,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: fallbackBgColor,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white70, width: 0.8),
        ),
        child: CachedNetworkImage(
          imageUrl: cleanUrl,
          fit: BoxFit.cover,
          memCacheWidth: 96,
          memCacheHeight: 96,
          fadeInDuration: Duration.zero,
          fadeOutDuration: Duration.zero,
          placeholder: (_, __) => Icon(
            Icons.person,
            color: fallbackIconColor,
            size: 13,
          ),
          errorWidget: (_, __, ___) => Icon(
            Icons.person,
            color: fallbackIconColor,
            size: 13,
          ),
        ),
      );
    }
    return CircleAvatar(
      radius: 11,
      backgroundColor: fallbackBgColor,
      child: Icon(
        Icons.person,
        color: fallbackIconColor,
        size: 13,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String senderName =
        (widget.activeGiftData['senderName'] ?? '送禮人').toString();
    final String recipientName =
        (widget.activeGiftData['recipientName'] ?? '收禮人').toString();
    final String senderAvatarUrl = (widget.activeGiftData['senderAvatarUrl'] ??
            widget.activeGiftData['senderAvatar'] ??
            '')
        .toString();
    final String recipientAvatarUrl =
        (widget.activeGiftData['recipientAvatarUrl'] ??
                widget.activeGiftData['recipientAvatar'] ??
                '')
            .toString();
    final String giftEmoji =
        (widget.activeGiftData['giftEmoji'] ?? '🎁').toString();
    final String giftImage =
        (widget.activeGiftData['giftImage'] ?? '').toString();

    final controller = _videoController;
    final bool showVideo =
        _isVideoReady && controller != null && controller.value.isInitialized;

    return Positioned.fill(
      child: GestureDetector(
        onTap: () {
          _fallbackEndTimer?.cancel();
          _finishCurrentGift();
        },
        child: Container(
          color: Colors.transparent,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.62,
              maxWidth: MediaQuery.of(context).size.width * 0.86,
            ),
            child: AspectRatio(
              aspectRatio: 4 / 5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (showVideo)
                      FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: controller.value.size.width,
                          height: controller.value.size.height,
                          child: VideoPlayer(controller),
                        ),
                      )
                    else
                      Center(
                        child: widget.artworkBuilder != null
                            ? widget.artworkBuilder!(
                                giftImage,
                                giftEmoji,
                                size: 68,
                              )
                            : _defaultArtwork(
                                giftImage,
                                giftEmoji,
                                size: 68,
                              ),
                      ),
                    Positioned(
                      top: 10,
                      left: 10,
                      right: 10,
                      child: IgnorePointer(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildOverlayAvatar(
                                    avatarUrl: senderAvatarUrl,
                                    fallbackBgColor: const Color(0xFFFF4B2B),
                                    fallbackIconColor: Colors.white,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    senderName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.favorite_rounded,
                              color: Color(0xFFFF4B2B),
                              size: 16,
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    recipientName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  _buildOverlayAvatar(
                                    avatarUrl: recipientAvatarUrl,
                                    fallbackBgColor: const Color(0xFFFFD200),
                                    fallbackIconColor: Colors.black,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}