import 'dart:async';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';
import 'chat_detail_screen.dart';
import 'group_dialog_helper.dart';
import 'group_media_editor_screen.dart';
import 'group_member_list_screen.dart';
import 'other_user_profile_screen.dart';
import 'profile_screen.dart';
import 'services/location_service.dart';
import 'video_feed_screen.dart';

enum GroupRole { host, admin, member }

class GroupDetailScreen extends StatefulWidget {
  final String? groupId;
  final String groupName;
  final String venueName;
  final String address;
  final double? latitude;
  final double? longitude;
  final String date;
  final String startTime;
  final String city;
  final String district;
  final String categoryTitle;
  final String subCategoryTitle;
  final String subCategoryIcon;
  final String coverUrl;
  final String videoUrl;
  final int maxMembers;
  final bool lockScanCheckIn;
  final bool requireApproval;
  final String feeDescription;
  final String ageRangeText;
  final String remarkText;
  final bool initialIsMember;
  final GroupRole initialRole;
  final int currentActiveJoinedCount;

  const GroupDetailScreen({
    super.key,
    this.groupId,
    this.groupName = '精彩組局',
    this.venueName = '精選場地',
    this.address = '商圈核心地標',
    this.latitude,
    this.longitude,
    this.date = '',
    this.startTime = '20:00',
    this.city = '香港',
    this.district = '香港島',
    this.categoryTitle = '派對節慶',
    this.subCategoryTitle = 'KTV歡唱',
    this.subCategoryIcon = '',
    this.coverUrl = '',
    this.videoUrl = '',
    this.maxMembers = 20,
    this.lockScanCheckIn = true,
    this.requireApproval = true,
    this.feeDescription = 'AA',
    this.ageRangeText = '18歲 ~ 不限',
    this.remarkText = '',
    this.initialIsMember = false,
    this.initialRole = GroupRole.member,
    this.currentActiveJoinedCount = 0,
  });

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  static const int _freeMaxActiveJoined = 2;
  static const int _vipMaxActiveJoined = 6;
  static const int _approvalThresholdMembers = 5;
  static const Color _bgDark = Color(0xFF0B0E16);
  static const Color _cardDark = Color(0xFF141824);
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _brightCyan = Color(0xFF80F6FF);
  static const Color _pinkColor = Color(0xFFFF69B4);
  static const Color _blueColor = Color(0xFF2A85FF);
  static const FontWeight _thinWeight = FontWeight.w300;

  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  final ImagePicker _picker = ImagePicker();

  String get currentUserId => _shared.resolveActiveUserIdentity().trim();
  RealtimeChannel? _groupChannel;

  late GroupRole _currentRole;
  late bool _isUserInGroup;
  bool _hasAppliedToGroup = false;
  late int _activeJoinedCount;
  bool _isJoiningGroup = false;
  String _joinLimitReminderText = '';

  late String _currentGroupName;
  late String _currentVenueName;
  late String _currentAddress;
  double? _currentLatitude;
  double? _currentLongitude;
  late String _currentDate;
  late String _currentStartTime;
  late String _currentCity;
  late String _currentDistrict;
  late String _currentCategoryTitle;
  late String _currentSubCategoryTitle;
  late String _currentFeeDescription;
  late RangeValues _currentAgeRange;
  late String _currentRemarkText;
  late int _currentMaxMembers;
  late int _enrolledCount;
  late bool _approvalAfterFiveEnabled;

  String _currentCoverUrl = '';
  XFile? _localCoverFile;
  Uint8List? _localCoverBytes;
  double _coverScale = 1.0;
  String _currentVideoUrl = '';
  XFile? _localVideoFile;
  double _videoScale = 1.0;

  bool _isDismissedByHost = false;
  bool _isNaturalExpired = false;
  bool _isNoticeExpanded = false;
  late String _noticeText;

  final List _pendingApplicants = [];
  late List _membersList;
  final Map<String, String> _avatarUrlByUserKey = {};

  bool get _isHost => _currentRole == GroupRole.host;
  bool get _isHostOrAdmin =>
      _currentRole == GroupRole.host || _currentRole == GroupRole.admin;
  int get _maxActiveJoinedLimit =>
      _shared.isMonthlyCardActive ? _vipMaxActiveJoined : _freeMaxActiveJoined;
  bool get _isGroupEnded => _isDismissedByHost || _isNaturalExpired;
  bool get _effectiveApprovalRequired =>
      _approvalAfterFiveEnabled && _enrolledCount >= _approvalThresholdMembers;

  bool _isMemberSelf(Map m) {
    final uid = (m['userId'] ?? m['user_id'] ?? '').toString().trim();
    final name = (m['name'] ?? '').toString().trim();
    final myName = _shared.currentUserName.trim();
    return (uid.isNotEmpty && currentUserId.isNotEmpty && uid == currentUserId) ||
        (myName.isNotEmpty && name == myName);
  }

  Future<int> _countUserActiveJoinedGroupsFromCloud() async {
    final String uid = currentUserId;
    if (uid.isEmpty) return _activeJoinedCount;
    try {
      final rows = await _supabase
          .from('groups')
          .select(
              'id, status, is_dismissed, event_date, start_time, group_members');
      int count = 0;
      for (final raw in rows) {
        final statusVal = (raw['status'] ?? '').toString().trim();
        if (raw['is_dismissed'] == true || statusVal == 'dismissed') {
          continue;
        }
        final dt = _parseEventDateTime(
          (raw['event_date'] ?? '').toString(),
          (raw['start_time'] ?? '').toString(),
        );
        if (dt != null &&
            !DateTime.now().isBefore(dt.add(const Duration(hours: 6)))) {
          continue;
        }
        final List mList = (raw['group_members'] as List?) ?? const [];
        final bool joined = mList.any((m) => m is Map && _isMemberSelf(m));
        if (joined) count++;
      }
      return count;
    } catch (_) {
      return _activeJoinedCount;
    }
  }

  DateTime? _parseEventDateTime(String dateStr, String timeStr) {
    try {
      final cleanDate = dateStr.replaceAll('/', '-').trim();
      final dateParts = cleanDate.split('-');
      if (dateParts.length < 3) return null;
      final int year = int.parse(dateParts[0]);
      final int month = int.parse(dateParts[1]);
      final int day = int.parse(dateParts[2]);
      int hour = 20;
      int minute = 0;
      final timeMatches = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(timeStr);
      if (timeMatches != null) {
        hour = int.parse(timeMatches.group(1)!);
        minute = int.parse(timeMatches.group(2)!);
      }
      return DateTime(year, month, day, hour, minute);
    } catch (_) {
      return null;
    }
  }

  void _checkNaturalExpiration(String dateStr, String timeStr) {
    final dt = _parseEventDateTime(dateStr, timeStr);
    if (dt != null &&
        !DateTime.now().isBefore(dt.add(const Duration(hours: 6)))) {
      _isNaturalExpired = true;
    }
  }

  @override
  void initState() {
    super.initState();
    _currentRole = widget.initialRole;
    _isUserInGroup = widget.initialIsMember;
    _activeJoinedCount = widget.currentActiveJoinedCount;
    _currentGroupName = widget.groupName;
    _currentVenueName = widget.venueName;
    _currentAddress = widget.address;
    _currentLatitude = widget.latitude;
    _currentLongitude = widget.longitude;
    _currentDate = widget.date;
    _currentStartTime = widget.startTime;
    _currentCity = widget.city;
    _currentDistrict = widget.district;
    _currentCategoryTitle = widget.categoryTitle;
    _currentSubCategoryTitle = widget.subCategoryTitle;
    _currentCoverUrl = widget.coverUrl;
    _currentVideoUrl = widget.videoUrl;
    _currentFeeDescription = widget.feeDescription;
    _currentAgeRange = _parseAgeRangeText(widget.ageRangeText);
    _currentRemarkText = widget.remarkText;
    _currentMaxMembers = widget.maxMembers.clamp(8, 100);
    _approvalAfterFiveEnabled = widget.requireApproval;
    _enrolledCount = _isUserInGroup ? 1 : 0;
    _membersList = _isUserInGroup
        ? [
            {
              'userId': currentUserId,
              'name': _shared.currentUserName.isNotEmpty
                  ? _shared.currentUserName
                  : '茶花 🤍',
              'role': _currentRole == GroupRole.host
                  ? '群主 (MASTER)'
                  : (_currentRole == GroupRole.admin ? '管理員' : '群友'),
            },
          ]
        : [];
    _noticeText = _buildInitialNoticeText();
    _checkNaturalExpiration(_currentDate, _currentStartTime);
    _shared.addListener(_onSharedStateChanged);
    final String? gid = widget.groupId;
    if (gid != null && gid.trim().isNotEmpty) {
      final String cleanGid = gid.trim();
      _hydrateFromSharedCache(cleanGid);
      _shared.startGroupJoinMonitor(cleanGid);
      _loadGroupFromSupabase(cleanGid);
      _subscribeGroupRealtime(cleanGid);
    } else {
      _hydrateMemberAvatarsFromProfiles();
    }
  }

