import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:video_player/video_player.dart';

class MediaTestScreen extends StatefulWidget {
  const MediaTestScreen({super.key});

  @override
  State<MediaTestScreen> createState() => _MediaTestScreenState();
}

class _MediaTestScreenState extends State<MediaTestScreen> {
  VideoPlayerController? _videoController;
  String _videoStatus = '未載入影片';
  String _lottieStatus = '未載入 Lottie';
  String _errorMessage = '';

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _playAssetVideo(String assetPath, String label) async {
    _videoController?.dispose();
    setState(() {
      _videoController = null;
      _videoStatus = '正在載入 $label...';
      _errorMessage = '';
    });

    try {
      final controller = VideoPlayerController.asset(assetPath);
      await controller.initialize();
      controller.setLooping(true);
      await controller.play();

      if (!mounted) {
        controller.dispose();
        return;
      }

      setState(() {
        _videoController = controller;
        _videoStatus =
            '影片播放中 ($label · ${controller.value.size.width.toInt()}x${controller.value.size.height.toInt()})';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _videoStatus = '影片載入失敗 ($label)';
        _errorMessage = 'Video Error ($assetPath):\n$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('多媒體獨立測試頁',
            style: TextStyle(color: Colors.cyanAccent)),
        backgroundColor: Colors.grey[900],
        iconTheme: const IconThemeData(color: Colors.cyanAccent),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('1. Lottie 動效測試 (good_man.json)',
                style: TextStyle(
                    color: Colors.yellowAccent,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              height: 180,
              decoration:
                  BoxDecoration(border: Border.all(color: Colors.white24)),
              child: Lottie.asset(
                'assets/images/first_emoti/good_man.json',
                repeat: true,
                onLoaded: (comp) {
                  if (!mounted) return;
                  setState(() => _lottieStatus =
                      'Lottie 載入成功 (${comp.duration.inMilliseconds}ms)');
                },
                errorBuilder: (context, error, stackTrace) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text('Lottie 失敗:\n$error',
                          style: const TextStyle(
                              color: Colors.redAccent, fontSize: 12)),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 4),
            Text(_lottieStatus,
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 24),
            const Text('2. 短片測試 (MP4 / MOV)',
                style: TextStyle(
                    color: Colors.yellowAccent,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ElevatedButton(
              style:
                  ElevatedButton.styleFrom(backgroundColor: Colors.cyan[800]),
              onPressed: () => _playAssetVideo(
                'assets/images/gift/monthly_card.mp4',
                'monthly_card.mp4',
              ),
              child: const Text('點擊載入並播放月卡影片 (MP4)',
                  style: TextStyle(color: Colors.white)),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              style:
                  ElevatedButton.styleFrom(backgroundColor: Colors.purple[800]),
              onPressed: () => _playAssetVideo(
                'assets/images/first_emoti/bad_laugh.mov',
                'bad_laugh.mov',
              ),
              child: const Text('點擊載入並播放 bad_laugh.mov',
                  style: TextStyle(color: Colors.white)),
            ),
            const SizedBox(height: 8),
            Container(
              height: 220,
              decoration:
                  BoxDecoration(border: Border.all(color: Colors.white24)),
              child: _videoController != null &&
                      _videoController!.value.isInitialized
                  ? Center(
                      child: AspectRatio(
                        aspectRatio: _videoController!.value.aspectRatio,
                        child: VideoPlayer(_videoController!),
                      ),
                    )
                  : Center(
                      child: Text(_videoStatus,
                          style: const TextStyle(color: Colors.white54))),
            ),
            if (_errorMessage.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(10),
                color: Colors.red[900]?.withValues(alpha: 0.5),
                child: Text(_errorMessage,
                    style:
                        const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}