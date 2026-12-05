import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'app_shared_state.dart';
import 'wallet_screen.dart';

class CreateSquarePostScreen extends StatefulWidget {
  const CreateSquarePostScreen({super.key});
  @override
  State<CreateSquarePostScreen> createState() => _CreateSquarePostScreenState();
}

class _CreateSquarePostScreenState extends State<CreateSquarePostScreen> {
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _bgDark = Color(0xFF0A101A);
  static const List<String> _sensitiveKeywords = [
    '色情',
    '約炮',
    '援交',
    '裸聊',
    '賭博',
    '六合彩',
    '毒品',
    '冰毒',
    '大麻',
    '代開',
    '洗錢',
    '假證',
  ];

  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _captionController = TextEditingController();

  String _coverPath = '';
  XFile? _coverFile;
  Uint8List? _coverBytes;
  String _mediaPath = '';
  XFile? _mediaFile;
  Uint8List? _mediaBytes;
  String _mediaType = 'none';
  double _mediaScale = 1.0;
  double _mediaDx = 0.0;
  double _mediaDy = 0.0;
  bool _showMask = true;
  bool _isPublishing = false;

  bool get _isMonthlyCard => _shared.isMonthlyCardActive;

  String get _activeUid {
    final u = _shared.resolveActiveUserIdentity().trim();
    return u.isNotEmpty ? u : _shared.currentUserId.trim();
  }

  String get _activeName {
    final n = _shared.currentUserName.trim();
    return n.isNotEmpty ? n : '茶花';
  }

  String get _activeAvatarUrl {
    return _shared.resolveUserAvatarUrl({
      'id': _activeUid,
      'nickname': _activeName,
      'monthly_card_days': _shared.monthlyCardDays,
      'is_monthly_active': _shared.isMonthlyCardActive,
    }).trim();
  }

  @override
  void initState() {
    super.initState();
    _shared.addListener(_onSharedChanged);
    _shared.syncCurrentUserFromSession();
  }

