import 'dart:io';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';

class EditAvatarScreen extends StatefulWidget {
  const EditAvatarScreen({super.key});
  @override
  State<EditAvatarScreen> createState() => _EditAvatarScreenState();
}

class _EditAvatarScreenState extends State<EditAvatarScreen> {
  static const Color _neonBlue = Color(0xFF00E5FF);
  static const Color _bgDark = Color(0xFF070C14);
  static const Color _cardDark = Color(0xFF0E1826);
  static const int _maxImageBytes = 5 * 1024 * 1024;
  static const double _previewCanvasSize = 220.0;
  static const double _maxNormOffset = 0.6;

  final SupabaseClient _supabase = Supabase.instance.client;
  final AppSharedState _shared = AppSharedState.instance;
  final ImagePicker _picker = ImagePicker();
  final GlobalKey _cropPreviewBoundaryKey = GlobalKey();

  String get _currentUserId =>
      _shared.resolveActiveUserIdentity().trim().isNotEmpty
          ? _shared.resolveActiveUserIdentity().trim()
          : _shared.currentUserId.trim();

  bool get _isVip => _shared.isMonthlyCardActive;

  Map _existingProfileRow = {};
  String _draftStaticUrl = '';
  String _draftDynamicUrl = '';
  String _draftSelectedType = 'static';
  final List<String> _draftPhotoUrls = ['', '', '', ''];
  bool _isLoading = false;