  void _onSharedStateChanged() {
    if (!mounted) return;
    final String? gid = widget.groupId;
    if (gid != null && gid.trim().isNotEmpty) {
      final String cleanGid = gid.trim();
      if (_shared.isGroupBlocked(cleanGid) ||
          _shared.isGroupBlocked(_currentGroupName)) {
        _isUserInGroup = false;
        _hasAppliedToGroup = false;
      }
      _hydrateFromSharedCache(cleanGid);
      final latestRow = _shared.getLatestGroupRow(cleanGid);
      if (latestRow != null) {
        _applyGroupRowData(latestRow, triggerSetState: true);
        return;
      }
    }
    setState(() {});
  }

  void _hydrateFromSharedCache(String gid) {
    final joinState = _shared.getOrCreateGroupJoinState(gid);
    _hasAppliedToGroup = joinState['hasApplied'] == true;
    final List cachedApps = (joinState['pendingApplicants'] as List?) ?? [];
    final List cachedMembers = (joinState['members'] as List?) ?? [];
    final int? cachedEnrolled = joinState['enrolledCount'] as int?;
    _pendingApplicants
      ..clear()
      ..addAll(cachedApps.map((e) => Map.from(e as Map)));
    if (cachedMembers.isNotEmpty) {
      _membersList = cachedMembers.map((e) => Map.from(e as Map)).toList();
      _resolveRoleAndMembershipFromList(_membersList);
    }
    if (cachedEnrolled != null) {
      _enrolledCount = cachedEnrolled.clamp(0, _currentMaxMembers);
    }
    _cacheAvatarsFromMemberMaps(_membersList);
  }

  void _cacheAvatarsFromMemberMaps(List members) {
    for (final raw in members) {
      if (raw is! Map) continue;
      final String uid =
          (raw['userId'] ?? raw['user_id'] ?? '').toString().trim();
      final String name = (raw['name'] ?? '').toString().trim();
      final String directUrl =
          (raw['avatarUrl'] ?? raw['avatar_url'] ?? '').toString().trim();
      if (directUrl.isNotEmpty) {
        if (uid.isNotEmpty) _avatarUrlByUserKey['uid:$uid'] = directUrl;
        if (name.isNotEmpty) _avatarUrlByUserKey['name:$name'] = directUrl;
      }
    }
  }

  Future<void> _hydrateMemberAvatarsFromProfiles() async {
    final List<String> uids = [];
    final List<String> names = [];
    for (final raw in _membersList) {
      if (raw is! Map) continue;
      final String uid =
          (raw['userId'] ?? raw['user_id'] ?? '').toString().trim();
      final String name = (raw['name'] ?? '').toString().trim();
      if (uid.isNotEmpty && !uids.contains(uid)) uids.add(uid);
      if (name.isNotEmpty && !names.contains(name)) names.add(name);
    }
    if (uids.isEmpty && names.isEmpty) return;
    try {
      const cols =
          'id, nickname, avatar_url, dynamic_avatar_url, active_avatar_type, monthly_card_days, is_monthly_active';
      List<dynamic> rows = uids.isNotEmpty
          ? await _supabase.from('profiles').select(cols).inFilter('id', uids)
          : const [];
      if (rows.isEmpty && names.isNotEmpty) {
        rows = await _supabase
            .from('profiles')
            .select(cols)
            .inFilter('nickname', names);
      }
      if (!mounted || rows.isEmpty) return;
      bool updated = false;
      for (final r in rows) {
        if (r is! Map) continue;
        final String resolvedUrl = _shared.resolveUserAvatarUrl(r).trim();
        if (resolvedUrl.isEmpty) continue;
        final String id = (r['id'] ?? '').toString().trim();
        final String nick = (r['nickname'] ?? '').toString().trim();
        if (id.isNotEmpty && _avatarUrlByUserKey['uid:$id'] != resolvedUrl) {
          _avatarUrlByUserKey['uid:$id'] = resolvedUrl;
          updated = true;
        }
        if (nick.isNotEmpty && _avatarUrlByUserKey['name:$nick'] != resolvedUrl) {
          _avatarUrlByUserKey['name:$nick'] = resolvedUrl;
          updated = true;
        }
      }
      if (updated && mounted) setState(() {});
    } catch (e) {
      debugPrint('ℹ️ [GroupDetailScreen] 載入成員頭像略過: $e');
    }
  }

  String _resolveMemberAvatar(Map? member, {String fallbackName = ''}) {
    final String uid =
        (member?['userId'] ?? member?['user_id'] ?? '').toString().trim();
    final String name = (member?['name'] ?? fallbackName).toString().trim();
    final String direct =
        (member?['avatarUrl'] ?? member?['avatar_url'] ?? '').toString().trim();
    if (direct.isNotEmpty) return direct;
    if (uid.isNotEmpty && (_avatarUrlByUserKey['uid:$uid'] ?? '').isNotEmpty) {
      return _avatarUrlByUserKey['uid:$uid']!;
    }
    if (name.isNotEmpty &&
        (_avatarUrlByUserKey['name:$name'] ?? '').isNotEmpty) {
      return _avatarUrlByUserKey['name:$name']!;
    }
    if (uid.isNotEmpty && uid == currentUserId) {
      return _shared.resolveUserAvatarUrl({
        'monthly_card_days': _shared.monthlyCardDays,
        'is_monthly_active': _shared.isMonthlyCardActive,
      }).trim();
    }
    return '';
  }

  void _resolveRoleAndMembershipFromList(List members, {String? creatorId}) {
    bool foundInList = false;
    GroupRole resolved = GroupRole.member;
    for (var raw in members) {
      if (raw is! Map) continue;
      final uid = (raw['userId'] ?? raw['user_id'] ?? '').toString().trim();
      final name = (raw['name'] ?? '').toString().trim();
      final roleText = (raw['role'] ?? '').toString();
      final bool isSelf =
          (uid.isNotEmpty && currentUserId.isNotEmpty && uid == currentUserId) ||
              (uid.isEmpty &&
                  name.isNotEmpty &&
                  name == _shared.currentUserName.trim());
      if (isSelf) {
        foundInList = true;
        if (roleText.contains('群主') ||
            roleText.toUpperCase().contains('MASTER')) {
          resolved = GroupRole.host;
        } else if (roleText.contains('管理')) {
          resolved = GroupRole.admin;
        }
      }
    }
    if (!foundInList && creatorId != null && creatorId.trim() == currentUserId) {
      resolved = GroupRole.host;
    }
    _currentRole = resolved;
    _isUserInGroup = foundInList;
  }

  void _subscribeGroupRealtime(String gid) {
    try {
      _groupChannel?.unsubscribe();
      _groupChannel = _supabase
          .channel('public:groups:$gid')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'groups',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: gid,
            ),
            callback: (payload) {
              if (!mounted) return;
              final Map<String, dynamic> row = payload.newRecord;
              if (row.isNotEmpty) _applyGroupRowData(row);
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('ℹ️ [GroupDetailScreen] Realtime 訂閱略過: $e');
    }
  }

  @override
  void dispose() {
    _shared.stopGroupJoinMonitor();
    _shared.removeListener(_onSharedStateChanged);
    _groupChannel?.unsubscribe();
    super.dispose();
  }

  void _syncMembersToCacheAndCloud(List nextMembers, int nextCount) {
    _cacheAvatarsFromMemberMaps(nextMembers);
    _hydrateMemberAvatarsFromProfiles();
    final String? gid = widget.groupId;
    if (gid != null && gid.trim().isNotEmpty) {
      final cache = _shared.getOrCreateGroupJoinState(gid.trim());
      cache['members'] = nextMembers;
      cache['enrolledCount'] = nextCount;
    }
    _updateGroupFieldsInSupabase({
      'group_members': nextMembers,
      'enrolled_count': nextCount,
    });
  }

