import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'app_shared_state.dart';

class GroupMediaEditorResult {
  final XFile? coverFile;
  final Uint8List? coverBytes;
  final String coverName;
  final double coverScale;
  final Offset coverOffset;
  final bool coverIsBakedPng;

  final XFile? videoFile;
  final String videoName;
  final double videoScale;
  final Offset videoOffset;

  const GroupMediaEditorResult({
    this.coverFile,
    this.coverBytes,
    this.coverName = '',
    this.coverScale = 1.0,
    this.coverOffset = Offset.zero,
    this.coverIsBakedPng = false,
    this.videoFile,
    this.videoName = '',
    this.videoScale = 1.0,
    this.videoOffset = Offset.zero,
  });
}

class GroupMediaEditorScreen extends StatefulWidget {
  final String groupTitle;
  final String venueLabel;
  final int initialMode;
  final XFile? initialCoverFile;
  final Uint8List? initialCoverBytes;
  final String initialCoverName;
  final double initialCoverScale;
  final Offset initialCoverOffset;
  final XFile? initialVideoFile;
  final String initialVideoName;
  final double initialVideoScale;
  final Offset initialVideoOffset;

  const GroupMediaEditorScreen({
    super.key,
    required this.groupTitle,
    required this.venueLabel,
    this.initialMode = 0,
    this.initialCoverFile,
    this.initialCoverBytes,
    this.initialCoverName = '',
    this.initialCoverScale = 1.0,
    this.initialCoverOffset = Offset.zero,
    this.initialVideoFile,
    this.initialVideoName = '',
    this.initialVideoScale = 1.0,
    this.initialVideoOffset = Offset.zero,
  });

  @override
  State<GroupMediaEditorScreen> createState() => _GroupMediaEditorScreenState();
}

class _GroupMediaEditorScreenState extends State<GroupMediaEditorScreen> {
  final ImagePicker _picker = ImagePicker();

  late int _mode; // 0 = 照片頁, 1 = 短片頁
  int _pressedAction = -1; // -1 無, 0 照片頁, 1 換照片, 2 短片頁, 3 換短片

  XFile? _coverFile;
  Uint8List? _coverBytes;
  String _coverName = '';
  double _coverScale = 1.0;
  Offset _coverOffset = Offset.zero;

  XFile? _videoFile;
  String _videoName = '';
  double _videoScale = 1.0;
  Offset _videoOffset = Offset.zero;

  VideoPlayerController? _videoCtrl;
  bool _isVideoReady = false;
  bool _isDisposingVideo = false;
  bool _showFeedOverlayGuide = true;
  final GlobalKey _coverStageKey = GlobalKey();
  bool _coverTransformDirty = false;
  Uint8List? _bakedCoverBytes;
  bool _isFinishing = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _coverFile = widget.initialCoverFile;
    _coverBytes = widget.initialCoverBytes;
    _coverName = widget.initialCoverName;
    _coverScale = widget.initialCoverScale.clamp(0.6, 2.2);
    _coverOffset = widget.initialCoverOffset;

    _videoFile = widget.initialVideoFile;
    _videoName = widget.initialVideoName;
    _videoScale = widget.initialVideoScale.clamp(0.6, 2.2);
    _videoOffset = widget.initialVideoOffset;