  XFile? _pendingImageFile;
  Uint8List? _pendingImageBytes;
  String _pendingTargetKind = 'static';
  int _pendingPhotoIndex = 0;
  double _adjustScale = 1.0;
  Offset _adjustOffset = Offset.zero;
  double _dynamicScale = 1.0;
  Offset _dynamicOffset = Offset.zero;
  bool _previewCircle = true;
  bool _isApplyingCrop = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentData();
  }

  Future<void> _loadCurrentData() async {
    if (_currentUserId.isEmpty) return;
    try {
      final data = await _supabase
          .from('profiles')
          .select()
          .eq('id', _currentUserId)
          .maybeSingle();
      if (data != null && mounted) {
        final Map row = data;
        setState(() {
          _existingProfileRow = row;
          _draftStaticUrl = (row['avatar_url'] as String?) ?? '';
          _draftDynamicUrl = (row['dynamic_avatar_url'] as String?) ?? '';
          final String activeType =
              (row['active_avatar_type'] as String?) ?? 'static';
          _draftSelectedType = (_isVip &&
                  activeType == 'dynamic' &&
                  _draftDynamicUrl.isNotEmpty)
              ? 'dynamic'
              : 'static';
          _dynamicScale =
              ((row['dynamic_avatar_scale'] as num?)?.toDouble() ?? 1.0)
                  .clamp(0.8, 2.8);
          final double rawDx =
              ((row['dynamic_avatar_dx'] as num?)?.toDouble() ?? 0.0);
          final double rawDy =
              ((row['dynamic_avatar_dy'] as num?)?.toDouble() ?? 0.0);
          final bool isLegacyPx = rawDx.abs() > 1.5 || rawDy.abs() > 1.5;
          final double normDx =
              (isLegacyPx ? rawDx / _previewCanvasSize : rawDx)
                  .clamp(-_maxNormOffset, _maxNormOffset);
          final double normDy =
              (isLegacyPx ? rawDy / _previewCanvasSize : rawDy)
                  .clamp(-_maxNormOffset, _maxNormOffset);
          _dynamicOffset = Offset(normDx, normDy);

          final rawPhotos = row['profile_photos'];
          if (rawPhotos is List) {
            for (int i = 0; i < 4; i++) {
              _draftPhotoUrls[i] =
                  i < rawPhotos.length ? (rawPhotos[i] ?? '').toString() : '';
            }
          }
        });
      }
    } catch (e) {
      debugPrint('❌ 讀取頭像與相片草稿失敗: $e');
    }
  }

  void _showToast(String msg, {bool isError = false}) {
    if (!mounted) return;
    _shared.showTechBanner(
      msg,
      accentColor:
          isError ? const Color(0xFFFF4B2B) : const Color(0xFF00E5FF),
    );
  }

  Future<Uint8List> _flattenToStaticFrame(
    Uint8List rawBytes, {
    int targetWidth = 720,
  }) async {
    try {
      final codec = await ui.instantiateImageCodec(
        rawBytes,
        targetWidth: targetWidth,
      );
      final frameInfo = await codec.getNextFrame();
      final byteData =
          await frameInfo.image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData != null) {
        return byteData.buffer.asUint8List();
      }
    } catch (e) {
      debugPrint('ℹ️ 單幀抽取轉檔略過: $e');
    }
    return rawBytes;
  }

  bool _isStaticImageFileName(String nameOrPath) {
    final lower = nameOrPath.toLowerCase();
    for (final badExt
        in const ['.mp4', '.mov', '.avi', '.mkv', '.webm', '.gif']) {
      if (lower.endsWith(badExt) || lower.contains('$badExt?')) {
        return false;
      }
    }
    return true;
  }

  Future<bool> _validateImageSize(XFile file, Uint8List bytes) async {
    int size = bytes.lengthInBytes;
    if (size <= 0) {
      try {
        size = await file.length();
      } catch (_) {}
    }
    if (size > _maxImageBytes) {
      _showToast('圖片超過5MB請重選', isError: true);
      return false;
    }
    return true;
  }

  Future<Uint8List?> _captureCroppedPreviewPng() async {
    try {
      final RenderObject? ro =
          _cropPreviewBoundaryKey.currentContext?.findRenderObject();
      if (ro is! RenderRepaintBoundary) return null;
      final ui.Image img = await ro.toImage(pixelRatio: 3.0);
      try {
        final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
        return byteData?.buffer.asUint8List();
      } finally {
        img.dispose();
      }
    } catch (e) {
      debugPrint('⚠️ 擷取裁切預覽失敗，將退回原圖: $e');
      return null;
    }
  }

  Future<String> _uploadToStorage({
    required XFile file,
    Uint8List? preloadedBytes,
    required String bucket,
    required String folder,
    required String defaultExt,
    bool forceDefaultExt = false,
  }) async {
    final String lower = '${file.name} ${file.path}'.toLowerCase();
    String ext = defaultExt;
    if (!forceDefaultExt) {
      for (var candidate in ['png', 'jpg', 'jpeg', 'webp']) {
        if (lower.contains('.$candidate')) {
          ext = candidate;
          break;
        }
      }
    }
    final String path = '$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';
    if (kIsWeb) {
      final Uint8List bytes = preloadedBytes ?? await file.readAsBytes();
      if (bytes.isEmpty) return '';
      await _supabase.storage.from(bucket).uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(upsert: true),
          );
    } else {
      if (preloadedBytes != null) {
        await _supabase.storage.from(bucket).uploadBinary(
              path,
              preloadedBytes,
              fileOptions: const FileOptions(upsert: true),
            );
      } else {
        final File f = File(file.path);
        if (!await f.exists()) return '';
        await _supabase.storage.from(bucket).upload(
              path,
              f,
              fileOptions: const FileOptions(upsert: true),
            );
      }
    }
    return _supabase.storage.from(bucket).getPublicUrl(path);
  }

  Future<void> _pickDraftStaticAvatar() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 78,
        maxWidth: 720,
        maxHeight: 960,
      );
      if (file == null || !mounted) return;
      if (!_isStaticImageFileName('${file.name} ${file.path}')) {
        _showToast('僅支援靜態PNG/JPG', isError: true);
        return;
      }
      Uint8List bytes = await file.readAsBytes();
      if (!await _validateImageSize(file, bytes)) return;
      bytes = await _flattenToStaticFrame(bytes, targetWidth: 720);
      if (!mounted) return;
      setState(() {
        _pendingImageFile = file;
        _pendingImageBytes = bytes;
        _pendingTargetKind = 'static';
        _pendingPhotoIndex = 0;
        _adjustScale = 1.0;
        _adjustOffset = Offset.zero;
        _previewCircle = true;
      });
    } catch (e) {
      debugPrint('❌ 選擇靜態頭像失敗: $e');
      _showToast('選擇圖片失敗請重試', isError: true);
    }
  }

  Future<void> _pickDraftDynamicAvatar() async {
    if (!_isVip) {
      _showToast('動態頭像需啟用月卡', isError: true);
      return;
    }
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 800,
        maxHeight: 1066,
      );
      if (file == null || !mounted) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!await _validateImageSize(file, bytes)) return;
      if (!mounted) return;
      setState(() {
        _pendingImageFile = file;
        _pendingImageBytes = bytes;
        _pendingTargetKind = 'dynamic';
        _adjustScale = 1.0;
        _adjustOffset = Offset.zero;
        _previewCircle = true;
      });
    } catch (e) {
      debugPrint('❌ 選擇動態頭像 PNG 失敗: $e');
      _showToast('選擇PNG失敗請重試', isError: true);
    }
  }

  void _openExistingDynamicAdjust() {
    if (!_isVip) {
      _showToast('動態頭像需啟用月卡', isError: true);
      return;
    }
    if (_draftDynamicUrl.isEmpty) {
      _pickDraftDynamicAvatar();
      return;
    }
    setState(() {
      _pendingImageFile = null;
      _pendingImageBytes = null;
      _pendingTargetKind = 'dynamic';
      _adjustScale = _dynamicScale.clamp(0.8, 2.8);
      _adjustOffset = Offset(
        _dynamicOffset.dx * _previewCanvasSize,
        _dynamicOffset.dy * _previewCanvasSize,
      );
      _previewCircle = true;
    });
  }

  Future<void> _pickDraftPhotoSlot(int index) async {
    final bool isUnlocked = index < 2 || _isVip;
    if (!isUnlocked) {
      _showToast('第3、4格需月卡解鎖', isError: true);
      return;
    }
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 78,
        maxWidth: 800,
        maxHeight: 1066,
      );
      if (file == null || !mounted) return;
      if (!_isStaticImageFileName('${file.name} ${file.path}')) {
        _showToast('僅支援靜態PNG/JPG', isError: true);
        return;
      }
      Uint8List bytes = await file.readAsBytes();
      if (!await _validateImageSize(file, bytes)) return;
      bytes = await _flattenToStaticFrame(bytes, targetWidth: 720);
      if (!mounted) return;
      setState(() {
        _pendingImageFile = file;
        _pendingImageBytes = bytes;
        _pendingTargetKind = 'photo';
        _pendingPhotoIndex = index;
        _adjustScale = 1.0;
        _adjustOffset = Offset.zero;
        _previewCircle = false;
      });
    } catch (e) {
      debugPrint('❌ 選擇相片失敗: $e');
      _showToast('選擇相片失敗', isError: true);
    }
  }

  Future<void> _confirmPendingAdjustUpload() async {
    if (_isLoading || _isApplyingCrop) return;
    if (_pendingTargetKind == 'dynamic' &&
        _pendingImageFile == null &&
        _draftDynamicUrl.isNotEmpty) {
      setState(() {
        _draftSelectedType = 'dynamic';
        _dynamicScale = _adjustScale.clamp(0.8, 2.8);
        _dynamicOffset = Offset(
          (_adjustOffset.dx / _previewCanvasSize)
              .clamp(-_maxNormOffset, _maxNormOffset),
          (_adjustOffset.dy / _previewCanvasSize)
              .clamp(-_maxNormOffset, _maxNormOffset),
        );
        _pendingTargetKind = 'static';
        _adjustScale = 1.0;
        _adjustOffset = Offset.zero;
      });
      _showToast('已更新動態頭像設定');
      return;
    }
    final file = _pendingImageFile;
    if (file == null) return;
    _isApplyingCrop = true;
    try {
      final bool isDynamicTarget = _pendingTargetKind == 'dynamic';
      final bool isStaticTarget = _pendingTargetKind == 'static';

      Uint8List? uploadBytes = _pendingImageBytes;
      bool forcePngExt = false;
      if (!isDynamicTarget) {
        final Uint8List? bakedBytes = await _captureCroppedPreviewPng();
        if (bakedBytes != null && bakedBytes.isNotEmpty) {
          uploadBytes = bakedBytes;
          forcePngExt = true;
        }
      }
      if (!mounted) return;
      setState(() => _isLoading = true);

      final String folder = isDynamicTarget
          ? '${_currentUserId}_dyn_png'
          : (isStaticTarget
              ? '${_currentUserId}_static'
              : '${_currentUserId}_photos');
      final String url = await _uploadToStorage(
        file: file,
        preloadedBytes: uploadBytes,
        bucket: 'avatars',
        folder: folder,
        defaultExt: 'png',
        forceDefaultExt: forcePngExt,
      );
      if (url.isNotEmpty && mounted) {
        setState(() {
          if (isDynamicTarget) {
            _draftDynamicUrl = url;
            _draftSelectedType = 'dynamic';
            _dynamicScale = _adjustScale.clamp(0.8, 2.8);
            _dynamicOffset = Offset(
              (_adjustOffset.dx / _previewCanvasSize)
                  .clamp(-_maxNormOffset, _maxNormOffset),
              (_adjustOffset.dy / _previewCanvasSize)
                  .clamp(-_maxNormOffset, _maxNormOffset),
            );
          } else if (isStaticTarget) {
            _draftStaticUrl = url;
            _draftSelectedType = 'static';
          } else {
            _draftPhotoUrls[_pendingPhotoIndex] = url;
          }
          _pendingImageFile = null;
          _pendingImageBytes = null;
          _pendingTargetKind = 'static';
          _adjustScale = 1.0;
          _adjustOffset = Offset.zero;
        });
        _showToast('已暫存圖片，確定生效');
      }
    } catch (e) {
      debugPrint('❌ 確認上傳圖片失敗: $e');
      _showToast('上傳失敗，請稍後重試', isError: true);
    } finally {
      _isApplyingCrop = false;
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmAndSaveAll() async {
    if (_currentUserId.isEmpty) {
      _showToast('請重新登入帳號再試', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final String effectiveType = (_isVip &&
              _draftSelectedType == 'dynamic' &&
              _draftDynamicUrl.isNotEmpty)
          ? 'dynamic'
          : 'static';
      final Map<String, dynamic> payload = {
        'id': _currentUserId,
        'nickname': (_existingProfileRow['nickname'] ?? _shared.currentUserName)
            .toString(),
        'gender': (_existingProfileRow['gender'] ?? '男').toString(),
        'city': (_existingProfileRow['city'] ?? '香港').toString(),
        'avatar_url': _draftStaticUrl,
        'dynamic_avatar_url': _draftDynamicUrl,
        'active_avatar_type': effectiveType,
        'profile_photos': _draftPhotoUrls,
      };
      try {
        await _supabase.from('profiles').upsert({
          ...payload,
          'dynamic_avatar_scale': _dynamicScale.clamp(0.8, 2.8),
          'dynamic_avatar_dx':
              _dynamicOffset.dx.clamp(-_maxNormOffset, _maxNormOffset),
          'dynamic_avatar_dy':
              _dynamicOffset.dy.clamp(-_maxNormOffset, _maxNormOffset),
        });
      } catch (_) {
        await _supabase.from('profiles').upsert(payload);
      }
      final String activeAvatarUrl =
          (effectiveType == 'dynamic' && _draftDynamicUrl.isNotEmpty)
              ? _draftDynamicUrl
              : _draftStaticUrl;
      if (activeAvatarUrl.isNotEmpty) {
        _shared.currentUserAvatarUrl = activeAvatarUrl;
      }
      _shared.notifyStateChanged();
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('❌ 儲存頭像與相片失敗: $e');
      _showToast('儲存失敗，請檢查網路', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildPendingAdjustPanel() {
    final bool isDynamicExistingOnly = _pendingTargetKind == 'dynamic' &&
        _pendingImageFile == null &&
        _draftDynamicUrl.isNotEmpty;
    if (_pendingImageFile == null && !isDynamicExistingOnly) {
      return const SizedBox.shrink();
    }
    final bool isPhotoTarget = _pendingTargetKind == 'photo';
    final bool isDynamicTarget = _pendingTargetKind == 'dynamic';
    final bool showCirclePreview = !isPhotoTarget && _previewCircle;
    final double minScale = isDynamicTarget ? 0.8 : 1.0;
    const double maxScale = 2.8;
    final double effectiveScale = _adjustScale.clamp(minScale, maxScale);

    final Widget contentWidget = isDynamicExistingOnly
        ? (kIsWeb
            ? Image.network(
                _draftDynamicUrl,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white38,
                    size: 28,
                  ),
                ),
              )
            : CachedNetworkImage(
                imageUrl: _draftDynamicUrl,
                fit: BoxFit.cover,
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
                errorWidget: (context, url, error) => const Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white38,
                    size: 28,
                  ),
                ),
              ))
        : (_pendingImageBytes != null && _pendingImageBytes!.isNotEmpty
            ? Image.memory(
                _pendingImageBytes!,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              )
            : (kIsWeb
                ? Image.network(
                    _pendingImageFile!.path,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  )
                : CachedNetworkImage(
                    imageUrl: _pendingImageFile!.path,
                    fit: BoxFit.cover,
                    fadeInDuration: Duration.zero,
                    fadeOutDuration: Duration.zero,
                  )));

    String titleText = '靜態頭像微調（1:1 圓形實景預覽）';
    if (isDynamicTarget) {
      titleText = '動態頭像 PNG 大小與位置微調（1:1 圓形實景預覽）';
    } else if (isPhotoTarget) {
      titleText = '主頁相片 #${_pendingPhotoIndex + 1} 微調（1:1 正方形實景預覽）';
    }

    final Widget cropCanvas = RepaintBoundary(
      key: _cropPreviewBoundaryKey,
      child: SizedBox(
        width: _previewCanvasSize,
        height: _previewCanvasSize,
        child: ClipRect(
          child: ColoredBox(
            color: Colors.black,
            child: Transform.translate(
              offset: _adjustOffset,
              child: Transform.scale(
                scale: effectiveScale,
                child: SizedBox.expand(child: contentWidget),
              ),
            ),
          ),
        ),
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _neonBlue, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune_rounded, color: _neonBlue, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  titleText,
                  style: const TextStyle(
                      color: _neonBlue,
                      fontSize: 13,
                      fontWeight: FontWeight.bold),
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _adjustScale = 1.0;
                    _adjustOffset = Offset.zero;
                  });
                },
                child: const Text('重設',
                    style: TextStyle(color: _neonBlue, fontSize: 12)),
              ),
            ],
          ),
          if (!isPhotoTarget) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                ChoiceChip(
                  label: const Text('圓形頭像預覽',
                      style: TextStyle(fontSize: 11.5)),
                  selected: _previewCircle,
                  selectedColor: _neonBlue.withValues(alpha: 0.25),
                  backgroundColor: Colors.black38,
                  labelStyle: TextStyle(
                      color: _previewCircle ? _neonBlue : Colors.white70),
                  side: BorderSide(
                      color: _previewCircle ? _neonBlue : Colors.white24),
                  onSelected: (_) => setState(() => _previewCircle = true),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('1:1 正方形預覽',
                      style: TextStyle(fontSize: 11.5)),
                  selected: !_previewCircle,
                  selectedColor: _neonBlue.withValues(alpha: 0.25),
                  backgroundColor: Colors.black38,
                  labelStyle: TextStyle(
                      color: !_previewCircle ? _neonBlue : Colors.white70),
                  side: BorderSide(
                      color: !_previewCircle ? _neonBlue : Colors.white24),
                  onSelected: (_) => setState(() => _previewCircle = false),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Center(
            child: GestureDetector(
              onPanUpdate: (details) {
                const double maxPx = _previewCanvasSize * _maxNormOffset;
                setState(() {
                  _adjustOffset = Offset(
                    (_adjustOffset.dx + details.delta.dx).clamp(-maxPx, maxPx),
                    (_adjustOffset.dy + details.delta.dy).clamp(-maxPx, maxPx),
                  );
                });
              },
              child: SizedBox(
                width: _previewCanvasSize,
                height: _previewCanvasSize,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    showCirclePreview
                        ? ClipOval(child: cropCanvas)
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: cropCanvas,
                          ),
                    IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          shape: showCirclePreview
                              ? BoxShape.circle
                              : BoxShape.rectangle,
                          borderRadius: showCirclePreview
                              ? null
                              : BorderRadius.circular(12),
                          border: Border.all(color: _neonBlue, width: 1.8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Center(
            child: Text(
              '可直接在框內拖曳上下左右對齊',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('縮放：',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
              Expanded(
                child: Slider(
                  value: effectiveScale,
                  min: minScale,
                  max: maxScale,
                  activeColor: _neonBlue,
                  inactiveColor: Colors.white24,
                  onChanged: (v) => setState(() => _adjustScale = v),
                ),
              ),
              Text(
                '${effectiveScale.toStringAsFixed(2)}x',
                style: const TextStyle(color: _neonBlue, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white30),
                  ),
                  onPressed: _isLoading
                      ? null
                      : () => setState(() {
                            _pendingImageFile = null;
                            _pendingImageBytes = null;
                            _pendingTargetKind = 'static';
                            _adjustScale = 1.0;
                            _adjustOffset = Offset.zero;
                          }),
                  child: const Text('取消',
                      style: TextStyle(color: Colors.white70, fontSize: 12.5)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF093247),
                    side: const BorderSide(color: _neonBlue),
                  ),
                  onPressed: _isLoading ? null : _confirmPendingAdjustUpload,
                  child: const Text('套用',
                      style: TextStyle(
                          color: _neonBlue,
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _bgDark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: _neonBlue, size: 18),
          onPressed: () => Navigator.pop(context, false),
        ),
        title: const Text(
          '編輯頭像與主頁相片',
          style: TextStyle(
              color: _neonBlue, fontSize: 17, fontWeight: FontWeight.bold),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _neonBlue.withValues(alpha: 0.28)),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _cardDark,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _neonBlue.withValues(alpha: 0.35)),
              ),
              child: const Text(
                '提示：圖片上限 5MB，內部自動轉換為單幀標準靜態圖；動態頭像（PNG）僅限月卡會員使用，可調大小與上下左右位置。按「確定並返回個人主頁」才生效。',
                style:
                    TextStyle(color: Colors.white70, fontSize: 11.5, height: 1.4),
              ),
            ),
            const SizedBox(height: 18),
            _buildPendingAdjustPanel(),
            Row(
              children: [
                Expanded(
                  child: _buildAvatarCard(
                    title: '不動頭像 (靜態)',
                    subtitle: '限靜態 PNG/JPG·≤5MB',
                    imageUrl: _draftStaticUrl,
                    isLocked: false,
                    isSelected: _draftSelectedType == 'static',
                    onSelect: () => setState(() => _draftSelectedType = 'static'),
                    onUpload: _pickDraftStaticAvatar,
                    onAdjust: null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildAvatarCard(
                    title: '動態頭像 (PNG)',
                    subtitle: _isVip
                        ? '月卡專屬·≤5MB·${_dynamicScale.toStringAsFixed(1)}x'
                        : '🔒 需月卡才能上傳',
                    imageUrl: _draftDynamicUrl,
                    isLocked: !_isVip,
                    isSelected: _draftSelectedType == 'dynamic',
                    onSelect: () {
                      if (!_isVip) {
                        _showToast('動態頭像需啟用月卡', isError: true);
                        return;
                      }
                      if (_draftDynamicUrl.isEmpty) {
                        _showToast('請先上傳動態頭像PNG');
                        return;
                      }
                      setState(() => _draftSelectedType = 'dynamic');
                    },
                    onUpload: _pickDraftDynamicAvatar,
                    onAdjust: (_isVip && _draftDynamicUrl.isNotEmpty)
                        ? _openExistingDynamicAdjust
                        : null,
                    isDynamic: true,
                    previewScale: _dynamicScale,
                    previewNormOffset: _dynamicOffset,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              '主頁 4 張展示相片（前 2 格免費，第 3、4 格需月卡解鎖 · ≤5MB）',
              style: TextStyle(
                  color: _neonBlue, fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(4, (idx) {
                final bool unlocked = idx < 2 || _isVip;
                final String pUrl = _draftPhotoUrls[idx];
                return GestureDetector(
                  onTap: () => _pickDraftPhotoSlot(idx),
                  child: Container(
                    width: 72,
                    height: 72,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: unlocked
                            ? _neonBlue.withValues(alpha: 0.45)
                            : Colors.white12,
                      ),
                    ),
                    child: pUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: pUrl,
                            fit: BoxFit.cover,
                            memCacheWidth: 240,
                            fadeInDuration: Duration.zero,
                            fadeOutDuration: Duration.zero,
                            errorWidget: (context, url, error) => const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white38,
                              size: 20,
                            ),
                          )
                        : Icon(
                            unlocked
                                ? Icons.add_photo_alternate_outlined
                                : Icons.lock_rounded,
                            color: unlocked ? _neonBlue : Colors.white30,
                            size: 24,
                          ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 28),
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: CircularProgressIndicator(color: _neonBlue),
                ),
              ),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _confirmAndSaveAll,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A2E42),
                  foregroundColor: _neonBlue,
                  side: const BorderSide(color: _neonBlue, width: 1.2),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22)),
                ),
                child: const Text(
                  '確定並返回個人主頁',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarCard({
    required String title,
    required String subtitle,
    required String imageUrl,
    required bool isLocked,
    required bool isSelected,
    required VoidCallback onSelect,
    required VoidCallback onUpload,
    VoidCallback? onAdjust,
    bool isDynamic = false,
    double previewScale = 1.0,
    Offset previewNormOffset = Offset.zero,
  }) {
    const double avatarDiameter = 84.0;
    final bool canShowImage = imageUrl.isNotEmpty;
    Widget? avatarImageWidget;
    if (canShowImage) {
      final Widget rawImg = kIsWeb
          ? Image.network(
              imageUrl,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (context, error, stackTrace) => Icon(
                Icons.person,
                size: 38,
                color: _neonBlue.withValues(alpha: 0.6),
              ),
            )
          : CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              memCacheWidth: isDynamic ? null : 240,
              fadeInDuration: Duration.zero,
              fadeOutDuration: Duration.zero,
              errorWidget: (context, url, error) => Icon(
                Icons.person,
                size: 38,
                color: _neonBlue.withValues(alpha: 0.6),
              ),
            );
      avatarImageWidget = isDynamic
          ? Transform.translate(
              offset: Offset(
                previewNormOffset.dx * avatarDiameter,
                previewNormOffset.dy * avatarDiameter,
              ),
              child: Transform.scale(
                scale: previewScale.clamp(0.8, 2.8),
                child: SizedBox.expand(child: rawImg),
              ),
            )
          : SizedBox.expand(child: rawImg);
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected ? _neonBlue : _neonBlue.withValues(alpha: 0.25),
          width: isSelected ? 1.6 : 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              GestureDetector(
                onTap: onSelect,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? _neonBlue : Colors.transparent,
                    border: Border.all(
                      color: isSelected ? _neonBlue : Colors.white38,
                      width: 2,
                    ),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, size: 13, color: Colors.black)
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Stack(
            alignment: Alignment.center,
            children: [
              ClipOval(
                child: Container(
                  width: avatarDiameter,
                  height: avatarDiameter,
                  color: const Color(0xFF152436),
                  alignment: Alignment.center,
                  child: avatarImageWidget ??
                      Icon(
                        Icons.person,
                        size: 38,
                        color: _neonBlue.withValues(alpha: 0.6),
                      ),
                ),
              ),
              if (isLocked)
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.7),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_rounded, color: _neonBlue, size: 22),
                      SizedBox(height: 2),
                      Text('月卡專屬',
                          style: TextStyle(color: _neonBlue, fontSize: 9)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
                color: isLocked ? Colors.white38 : _neonBlue, fontSize: 10.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 32,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isLocked ? Colors.white10 : const Color(0xFF093247),
                foregroundColor: isLocked ? Colors.white54 : _neonBlue,
                side:
                    BorderSide(color: isLocked ? Colors.white24 : _neonBlue),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                elevation: 0,
              ),
              onPressed: onUpload,
              child: Text(
                isLocked
                    ? '月卡解鎖'
                    : (imageUrl.isEmpty ? '上傳頭像' : '重新上傳'),
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
          ),
          if (onAdjust != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              height: 28,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: _neonBlue.withValues(alpha: 0.7)),
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: onAdjust,
                child: const Text(
                  '調整大小與位置',
                  style: TextStyle(color: _neonBlue, fontSize: 11),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}