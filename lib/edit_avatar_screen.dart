import 'dart:io';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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

  final SupabaseClient _supabase = Supabase.instance.client;
  final AppSharedState _shared = AppSharedState.instance;
  final ImagePicker _picker = ImagePicker();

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
  bool _previewCircle = false;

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
                  .clamp(0.8, 2.5);
          final double dx =
              ((row['dynamic_avatar_dx'] as num?)?.toDouble() ?? 0.0);
          final double dy =
              ((row['dynamic_avatar_dy'] as num?)?.toDouble() ?? 0.0);
          _dynamicOffset = Offset(dx.clamp(-90.0, 90.0), dy.clamp(-90.0, 90.0));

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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF0A2A3D),
        duration: const Duration(seconds: 2),
      ),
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
      _showToast('檔案大小超過 5MB 限制，請選擇較小的圖片', isError: true);
      return false;
    }
    return true;
  }

  Future<String> _uploadToStorage({
    required XFile file,
    Uint8List? preloadedBytes,
    required String bucket,
    required String folder,
    required String defaultExt,
  }) async {
    final String lower = '${file.name} ${file.path}'.toLowerCase();
    String ext = defaultExt;
    for (var candidate in ['png', 'jpg', 'jpeg', 'webp']) {
      if (lower.contains('.$candidate')) {
        ext = candidate;
        break;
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
        _showToast('靜態頭像僅支援靜態 PNG/JPG 圖片', isError: true);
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
        _previewCircle = false;
      });
    } catch (e) {
      debugPrint('❌ 選擇靜態頭像失敗: $e');
      _showToast('選擇圖片失敗，請稍後重試', isError: true);
    }
  }

  Future<void> _pickDraftDynamicAvatar() async {
    if (!_isVip) {
      _showToast('需啟用月卡後才可使用動態頭像，請先啟用月卡', isError: true);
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
        _adjustScale = _dynamicScale;
        _adjustOffset = _dynamicOffset;
        _previewCircle = false;
      });
    } catch (e) {
      debugPrint('❌ 選擇動態頭像 PNG 失敗: $e');
      _showToast('選擇 PNG 失敗，請稍後重試', isError: true);
    }
  }

  void _openExistingDynamicAdjust() {
    if (!_isVip) {
      _showToast('需啟用月卡後才可使用動態頭像', isError: true);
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
      _adjustScale = _dynamicScale;
      _adjustOffset = _dynamicOffset;
      _previewCircle = false;
    });
  }

  Future<void> _pickDraftPhotoSlot(int index) async {
    final bool isUnlocked = index < 2 || _isVip;
    if (!isUnlocked) {
      _showToast('第 3、4 格相片需啟用月卡解鎖', isError: true);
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
        _showToast('相片欄位僅支援靜態 PNG/JPG 圖片', isError: true);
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
    if (_pendingTargetKind == 'dynamic' &&
        _pendingImageFile == null &&
        _draftDynamicUrl.isNotEmpty) {
      setState(() {
        _draftSelectedType = 'dynamic';
        _dynamicScale = _adjustScale;
        _dynamicOffset = _adjustOffset;
        _pendingTargetKind = 'static';
        _adjustScale = 1.0;
        _adjustOffset = Offset.zero;
      });
      _showToast('已更新動態 PNG 大小與位置，按「確定並返回個人主頁」生效');
      return;
    }
    final file = _pendingImageFile;
    if (file == null) return;
    setState(() => _isLoading = true);
    try {
      final bool isDynamicTarget = _pendingTargetKind == 'dynamic';
      final bool isStaticTarget = _pendingTargetKind == 'static';
      final String folder = isDynamicTarget
          ? '${_currentUserId}_dyn_png'
          : (isStaticTarget
              ? '${_currentUserId}_static'
              : '${_currentUserId}_photos');
      final String url = await _uploadToStorage(
        file: file,
        preloadedBytes: _pendingImageBytes,
        bucket: 'avatars',
        folder: folder,
        defaultExt: 'png',
      );
      if (url.isNotEmpty && mounted) {
        setState(() {
          if (isDynamicTarget) {
            _draftDynamicUrl = url;
            _draftSelectedType = 'dynamic';
            _dynamicScale = _adjustScale;
            _dynamicOffset = _adjustOffset;
          } else if (isStaticTarget) {
            _draftStaticUrl = url;
            _draftSelectedType = 'static';
          } else {
            _draftPhotoUrls[_pendingPhotoIndex] = url;
          }
          _pendingImageFile = null;
          _pendingImageBytes = null;
          _adjustScale = 1.0;
          _adjustOffset = Offset.zero;
        });
        _showToast('已暫存圖片，按「確定並返回個人主頁」生效');
      }
    } catch (e) {
      debugPrint('❌ 確認上傳圖片失敗: $e');
      _showToast('上傳失敗，請稍後重試', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmAndSaveAll() async {
    if (_currentUserId.isEmpty) {
      _showToast('無法取得目前帳號，請重新登入後再試', isError: true);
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
          'dynamic_avatar_scale': _dynamicScale,
          'dynamic_avatar_dx': _dynamicOffset.dx,
          'dynamic_avatar_dy': _dynamicOffset.dy,
        });
      } catch (_) {
        await _supabase.from('profiles').upsert(payload);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('❌ 儲存頭像與相片失敗: $e');
      _showToast('儲存失敗，請檢查網路連線', isError: true);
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
    final Widget contentWidget = isDynamicExistingOnly
        ? CachedNetworkImage(
            imageUrl: _draftDynamicUrl,
            fit: BoxFit.cover,
            fadeInDuration: Duration.zero,
            fadeOutDuration: Duration.zero,
          )
        : (_pendingImageBytes != null && _pendingImageBytes!.isNotEmpty
            ? Image.memory(_pendingImageBytes!, fit: BoxFit.cover)
            : CachedNetworkImage(
                imageUrl: _pendingImageFile!.path,
                fit: BoxFit.cover,
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
              ));
    String titleText = '靜態頭像 PNG 微調（3:4 聊天 / 圓形預覽）';
    if (_pendingTargetKind == 'dynamic') {
      titleText = '動態頭像 PNG 大小與位置微調（3:4 / 圓形預覽）';
    } else if (_pendingTargetKind == 'photo') {
      titleText = '主頁相片 #${_pendingPhotoIndex + 1} 微調（3:4 卡片 / 圓形預覽）';
    }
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
          const SizedBox(height: 8),
          Row(
            children: [
              ChoiceChip(
                label:
                    const Text('3:4 聊天/卡片', style: TextStyle(fontSize: 11.5)),
                selected: !_previewCircle,
                selectedColor: _neonBlue.withValues(alpha: 0.25),
                backgroundColor: Colors.black38,
                labelStyle: TextStyle(
                    color: !_previewCircle ? _neonBlue : Colors.white70),
                side: BorderSide(
                    color: !_previewCircle ? _neonBlue : Colors.white24),
                onSelected: (_) => setState(() => _previewCircle = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label:
                    const Text('圓形頭像預覽', style: TextStyle(fontSize: 11.5)),
                selected: _previewCircle,
                selectedColor: _neonBlue.withValues(alpha: 0.25),
                backgroundColor: Colors.black38,
                labelStyle: TextStyle(
                    color: _previewCircle ? _neonBlue : Colors.white70),
                side: BorderSide(
                    color: _previewCircle ? _neonBlue : Colors.white24),
                onSelected: (_) => setState(() => _previewCircle = true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: GestureDetector(
              onPanUpdate: (details) {
                setState(() {
                  _adjustOffset = Offset(
                    (_adjustOffset.dx + details.delta.dx).clamp(-90.0, 90.0),
                    (_adjustOffset.dy + details.delta.dy).clamp(-90.0, 90.0),
                  );
                });
              },
              child: Container(
                width: _previewCircle ? 150 : 144,
                height: _previewCircle ? 150 : 192,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: _previewCircle ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius:
                      _previewCircle ? null : BorderRadius.circular(12),
                  border: Border.all(color: _neonBlue, width: 1.8),
                  color: Colors.black,
                ),
                child: Transform.translate(
                  offset: _adjustOffset,
                  child: Transform.scale(
                    scale: _adjustScale,
                    child: contentWidget,
                  ),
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
                  value: _adjustScale,
                  min: 0.8,
                  max: 2.5,
                  activeColor: _neonBlue,
                  inactiveColor: Colors.white24,
                  onChanged: (v) => setState(() => _adjustScale = v),
                ),
              ),
              Text(
                '${_adjustScale.toStringAsFixed(2)}x',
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
                        _showToast('只有啟用月卡才能使用動態頭像', isError: true);
                        return;
                      }
                      if (_draftDynamicUrl.isEmpty) {
                        _showToast('請先上傳動態頭像 PNG');
                        return;
                      }
                      setState(() => _draftSelectedType = 'dynamic');
                    },
                    onUpload: _pickDraftDynamicAvatar,
                    onAdjust: (_isVip && _draftDynamicUrl.isNotEmpty)
                        ? _openExistingDynamicAdjust
                        : null,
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
                            memCacheWidth: 160,
                            memCacheHeight: 160,
                            fadeInDuration: Duration.zero,
                            fadeOutDuration: Duration.zero,
                            errorWidget: (_, __, ___) => const Icon(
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
  }) {
    final bool canShowImage = imageUrl.isNotEmpty;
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
              CircleAvatar(
                radius: 42,
                backgroundColor: const Color(0xFF152436),
                backgroundImage:
                    canShowImage ? CachedNetworkImageProvider(imageUrl) : null,
                child: !canShowImage
                    ? Icon(
                        Icons.person,
                        size: 38,
                        color: _neonBlue.withValues(alpha: 0.6),
                      )
                    : null,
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