import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';
import 'auth_screen.dart';
import 'group_detail_screen.dart';
import 'group_media_editor_screen.dart';
import 'main.dart';
import 'services/location_service.dart';

class CreateGroupDetailScreen extends StatefulWidget {
  final String selectedDate;
  final String selectedCity;
  final String selectedDistrict;
  final String categoryTitle;
  final String subCategoryTitle;
  final String subCategoryIcon;

  const CreateGroupDetailScreen({
    super.key,
    required this.selectedDate,
    required this.selectedCity,
    required this.selectedDistrict,
    required this.categoryTitle,
    required this.subCategoryTitle,
    required this.subCategoryIcon,
  });

  @override
  State<CreateGroupDetailScreen> createState() => _CreateGroupDetailScreenState();
}

class _CreateGroupDetailScreenState extends State<CreateGroupDetailScreen> {
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _brightCyan = Color(0xFF80F6FF);
  static const FontWeight _thinWeight = FontWeight.w300;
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

  final SupabaseClient _supabase = Supabase.instance.client;
  final AppSharedState _shared = AppSharedState.instance;
  final ImagePicker _picker = ImagePicker();

  String get _currentUserId => _shared.resolveActiveUserIdentity().trim();
  bool _isFinalStep = false;
  bool _isPublishing = false;

  final TextEditingController _groupNameController = TextEditingController();
  final TextEditingController _venueNameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _startTimeController =
      TextEditingController(text: '20:00');
  final TextEditingController _endTimeController = TextEditingController();

  int _maxMembers = 53;
  RangeValues _ageRange = const RangeValues(18, 80);
  String _feeType = 'AA';
  final TextEditingController _customFeeController = TextEditingController();
  bool _needApproval = true;
  bool _lockScanCheckIn = true;
  final TextEditingController _remarkController = TextEditingController();

  XFile? _pickedCoverFile;
  String _pickedCoverPath = '';
  String _pickedCoverName = '';
  Uint8List? _pickedCoverBytes;
  bool _pickedCoverIsBakedPng = false;
  double _coverScale = 1.0;
  Offset _coverOffset = Offset.zero;

  XFile? _pickedVideoFile;
  String _pickedVideoName = '';
  double _videoScale = 1.0;
  Offset _videoOffset = Offset.zero;
  double? _pickedLatitude;
  double? _pickedLongitude;
  String _coordBoundAddress = '';

  @override
  void dispose() {
    _groupNameController.dispose();
    _venueNameController.dispose();
    _addressController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    _customFeeController.dispose();
    _remarkController.dispose();
    super.dispose();
  }

  String? _findSensitiveWordInInputs() {
    final String combined = [
      _groupNameController.text,
      _venueNameController.text,
      _addressController.text,
      _customFeeController.text,
      _remarkController.text,
    ].join(' ').toLowerCase();
    for (final word in _sensitiveKeywords) {
      if (combined.contains(word.toLowerCase())) {
        return word;
      }
    }
    return null;
  }

  bool _validateSensitiveWordsBeforeProceed() {
    final String? hit = _findSensitiveWordInInputs();
    if (hit == null) return true;
    if (mounted) {
      _shared.showTechBanner(
        '含敏感詞「$hit」',
        accentColor: const Color(0xFFFF4B72),
      );
    }
    return false;
  }