  void _applyGroupRowData(
    Map<String, dynamic> row, {
    bool triggerSetState = true,
  }) {
    final String statusVal = (row['status'] ?? '').toString();
    final bool dismissedFlag =
        row['is_dismissed'] == true || statusVal == 'dismissed';
    final String dbDate = (row['event_date'] as String?) ?? _currentDate;
    final String dbTime = (row['start_time'] as String?) ?? _currentStartTime;
    final dt = _parseEventDateTime(dbDate, dbTime);
    final bool naturalExpired =
        dt != null && !DateTime.now().isBefore(dt.add(const Duration(hours: 6)));
    List loadedMembers = [];
    if (row['group_members'] is List &&
        (row['group_members'] as List).isNotEmpty) {
      loadedMembers = (row['group_members'] as List)
          .map((e) => Map.from(e as Map))
          .toList();
    }
    final String creator = (row['creator_id'] ?? '').toString().trim();
    if (loadedMembers.isEmpty && creator.isNotEmpty) {
      loadedMembers.add({
        'userId': creator,
        'name': creator == currentUserId && _shared.currentUserName.isNotEmpty
            ? _shared.currentUserName
            : '群主',
        'role': '群主 (MASTER)',
      });
    }
    _cacheAvatarsFromMemberMaps(loadedMembers);
    _resolveRoleAndMembershipFromList(loadedMembers, creatorId: creator);
    final int nextMax =
        ((row['max_members'] as int?) ?? _currentMaxMembers).clamp(8, 100);
    final int nextEnrolled =
        ((row['enrolled_count'] as int?) ?? loadedMembers.length)
            .clamp(0, nextMax);
    List loadedApplicants = [];
    if (row['pending_applicants'] is List) {
      loadedApplicants = (row['pending_applicants'] as List)
          .where((a) => a is Map)
          .map((a) => Map.from(a as Map))
          .toList();
    }
    final String? gid = widget.groupId;
    bool nextHasApplied = _hasAppliedToGroup;
    if (gid != null && gid.trim().isNotEmpty) {
      final cache = _shared.getOrCreateGroupJoinState(gid.trim());
      cache['members'] = loadedMembers;
      cache['enrolledCount'] = nextEnrolled;
      if (row['pending_applicants'] is List) {
        cache['pendingApplicants'] = loadedApplicants;
      }
      final List effectiveApps = (cache['pendingApplicants'] as List?) ?? [];
      if (_isUserInGroup) {
        cache['hasApplied'] = false;
        nextHasApplied = false;
      } else if (row['pending_applicants'] is List) {
        nextHasApplied = effectiveApps.any((a) =>
            a is Map &&
            (a['userId'] ?? a['user_id'] ?? '').toString().trim() ==
                currentUserId);
        cache['hasApplied'] = nextHasApplied;
      }
    }
    void applyState() {
      _isDismissedByHost = dismissedFlag;
      _isNaturalExpired = naturalExpired;
      _hasAppliedToGroup = nextHasApplied;
      _membersList = loadedMembers;
      if (row['pending_applicants'] is List) {
        _pendingApplicants
          ..clear()
          ..addAll(loadedApplicants);
      }
      _currentGroupName = (row['group_name'] as String?) ?? _currentGroupName;
      _currentVenueName = (row['venue_name'] as String?) ?? _currentVenueName;
      _currentAddress = (row['address'] as String?) ?? _currentAddress;
      if (row.containsKey('latitude') || row.containsKey('longitude')) {
        final double? dbLat = LocationService.parseCoordinate(row['latitude']);
        final double? dbLng = LocationService.parseCoordinate(row['longitude']);
        if (dbLat != null && dbLng != null) {
          _currentLatitude = dbLat;
          _currentLongitude = dbLng;
        } else {
          _currentLatitude = null;
          _currentLongitude = null;
        }
      }
      _currentDate = dbDate;
      _currentStartTime = dbTime;
      _currentCity = (row['city'] as String?) ?? _currentCity;
      _currentDistrict = (row['district'] as String?) ?? _currentDistrict;
      _currentCategoryTitle =
          (row['category_title'] as String?) ?? _currentCategoryTitle;
      _currentSubCategoryTitle =
          (row['sub_category_title'] as String?) ?? _currentSubCategoryTitle;
      _currentCoverUrl = (row['cover_url'] as String?) ?? _currentCoverUrl;
      _currentVideoUrl = (row['video_url'] as String?) ?? _currentVideoUrl;
      _currentMaxMembers = nextMax;
      _enrolledCount = nextEnrolled;
      _currentFeeDescription =
          (row['fee_description'] as String?) ?? _currentFeeDescription;
      final dbAgeRange = row['age_range_text'] as String?;
      if (dbAgeRange != null && dbAgeRange.trim().isNotEmpty) {
        _currentAgeRange = _parseAgeRangeText(dbAgeRange);
      }
      _approvalAfterFiveEnabled =
          (row['require_approval'] as bool?) ?? _approvalAfterFiveEnabled;
      _currentRemarkText = (row['remark_text'] as String?) ?? _currentRemarkText;
      final dbNotice = (row['notice_text'] as String?) ?? '';
      _noticeText =
          dbNotice.trim().isNotEmpty ? dbNotice : _buildInitialNoticeText();
    }

    if (triggerSetState && mounted) {
      setState(applyState);
    } else {
      applyState();
    }
    _hydrateMemberAvatarsFromProfiles();
  }

  Future<void> _loadGroupFromSupabase(String groupId) async {
    try {
      final row = await _shared.fetchGroupLatestFromSupabase(groupId);
      if (row != null && mounted) {
        _applyGroupRowData(Map<String, dynamic>.from(row as Map));
      }
    } catch (e) {
      debugPrint('❌ 讀取組局詳情失敗: $e');
    }
  }

  Future<void> _updateGroupFieldsInSupabase(Map fields) async {
    final String? gid = widget.groupId;
    if (gid == null || gid.isEmpty) return;
    try {
      await _supabase.from('groups').update(fields).eq('id', gid);
    } catch (e) {
      debugPrint('❌ 同步更新 Supabase groups 失敗: $e');
    }
  }