  void _onSharedChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _shared.removeListener(_onSharedChanged);
    _captionController.dispose();
    super.dispose();
  }

  String? _findSensitiveWord(String text) {
    final lower = text.toLowerCase();
    for (final word in _sensitiveKeywords) {
      if (lower.contains(word.toLowerCase())) {
        return word;
      }
    }
    return null;
  }

  Future<void> _pickCoverImage() async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1080,
      );
      if (picked == null || !mounted) return;
      final Uint8List? bytes = kIsWeb ? await picked.readAsBytes() : null;
      if (!mounted) return;
      setState(() {
        _coverFile = picked;
        _coverBytes = bytes;
        _coverPath = picked.path;
        if (_mediaType == 'none') {
          _mediaType = 'image';
        }
      });
      await _openFullStageTrial(initialVideoMode: false);
    } catch (e) {
      debugPrint('❌ 選取封面照失敗: $e');
    }
  }

  Future<void> _pickVideoOrPhoto() async {
    try {
      final XFile? pickedVideo = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 60),
      );
      if (pickedVideo != null && mounted) {
        final Uint8List? bytes =
            kIsWeb ? await pickedVideo.readAsBytes() : null;
        if (!mounted) return;
        setState(() {
          _mediaFile = pickedVideo;
          _mediaBytes = bytes;
          _mediaPath = pickedVideo.path;
          _mediaType = 'video';
        });
        await _openFullStageTrial(initialVideoMode: true);
        return;
      }
      final XFile? pickedPhoto = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1080,
      );
      if (pickedPhoto != null && mounted) {
        final Uint8List? bytes =
            kIsWeb ? await pickedPhoto.readAsBytes() : null;
        if (!mounted) return;
        setState(() {
          _mediaFile = pickedPhoto;
          _mediaBytes = bytes;
          _mediaPath = pickedPhoto.path;
          _mediaType = 'image';
        });
        await _openFullStageTrial(initialVideoMode: false);
      }
    } catch (e) {
      debugPrint('❌ 選取視頻/照片失敗: $e');
    }
  }

  Widget _buildImageWidget({
    required String path,
    Uint8List? bytes,
    BoxFit fit = BoxFit.cover,
  }) {
    if (kIsWeb && bytes != null && bytes.isNotEmpty) {
      return Image.memory(bytes, fit: fit);
    }
    if (path.startsWith('http') || path.startsWith('blob:') || kIsWeb) {
      return CachedNetworkImage(
        imageUrl: path,
        fit: fit,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
        errorWidget: (_, __, ___) => const Center(
          child: Icon(Icons.image_not_supported_outlined, color: _neonCyan),
        ),
      );
    }
    return Image.file(
      File(path),
      fit: fit,
      errorBuilder: (_, __, ___) => const Center(
        child: Icon(Icons.image_not_supported_outlined, color: _neonCyan),
      ),
    );
  }

  Future<String> _uploadFileToSupabase({
    required XFile? file,
    required Uint8List? cachedBytes,
    required String fallbackPath,
    required bool isVideo,
  }) async {
    if (fallbackPath.startsWith('http')) {
      return fallbackPath;
    }
    if (file == null && (cachedBytes == null || cachedBytes.isEmpty)) {
      return '';
    }
    final String resolvedPath = isVideo
        ? await _shared.optimizeSquareVideoForUpload(
            file?.path.isNotEmpty == true ? file!.path : fallbackPath)
        : (file?.path.isNotEmpty == true ? file!.path : fallbackPath);

    final String lower = '${file?.name ?? ''} $resolvedPath'.toLowerCase();
    String ext = isVideo ? 'mp4' : 'png';
    for (final e in ['jpg', 'jpeg', 'png', 'webp', 'mp4', 'mov', 'webm']) {
      if (lower.contains('.$e')) {
        ext = e;
        break;
      }
    }
    final String ownerFolder = _activeUid.isNotEmpty ? _activeUid : 'guest';
    final String objectPath =
        '$ownerFolder/${DateTime.now().microsecondsSinceEpoch}.$ext';
    final List<String> candidateBuckets = isVideo
        ? const ['group-videos', 'post-media', 'group-covers']
        : const ['group-covers', 'post-media', 'group-videos'];
    for (final bucket in candidateBuckets) {
      try {
        if (kIsWeb) {
          final Uint8List data = (cachedBytes != null && cachedBytes.isNotEmpty)
              ? cachedBytes
              : await file!.readAsBytes();
          if (data.isEmpty) return '';
          await _supabase.storage.from(bucket).uploadBinary(
                objectPath,
                data,
                fileOptions: const FileOptions(upsert: true),
              );
        } else {
          if (resolvedPath.isEmpty) return '';
          final f = File(resolvedPath);
          if (!await f.exists()) return '';
          await _supabase.storage.from(bucket).upload(
                objectPath,
                f,
                fileOptions: const FileOptions(upsert: true),
              );
        }
        final publicUrl = _supabase.storage.from(bucket).getPublicUrl(objectPath);
        debugPrint('✅ 上傳至 Supabase Storage [$bucket]: $publicUrl');
        return publicUrl;
      } catch (e) {
        debugPrint('ℹ️ Bucket [$bucket] 上傳嘗試略過: $e');
      }
    }
    return '';
  }

  Future<bool> _insertPostWithFallback(Map<String, dynamic> payload) async {
    final Map<String, dynamic> current = Map<String, dynamic>.from(payload);
    for (int attempt = 0; attempt < 8; attempt++) {
      try {
        await _supabase.from('posts').insert(current);
        debugPrint('✅ 成功寫入 Supabase posts');
        return true;
      } on PostgrestException catch (e) {
        final match = RegExp(r"Could not find the '([^']+)' column")
            .firstMatch(e.message);
        if (e.code == 'PGRST204' && match != null) {
          final missingCol = match.group(1)!;
          if (current.containsKey(missingCol)) {
            debugPrint('ℹ️ posts 缺少欄位 [$missingCol]，自動略過該欄位重試');
            current.remove(missingCol);
            continue;
          }
        }
        debugPrint('❌ 寫入 Supabase posts 失敗: $e');
        return false;
      } catch (e) {
        debugPrint('❌ 寫入 Supabase posts 失敗: $e');
        return false;
      }
    }
    return false;
  }

  Future<void> _openFullStageTrial({bool? initialVideoMode}) async {
    String tempCoverPath = _coverPath;
    XFile? tempCoverFile = _coverFile;
    Uint8List? tempCoverBytes = _coverBytes;
    String tempMediaPath = _mediaPath;
    XFile? tempMediaFile = _mediaFile;
    Uint8List? tempMediaBytes = _mediaBytes;
    String tempMediaType = _mediaType;
    double tempScale = _mediaScale.clamp(0.8, 2.0);
    double tempDx = _mediaDx;
    double tempDy = _mediaDy;
    bool tempMask = _showMask;
    bool isVideoMode = initialVideoMode ?? (_mediaType == 'video');
    bool isPaused = false;
    VideoPlayerController? videoCtrl;
    String boundUrl = '';

    void disposeVideo() {
      final ctrl = videoCtrl;
      videoCtrl = null;
      boundUrl = '';
      if (ctrl != null) {
        try {
          ctrl.setVolume(0);
          if (ctrl.value.isPlaying) ctrl.pause();
        } catch (_) {}
        try {
          ctrl.dispose();
        } catch (_) {}
      }
    }

    void bindVideo(String url, void Function(void Function()) refresh) {
      if (url.isEmpty) {
        disposeVideo();
        return;
      }
      if (boundUrl == url && videoCtrl != null) return;
      disposeVideo();
      boundUrl = url;
      isPaused = false;
      VideoPlayerController ctrl;
      try {
        ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
      } catch (e) {
        debugPrint('❌ 試看短片網址無效: $e');
        return;
      }
      videoCtrl = ctrl;
      ctrl.initialize().then((_) {
        if (!mounted || videoCtrl != ctrl || boundUrl != url) {
          try {
            ctrl.dispose();
          } catch (_) {}
          return;
        }
        try {
          ctrl.setLooping(true);
          ctrl.setVolume(1);
          ctrl.play().catchError((_) {});
        } catch (_) {}
        refresh(() {});
      }).catchError((e) {
        debugPrint('❌ 試看短片播放失敗: $e');
      });
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (stageContext) => StatefulBuilder(
          builder: (context, setStageState) {
            final String activePath = isVideoMode
                ? (tempMediaPath.isNotEmpty ? tempMediaPath : tempCoverPath)
                : (tempCoverPath.isNotEmpty ? tempCoverPath : tempMediaPath);
            final Uint8List? activeBytes = isVideoMode
                ? (tempMediaPath.isNotEmpty ? tempMediaBytes : tempCoverBytes)
                : (tempCoverPath.isNotEmpty ? tempCoverBytes : tempMediaBytes);
            if (isVideoMode && tempMediaPath.isNotEmpty) {
              bindVideo(tempMediaPath, setStageState);
            } else {
              disposeVideo();
            }
            final bool videoReady = isVideoMode &&
                videoCtrl != null &&
                videoCtrl!.value.isInitialized;
            return Scaffold(
              backgroundColor: Colors.black,
              appBar: AppBar(
                backgroundColor: Colors.black.withValues(alpha: 0.75),
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: Colors.white),
                  onPressed: () {
                    disposeVideo();
                    Navigator.pop(stageContext);
                  },
                ),
                title: const Text(
                  '全螢幕試看',
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
                actions: [
                  TextButton(
                    onPressed: () =>
                        setStageState(() => tempMask = !tempMask),
                    child: Text(
                      '遮罩:${tempMask ? "開" : "關"}',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      disposeVideo();
                      if (mounted) {
                        setState(() {
                          _coverPath = tempCoverPath;
                          _coverFile = tempCoverFile;
                          _coverBytes = tempCoverBytes;
                          _mediaPath = tempMediaPath;
                          _mediaFile = tempMediaFile;
                          _mediaBytes = tempMediaBytes;
                          _mediaType = tempMediaType;
                          _mediaScale = tempScale;
                          _mediaDx = tempDx;
                          _mediaDy = tempDy;
                          _showMask = tempMask;
                        });
                      }
                      Navigator.pop(stageContext);
                    },
                    child: const Text(
                      '完成',
                      style: TextStyle(
                        color: _neonCyan,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              body: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (videoReady) {
                        setStageState(() {
                          if (videoCtrl!.value.isPlaying) {
                            videoCtrl!.pause();
                            isPaused = true;
                          } else {
                            videoCtrl!.play();
                            isPaused = false;
                          }
                        });
                      }
                    },
                    onPanUpdate: (d) {
                      setStageState(() {
                        tempDx = (tempDx + d.delta.dx).clamp(-160.0, 160.0);
                        tempDy = (tempDy + d.delta.dy).clamp(-220.0, 220.0);
                      });
                    },
                    child: activePath.isNotEmpty ||
                            (activeBytes != null && activeBytes.isNotEmpty)
                        ? Transform.translate(
                            offset: Offset(tempDx, tempDy),
                            child: Transform.scale(
                              scale: tempScale,
                              child: videoReady
                                  ? SizedBox.expand(
                                      child: FittedBox(
                                        fit: BoxFit.cover,
                                        child: SizedBox(
                                          width: videoCtrl!.value.size.width > 0
                                              ? videoCtrl!.value.size.width
                                              : 16,
                                          height:
                                              videoCtrl!.value.size.height > 0
                                                  ? videoCtrl!.value.size.height
                                                  : 9,
                                          child: VideoPlayer(videoCtrl!),
                                        ),
                                      ),
                                    )
                                  : _buildImageWidget(
                                      path: activePath,
                                      bytes: activeBytes,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          )
                        : const Center(
                            child: Text(
                              '尚未選擇照片或短片，請點下方「換照片／換短片」',
                              style: TextStyle(color: _neonCyan, fontSize: 13),
                            ),
                          ),
                  ),
                  if (tempMask)
                    IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.45),
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.82),
                            ],
                            stops: const [0.0, 0.35, 1.0],
                          ),
                        ),
                      ),
                    ),
                  if (isPaused && videoReady)
                    IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                            border: Border.all(color: _neonCyan),
                          ),
                          child: const Icon(Icons.play_arrow_rounded,
                              color: _neonCyan, size: 34),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 112,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '✨ ${_captionController.text.trim().isNotEmpty ? _captionController.text.trim() : "精彩動態"}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 6)
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '📍 $_activeName',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 6)
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${isVideoMode ? "短片" : "照片"}縮放：${tempScale.toStringAsFixed(2)}x（可拖曳對齊）',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                shadows: [
                                  Shadow(color: Colors.black, blurRadius: 4)
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: () =>
                                      setStageState(() => tempScale = 1.35),
                                  child: const Text('填滿',
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 12)),
                                ),
                                const SizedBox(width: 12),
                                GestureDetector(
                                  onTap: () => setStageState(() {
                                    tempScale = 1.0;
                                    tempDx = 0.0;
                                    tempDy = 0.0;
                                  }),
                                  child: const Text('重設',
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 12)),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Slider(
                          value: tempScale,
                          min: 0.8,
                          max: 2.0,
                          activeColor: Colors.white,
                          inactiveColor: Colors.white30,
                          onChanged: (v) => setStageState(() => tempScale = v),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: Container(
                color: Colors.black,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    TextButton(
                      onPressed: () => setStageState(() => isVideoMode = false),
                      child: Text(
                        '照片頁',
                        style: TextStyle(
                          color: !isVideoMode ? _neonCyan : Colors.white70,
                          fontWeight:
                              !isVideoMode ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final XFile? p = await _picker.pickImage(
                            source: ImageSource.gallery);
                        if (p != null) {
                          final b = kIsWeb ? await p.readAsBytes() : null;
                          setStageState(() {
                            tempCoverFile = p;
                            tempCoverBytes = b;
                            tempCoverPath = p.path;
                            if (tempMediaType == 'none') {
                              tempMediaType = 'image';
                            }
                            isVideoMode = false;
                          });
                        }
                      },
                      child: const Text('換照片',
                          style: TextStyle(color: Colors.white70)),
                    ),
                    TextButton(
                      onPressed: () => setStageState(() => isVideoMode = true),
                      child: Text(
                        '短片頁',
                        style: TextStyle(
                          color: isVideoMode ? _neonCyan : Colors.white70,
                          fontWeight:
                              isVideoMode ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final XFile? v = await _picker.pickVideo(
                            source: ImageSource.gallery);
                        if (v != null) {
                          disposeVideo();
                          final b = kIsWeb ? await v.readAsBytes() : null;
                          setStageState(() {
                            tempMediaFile = v;
                            tempMediaBytes = b;
                            tempMediaPath = v.path;
                            tempMediaType = 'video';
                            isVideoMode = true;
                          });
                        }
                      },
                      child: const Text('換短片',
                          style: TextStyle(color: Colors.white70)),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    disposeVideo();
  }

  Future<void> _submitPost() async {
    if (_isPublishing) return;

    final String text = _captionController.text.trim();
    final String? hitSensitive = _findSensitiveWord(text);
    if (hitSensitive != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('內容包含違規或敏感詞彙「$hitSensitive」，請修改後再發布'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }

    final bool hasCover =
        _coverPath.isNotEmpty || (_coverBytes != null && _coverBytes!.isNotEmpty);
    final bool hasMedia =
        _mediaPath.isNotEmpty || (_mediaBytes != null && _mediaBytes!.isNotEmpty);
    if (!hasCover && !hasMedia) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('請先選擇照片或短片後再發布'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }

    setState(() => _isPublishing = true);
    try {
      await _shared.syncCurrentUserFromSession();
      final String finalCaption = text.isNotEmpty
          ? text
          : (_mediaType == 'video' ? '分享一段精彩短片 ✨' : '分享一張生活照片 ✨');

      String uploadedCoverUrl = '';
      if (hasCover) {
        uploadedCoverUrl = await _uploadFileToSupabase(
          file: _coverFile,
          cachedBytes: _coverBytes,
          fallbackPath: _coverPath,
          isVideo: false,
        );
      }

      String uploadedVideoUrl = '';
      if (_mediaType == 'video' && hasMedia) {
        uploadedVideoUrl = await _uploadFileToSupabase(
          file: _mediaFile,
          cachedBytes: _mediaBytes,
          fallbackPath: _mediaPath,
          isVideo: true,
        );
      } else if (_mediaType == 'image' &&
          uploadedCoverUrl.isEmpty &&
          hasMedia) {
        uploadedCoverUrl = await _uploadFileToSupabase(
          file: _mediaFile,
          cachedBytes: _mediaBytes,
          fallbackPath: _mediaPath,
          isVideo: false,
        );
      }

      final String newId = DateTime.now().millisecondsSinceEpoch.toString();
      final String uid = _activeUid;
      final String uname = _activeName;
      final String avatar = _activeAvatarUrl;

      final Map<String, dynamic> dbPayload = {
        'id': newId,
        'user_id': uid,
        'username': uname,
        'avatar_url': avatar,
        'caption': finalCaption,
        'likes_count': 0,
        'comments_count': 0,
        'is_followed': true,
        'is_friend': true,
        'is_in_group': true,
        'has_ad': false,
        'has_monthly_card': _isMonthlyCard,
        'views_count': 0,
        'media_scale': _mediaScale,
        'media_dx': _mediaDx,
        'media_dy': _mediaDy,
        'show_mask': _showMask,
      };
      if (uploadedCoverUrl.isNotEmpty) {
        dbPayload['cover_url'] = uploadedCoverUrl;
      }
      if (uploadedVideoUrl.isNotEmpty) {
        dbPayload['video_url'] = uploadedVideoUrl;
      }

      final bool cloudSaved = await _insertPostWithFallback(dbPayload);
      final Map<String, dynamic> localPost = {
        'id': newId,
        'userId': uid,
        'username': uname,
        'avatarUrl': avatar,
        'coverPath': uploadedCoverUrl.isNotEmpty ? uploadedCoverUrl : _coverPath,
        'mediaPath': uploadedVideoUrl.isNotEmpty ? uploadedVideoUrl : _mediaPath,
        'mediaType': _mediaType,
        'mediaScale': _mediaScale,
        'mediaDx': _mediaDx,
        'mediaDy': _mediaDy,
        'showMask': _showMask,
        'caption': finalCaption,
        'likesCount': 0,
        'likedByUsers': [],
        'commentsList': [],
        'isLiked': false,
        'isFollowed': true,
        'isFriend': true,
        'isInGroup': true,
        'hasAd': false,
        'hasMonthlyCard': _isMonthlyCard,
        'views': 0,
        'isRead': false,
      };
      _shared.latestCloudMsgByCardId['square_new_post_$newId'] = {
        ...localPost,
        'cloudSaved': cloudSaved,
        'videoUploaded': uploadedVideoUrl.isNotEmpty,
      };
      if (!mounted) return;
      Navigator.pop(context, {
        'postId': newId,
        'post': localPost,
        'cloudSaved': cloudSaved,
        'videoUploaded': uploadedVideoUrl.isNotEmpty,
      });
    } finally {
      if (mounted) {
        setState(() => _isPublishing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _bgDark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: _neonCyan),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '發布新動態 / 靈感',
          style: TextStyle(
            color: _neonCyan,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '選擇上傳媒體：',
              style: TextStyle(
                color: _neonCyan,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: _pickCoverImage,
                    child: Container(
                      height: 88,
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _coverPath.isNotEmpty
                              ? _neonCyan
                              : _neonCyan.withValues(alpha: 0.25),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _coverPath.isNotEmpty
                          ? _buildImageWidget(
                              path: _coverPath,
                              bytes: _coverBytes,
                              fit: BoxFit.cover,
                            )
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.image, color: _neonCyan, size: 24),
                                SizedBox(height: 4),
                                Text('封面照片',
                                    style: TextStyle(
                                        color: _neonCyan, fontSize: 11)),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: _pickVideoOrPhoto,
                    child: Container(
                      height: 88,
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _mediaPath.isNotEmpty
                              ? _neonCyan
                              : _neonCyan.withValues(alpha: 0.25),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _mediaType == 'video'
                                ? Icons.videocam
                                : Icons.video_collection,
                            color: _neonCyan,
                            size: 24,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _mediaPath.isNotEmpty
                                ? (_mediaType == 'video' ? '已選短片' : '已選照片')
                                : '視頻 / 照片先',
                            style: const TextStyle(
                                color: _neonCyan, fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: _neonCyan.withValues(alpha: 0.55)),
                  backgroundColor: Colors.black45,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => _openFullStageTrial(),
                icon: const Icon(Icons.crop_free_rounded,
                    color: _neonCyan, size: 18),
                label: Text(
                  '進入全螢幕試看（縮放 ${_mediaScale.toStringAsFixed(2)}x · 遮罩:${_showMask ? "開" : "關"}）',
                  style: const TextStyle(color: _neonCyan, fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _captionController,
              maxLines: 4,
              style: const TextStyle(color: _neonCyan, fontSize: 13),
              decoration: InputDecoration(
                hintText: '分享你的想法，靈感，知識，經驗，經歷，或本周去哪裡？ (#話題)',
                hintStyle: TextStyle(color: _neonCyan.withValues(alpha: 0.45)),
                filled: true,
                fillColor: Colors.black54,
                border: const OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(10)),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '推廣權重與特權設定：',
              style: TextStyle(
                color: _neonCyan,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _neonCyan.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.card_membership,
                      color: _neonCyan, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _isMonthlyCard
                          ? '👑 月卡會員專屬曝光加權 (已自動啟用)'
                          : '⚠️ 您當前不是月卡會員，無法享有優先曝光',
                      style: const TextStyle(color: _neonCyan, fontSize: 12),
                    ),
                  ),
                  if (_isMonthlyCard)
                    const Icon(Icons.check_circle, color: _neonCyan, size: 18)
                  else
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0A2535),
                        side: const BorderSide(color: _neonCyan),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const WalletScreen(),
                          ),
                        );
                      },
                      child: const Text(
                        '+',
                        style: TextStyle(
                            color: _neonCyan,
                            fontSize: 16,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _neonCyan.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Icon(Icons.campaign_outlined,
                      color: _neonCyan.withValues(alpha: 0.75), size: 18),
                  const SizedBox(width: 8),
                  Text(
                    '廣告功能即將開放',
                    style: TextStyle(
                      color: _neonCyan.withValues(alpha: 0.85),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A2535),
                  side: const BorderSide(color: _neonCyan),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _isPublishing ? null : _submitPost,
                child: _isPublishing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            color: _neonCyan, strokeWidth: 2),
                      )
                    : const Text(
                        '確認正式發布',
                        style: TextStyle(
                          color: _neonCyan,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}