  Future<void> _pickStartTime() async {
    int initialHour = 20;
    int initialMinute = 0;
    final match =
        RegExp(r'(\d{1,2}):(\d{2})').firstMatch(_startTimeController.text);
    if (match != null) {
      initialHour = (int.tryParse(match.group(1)!) ?? 20).clamp(0, 23);
      initialMinute = (int.tryParse(match.group(2)!) ?? 0).clamp(0, 59);
    }
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMinute),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: _neonCyan,
              onPrimary: Colors.black,
              surface: Color(0xFF141824),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      if (picked.hour >= 0 && picked.hour < 6) {
        _shared.showTechBanner(
          '限06:00~23:30',
          accentColor: const Color(0xFFFF4B2B),
        );
        setState(() {
          _startTimeController.text = '20:00';
        });
        return;
      }
      final String hh = picked.hour.toString().padLeft(2, '0');
      final String mm = picked.minute.toString().padLeft(2, '0');
      setState(() {
        _startTimeController.text = '$hh:$mm';
      });
    }
  }

  Future<void> _openMediaEditor(int mode) async {
    XFile? cover = _pickedCoverFile;
    Uint8List? coverBytes = _pickedCoverBytes;
    String coverName = _pickedCoverName;
    XFile? video = _pickedVideoFile;
    String videoName = _pickedVideoName;
    if (mode == 0 && cover == null) {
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
        cover = file;
        coverBytes = bytes;
        coverName = file.name.isNotEmpty ? file.name : '封面照片';
      } catch (_) {}
    } else if (mode == 1 && video == null) {
      try {
        final XFile? file = await _picker.pickVideo(
          source: ImageSource.gallery,
          maxDuration: const Duration(seconds: 60),
        );
        if (file == null || !mounted) return;
        video = file;
        videoName = file.name.isNotEmpty ? file.name : '介紹短片';
      } catch (_) {}
    }
    if (!mounted) return;
    final String titleText = _groupNameController.text.trim().isEmpty
        ? '精彩組局'
        : _groupNameController.text.trim();
    final String venueText = _venueNameController.text.trim().isEmpty
        ? '${widget.selectedCity} ${widget.selectedDistrict}'
        : _venueNameController.text.trim();
    final dynamic rawResult = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GroupMediaEditorScreen(
          groupTitle: titleText,
          venueLabel: venueText,
          initialMode: mode,
          initialCoverFile: cover,
          initialCoverBytes: coverBytes,
          initialCoverName: coverName,
          initialCoverScale: _coverScale,
          initialCoverOffset: _coverOffset,
          initialVideoFile: video,
          initialVideoName: videoName,
          initialVideoScale: _videoScale,
          initialVideoOffset: _videoOffset,
        ),
      ),
    );
    if (rawResult is GroupMediaEditorResult && mounted) {
      final bool isNewCoverFile = rawResult.coverFile != null &&
          rawResult.coverFile!.path != _pickedCoverPath;
      Uint8List? nextCoverBytes;
      if (rawResult.coverBytes != null && rawResult.coverBytes!.isNotEmpty) {
        nextCoverBytes = rawResult.coverBytes;
      } else if (kIsWeb && rawResult.coverFile != null) {
        nextCoverBytes = await rawResult.coverFile!.readAsBytes();
      } else if (isNewCoverFile) {
        nextCoverBytes = null;
      } else {
        nextCoverBytes = _pickedCoverBytes;
      }
      if (!mounted) return;
      setState(() {
        if (rawResult.coverFile != null) {
          _pickedCoverFile = rawResult.coverFile;
          _pickedCoverPath = rawResult.coverFile!.path;
          _pickedCoverName = rawResult.coverName;
          _pickedCoverBytes = nextCoverBytes;
          if (rawResult.coverIsBakedPng) {
            _pickedCoverIsBakedPng = true;
          } else if (isNewCoverFile) {
            _pickedCoverIsBakedPng = false;
          }
        }
        _coverScale = rawResult.coverScale;
        _coverOffset = rawResult.coverOffset;
        if (rawResult.videoFile != null) {
          _pickedVideoFile = rawResult.videoFile;
          _pickedVideoName = rawResult.videoName;
        }
        _videoScale = rawResult.videoScale;
        _videoOffset = rawResult.videoOffset;
      });
    }
  }

  Future<String> _uploadMediaToSupabaseStorage({
    required XFile? file,
    Uint8List? preloadedBytes,
    required String bucket,
    required String folder,
    required String defaultExt,
    bool forceDefaultExt = false,
    bool isVideo = false,
  }) async {
    final bool hasPreloadedBytes =
        preloadedBytes != null && preloadedBytes.isNotEmpty;
    if (file == null && !hasPreloadedBytes) return '';
    final String sourcePath = (isVideo && file != null)
        ? await _shared.optimizeSquareVideoForUpload(file.path)
        : (file?.path ?? '');
    String ext = defaultExt;
    if (!forceDefaultExt) {
      final String lower = '${file?.name ?? ''} $sourcePath'.toLowerCase();
      for (var candidate in ['jpg', 'jpeg', 'png', 'webp', 'mp4', 'mov', 'webm']) {
        if (lower.contains('.$candidate')) {
          ext = candidate;
          break;
        }
      }
    }
    final String storagePath =
        '$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';
    if (hasPreloadedBytes) {
      await _supabase.storage.from(bucket).uploadBinary(
            storagePath,
            preloadedBytes,
            fileOptions: const FileOptions(upsert: true),
          );
    } else if (kIsWeb) {
      if (file == null) return '';
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.isEmpty) return '';
      await _supabase.storage.from(bucket).uploadBinary(
            storagePath,
            bytes,
            fileOptions: const FileOptions(upsert: true),
          );
    } else {
      if (sourcePath.isEmpty) return '';
      final File localFile = File(sourcePath);
      if (!await localFile.exists()) return '';
      await _supabase.storage.from(bucket).upload(
            storagePath,
            localFile,
            fileOptions: const FileOptions(upsert: true),
          );
    }
    return _supabase.storage.from(bucket).getPublicUrl(storagePath);
  }

  Widget _buildCoverPreviewWidget() {
    if (_pickedCoverBytes != null && _pickedCoverBytes!.isNotEmpty) {
      return Image.memory(
        _pickedCoverBytes!,
        fit: BoxFit.cover,
        errorBuilder: (c, e, s) => const SizedBox.shrink(),
      );
    }
    if (kIsWeb) {
      if (_pickedCoverPath.isNotEmpty) {
        return Image.network(
          _pickedCoverPath,
          fit: BoxFit.cover,
          errorBuilder: (c, e, s) => const SizedBox.shrink(),
        );
      }
      return const SizedBox.shrink();
    }
    if (_pickedCoverPath.isNotEmpty) {
      return Image.file(
        File(_pickedCoverPath),
        fit: BoxFit.cover,
        errorBuilder: (c, e, s) => const SizedBox.shrink(),
      );
    }
    return const SizedBox.shrink();
  }

  String get _finalFeeDescription {
    if (_feeType == '其他') {
      return _customFeeController.text.trim().isEmpty
          ? '其他 (群內商議)'
          : _customFeeController.text.trim();
    }
    return _feeType;
  }

  String get _ageRangeText {
    final start = _ageRange.start.toInt();
    final endText = _ageRange.end >= 80 ? '不限' : '${_ageRange.end.toInt()} 歲';
    return '$start 歲 ~ $endText';
  }

  String _buildDefaultNoticeText({
    required String displayStartTime,
    required String remarkText,
  }) {
    final lines = [
      '1) 請大家準時出席（日期：${widget.selectedDate} 開始時間：$displayStartTime）',
      '2) 費用安排：$_finalFeeDescription｜人數上限：$_maxMembers 人｜年齡限制：$_ageRangeText',
      '3) 遲到一小時的，踢！',
      '4) 愛護群友，不准人身攻擊',
    ];
    if (remarkText.isNotEmpty) {
      lines.add('5) 活動備註：$remarkText');
    }
    return lines.join('\n');
  }

  Map<String, dynamic> _buildNewGroupPayload({
    required String groupId,
    required String displayGroupName,
    required String displayVenueName,
    required String displayAddress,
    required String displayStartTime,
    required String coverUrl,
    required String videoUrl,
    required bool includeMediaColumns,
    bool includeCoordinates = true,
  }) {
    final String remark = _remarkController.text.trim();
    final String creatorId = _currentUserId;
    final String creatorName = _shared.currentUserName.trim().isNotEmpty
        ? _shared.currentUserName.trim()
        : '群主';
    final Map<String, dynamic> payload = {
      'id': groupId,
      'creator_id': creatorId,
      'group_name': displayGroupName,
      'venue_name': displayVenueName,
      'address': displayAddress,
      'event_date': widget.selectedDate,
      'start_time': displayStartTime,
      'city': widget.selectedCity,
      'district': widget.selectedDistrict,
      'category_title': widget.categoryTitle,
      'sub_category_title': widget.subCategoryTitle,
      'max_members': _maxMembers,
      'enrolled_count': 1,
      'group_members': [
        {
          'userId': creatorId,
          'name': creatorName,
          'role': '群主',
        }
      ],
      'fee_description': _finalFeeDescription,
      'age_range_text': _ageRangeText,
      'require_approval': _needApproval,
      'lock_scan_check_in': _lockScanCheckIn,
      'remark_text': remark,
      'status': 'active',
      'is_dismissed': false,
      'notice_text': _buildDefaultNoticeText(
        displayStartTime: displayStartTime,
        remarkText: remark,
      ),
    };
    if (includeMediaColumns) {
      payload['cover_url'] = coverUrl;
      payload['video_url'] = videoUrl;
      payload['video_scale'] = _videoScale;
      payload['video_offset_x'] = _videoOffset.dx;
      payload['video_offset_y'] = _videoOffset.dy;
    }
    if (includeCoordinates &&
        _pickedLatitude != null &&
        _pickedLongitude != null) {
      payload['latitude'] = _pickedLatitude;
      payload['longitude'] = _pickedLongitude;
    }
    return payload;
  }

  void _registerCreatedGroupLocally({
    required String groupId,
    required Map<String, dynamic> groupPayload,
  }) {
    final String title = (groupPayload['group_name'] ?? '精彩組局').toString();
    final joinState = _shared.getOrCreateGroupJoinState(groupId);
    joinState['enrolledCount'] = (groupPayload['enrolled_count'] as int?) ?? 1;
    final List rawMembers = (groupPayload['group_members'] as List?) ?? const [];
    joinState['members'] = [
      for (final m in rawMembers)
        if (m is Map) Map<String, dynamic>.from(m),
    ];
    final List roomMsgs = _shared.getOrCreateRoomMessages(
      chatTitle: title,
      isGroup: true,
    );
    if (roomMsgs.isEmpty) {
      final now = DateTime.now();
      final String timeStr =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      roomMsgs.add({
        'id': 'sys_welcome_$groupId',
        'sender': 'system',
        'senderId': 'system',
        'senderName': '系統提示',
        'time': timeStr,
        'text': '歡迎加入群組',
        'type': 'text',
        'readBy': <String>[],
      });
    }
    _shared.injectLocallyCreatedGroup(groupPayload);
  }

  Future<void> _publishGroupToSupabase({
    required String displayGroupName,
    required String displayVenueName,
    required String displayAddress,
    required String displayStartTime,
  }) async {
    if (_isPublishing) return;
    if (!_validateSensitiveWordsBeforeProceed()) return;
    if (!_shared.isAuthenticated || _currentUserId.isEmpty) {
      await _shared.requireLoginForAction(
        context,
        authPage: const AuthScreen(),
        message: '請先登入或註冊以發布組局',
      );
      return;
    }
    final String endTimeRaw = _endTimeController.text.trim();
    if (endTimeRaw.isNotEmpty &&
        !RegExp(r'^\d{1,2}:\d{2}$').hasMatch(endTimeRaw)) {
      if (mounted) {
        _shared.showTechBanner(
          '時間格式HH:mm',
          accentColor: const Color(0xFFFF4B2B),
        );
      }
      return;
    }
    setState(() => _isPublishing = true);
    final String groupId = 'grp_${DateTime.now().microsecondsSinceEpoch}';
    String coverUrl = '';
    String videoUrl = '';
    try {
      if (_pickedCoverFile != null ||
          (_pickedCoverBytes != null && _pickedCoverBytes!.isNotEmpty)) {
        try {
          coverUrl = await _uploadMediaToSupabaseStorage(
            file: _pickedCoverFile,
            preloadedBytes: _pickedCoverBytes,
            bucket: 'group-covers',
            folder: _currentUserId,
            defaultExt: _pickedCoverIsBakedPng ? 'png' : 'jpg',
            forceDefaultExt: _pickedCoverIsBakedPng,
            isVideo: false,
          );
        } catch (e) {
          debugPrint('ℹ️ 封面圖上傳 Storage 略過: $e');
        }
      }
      if (_pickedVideoFile != null) {
        try {
          videoUrl = await _uploadMediaToSupabaseStorage(
            file: _pickedVideoFile,
            bucket: 'group-videos',
            folder: _currentUserId,
            defaultExt: 'mp4',
            isVideo: true,
          );
        } catch (e) {
          debugPrint('ℹ️ 介紹短片上傳 Storage 略過: $e');
        }
      }
      final payloadWithMedia = _buildNewGroupPayload(
        groupId: groupId,
        displayGroupName: displayGroupName,
        displayVenueName: displayVenueName,
        displayAddress: displayAddress,
        displayStartTime: displayStartTime,
        coverUrl: coverUrl,
        videoUrl: videoUrl,
        includeMediaColumns: true,
        includeCoordinates: true,
      );
      try {
        await _supabase.from('groups').insert(payloadWithMedia);
      } catch (_) {
        try {
          final payloadNoCoords = _buildNewGroupPayload(
            groupId: groupId,
            displayGroupName: displayGroupName,
            displayVenueName: displayVenueName,
            displayAddress: displayAddress,
            displayStartTime: displayStartTime,
            coverUrl: coverUrl,
            videoUrl: videoUrl,
            includeMediaColumns: true,
            includeCoordinates: false,
          );
          await _supabase.from('groups').insert(payloadNoCoords);
        } catch (_) {
          final fallbackPayload = _buildNewGroupPayload(
            groupId: groupId,
            displayGroupName: displayGroupName,
            displayVenueName: displayVenueName,
            displayAddress: displayAddress,
            displayStartTime: displayStartTime,
            coverUrl: '',
            videoUrl: '',
            includeMediaColumns: false,
            includeCoordinates: false,
          );
          await _supabase.from('groups').insert(fallbackPayload);
        }
      }
      unawaited(_shared.sendSameCityActivityNotification(
        groupId: groupId,
        groupName: displayGroupName,
        city: widget.selectedCity,
        district: widget.selectedDistrict,
      ));
      try {
        await _supabase.from('chat_messages').insert({
          'id': 'sys_welcome_$groupId',
          'room_id': 'grp_$groupId',
          'sender_id': 'system',
          'recipient_id': groupId,
          'message': '歡迎加入群組',
          'msg_type': 'text',
          'read_by': const <String>[],
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      } catch (_) {}
      _registerCreatedGroupLocally(
        groupId: groupId,
        groupPayload: payloadWithMedia,
      );
      debugPrint('✅ 已寫入 Supabase groups 表: $groupId');
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
        (route) => false,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _shared.showTechBanner(
          '已發布組局',
          accentColor: _neonCyan,
        );
      });
    } catch (e) {
      debugPrint('❌ 發布組局寫入失敗: $e');
      if (!mounted) return;
      _shared.showTechBanner(
        '發布失敗',
        accentColor: const Color(0xFFFF4B72),
      );
    } finally {
      if (mounted) {
        setState(() => _isPublishing = false);
      }
    }
  }

  Future<void> _openMapPicker() async {
    final PickedLocation? picked = await LocationService.showLocationPickerSheet(
      context: context,
      sheetTitle: '設定活動地點與真實定位',
      confirmLabel: '套用活動定位',
      cityBias: widget.selectedCity,
      initialTitle: _venueNameController.text.trim(),
      initialAddress: _addressController.text.trim(),
      initialLatitude: _pickedLatitude,
      initialLongitude: _pickedLongitude,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (picked.title.trim().isNotEmpty) {
        _venueNameController.text = picked.title.trim();
      }
      _addressController.text = picked.address.trim();
      _pickedLatitude = picked.latitude;
      _pickedLongitude = picked.longitude;
      _coordBoundAddress = picked.hasCoordinates ? picked.address.trim() : '';
    });
    _shared.showTechBanner(
      picked.hasCoordinates ? '已記錄活動真實座標與地址' : '已帶入活動地點地址',
      accentColor: _neonCyan,
    );
  }

  InputDecoration _techInputDecoration({
    required String hintText,
    Widget? prefixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        color: Colors.white38,
        fontSize: 13,
        fontWeight: _thinWeight,
      ),
      prefixIcon: prefixIcon,
      filled: true,
      fillColor: const Color(0xFF141824),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _neonCyan.withValues(alpha: 0.22)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _neonCyan.withValues(alpha: 0.22)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _neonCyan, width: 1.3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Scaffold(
        backgroundColor: const Color(0xFF0B0E16),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B0E16),
          elevation: 0,
          leading: IconButton(
            icon: const FaIcon(
              FontAwesomeIcons.arrowLeft,
              color: Colors.white,
              size: 16,
            ),
            onPressed: () {
              if (_isFinalStep) {
                setState(() => _isFinalStep = false);
              } else {
                Navigator.pop(context);
              }
            },
          ),
          title: Text(
            _isFinalStep ? '活動規則與預覽發佈 (3/3)' : '填寫活動詳情 (2/3)',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: _thinWeight,
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: _isFinalStep ? _buildFinalStepBody() : _buildDetailStepBody(),
        ),
      ),
    );
  }

  Widget _buildDetailStepBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF132232), Color(0xFF0E1420)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _neonCyan.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Image.asset(
                widget.subCategoryIcon,
                width: 40,
                height: 40,
                errorBuilder: (c, e, s) =>
                    const Icon(Icons.star, color: _neonCyan),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          widget.categoryTitle,
                          style: const TextStyle(
                            color: _neonCyan,
                            fontSize: 12.5,
                            fontWeight: _thinWeight,
                          ),
                        ),
                        const Text(
                          ' · ',
                          style: TextStyle(
                              color: Colors.white54, fontWeight: _thinWeight),
                        ),
                        Text(
                          widget.subCategoryTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '日期：${widget.selectedDate}  |  地區：${widget.selectedCity}·${widget.selectedDistrict}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: _thinWeight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          '活動名稱',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: _thinWeight,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _groupNameController,
          style: const TextStyle(
              color: Colors.white, fontSize: 13.5, fontWeight: _thinWeight),
          decoration: _techInputDecoration(
            hintText: '例如：中秋福田唱歌 / 週末維港海景微醺夜',
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          '地點名稱',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: _thinWeight,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _venueNameController,
          style: const TextStyle(
              color: Colors.white, fontSize: 13.5, fontWeight: _thinWeight),
          decoration: _techInputDecoration(
            hintText: '例如：安密公館 / Commix Bar',
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              '詳細地址',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: _thinWeight,
              ),
            ),
            GestureDetector(
              onTap: _openMapPicker,
              child: const Row(
                children: [
                  FaIcon(
                    FontAwesomeIcons.mapLocationDot,
                    color: _neonCyan,
                    size: 12,
                  ),
                  SizedBox(width: 5),
                  Text(
                    '地圖定位',
                    style: TextStyle(
                      color: _neonCyan,
                      fontSize: 12,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _addressController,
          onChanged: (value) {
            if (_pickedLatitude == null && _pickedLongitude == null) return;
            final String clean = value.trim();
            final bool stillMatchesBound = _coordBoundAddress.isNotEmpty &&
                clean.isNotEmpty &&
                clean.startsWith(_coordBoundAddress);
            if (!stillMatchesBound) {
              setState(() {
                _pickedLatitude = null;
                _pickedLongitude = null;
                _coordBoundAddress = '';
              });
            }
          },
          style: const TextStyle(
              color: Colors.white, fontSize: 13.5, fontWeight: _thinWeight),
          decoration: _techInputDecoration(
            hintText: '點擊右上方「地圖定位」取得真實座標與地址',
          ),
        ),
        if (_pickedLatitude != null && _pickedLongitude != null) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.gps_fixed_rounded, color: _neonCyan, size: 13),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  '已記錄 GPS 座標：${_pickedLatitude!.toStringAsFixed(5)}, ${_pickedLongitude!.toStringAsFixed(5)}',
                  style: const TextStyle(
                    color: _brightCyan,
                    fontSize: 11,
                    fontWeight: _thinWeight,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () {
                  setState(() {
                    _pickedLatitude = null;
                    _pickedLongitude = null;
                    _coordBoundAddress = '';
                  });
                },
                child: const Text(
                  '清除座標',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: _thinWeight,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '開始時間',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: _thinWeight,
                        ),
                      ),
                      GestureDetector(
                        onTap: _pickStartTime,
                        child: const Text(
                          '點擊選時間',
                          style: TextStyle(
                            color: _neonCyan,
                            fontSize: 11.5,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _pickStartTime,
                    child: AbsorbPointer(
                      child: TextField(
                        controller: _startTimeController,
                        readOnly: true,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: _thinWeight,
                        ),
                        decoration: _techInputDecoration(
                          hintText: '請點擊選取時間',
                          prefixIcon: const Icon(
                            Icons.access_time_rounded,
                            color: _neonCyan,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '結束時間 (選填)',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _endTimeController,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: _thinWeight),
                    decoration: _techInputDecoration(
                      hintText: '可不填 (如 23:00)',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 40),
        _TechActionButton(
          height: 52,
          flowSeconds: 5,
          onConfirmed: () {
            if (!_validateSensitiveWordsBeforeProceed()) return;
            setState(() => _isFinalStep = true);
          },
          child: const Text(
            '下一步',
            style: TextStyle(
              fontSize: 15,
              fontWeight: _thinWeight,
              color: Colors.white,
              letterSpacing: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildFinalStepBody() {
    final String displayGroupName = _groupNameController.text.trim().isEmpty
        ? '精彩組局'
        : _groupNameController.text.trim();
    final String displayVenueName = _venueNameController.text.trim().isEmpty
        ? widget.selectedDistrict
        : _venueNameController.text.trim();
    final String displayAddress = _addressController.text.trim().isEmpty
        ? '熱門商圈核心地標'
        : _addressController.text.trim();
    final String displayStartTime = _startTimeController.text.trim().isEmpty
        ? '20:00'
        : _startTimeController.text.trim();
    final bool hasCover = _pickedCoverFile != null;
    final bool hasVideo = _pickedVideoFile != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF132232), Color(0xFF0E1420)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _neonCyan.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  FaIcon(
                    FontAwesomeIcons.circleCheck,
                    color: _neonCyan,
                    size: 14,
                  ),
                  SizedBox(width: 6),
                  Text(
                    '已確認活動資訊覆核',
                    style: TextStyle(
                      color: _neonCyan,
                      fontSize: 13,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ],
              ),
              const Divider(color: Colors.white24, height: 16),
              Text(
                '主題類別：${widget.categoryTitle} · ${widget.subCategoryTitle}',
                style: const TextStyle(
                    color: Colors.white, fontSize: 12, fontWeight: _thinWeight),
              ),
              const SizedBox(height: 4),
              Text(
                '活動日期：${widget.selectedDate}',
                style: const TextStyle(
                    color: Colors.white, fontSize: 12, fontWeight: _thinWeight),
              ),
              const SizedBox(height: 4),
              Text(
                '活動地區：${widget.selectedCity} · ${widget.selectedDistrict}',
                style: const TextStyle(
                    color: Colors.white, fontSize: 12, fontWeight: _thinWeight),
              ),
              const SizedBox(height: 4),
              Text(
                '活動名稱：$displayGroupName',
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: _thinWeight),
              ),
              const SizedBox(height: 4),
              Text(
                '地點名稱：$displayVenueName',
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: _thinWeight),
              ),
              const SizedBox(height: 4),
              Text(
                '詳細地址：$displayAddress',
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: _thinWeight),
              ),
              const SizedBox(height: 4),
              Text(
                '開始時間：$displayStartTime',
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: _thinWeight),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          '群組視覺與宣傳短片（點擊進入全螢幕預覽與縮放對齊）',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: _thinWeight,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _openMediaEditor(0),
                child: Container(
                  height: 100,
                  decoration: BoxDecoration(
                    color: const Color(0xFF141824),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: hasCover
                          ? _neonCyan
                          : _neonCyan.withValues(alpha: 0.25),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasCover) _buildCoverPreviewWidget(),
                        Container(
                          color: hasCover
                              ? Colors.black.withValues(alpha: 0.45)
                              : Colors.transparent,
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const FaIcon(
                              FontAwesomeIcons.image,
                              color: _neonCyan,
                              size: 20,
                            ),
                            const SizedBox(height: 6),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                hasCover
                                    ? '$_pickedCoverName (${_coverScale.toStringAsFixed(2)}x)'
                                    : '上傳／編輯封面',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: () => _openMediaEditor(1),
                child: Container(
                  height: 100,
                  decoration: BoxDecoration(
                    color: const Color(0xFF141824),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: hasVideo
                          ? _neonCyan
                          : _neonCyan.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.video,
                        color: _neonCyan,
                        size: 20,
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          hasVideo
                              ? '$_pickedVideoName (${_videoScale.toStringAsFixed(2)}x)'
                              : '上傳／編輯短片',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              '人數上限',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: _thinWeight,
              ),
            ),
            Text(
              '$_maxMembers 人',
              style: const TextStyle(
                color: _neonCyan,
                fontSize: 14,
                fontWeight: _thinWeight,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF0E1622),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _neonCyan.withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                color: _neonCyan.withValues(alpha: 0.14),
                blurRadius: 14,
                spreadRadius: 1,
              ),
            ],
          ),
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4.5,
              activeTrackColor: _neonCyan,
              inactiveTrackColor: _neonCyan.withValues(alpha: 0.16),
              thumbColor: _brightCyan,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.0),
              overlayColor: _neonCyan.withValues(alpha: 0.24),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14.0),
              valueIndicatorColor: const Color(0xFF0B2430),
              valueIndicatorTextStyle: const TextStyle(
                color: _neonCyan,
                fontSize: 12,
                fontWeight: _thinWeight,
              ),
            ),
            child: Slider(
              value: _maxMembers.toDouble(),
              min: 8,
              max: 100,
              divisions: 92,
              label: '$_maxMembers 人',
              onChanged: (val) {
                setState(() => _maxMembers = val.toInt());
              },
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              '年齡限制 (差距≥10年)',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: _thinWeight,
              ),
            ),
            Text(
              _ageRangeText,
              style: const TextStyle(
                color: _neonCyan,
                fontSize: 13.5,
                fontWeight: _thinWeight,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF0E1622),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _neonCyan.withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                color: _neonCyan.withValues(alpha: 0.14),
                blurRadius: 14,
                spreadRadius: 1,
              ),
            ],
          ),
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4.5,
              activeTrackColor: _neonCyan,
              inactiveTrackColor: _neonCyan.withValues(alpha: 0.16),
              thumbColor: _brightCyan,
              rangeThumbShape:
                  const RoundRangeSliderThumbShape(enabledThumbRadius: 7.0),
              overlayColor: _neonCyan.withValues(alpha: 0.24),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14.0),
              valueIndicatorColor: const Color(0xFF0B2430),
              valueIndicatorTextStyle: const TextStyle(
                color: _neonCyan,
                fontSize: 12,
                fontWeight: _thinWeight,
              ),
            ),
            child: RangeSlider(
              values: _ageRange,
              min: 18,
              max: 80,
              divisions: 62,
              labels: RangeLabels(
                '${_ageRange.start.toInt()}歲',
                _ageRange.end >= 80 ? '不限' : '${_ageRange.end.toInt()}歲',
              ),
              onChanged: (values) {
                if (values.end - values.start >= 10) {
                  setState(() => _ageRange = values);
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          '費用安排',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: _thinWeight,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['AA', '男A', '女A', '群主全資', '其他'].map((fee) {
            final bool isSelected = _feeType == fee;
            return GestureDetector(
              onTap: () => setState(() => _feeType = fee),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? const LinearGradient(
                          colors: [Color(0xFF133648), Color(0xFF0C1E2B)],
                        )
                      : null,
                  color: isSelected ? null : const Color(0xFF141824),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSelected
                        ? _neonCyan
                        : _neonCyan.withValues(alpha: 0.22),
                    width: isSelected ? 1.4 : 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: _neonCyan.withValues(alpha: 0.22),
                            blurRadius: 12,
                            spreadRadius: 0.5,
                          ),
                        ]
                      : [],
                ),
                child: Text(
                  fee,
                  style: TextStyle(
                    color: isSelected ? _brightCyan : Colors.white70,
                    fontSize: 13,
                    fontWeight: _thinWeight,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (_feeType == '其他') ...[
          const SizedBox(height: 12),
          TextField(
            controller: _customFeeController,
            style: const TextStyle(
                color: Colors.white, fontSize: 13.5, fontWeight: _thinWeight),
            decoration: _techInputDecoration(
              hintText: '請自行輸入費用說明（例如：各自點餐，男女免單）',
            ),
          ),
        ],
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF141824),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _neonCyan.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '入群需要批核',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: _thinWeight,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '開啟後，第六名或之後報名的新成員，需經群主批核通過',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontWeight: _thinWeight,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _needApproval,
                activeThumbColor: _brightCyan,
                activeTrackColor: _neonCyan.withValues(alpha: 0.45),
                inactiveThumbColor: Colors.grey,
                inactiveTrackColor: Colors.black45,
                onChanged: (val) {
                  setState(() => _needApproval = val);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF141824),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _neonCyan.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '開局鎖定簽到',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: _thinWeight,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '活動開始後啟用現場簽到驗證機制',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontWeight: _thinWeight,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _lockScanCheckIn,
                activeThumbColor: _brightCyan,
                activeTrackColor: _neonCyan.withValues(alpha: 0.45),
                inactiveThumbColor: Colors.grey,
                inactiveTrackColor: Colors.black45,
                onChanged: (val) {
                  setState(() => _lockScanCheckIn = val);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          '其他備註 (選填)',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: _thinWeight,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _remarkController,
          maxLines: 3,
          style: const TextStyle(
              color: Colors.white, fontSize: 13.5, fontWeight: _thinWeight),
          decoration: _techInputDecoration(
            hintText: '請輸入活動注意事項、服裝要求或集合暗號...',
          ),
        ),
        const SizedBox(height: 36),
        Row(
          children: [
            Expanded(
              child: _TechActionButton(
                height: 48,
                isPrimary: false,
                flowSeconds: 6,
                onConfirmed: () {
                  if (!_validateSensitiveWordsBeforeProceed()) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => GroupDetailScreen(
                        groupName: displayGroupName,
                        venueName: displayVenueName,
                        address: displayAddress,
                        latitude: _pickedLatitude,
                        longitude: _pickedLongitude,
                        date: widget.selectedDate,
                        startTime: displayStartTime,
                        city: widget.selectedCity,
                        district: widget.selectedDistrict,
                        categoryTitle: widget.categoryTitle,
                        subCategoryTitle: widget.subCategoryTitle,
                        subCategoryIcon: widget.subCategoryIcon,
                        maxMembers: _maxMembers,
                        lockScanCheckIn: _lockScanCheckIn,
                        requireApproval: _needApproval,
                        feeDescription: _finalFeeDescription,
                        ageRangeText: _ageRangeText,
                        remarkText: _remarkController.text.trim(),
                      ),
                    ),
                  );
                },
                child: const Text(
                  '預覽群組資料',
                  style: TextStyle(
                    color: _neonCyan,
                    fontSize: 12.5,
                    fontWeight: _thinWeight,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TechActionButton(
                height: 48,
                isPrimary: true,
                flowSeconds: 5,
                onConfirmed: _isPublishing
                    ? () {}
                    : () => _publishGroupToSupabase(
                          displayGroupName: displayGroupName,
                          displayVenueName: displayVenueName,
                          displayAddress: displayAddress,
                          displayStartTime: displayStartTime,
                        ),
                child: Text(
                  _isPublishing ? '發佈中...' : '確認發佈',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: _thinWeight,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 30),
      ],
    );
  }
}

class _TechActionButton extends StatefulWidget {
  final double height;
  final bool isPrimary;
  final int flowSeconds;
  final VoidCallback onConfirmed;
  final Widget child;

  const _TechActionButton({
    required this.height,
    this.isPrimary = true,
    required this.flowSeconds,
    required this.onConfirmed,
    required this.child,
  });

  @override
  State<_TechActionButton> createState() => _TechActionButtonState();
}

class _TechActionButtonState extends State<_TechActionButton>
    with TickerProviderStateMixin {
  late final AnimationController _lampController;
  late final Animation<double> _lampPulse;
  late final AnimationController _flowController;
  bool _isTriggering = false;

  @override
  void initState() {
    super.initState();
    _lampController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _lampPulse = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.85), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 0.08), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.08, end: 0.95), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.95, end: 0.0), weight: 25),
    ]).animate(CurvedAnimation(parent: _lampController, curve: Curves.easeOut));
    _flowController = AnimationController(
      vsync: this,
      duration: Duration(seconds: widget.flowSeconds),
    )..repeat();
  }

  @override
  void dispose() {
    _lampController.dispose();
    _flowController.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (_isTriggering) return;
    _isTriggering = true;
    try {
      await _lampController.forward(from: 0.0);
    } finally {
      _isTriggering = false;
    }
    if (!mounted) return;
    widget.onConfirmed();
  }

  @override
  Widget build(BuildContext context) {
    final Color borderBase = widget.isPrimary
        ? _CreateGroupDetailScreenState._neonCyan.withValues(alpha: 0.72)
        : _CreateGroupDetailScreenState._neonCyan.withValues(alpha: 0.36);
    final List<Color> bgColors = widget.isPrimary
        ? const [Color(0xFF102A38), Color(0xFF0B1924)]
        : const [Color(0xFF161B26), Color(0xFF0E121B)];

    return GestureDetector(
      onTap: _handleTap,
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AnimatedBuilder(
            animation: Listenable.merge([_lampController, _flowController]),
            builder: (context, _) {
              final double lamp = _lampPulse.value.clamp(0.0, 1.0);
              final double flowT = _flowController.value;
              final bool showFlow = flowT < 0.22;
              final double sweepX = -1.4 + (flowT / 0.22) * 2.8;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: bgColors,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: lamp > 0.05
                            ? Color.lerp(
                                borderBase,
                                _CreateGroupDetailScreenState._brightCyan,
                                lamp,
                              )!
                            : borderBase,
                        width: lamp > 0.05 ? 1.6 : 1.0,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 9,
                    bottom: 9,
                    child: Container(
                      width: 2,
                      decoration: BoxDecoration(
                        color: _CreateGroupDetailScreenState._neonCyan
                            .withValues(alpha: widget.isPrimary ? 0.65 : 0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  if (showFlow)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment(sweepX - 0.35, -0.2),
                            end: Alignment(sweepX + 0.35, 0.2),
                            colors: const [
                              Colors.transparent,
                              Color(0x2480F6FF),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (lamp > 0.01)
                    IgnorePointer(
                      child: Container(
                        color: _CreateGroupDetailScreenState._brightCyan
                            .withValues(alpha: (lamp * 0.28).clamp(0.0, 0.32)),
                      ),
                    ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: widget.child,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}