  Future<void> _editGroupLocationFromDetail() async {
    if (!_isHostOrAdmin || _isGroupEnded) return;
    final PickedLocation? picked = await LocationService.showLocationPickerSheet(
      context: context,
      sheetTitle: '修改活動地點與真實定位',
      confirmLabel: '儲存活動定位',
      cityBias: _currentCity,
      initialTitle: _currentVenueName,
      initialAddress: _currentAddress,
      initialLatitude: _currentLatitude,
      initialLongitude: _currentLongitude,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (picked.title.trim().isNotEmpty) {
        _currentVenueName = picked.title.trim();
      }
      _currentAddress = picked.address.trim();
      _currentLatitude = picked.latitude;
      _currentLongitude = picked.longitude;
    });
    final String? gid = widget.groupId;
    if (gid != null && gid.trim().isNotEmpty) {
      final Map<String, dynamic> fullPayload = {
        'venue_name': _currentVenueName,
        'address': _currentAddress,
        'latitude': _currentLatitude,
        'longitude': _currentLongitude,
      };
      try {
        await _supabase.from('groups').update(fullPayload).eq('id', gid.trim());
      } catch (_) {
        await _updateGroupFieldsInSupabase({
          'venue_name': _currentVenueName,
          'address': _currentAddress,
        });
      }
    }
    if (!mounted) return;
    _shared.showTechBanner(
      picked.hasCoordinates ? '活動真實定位已更新' : '活動地址已更新',
      accentColor: _neonCyan,
    );
  }

  Future<bool> _canApplicantJoinGroup(Map applicant) async {
    final String uid =
        (applicant['userId'] ?? applicant['user_id'] ?? '').toString().trim();
    int? applicantJoinedCount = applicant['activeJoinedCount'] is int
        ? applicant['activeJoinedCount'] as int
        : null;
    bool applicantHasMonthlyCard = applicant['isMonthlyCardActive'] == true;
    if (uid.isNotEmpty) {
      try {
        final profileRow = await _supabase
            .from('profiles')
            .select('monthly_card_days, is_monthly_active')
            .eq('id', uid)
            .maybeSingle();
        if (profileRow != null) {
          final int days = (profileRow['monthly_card_days'] as int?) ?? 0;
          applicantHasMonthlyCard =
              (profileRow['is_monthly_active'] == true) || (days > 0);
        }
        if (applicantJoinedCount == null) {
          final allGroups = await _supabase
              .from('groups')
              .select('id, status, is_dismissed, group_members');
          int count = 0;
          for (final g in allGroups) {
            if (g['is_dismissed'] == true ||
                (g['status'] ?? '').toString() == 'dismissed') {
              continue;
            }
            final List mList = (g['group_members'] as List?) ?? const [];
            if (mList.any((m) =>
                m is Map &&
                (m['userId'] ?? m['user_id'] ?? '').toString().trim() == uid)) {
              count++;
            }
          }
          applicantJoinedCount = count;
        }
      } catch (e) {
        debugPrint('ℹ️ [GroupDetailScreen] 查詢申請者入群上限略過: $e');
      }
    }
    final int limit =
        applicantHasMonthlyCard ? _vipMaxActiveJoined : _freeMaxActiveJoined;
    return (applicantJoinedCount ?? 0) < limit;
  }

  Future<String> _uploadMediaToStorage({
    required XFile file,
    required String bucket,
    required String folder,
    required String defaultExt,
  }) async {
    final String lower = '${file.name} ${file.path}'.toLowerCase();
    String ext = defaultExt;
    for (var candidate in ['jpg', 'jpeg', 'png', 'webp', 'mp4', 'mov', 'webm']) {
      if (lower.contains('.$candidate')) {
        ext = candidate;
        break;
      }
    }
    final String path = '$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';
    if (kIsWeb) {
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.isEmpty) return '';
      await _supabase.storage.from(bucket).uploadBinary(
            path,
            bytes,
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
    return _supabase.storage.from(bucket).getPublicUrl(path);
  }

  Future<void> _openMediaEditorFromDetail(int mode) async {
    if (!_isHostOrAdmin) {
      _showPermissionDenied('僅限群主與管理員修改主圖或短片');
      return;
    }
    if (_isGroupEnded) {
      _showPermissionDenied('已結束或已解散的群組無法修改媒體');
      return;
    }
    XFile? cover = _localCoverFile;
    Uint8List? coverBytes = _localCoverBytes;
    XFile? video = _localVideoFile;
    if (mode == 0 && cover == null) {
      try {
        final XFile? file = await _picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 80,
          maxWidth: 1080,
        );
        if (file == null || !mounted) return;
        cover = file;
        if (kIsWeb) coverBytes = await file.readAsBytes();
      } catch (_) {}
    } else if (mode == 1 && video == null) {
      try {
        final XFile? file = await _picker.pickVideo(
          source: ImageSource.gallery,
          maxDuration: const Duration(seconds: 60),
        );
        if (file == null || !mounted) return;
        video = file;
      } catch (_) {}
    }
    if (!mounted) return;
    final dynamic rawResult = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GroupMediaEditorScreen(
          groupTitle: _currentGroupName,
          venueLabel: '$_currentCity $_currentDistrict · $_currentVenueName',
          initialMode: mode,
          initialCoverFile: cover,
          initialCoverBytes: coverBytes,
          initialCoverName: cover?.name ?? '',
          initialCoverScale: _coverScale,
          initialVideoFile: video,
          initialVideoName: video?.name ?? '',
          initialVideoScale: _videoScale,
        ),
      ),
    );
    if (rawResult is! GroupMediaEditorResult || !mounted) return;
    setState(() {
      if (rawResult.coverFile != null) {
        _localCoverFile = rawResult.coverFile;
        _localCoverBytes = rawResult.coverBytes;
      }
      _coverScale = rawResult.coverScale;
      if (rawResult.videoFile != null) _localVideoFile = rawResult.videoFile;
      _videoScale = rawResult.videoScale;
    });
    final Map updates = {};
    if (rawResult.coverFile != null) {
      try {
        final url = await _uploadMediaToStorage(
          file: rawResult.coverFile!,
          bucket: 'group-covers',
          folder: currentUserId,
          defaultExt: 'jpg',
        );
        if (url.isNotEmpty && mounted) {
          setState(() => _currentCoverUrl = url);
          updates['cover_url'] = url;
        }
      } catch (_) {}
    }
    if (rawResult.videoFile != null) {
      try {
        final url = await _uploadMediaToStorage(
          file: rawResult.videoFile!,
          bucket: 'group-videos',
          folder: currentUserId,
          defaultExt: 'mp4',
        );
        if (url.isNotEmpty && mounted) {
          setState(() => _currentVideoUrl = url);
          updates['video_url'] = url;
        }
      } catch (_) {}
    }
    if (updates.isNotEmpty) await _updateGroupFieldsInSupabase(updates);
    if (mounted) {
      _shared.showTechBanner(
        mode == 0 ? '已更新主圖' : '已更新短片',
        accentColor: _neonCyan,
      );
    }
  }

  Widget _buildCardThumbnail() {
    if (_localCoverFile != null) {
      if (kIsWeb && _localCoverBytes != null && _localCoverBytes!.isNotEmpty) {
        return Transform.scale(
          scale: _coverScale.clamp(0.8, 1.5),
          child: Image.memory(_localCoverBytes!, fit: BoxFit.cover),
        );
      }
      if (!kIsWeb && _localCoverFile!.path.isNotEmpty) {
        return Transform.scale(
          scale: _coverScale.clamp(0.8, 1.5),
          child: Image.file(File(_localCoverFile!.path), fit: BoxFit.cover),
        );
      }
    }
    if (_currentCoverUrl.trim().isNotEmpty) {
      return Transform.scale(
        scale: _coverScale.clamp(0.8, 1.5),
        child: CachedNetworkImage(
          imageUrl: _currentCoverUrl.trim(),
          fit: BoxFit.cover,
          memCacheWidth: 240,
          memCacheHeight: 240,
          fadeInDuration: Duration.zero,
          fadeOutDuration: Duration.zero,
          placeholder: (_, __) => _buildDefaultCategoryThumb(),
          errorWidget: (_, __, ___) => _buildDefaultCategoryThumb(),
        ),
      );
    }
    return _buildDefaultCategoryThumb();
  }

  Widget _buildDefaultCategoryThumb() {
    if (widget.subCategoryIcon.isNotEmpty) {
      return Image.asset(
        widget.subCategoryIcon,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Center(
          child: FaIcon(FontAwesomeIcons.champagneGlasses,
              color: _neonCyan, size: 30),
        ),
      );
    }
    return const Center(
      child: FaIcon(FontAwesomeIcons.champagneGlasses,
          color: _neonCyan, size: 30),
    );
  }

  Future<void> _dismissGroupAction() async {
    if (!_isHost) {
      _showPermissionDenied('僅限群主可解散本群');
      return;
    }
    setState(() {
      _isDismissedByHost = true;
      _enrolledCount = 0;
      _hasAppliedToGroup = false;
      _pendingApplicants.clear();
      _membersList.removeWhere((raw) {
        final roleStr = ((raw as Map)['role'] ?? '').toString();
        return !roleStr.contains('群主') && !roleStr.contains('MASTER');
      });
    });
    final String? gid = widget.groupId;
    if (gid != null && gid.isNotEmpty) {
      try {
        await _supabase.from('groups').update({
          'status': 'dismissed',
          'is_dismissed': true,
          'dismissed_at': DateTime.now().toIso8601String(),
          'enrolled_count': 0,
          'group_members': _membersList,
          'pending_applicants': const [],
        }).eq('id', gid);
      } catch (e) {
        debugPrint('❌ 軟解散寫入失敗: $e');
      }
    }
    if (mounted) {
      _shared.showTechBanner(
        '本群已解散',
        accentColor: Colors.redAccent,
      );
      if (Navigator.canPop(context)) Navigator.pop(context, true);
    }
  }

  int _resolveCategoryIndex() {
    if (_currentCategoryTitle.contains('運動')) return 1;
    if (_currentCategoryTitle.contains('休閒')) return 2;
    if (_currentCategoryTitle.contains('派對')) return 3;
    return 0;
  }

  void _openEventVideoFeed(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VideoFeedScreen(
          initialCity: _currentCity,
          initialDistrict: _currentDistrict,
          initialCategoryIndex: _resolveCategoryIndex(),
          initialSubCategoryIndex: 0,
        ),
      ),
    );
  }

  void _openGroupChatRoom(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatDetailScreen(
          groupId: widget.groupId,
          chatTitle: _currentGroupName,
          isGroup: true,
          isDismissed: _isGroupEnded,
        ),
      ),
    );
  }

  Map _getCurrentHostProfile() {
    for (var m in _membersList) {
      if (m is Map) {
        final roleStr = (m['role'] ?? '').toString();
        if (roleStr.contains('群主') ||
            roleStr.toUpperCase().contains('MASTER')) {
          return m;
        }
      }
    }
    return {
      'userId': currentUserId,
      'name': _shared.currentUserName.isNotEmpty
          ? _shared.currentUserName
          : '群主',
      'role': '群主 (MASTER)',
    };
  }

  List _getCurrentAdminItems() {
    return [
      for (var m in _membersList)
        if (m is Map && ((m['role'] ?? '').toString().contains('管理'))) m,
    ];
  }

  RangeValues _parseAgeRangeText(String text) {
    final matches = RegExp(r'(\d+)').allMatches(text).toList();
    double start = 18;
    double end = 80;
    if (matches.isNotEmpty) {
      start = (double.tryParse(matches[0].group(1) ?? '') ?? 18).clamp(18, 70);
    }
    if (!text.contains('不限') && matches.length >= 2) {
      end = (double.tryParse(matches[1].group(1) ?? '') ?? 80)
          .clamp(start + 10, 80);
    }
    return RangeValues(start, end);
  }

  String get _formattedAgeRangeText {
    final start = _currentAgeRange.start.toInt();
    final end =
        _currentAgeRange.end >= 80 ? '不限' : '${_currentAgeRange.end.toInt()} 歲';
    return '$start 歲 ~ $end';
  }

  String _buildInitialNoticeText() {
    final baseLines = [
      '1) 請大家準時出席（開始時間：$_currentStartTime）',
      '2) 費用安排：$_currentFeeDescription｜人數上限：$_currentMaxMembers 人｜年齡限制：$_formattedAgeRangeText',
      '3) 遲到一小時的，踢！',
      '4) 愛護群友，不准人身攻擊',
    ];
    if (_currentRemarkText.isNotEmpty) {
      baseLines.add('5) 活動備註：$_currentRemarkText');
    }
    return baseLines.join('\n');
  }

  void _showPermissionDenied(String message) {
    _shared.showTechBanner(
      message,
      accentColor: Colors.redAccent,
    );
  }

  void _navigateToProfile(
    BuildContext context, {
    required String name,
    Map? memberMap,
  }) {
    final String cleanName = name.trim();
    final String targetUid =
        (memberMap?['userId'] ?? memberMap?['user_id'] ?? '').toString().trim();
    final bool isSelf =
        (targetUid.isNotEmpty &&
                currentUserId.isNotEmpty &&
                targetUid == currentUserId) ||
            cleanName == _shared.currentUserName.trim();
    if (isSelf) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const MyProfileScreen()),
      );
      return;
    }
    if (targetUid.isNotEmpty) {
      _shared.latestCloudMsgByCardId['profile_target_$cleanName'] = {
        'userId': targetUid,
        'name': cleanName,
        'avatarUrl': _resolveMemberAvatar(memberMap, fallbackName: cleanName),
      };
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OtherUserProfileDetailScreen(userName: cleanName),
      ),
    );
  }

  void _navigateToFullMemberList() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullMemberListScreen(
          groupId: widget.groupId,
          totalMembers: _currentMaxMembers,
          currentRole: _currentRole,
          members: _membersList,
          onDismissGroup: _dismissGroupAction,
          onUpdateMembers: (updated) {
            final nextCount = updated.length.clamp(0, _currentMaxMembers);
            setState(() {
              _membersList = updated;
              _enrolledCount = nextCount;
              _resolveRoleAndMembershipFromList(updated);
            });
            _syncMembersToCacheAndCloud(updated, nextCount);
          },
        ),
      ),
    );
  }

  void _handleLeaveGroup() {
    final updated = List.from(_membersList)
      ..removeWhere((raw) {
        final m = raw as Map;
        final uid = (m['userId'] ?? m['user_id'] ?? '').toString().trim();
        final n = (m['name'] ?? '').toString().trim();
        return (uid.isNotEmpty &&
                currentUserId.isNotEmpty &&
                uid == currentUserId) ||
            n == _shared.currentUserName.trim() ||
            n == '匿名群友' ||
            n == '我 (新成員)';
      });
    final int nextCount = updated.length.clamp(0, _currentMaxMembers);
    setState(() {
      _isUserInGroup = false;
      _hasAppliedToGroup = false;
      _currentRole = GroupRole.member;
      _enrolledCount = nextCount;
      _membersList = updated;
      if (_activeJoinedCount > 0) _activeJoinedCount -= 1;
    });
    final String? gid = widget.groupId;
    if (gid != null && gid.trim().isNotEmpty) {
      final cleanGid = gid.trim();
      final cache = _shared.getOrCreateGroupJoinState(cleanGid);
      cache['members'] = updated;
      cache['enrolledCount'] = nextCount;
      cache['hasApplied'] = false;
      _shared.recordExitGroup({
        'id': cleanGid,
        'name': _currentGroupName,
        'badge': '已退出',
        'isDismissed': false,
      });
      final String normId =
          _shared.normalizeGroupId(cleanGid, fallbackName: _currentGroupName);
      for (final item in _shared.localExitedGroupsList) {
        if (item is Map &&
            _shared.normalizeGroupId((item['id'] ?? '').toString(),
                    fallbackName: (item['name'] ?? '').toString()) ==
                normId) {
          item['createdAt'] = DateTime.now().toIso8601String();
          break;
        }
      }
    }
    _updateGroupFieldsInSupabase({
      'group_members': updated,
      'enrolled_count': nextCount,
    });
    _shared.notifyStateChanged();
  }

  Future<void> _handleJoinOrApplyGroup() async {
    if (_isJoiningGroup) return;
    if (_isGroupEnded) {
      _showPermissionDenied('活動已結束或已解散');
      return;
    }
    if (_hasAppliedToGroup) {
      _shared.showTechBanner(
        '已申請待批核',
        accentColor: _neonCyan,
      );
      return;
    }
    if (_enrolledCount >= _currentMaxMembers) {
      setState(() {
        _joinLimitReminderText =
            '本組局人數已滿（$_enrolledCount/$_currentMaxMembers），無法再加入';
      });
      _showPermissionDenied('本群已滿人');
      return;
    }
    _isJoiningGroup = true;
    try {
      final String? gid = widget.groupId;
      if (gid != null && gid.trim().isNotEmpty) {
        final latestRow =
            await _shared.fetchGroupLatestFromSupabase(gid.trim());
        if (latestRow != null && mounted) {
          _applyGroupRowData(Map<String, dynamic>.from(latestRow as Map));
          if (_isGroupEnded) {
            _showPermissionDenied('活動已結束或已解散');
            return;
          }
          if (_enrolledCount >= _currentMaxMembers) {
            setState(() {
              _joinLimitReminderText =
                  '本組局人數已滿（$_enrolledCount/$_currentMaxMembers），無法再加入';
            });
            _showPermissionDenied('本群已滿人');
            return;
          }
        }
      }
      final int syncedJoinedCount = await _countUserActiveJoinedGroupsFromCloud();
      if (!mounted) return;
      _activeJoinedCount = syncedJoinedCount;
      if (_activeJoinedCount >= _maxActiveJoinedLimit) {
        final String reminder = _shared.isMonthlyCardActive
            ? '已到加入上限（月卡最多同時加入 $_vipMaxActiveJoined 個活動，目前 $_activeJoinedCount 個）'
            : '已到加入上限（無月卡最多同時加入 $_freeMaxActiveJoined 個活動，目前 $_activeJoinedCount 個；開通月卡可至 $_vipMaxActiveJoined 個）';
        setState(() => _joinLimitReminderText = reminder);
        _shared.showTechBanner(
          _shared.isMonthlyCardActive ? '已達6群上限' : '無月卡限2群',
          accentColor: _neonCyan,
        );
        return;
      }
      setState(() => _joinLimitReminderText = '');
      final String actorName = _shared.currentUserName.isNotEmpty
          ? _shared.currentUserName
          : '茶花 🤍';
      if (_effectiveApprovalRequired) {
        final Map<String, dynamic> appPayload = {
          'userId': currentUserId,
          'name': actorName,
          'note': '申請加入本組局',
          'activeJoinedCount': _activeJoinedCount,
          'isMonthlyCardActive': _shared.isMonthlyCardActive,
          'appliedAt': DateTime.now().toIso8601String(),
        };
        setState(() {
          _hasAppliedToGroup = true;
          _pendingApplicants
            ..removeWhere((a) =>
                a is Map &&
                (a['userId'] ?? a['user_id'] ?? '').toString().trim() ==
                    currentUserId)
            ..insert(0, appPayload);
        });
        if (gid != null && gid.trim().isNotEmpty) {
          _shared.submitGroupApplicationToSupabase(
            groupId: gid.trim(),
            applicantName: actorName,
            note: '申請加入本組局',
            activeJoinedCount: _activeJoinedCount,
            isMonthlyCardActive: _shared.isMonthlyCardActive,
          );
        }
        _shared.showTechBanner(
          '已送出入群申請',
          accentColor: _neonCyan,
        );
        return;
      }
      final updated = List.from(_membersList);
      final bool alreadyInList = updated.any((raw) {
        final m = raw as Map;
        final uid = (m['userId'] ?? m['user_id'] ?? '').toString().trim();
        final name = (m['name'] ?? '').toString().trim();
        return (uid.isNotEmpty &&
                currentUserId.isNotEmpty &&
                uid == currentUserId) ||
            (name.isNotEmpty && name == actorName);
      });
      if (!alreadyInList) {
        updated.add({'userId': currentUserId, 'name': actorName, 'role': '群友'});
      }
      final int nextCount = updated.length.clamp(0, _currentMaxMembers);
      setState(() {
        _isUserInGroup = true;
        _hasAppliedToGroup = false;
        _currentRole = GroupRole.member;
        _enrolledCount = nextCount;
        _membersList = updated;
        _activeJoinedCount += 1;
      });
      if (gid != null && gid.trim().isNotEmpty) {
        _shared.syncDirectJoinToSupabase(
          groupId: gid.trim(),
          members: updated,
          enrolledCount: nextCount,
        );
      }
      _shared.showTechBanner(
        '已加入群組',
        accentColor: _neonCyan,
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ChatDetailScreen(
            groupId: widget.groupId,
            chatTitle: _currentGroupName,
            isGroup: true,
            isDismissed: _isGroupEnded,
          ),
        ),
      );
    } finally {
      _isJoiningGroup = false;
    }
  }

  BoxDecoration _techBoxDecoration({
    bool highlight = false,
    double radius = 16,
  }) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: highlight
            ? const [Color(0xFF132638), Color(0xFF0D1522)]
            : const [Color(0xFF161C2B), _cardDark],
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: highlight
            ? _neonCyan.withValues(alpha: 0.45)
            : _neonCyan.withValues(alpha: 0.18),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int femaleCount =
        (_enrolledCount * 0.58).round().clamp(0, _enrolledCount);
    final int maleCount =
        (_enrolledCount - femaleCount).clamp(0, _enrolledCount);
    final double femaleRatio =
        _enrolledCount > 0 ? (femaleCount / _enrolledCount).clamp(0.0, 1.0) : 1.0;
    final bool hasPendingBadge = _isHostOrAdmin &&
        _approvalAfterFiveEnabled &&
        _pendingApplicants.isNotEmpty;
    final hostProfile = _getCurrentHostProfile();
    final String hostName = (hostProfile['name'] ?? '群主').toString();
    final currentAdminItems = _getCurrentAdminItems();
    final List regularMemberItems = [
      for (var m in _membersList)
        if (m is Map &&
            !((m['role'] ?? '').toString().contains('群主')) &&
            !((m['role'] ?? '').toString().toUpperCase().contains('MASTER')) &&
            !((m['role'] ?? '').toString().contains('管理')))
          m,
    ].take(6).toList();

    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Scaffold(
        backgroundColor: _bgDark,
        appBar: AppBar(
          backgroundColor: _bgDark,
          elevation: 0,
          leading: IconButton(
            icon: const FaIcon(FontAwesomeIcons.arrowLeft,
                color: Colors.white, size: 16),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            _isGroupEnded ? '群組設置（已解散/已結束）' : '群組設置',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: _thinWeight,
            ),
          ),
          actions: [
            IconButton(
              icon: FaIcon(
                FontAwesomeIcons.gear,
                color: _isHost && !_isGroupEnded ? _neonCyan : Colors.white38,
                size: 18,
              ),
              onPressed: () {
                if (!_isHost) {
                  _showPermissionDenied('群主組局管理中心僅限群主進入');
                  return;
                }
                if (_isGroupEnded) {
                  _showPermissionDenied('本群已結束或已解散');
                  return;
                }
                GroupDialogHelper.showGroupManagementSheet(
                  context: context,
                  groupId: widget.groupId,
                  currentMaxMembers: _currentMaxMembers,
                  enrolledCount: _enrolledCount,
                  currentFeeDescription: _currentFeeDescription,
                  currentAgeRange: _currentAgeRange,
                  formattedAgeRangeText: _formattedAgeRangeText,
                  currentRole: _currentRole,
                  membersList: _membersList,
                  approvalAfterFiveEnabled: _approvalAfterFiveEnabled,
                  onToggleApprovalAfterFive: (val) =>
                      setState(() => _approvalAfterFiveEnabled = val),
                  onUpdateMembers: (updated) {
                    final nextCount = updated.length.clamp(0, _currentMaxMembers);
                    setState(() {
                      _membersList = updated;
                      _enrolledCount = nextCount;
                      _resolveRoleAndMembershipFromList(updated);
                    });
                    _syncMembersToCacheAndCloud(updated, nextCount);
                  },
                  onOpenEditNotice: () {
                    GroupDialogHelper.showEditNoticeDialog(
                      context: context,
                      isHostOrAdmin: _isHostOrAdmin,
                      noticeText: _noticeText,
                      onSaveNotice: (newNotice) {
                        setState(() => _noticeText = newNotice);
                        _updateGroupFieldsInSupabase({'notice_text': newNotice});
                      },
                    );
                  },
                  onSaveRules: (nextMax, nextAge, nextFee) {
                    final int clampedMax = nextMax.clamp(8, 100);
                    final int nextEnrolled =
                        _enrolledCount > clampedMax ? clampedMax : _enrolledCount;
                    final int startAge = nextAge.start.toInt();
                    final String endAgeText =
                        nextAge.end >= 80 ? '不限' : '${nextAge.end.toInt()} 歲';
                    final String ageText = '$startAge 歲 ~ $endAgeText';
                    setState(() {
                      _currentMaxMembers = clampedMax;
                      _enrolledCount = nextEnrolled;
                      _currentAgeRange = nextAge;
                      _currentFeeDescription = nextFee;
                      _noticeText = _buildInitialNoticeText();
                    });
                    _updateGroupFieldsInSupabase({
                      'max_members': clampedMax,
                      'enrolled_count': nextEnrolled,
                      'age_range_text': ageText,
                      'fee_description': nextFee,
                      'notice_text': _noticeText,
                    });
                  },
                  onDismissGroup: _dismissGroupAction,
                );
              },
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isGroupEnded)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 14),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B1419),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: Colors.redAccent.withValues(alpha: 0.6)),
                  ),
                  child: Text(
                    _isDismissedByHost
                        ? '本群已由群主解散，成員已清空，但仍可查看群資料、聊天紀錄與活動短片。'
                        : '本活動已超過開始時間 6 小時自然解散，僅供查看群資料與歷史紀錄。',
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 12,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: _techBoxDecoration(highlight: true),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 90,
                            height: 90,
                            color: Colors.black54,
                            child: _buildCardThumbnail(),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _currentGroupName.isEmpty
                                          ? '未命名活動'
                                          : _currentGroupName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: _thinWeight,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    icon: const FaIcon(
                                      FontAwesomeIcons.ellipsisVertical,
                                      color: _neonCyan,
                                      size: 16,
                                    ),
                                    onPressed: () {
                                      if (_isGroupEnded) {
                                        _showPermissionDenied('已結束或已解散的活動無法編輯');
                                        return;
                                      }
                                      GroupDialogHelper.showActivityActionSheet(
                                        context: context,
                                        isHostOrAdmin: _isHostOrAdmin,
                                        currentGroupName: _currentGroupName,
                                        categoryTitle: _currentCategoryTitle,
                                        subCategoryTitle:
                                            _currentSubCategoryTitle,
                                        date: _currentDate,
                                        currentStartTime: _currentStartTime,
                                        city: _currentCity,
                                        district: _currentDistrict,
                                        currentVenueName: _currentVenueName,
                                        currentAddress: _currentAddress,
                                        latitude: _currentLatitude,
                                        longitude: _currentLongitude,
                                        onEditLocation:
                                            (_isHostOrAdmin && !_isGroupEnded)
                                                ? _editGroupLocationFromDetail
                                                : null,
                                        currentFeeDescription:
                                            _currentFeeDescription,
                                        enrolledCount: _enrolledCount,
                                        currentMaxMembers: _currentMaxMembers,
                                        formattedAgeRangeText:
                                            _formattedAgeRangeText,
                                        currentRemarkText: _currentRemarkText,
                                        onOpenVideoFeed: () =>
                                            _openEventVideoFeed(context),
                                        onSaveActivityEdit: (nextName,
                                            nextVenue, nextTime, nextRemark) {
                                          setState(() {
                                            _currentGroupName = nextName;
                                            _currentVenueName = nextVenue;
                                            _currentStartTime = nextTime;
                                            _currentRemarkText = nextRemark;
                                            _noticeText =
                                                _buildInitialNoticeText();
                                          });
                                          _updateGroupFieldsInSupabase({
                                            'group_name': nextName,
                                            'venue_name': nextVenue,
                                            'start_time': nextTime,
                                            'remark_text': nextRemark,
                                            'notice_text': _noticeText,
                                          });
                                        },
                                      );
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$_currentCategoryTitle · $_currentSubCategoryTitle',
                                style: const TextStyle(
                                  color: _neonCyan,
                                  fontSize: 11.5,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _buildInfoRow(FontAwesomeIcons.clock,
                                  '開始時間：$_currentStartTime'),
                              const SizedBox(height: 4),
                              _buildInfoRow(FontAwesomeIcons.calendarDay,
                                  '日期：$_currentDate'),
                              const SizedBox(height: 4),
                              _buildInfoRow(
                                FontAwesomeIcons.coins,
                                '費用：$_currentFeeDescription  |  年齡：$_formattedAgeRangeText',
                              ),
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: () =>
                                    GroupDialogHelper.showAddressActionDialog(
                                  context: context,
                                  city: _currentCity,
                                  district: _currentDistrict,
                                  venueName: _currentVenueName,
                                  address: _currentAddress,
                                  latitude: _currentLatitude,
                                  longitude: _currentLongitude,
                                  onEditLocation:
                                      (_isHostOrAdmin && !_isGroupEnded)
                                          ? _editGroupLocationFromDetail
                                          : null,
                                ),
                                child: _buildInfoRow(
                                  FontAwesomeIcons.locationDot,
                                  _currentLatitude != null &&
                                          _currentLongitude != null
                                      ? '定位：$_currentCity·$_currentDistrict $_currentVenueName ($_currentAddress) · 已定位(點擊導航)'
                                      : '定位：$_currentCity·$_currentDistrict $_currentVenueName ($_currentAddress) (點擊導航)',
                                ),
                              ),
                              if (_currentRemarkText.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                _buildInfoRow(FontAwesomeIcons.noteSticky,
                                    '備註：$_currentRemarkText'),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(
                        color: _neonCyan.withValues(alpha: 0.14), height: 1),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () => _openEventVideoFeed(context),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: const Color(0xFF102433),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: _neonCyan.withValues(alpha: 0.4)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.play_circle_fill_rounded,
                                color: _neonCyan, size: 18),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '活動視頻介紹與現場短片流',
                                style: TextStyle(
                                  color: _brightCyan,
                                  fontSize: 12.5,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                            ),
                            Text(
                              '前往視頻',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: _thinWeight,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(Icons.arrow_forward_ios,
                                color: Colors.white54, size: 11),
                          ],
                        ),
                      ),
                    ),
                    if (_isHostOrAdmin && !_isGroupEnded) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _openMediaEditorFromDetail(0),
                              icon: const Icon(Icons.image_outlined,
                                  color: _neonCyan, size: 15),
                              label: const Text(
                                '改主圖',
                                style: TextStyle(
                                  color: _neonCyan,
                                  fontSize: 12,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                    color: _neonCyan.withValues(alpha: 0.45)),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _openMediaEditorFromDetail(1),
                              icon: const Icon(Icons.videocam_outlined,
                                  color: _brightCyan, size: 16),
                              label: const Text(
                                '改視頻',
                                style: TextStyle(
                                  color: _brightCyan,
                                  fontSize: 12,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                    color: _neonCyan.withValues(alpha: 0.45)),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _editGroupLocationFromDetail,
                              icon: const Icon(Icons.edit_location_alt_outlined,
                                  color: Color(0xFFFFF01F), size: 15),
                              label: const Text(
                                '改定位',
                                style: TextStyle(
                                  color: Color(0xFFFFF01F),
                                  fontSize: 12,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                    color: const Color(0xFFFFF01F)
                                        .withValues(alpha: 0.5)),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 10),
                        decoration: _techBoxDecoration(),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 44,
                              height: 44,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CircularProgressIndicator(
                                    value: femaleRatio,
                                    strokeWidth: 4.5,
                                    backgroundColor: _blueColor,
                                    valueColor:
                                        const AlwaysStoppedAnimation(_pinkColor),
                                  ),
                                  Text(
                                    '$_enrolledCount',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: _thinWeight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('$femaleCount',
                                        style: const TextStyle(
                                            color: _pinkColor,
                                            fontSize: 12,
                                            fontWeight: _thinWeight)),
                                    const SizedBox(width: 2),
                                    const FaIcon(FontAwesomeIcons.venus,
                                        color: _pinkColor, size: 11),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('$maleCount',
                                        style: const TextStyle(
                                            color: _blueColor,
                                            fontSize: 12,
                                            fontWeight: _thinWeight)),
                                    const SizedBox(width: 2),
                                    const FaIcon(FontAwesomeIcons.mars,
                                        color: _blueColor, size: 11),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 1,
                      child: GestureDetector(
                        onTap: () {
                          if (!_isHostOrAdmin) {
                            _showPermissionDenied('入群申請審核僅限群主與管理員查看');
                            return;
                          }
                          if (_isGroupEnded) {
                            _showPermissionDenied('已結束或已解散的群組無法審核申請');
                            return;
                          }
                          GroupDialogHelper.showApprovalDialog(
                            context: context,
                            groupId: widget.groupId,
                            isHostOrAdmin: _isHostOrAdmin,
                            requireApproval: _approvalAfterFiveEnabled,
                            pendingApplicants: _pendingApplicants,
                            enrolledCount: _enrolledCount,
                            currentMaxMembers: _currentMaxMembers,
                            membersList: _membersList,
                            onApproved: (nextCount, nextApplicants, nextMembers) {
                              void commitApplicantsSync() {
                                _pendingApplicants
                                  ..clear()
                                  ..addAll(nextApplicants);
                                final String? gid = widget.groupId;
                                if (gid != null && gid.trim().isNotEmpty) {
                                  _shared.syncGroupPendingApplicantsToSupabase(
                                    groupId: gid.trim(),
                                    pendingApplicants: nextApplicants,
                                  );
                                }
                              }

                              void commitMembers(int c, List m) {
                                commitApplicantsSync();
                                setState(() {
                                  _enrolledCount = c;
                                  _membersList = m;
                                  _resolveRoleAndMembershipFromList(m);
                                });
                                _syncMembersToCacheAndCloud(m, c);
                              }

                              if (nextCount > _enrolledCount &&
                                  nextMembers.isNotEmpty &&
                                  nextMembers.last is Map) {
                                _canApplicantJoinGroup(
                                        nextMembers.last as Map)
                                    .then((allowed) {
                                  if (!mounted) return;
                                  if (!allowed) {
                                    _showPermissionDenied(
                                        '該申請者已達同時加入組局上限（無月卡2個／有月卡6個），無法進群');
                                    return;
                                  }
                                  commitMembers(nextCount, nextMembers);
                                });
                                return;
                              }
                              commitMembers(nextCount, nextMembers);
                            },
                          );
                        },
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: double.infinity,
                              height: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 10),
                              decoration: _techBoxDecoration(highlight: true),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '$_enrolledCount/$_currentMaxMembers',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: _thinWeight,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    '已報 / 上限',
                                    style: TextStyle(
                                      color: _neonCyan,
                                      fontSize: 9.5,
                                      fontWeight: _thinWeight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (hasPendingBadge)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: _neonCyan,
                                    shape: BoxShape.circle,
                                    border:
                                        Border.all(color: _cardDark, width: 1.5),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: GestureDetector(
                        onTap: () =>
                            GroupDialogHelper.showPointsRankingDialog(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 10),
                          decoration: _techBoxDecoration(),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('今天',
                                      style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10.5,
                                          fontWeight: _thinWeight)),
                                  Text('看榜',
                                      style: TextStyle(
                                          color: _neonCyan,
                                          fontSize: 9.5,
                                          fontWeight: _thinWeight)),
                                ],
                              ),
                              SizedBox(height: 4),
                              Row(
                                children: [
                                  FaIcon(FontAwesomeIcons.solidMessage,
                                      color: _neonCyan, size: 10.5),
                                  SizedBox(width: 5),
                                  Expanded(
                                    child: Text('5261 訊息',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: _thinWeight),
                                        overflow: TextOverflow.ellipsis),
                                  ),
                                ],
                              ),
                              SizedBox(height: 4),
                              Row(
                                children: [
                                  FaIcon(FontAwesomeIcons.coins,
                                      color: _brightCyan, size: 10.5),
                                  SizedBox(width: 5),
                                  Expanded(
                                    child: Text('9,850 分',
                                        style: TextStyle(
                                            color: _brightCyan,
                                            fontSize: 11.5,
                                            fontWeight: _thinWeight),
                                        overflow: TextOverflow.ellipsis),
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
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () =>
                    setState(() => _isNoticeExpanded = !_isNoticeExpanded),
                onLongPress: () {
                  if (_isGroupEnded) {
                    _showPermissionDenied('已結束或已解散的活動無法編輯公告');
                    return;
                  }
                  GroupDialogHelper.showEditNoticeDialog(
                    context: context,
                    isHostOrAdmin: _isHostOrAdmin,
                    noticeText: _noticeText,
                    onSaveNotice: (newNotice) {
                      setState(() => _noticeText = newNotice);
                      _updateGroupFieldsInSupabase({'notice_text': newNotice});
                    },
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: _techBoxDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Text('公告',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: _thinWeight)),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _neonCyan.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                      color: _neonCyan.withValues(alpha: 0.35)),
                                ),
                                child: const Text('NOTICE',
                                    style: TextStyle(
                                        color: _neonCyan,
                                        fontSize: 9,
                                        fontWeight: _thinWeight)),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Text(
                                _isNoticeExpanded
                                    ? (_isHostOrAdmin ? '收起 (長按編輯)' : '收起')
                                    : '展開全文',
                                style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 11,
                                    fontWeight: _thinWeight),
                              ),
                              const SizedBox(width: 4),
                              FaIcon(
                                _isNoticeExpanded
                                    ? FontAwesomeIcons.chevronUp
                                    : FontAwesomeIcons.chevronDown,
                                color: Colors.white54,
                                size: 12,
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _noticeText,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: _thinWeight,
                          height: 1.4,
                        ),
                        maxLines: _isNoticeExpanded ? 12 : 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: _techBoxDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Text('群主',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: _thinWeight)),
                            SizedBox(width: 8),
                            Text('MASTER',
                                style: TextStyle(
                                    color: _neonCyan,
                                    fontSize: 11,
                                    fontWeight: _thinWeight,
                                    letterSpacing: 1.2)),
                          ],
                        ),
                        GestureDetector(
                          onTap: () => GroupDialogHelper.showInviteQrCode(
                            context: context,
                            groupName: _currentGroupName,
                          ),
                          child: const FaIcon(FontAwesomeIcons.qrcode,
                              color: _neonCyan, size: 18),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _navigateToProfile(context,
                              name: hostName, memberMap: hostProfile),
                          child: Column(
                            children: [
                              _buildThreeByFourAvatar(
                                width: 42,
                                height: 56,
                                radius: 8,
                                avatarUrl: _resolveMemberAvatar(hostProfile,
                                    fallbackName: hostName),
                                iconSize: 22,
                                borderColor: _neonCyan.withValues(alpha: 0.55),
                              ),
                              const SizedBox(height: 4),
                              Text(hostName,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: _thinWeight)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Container(height: 54, width: 1, color: Colors.white12),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Text('管理',
                                      style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                          fontWeight: _thinWeight)),
                                  SizedBox(width: 6),
                                  Text('MANAGEMENT',
                                      style: TextStyle(
                                          color: _neonCyan,
                                          fontSize: 9,
                                          fontWeight: _thinWeight,
                                          letterSpacing: 1.0)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              currentAdminItems.isEmpty
                                  ? const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 6),
                                      child: Text('暫無管理員',
                                          style: TextStyle(
                                              color: Colors.white38,
                                              fontSize: 11,
                                              fontWeight: _thinWeight)),
                                    )
                                  : Wrap(
                                      spacing: 12,
                                      runSpacing: 8,
                                      children: currentAdminItems
                                          .map((adminMap) =>
                                              _buildManagerSlot(adminMap as Map))
                                          .toList(),
                                    ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Text('群友',
                        style: TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                            fontWeight: _thinWeight)),
                    const SizedBox(height: 10),
                    regularMemberItems.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.only(bottom: 6),
                            child: Text('暫無其他群友加入，點右上角 QR Code 邀請朋友！',
                                style: TextStyle(
                                    color: Colors.white38,
                                    fontSize: 11,
                                    fontWeight: _thinWeight)),
                          )
                        : Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              ...regularMemberItems.map((mMap) =>
                                  _buildMemberAvatar(mMap as Map)),
                              GestureDetector(
                                onTap: () {
                                  if (!_isHostOrAdmin) {
                                    _showPermissionDenied(
                                        '入群批核與管理員權限僅限群主與管理員進入');
                                    return;
                                  }
                                  _navigateToFullMemberList();
                                },
                                child: Column(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: _neonCyan.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: _neonCyan
                                                .withValues(alpha: 0.35)),
                                      ),
                                      child: const Icon(Icons.groups,
                                          color: _neonCyan, size: 18),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text('完整名單',
                                        style: TextStyle(
                                            color: _neonCyan,
                                            fontSize: 10,
                                            fontWeight: _thinWeight)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: InkWell(
                  onTap: () => GroupDialogHelper.showReportDialog(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    alignment: Alignment.center,
                    decoration: _techBoxDecoration(radius: 12),
                    child: const Text(
                      '舉報',
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13,
                        fontWeight: _thinWeight,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (_joinLimitReminderText.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF102433),
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: _neonCyan.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    _joinLimitReminderText,
                    style: const TextStyle(
                      color: _brightCyan,
                      fontSize: 11.5,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ),
              if (_isGroupEnded)
                Container(
                  width: double.infinity,
                  height: 50,
                  decoration: _techBoxDecoration(radius: 25),
                  child: ElevatedButton.icon(
                    onPressed: () => _openGroupChatRoom(context),
                    icon: const Icon(Icons.history_rounded,
                        color: Colors.white70, size: 18),
                    label: const Text('查看歷史聊天紀錄',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: _thinWeight)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(25)),
                    ),
                  ),
                )
              else if (!_isUserInGroup)
                Container(
                  width: double.infinity,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: _hasAppliedToGroup
                        ? const LinearGradient(
                            colors: [Color(0xFF1E2636), Color(0xFF141924)])
                        : const LinearGradient(
                            colors: [Color(0xFF13384C), Color(0xFF0C202E)]),
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(
                      color: _hasAppliedToGroup
                          ? Colors.white24
                          : _neonCyan.withValues(alpha: 0.75),
                      width: 1.3,
                    ),
                    boxShadow: _hasAppliedToGroup
                        ? []
                        : [
                            BoxShadow(
                              color: _neonCyan.withValues(alpha: 0.22),
                              blurRadius: 14,
                              offset: const Offset(0, 3),
                            ),
                          ],
                  ),
                  child: ElevatedButton(
                    onPressed: _handleJoinOrApplyGroup,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(25)),
                    ),
                    child: Text(
                      _hasAppliedToGroup
                          ? '已申請（待群主/管理員批核）'
                          : (_effectiveApprovalRequired ? '申請入群' : '直接加入'),
                      style: TextStyle(
                        color: _hasAppliedToGroup ? _brightCyan : Colors.white,
                        fontSize: 15,
                        fontWeight: _thinWeight,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      flex: 7,
                      child: Container(
                        height: 50,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                              colors: [Color(0xFF13384C), Color(0xFF0C202E)]),
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(
                            color: _neonCyan.withValues(alpha: 0.75),
                            width: 1.3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _neonCyan.withValues(alpha: 0.22),
                              blurRadius: 14,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () => _openGroupChatRoom(context),
                          icon: const Icon(Icons.chat_bubble_rounded,
                              color: _brightCyan, size: 18),
                          label: const Text(
                            '進入群聊',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: _thinWeight,
                              letterSpacing: 1.0,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: SizedBox(
                        height: 50,
                        child: OutlinedButton(
                          onPressed: () =>
                              GroupDialogHelper.showLeaveGroupConfirmDialog(
                            context: context,
                            onConfirmLeave: _handleLeaveGroup,
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.redAccent),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25)),
                          ),
                          child: const Text(
                            '退出本群',
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: 13.5,
                              fontWeight: _thinWeight,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThreeByFourAvatar({
    required double width,
    required double height,
    required double radius,
    required String avatarUrl,
    required double iconSize,
    Color? borderColor,
  }) {
    final String cleanUrl = avatarUrl.trim();
    final int memW = (width * 3).round().clamp(64, 300);
    final int memH = (height * 3).round().clamp(64, 360);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white12,
        borderRadius: BorderRadius.circular(radius),
        border: borderColor != null
            ? Border.all(color: borderColor, width: 1.0)
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: cleanUrl.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: cleanUrl,
                width: width,
                height: height,
                fit: BoxFit.cover,
                memCacheWidth: memW,
                memCacheHeight: memH,
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
                placeholder: (_, __) =>
                    Icon(Icons.person, color: Colors.white70, size: iconSize),
                errorWidget: (_, __, ___) =>
                    Icon(Icons.person, color: Colors.white70, size: iconSize),
              )
            : Icon(Icons.person, color: Colors.white70, size: iconSize),
      ),
    );
  }

  Widget _buildManagerSlot(Map adminMap) {
    final String name = (adminMap['name'] ?? '').toString();
    return GestureDetector(
      onTap: () => _navigateToProfile(context, name: name, memberMap: adminMap),
      child: Column(
        children: [
          _buildThreeByFourAvatar(
            width: 33,
            height: 44,
            radius: 7,
            avatarUrl: _resolveMemberAvatar(adminMap, fallbackName: name),
            iconSize: 19,
          ),
          const SizedBox(height: 4),
          Text(name,
              style: const TextStyle(
                  color: Colors.white70, fontSize: 10, fontWeight: _thinWeight)),
        ],
      ),
    );
  }

  Widget _buildInfoRow(dynamic icon, String text) {
    return Row(
      children: [
        FaIcon(icon, color: _neonCyan, size: 12),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: const TextStyle(
                  color: Colors.white70, fontSize: 12, fontWeight: _thinWeight),
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  Widget _buildMemberAvatar(Map memberMap) {
    final String name = (memberMap['name'] ?? '').toString();
    return GestureDetector(
      onTap: () => _navigateToProfile(context, name: name, memberMap: memberMap),
      child: Column(
        children: [
          _buildThreeByFourAvatar(
            width: 36,
            height: 48,
            radius: 7,
            avatarUrl: _resolveMemberAvatar(memberMap, fallbackName: name),
            iconSize: 20,
          ),
          const SizedBox(height: 4),
          Text(name,
              style: const TextStyle(
                  color: Colors.white70, fontSize: 10, fontWeight: _thinWeight),
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}