    if (_videoFile != null) {
      _loadVideo(_videoFile!);
    }
  }

  @override
  void dispose() {
    _disposeVideo();
    super.dispose();
  }

  void _onVideoControllerTick() {
    if (!mounted || _isDisposingVideo) return;
    final ctrl = _videoCtrl;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (_mode != 1) return;

    final pos = ctrl.value.position;
    final dur = ctrl.value.duration;
    if (dur > Duration.zero &&
        pos >= dur - const Duration(milliseconds: 120)) {
      ctrl.seekTo(Duration.zero);
      if (!ctrl.value.isPlaying) {
        ctrl.play();
      }
    } else if (!ctrl.value.isPlaying && !ctrl.value.isBuffering) {
      ctrl.setLooping(true);
      ctrl.play();
    }
  }

  void _disposeVideo() {
    _isDisposingVideo = true;
    final ctrl = _videoCtrl;
    _videoCtrl = null;
    _isVideoReady = false;
    if (ctrl != null) {
      ctrl.removeListener(_onVideoControllerTick);
      ctrl.setVolume(0);
      ctrl.pause();
      ctrl.dispose();
    }
    _isDisposingVideo = false;
  }

  Future<void> _loadVideo(XFile file) async {
    _disposeVideo();
    try {
      final VideoPlayerController ctrl = kIsWeb
          ? VideoPlayerController.networkUrl(Uri.parse(file.path))
          : VideoPlayerController.file(File(file.path));
      _videoCtrl = ctrl;
      await ctrl.initialize();
      if (!mounted || _videoCtrl != ctrl) {
        ctrl.dispose();
        return;
      }
      await ctrl.setLooping(true);
      await ctrl.setVolume(0.6);
      ctrl.addListener(_onVideoControllerTick);
      if (_mode == 1) {
        await ctrl.seekTo(Duration.zero);
        await ctrl.play();
      } else {
        await ctrl.pause();
      }
      if (mounted) {
        setState(() {
          _isVideoReady = true;
        });
      }
    } catch (e) {
      debugPrint('❌ 編輯頁短片載入失敗: $e');
    }
  }

  Future<Uint8List?> _captureCoverStagePng() async {
    try {
      final RenderRepaintBoundary? boundary = _coverStageKey.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: 2.0);
      try {
        final byteData = await image.toByteData(format: ImageByteFormat.png);
        return byteData?.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } catch (e) {
      debugPrint('ℹ️ 活動封面裁切固化略過: $e');
      return null;
    }
  }

  Future<void> _bakeCoverIfDirtyInPhotoMode() async {
    if (_mode != 0 || _coverFile == null) return;
    final bool isDirty = _coverTransformDirty ||
        (_coverScale - 1.0).abs() > 0.001 ||
        _coverOffset.distance > 0.5;
    if (!isDirty) return;
    final Uint8List? baked = await _captureCoverStagePng();
    if (!mounted) return;
    if (baked != null && baked.isNotEmpty) {
      _bakedCoverBytes = baked;
    }
  }

  Future<void> _switchToMode(int targetMode) async {
    if (targetMode == 1) {
      await _bakeCoverIfDirtyInPhotoMode();
      if (!mounted) return;
    }
    setState(() {
      _mode = targetMode;
    });
    if (targetMode == 1) {
      if (_videoFile != null && (!_isVideoReady || _videoCtrl == null)) {
        await _loadVideo(_videoFile!);
      } else if (_videoCtrl != null && _videoCtrl!.value.isInitialized) {
        await _videoCtrl!.setLooping(true);
        await _videoCtrl!.setVolume(0.6);
        await _videoCtrl!.play();
      }
    } else {
      if (_videoCtrl != null && _videoCtrl!.value.isInitialized) {
        await _videoCtrl!.pause();
      }
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1080,
      );
      if (file == null || !mounted) return;
      Uint8List? bytes;
      if (kIsWeb) {
        bytes = await file.readAsBytes();
      }
      if (!mounted) return;
      setState(() {
        _mode = 0;
        _coverFile = file;
        _coverBytes = bytes;
        _coverName = file.name.isNotEmpty ? file.name : '封面照片';
        _coverScale = 1.0;
        _coverOffset = Offset.zero;
        _coverTransformDirty = false;
        _bakedCoverBytes = null;
      });
      if (_videoCtrl != null && _videoCtrl!.value.isInitialized) {
        await _videoCtrl!.pause();
      }
    } catch (e) {
      debugPrint('❌ 選取照片失敗: $e');
      if (mounted) {
        AppSharedState.instance.showTechBanner(
          '選取照片失敗',
          accentColor: const Color(0xFFFF4B2B),
        );
      }
    }
  }

  Future<void> _pickVideo() async {
    try {
      final XFile? file = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 60),
      );
      if (file == null || !mounted) return;
      await _bakeCoverIfDirtyInPhotoMode();
      if (!mounted) return;
      setState(() {
        _mode = 1;
        _videoFile = file;
        _videoName = file.name.isNotEmpty ? file.name : '介紹短片';
        _videoScale = 1.0;
        _videoOffset = Offset.zero;
      });
      await _loadVideo(file);
    } catch (e) {
      debugPrint('❌ 選取短片失敗: $e');
      if (mounted) {
        AppSharedState.instance.showTechBanner(
          '選取短片失敗',
          accentColor: const Color(0xFFFF4B2B),
        );
      }
    }
  }

  double get _currentScale => _mode == 0 ? _coverScale : _videoScale;

  void _setCurrentScale(double v) {
    setState(() {
      if (_mode == 0) {
        _coverScale = v.clamp(0.6, 2.2);
        _coverTransformDirty = true;
        _bakedCoverBytes = null;
      } else {
        _videoScale = v.clamp(0.6, 2.2);
      }
    });
  }

  Offset _clampOffset(Offset next) {
    return Offset(next.dx.clamp(-240.0, 240.0), next.dy.clamp(-360.0, 360.0));
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      if (_mode == 0) {
        _coverOffset = _clampOffset(_coverOffset + details.delta);
        _coverTransformDirty = true;
        _bakedCoverBytes = null;
      } else {
        _videoOffset = _clampOffset(_videoOffset + details.delta);
      }
    });
  }

  void _resetCurrentTransform() {
    setState(() {
      if (_mode == 0) {
        _coverScale = 1.0;
        _coverOffset = Offset.zero;
        _coverTransformDirty = false;
        _bakedCoverBytes = null;
      } else {
        _videoScale = 1.0;
        _videoOffset = Offset.zero;
      }
    });
  }

  void _fillFullFrame() {
    setState(() {
      if (_mode == 0) {
        _coverScale = 1.35;
        _coverOffset = Offset.zero;
        _coverTransformDirty = true;
        _bakedCoverBytes = null;
      } else {
        _videoScale = 1.45;
        _videoOffset = Offset.zero;
      }
    });
  }

  Future<void> _finishEditing() async {
    if (_isFinishing) return;
    _isFinishing = true;
    try {
      Uint8List? finalCoverBytes = _coverBytes;
      double finalCoverScale = _coverScale;
      Offset finalCoverOffset = _coverOffset;
      bool isBakedPng = false;

      final bool coverAdjusted = _coverFile != null &&
          (_coverTransformDirty ||
              (_coverScale - 1.0).abs() > 0.001 ||
              _coverOffset.distance > 0.5);

      if (coverAdjusted) {
        Uint8List? baked = _bakedCoverBytes;
        if (_mode == 0) {
          baked = await _captureCoverStagePng();
        }
        if (baked != null && baked.isNotEmpty) {
          finalCoverBytes = baked;
          finalCoverScale = 1.0;
          finalCoverOffset = Offset.zero;
          isBakedPng = true;
        }
      }

      _disposeVideo();
      if (!mounted) return;
      Navigator.pop(
        context,
        GroupMediaEditorResult(
          coverFile: _coverFile,
          coverBytes: finalCoverBytes,
          coverName: _coverName,
          coverScale: finalCoverScale,
          coverOffset: finalCoverOffset,
          coverIsBakedPng: isBakedPng,
          videoFile: _videoFile,
          videoName: _videoName,
          videoScale: _videoScale,
          videoOffset: _videoOffset,
        ),
      );
    } finally {
      _isFinishing = false;
    }
  }

  Widget _buildRawPhoto() {
    if (_coverBytes != null && _coverBytes!.isNotEmpty) {
      return Image.memory(_coverBytes!,
          fit: BoxFit.contain,
          errorBuilder: (c, e, s) => const SizedBox.shrink());
    }
    if (_coverFile == null) return const SizedBox.shrink();
    if (kIsWeb) {
      if (_coverFile!.path.isNotEmpty) {
        return Image.network(_coverFile!.path,
            fit: BoxFit.contain,
            errorBuilder: (c, e, s) => const SizedBox.shrink());
      }
      return const SizedBox.shrink();
    }
    if (_coverFile!.path.isNotEmpty) {
      return Image.file(File(_coverFile!.path),
          fit: BoxFit.contain,
          errorBuilder: (c, e, s) => const SizedBox.shrink());
    }
    return const SizedBox.shrink();
  }

  Widget _buildAmbientBackdrop() {
    if (_mode == 0 &&
        (_coverFile != null ||
            (_coverBytes != null && _coverBytes!.isNotEmpty))) {
      Widget bgImg;
      if (_coverBytes != null && _coverBytes!.isNotEmpty) {
        bgImg = Image.memory(_coverBytes!, fit: BoxFit.cover);
      } else if (!kIsWeb && _coverFile != null && _coverFile!.path.isNotEmpty) {
        bgImg = Image.file(File(_coverFile!.path), fit: BoxFit.cover);
      } else {
        return Container(color: const Color(0xFF14141A));
      }
      return Positioned.fill(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(
              Colors.black.withOpacity(0.55),
              BlendMode.darken,
            ),
            child: bgImg,
          ),
        ),
      );
    }

    if (_mode == 1 && _isVideoReady && _videoCtrl != null) {
      return Positioned.fill(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(
              Colors.black.withOpacity(0.55),
              BlendMode.darken,
            ),
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _videoCtrl!.value.size.width > 0
                    ? _videoCtrl!.value.size.width
                    : 16,
                height: _videoCtrl!.value.size.height > 0
                    ? _videoCtrl!.value.size.height
                    : 9,
                child: VideoPlayer(_videoCtrl!),
              ),
            ),
          ),
        ),
      );
    }

    return Positioned.fill(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1D1B2A), Color(0xFF0E0E12)],
          ),
        ),
      ),
    );
  }

  Widget _buildEditableStageContent() {
    if (_mode == 0) {
      if (_coverFile == null) {
        return _buildEmptyPlaceholder('尚未選擇封面照片', '點下方「換照片」從相簿選取');
      }
      return Transform.translate(
        offset: _coverOffset,
        child: Transform.scale(
          scale: _coverScale,
          child: _buildRawPhoto(),
        ),
      );
    } else {
      if (_videoFile == null) {
        return _buildEmptyPlaceholder('尚未選擇介紹短片', '點下方「換短片」從相簿選取');
      }
      final ctrl = _videoCtrl;
      if (!_isVideoReady || ctrl == null) {
        return _buildEmptyPlaceholder(
            _videoName.isNotEmpty ? _videoName : '載入短片中...', '請稍候');
      }
      return Transform.translate(
        offset: _videoOffset,
        child: Transform.scale(
          scale: _videoScale,
          child: AspectRatio(
            aspectRatio:
                ctrl.value.aspectRatio > 0 ? ctrl.value.aspectRatio : 9 / 16,
            child: VideoPlayer(ctrl),
          ),
        ),
      );
    }
  }

  Widget _buildEmptyPlaceholder(String title, String sub) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FaIcon(
          _mode == 0 ? FontAwesomeIcons.image : FontAwesomeIcons.video,
          color: Colors.white38,
          size: 40,
        ),
        const SizedBox(height: 10),
        Text(title,
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(sub, style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ],
    );
  }

  Widget _buildBottomActionText({
    required int actionId,
    required String label,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    final bool isHighlighted = _pressedAction == actionId ||
        (actionId == 0 && _mode == 0) ||
        (actionId == 2 && _mode == 1);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressedAction = actionId),
      onTapUp: (_) => setState(() => _pressedAction = -1),
      onTapCancel: () => setState(() => _pressedAction = -1),
      onTap: onTap,
      child: Text(
        label,
        style: TextStyle(
          color: isHighlighted ? activeColor : Colors.white,
          fontSize: 12.5,
          fontWeight: isHighlighted ? FontWeight.bold : FontWeight.normal,
          shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onPanUpdate: _onPanUpdate,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    key: _coverStageKey,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildAmbientBackdrop(),
                        Center(child: _buildEditableStageContent()),
                      ],
                    ),
                  ),
                  if (_showFeedOverlayGuide) ...[
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 88,
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withOpacity(0.55),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 150,
                      left: 16,
                      right: 76,
                      child: IgnorePointer(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '🎤 ${widget.groupTitle.isEmpty ? '精彩組局' : widget.groupTitle}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(color: Colors.black, blurRadius: 5)
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '📍 ${widget.venueLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                shadows: [
                                  Shadow(color: Colors.black, blurRadius: 5)
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          Positioned(
            top: 8,
            left: 8,
            right: 14,
            child: SafeArea(
              child: Container(
                color: Colors.transparent,
                child: Row(
                  children: [
                    IconButton(
                      icon: const FaIcon(FontAwesomeIcons.arrowLeft,
                          color: Colors.white, size: 16),
                      onPressed: () {
                        _disposeVideo();
                        Navigator.pop(context);
                      },
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => setState(
                          () => _showFeedOverlayGuide = !_showFeedOverlayGuide),
                      child: Text(
                        _showFeedOverlayGuide ? '遮罩:開' : '遮罩:關',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: _finishEditing,
                      child: const Text(
                        '完成',
                        style: TextStyle(
                          color: Color(0xFFFF4B2B),
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${_mode == 0 ? '照片' : '短片'}縮放：${_currentScale.toStringAsFixed(2)}x（可拖曳對齊）',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 4)
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            GestureDetector(
                              onTap: _fillFullFrame,
                              child: const Text(
                                '填滿',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    shadows: [
                                      Shadow(color: Colors.black, blurRadius: 4)
                                    ]),
                              ),
                            ),
                            const SizedBox(width: 10),
                            GestureDetector(
                              onTap: _resetCurrentTransform,
                              child: const Text(
                                '重設',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    shadows: [
                                      Shadow(color: Colors.black, blurRadius: 4)
                                    ]),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: Colors.white,
                        inactiveTrackColor: Colors.white24,
                        thumbColor: Colors.white,
                      ),
                      child: Slider(
                        value: _currentScale,
                        min: 0.6,
                        max: 2.2,
                        divisions: 32,
                        onChanged: _setCurrentScale,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildBottomActionText(
                          actionId: 0,
                          label: '照片頁',
                          activeColor: const Color(0xFFFFD200),
                          onTap: () => _switchToMode(0),
                        ),
                        _buildBottomActionText(
                          actionId: 1,
                          label: '換照片',
                          activeColor: const Color(0xFFFFD200),
                          onTap: _pickPhoto,
                        ),
                        _buildBottomActionText(
                          actionId: 2,
                          label: '短片頁',
                          activeColor: const Color(0xFFFF4B2B),
                          onTap: () => _switchToMode(1),
                        ),
                        _buildBottomActionText(
                          actionId: 3,
                          label: '換短片',
                          activeColor: const Color(0xFFFF4B2B),
                          onTap: _pickVideo,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}