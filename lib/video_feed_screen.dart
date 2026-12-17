import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'app_shared_state.dart';
import 'auth_screen.dart';
import 'create_group_screen.dart';
import 'group_comments_sheet.dart';
import 'group_detail_screen.dart';
import 'other_user_profile_screen.dart';
import 'search_screen.dart';
import 'wallet_screen.dart';

class VideoFeedScreen extends StatefulWidget {
  final String initialCity;
  final String initialDistrict;
  final int? initialCategoryIndex;
  final int initialSubCategoryIndex;
  final String initialDateFilter;
  const VideoFeedScreen({
    super.key,
    this.initialCity = '香港',
    this.initialDistrict = '香港島',
    this.initialCategoryIndex,
    this.initialSubCategoryIndex = 0,
    this.initialDateFilter = '全部',
  });
  @override
  State<VideoFeedScreen> createState() => _VideoFeedScreenState();
}

class _VideoFeedScreenState extends State<VideoFeedScreen>
    with WidgetsBindingObserver {
  static const int _freeMaxActiveHosted = 1;
  static const int _vipMaxActiveHosted = 3;
  static const int _freeMaxActiveJoined = 2;
  static const int _vipMaxActiveJoined = 6;
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _neonRed = Color(0xFFFF4B72);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const String _allSubCategoryLabel = '全部小類';
  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  final PageController _videoPageController = PageController();
  bool _isDisposed = false;
  bool _isBootstrapping = false;
  String _lastObservedUid = '';
  List _cloudGroups = [];
  final Set<String> _reportedGroupIds = {};
  int _currentVideoIndex = 0;
  bool _isPausedByTap = false;
  String _activeVideoUrlInSlot = '';
  String _preloadedNextUrl = '';
  int _lastSyncedVideoIndex = -1;
  String _lastSyncedVideoUrl = '';
  late String selectedCity;
  late String selectedDistrict;
  int? selectedCategoryIndex;
  late int selectedSubCategoryIndex;
  late String selectedDateFilter;
  final Set<String> _bookmarkedGroupIds = {};
  final Map<String, Map<String, dynamic>> _creatorProfiles = {};
  final Map<int, VideoPlayerController> _controllers = {};
  final mainCategories = const [
    {
      'title': '美食旅行',
      'subtitle': 'TASTE & TRAVEL',
      'image': 'assets/images/food_travel.png',
    },
    {
      'title': '運動修練',
      'subtitle': 'SPORT & TRAINING',
      'image': 'assets/images/sport_training.png',
    },
    {
      'title': '休閒娛樂',
      'subtitle': 'GOOD EVENTS',
      'image': 'assets/images/relax_fun.png',
    },
    {
      'title': '派對節慶',
      'subtitle': 'XMAS FESTIVAL',
      'image': 'assets/images/parties_festival.png',
    },
  ];
  final subCategoryLists = const [
    [
      {'title': '燒烤派對', 'icon': 'assets/images/food/bbq_grill.png'},
      {'title': '漢堡披薩', 'icon': 'assets/images/food/burger_and_pizza.png'},
      {'title': '精緻點心', 'icon': 'assets/images/food/chinese_dim_sum.png'},
      {'title': '浪漫西餐', 'icon': 'assets/images/food/fine_western_food.png'},
      {'title': '日式料理', 'icon': 'assets/images/food/japanese_cuisine.png'},
      {'title': '海鮮品味', 'icon': 'assets/images/food/seafood_tasting.png'},
      {'title': '川味川菜', 'icon': 'assets/images/food/sichuan_cuisine.png'},
      {'title': '特色火鍋', 'icon': 'assets/images/food/special_hotpot.png'},
      {'title': '特色串燒', 'icon': 'assets/images/food/special_skewers.png'},
      {'title': '茶飲咖啡', 'icon': 'assets/images/food/tea_and_coffee.png'},
    ],
    [
      {'title': '體態雕塑', 'icon': 'assets/images/training/body_sculpting.png'},
      {'title': '拳擊訓練', 'icon': 'assets/images/training/boxing_training.png'},
      {'title': '呼吸冥想', 'icon': 'assets/images/training/breathwork_session.png'},
      {'title': '核心訓練', 'icon': 'assets/images/training/core_training.png'},
      {'title': '室內健身', 'icon': 'assets/images/training/indoor_fitness.png'},
      {'title': '靜心冥想', 'icon': 'assets/images/training/mindfulness_meditation.png'},
      {'title': '晨間瑜伽', 'icon': 'assets/images/training/morning_yoga.png'},
      {'title': '綜合訓練', 'icon': 'assets/images/training/other_training.png'},
      {'title': '拉伸放鬆', 'icon': 'assets/images/training/stretching_relax.png'},
      {'title': '太極修練', 'icon': 'assets/images/training/tai_chi_practice.png'},
    ],
    [
      {'title': '烘焙體驗', 'icon': 'assets/images/leisure/baking_experience.png'},
      {'title': '桌遊派對', 'icon': 'assets/images/leisure/board_games.png'},
      {'title': '密室逃脫', 'icon': 'assets/images/leisure/escape_room.png'},
      {'title': '休閒釣魚', 'icon': 'assets/images/leisure/fishing_leisure.png'},
      {'title': '驚悚密室', 'icon': 'assets/images/leisure/haunted_house.png'},
      {'title': '麻將棋牌', 'icon': 'assets/images/leisure/mahjong_game.png'},
      {'title': '陶藝手作', 'icon': 'assets/images/leisure/pottery_craft.png'},
      {'title': '劇本殺局', 'icon': 'assets/images/leisure/script_murder.png'},
      {'title': '電競遊戲', 'icon': 'assets/images/leisure/video_games.png'},
      {'title': '狼人殺局', 'icon': 'assets/images/leisure/werewolf_game.png'},
    ],
    [
      {'title': '樂隊現場', 'icon': 'assets/images/party/band_show.png'},
      {'title': '生日慶典', 'icon': 'assets/images/party/birthday_party.png'},
      {'title': '微醺酒吧', 'icon': 'assets/images/party/chill_bar.png'},
      {'title': '雞尾酒夜', 'icon': 'assets/images/party/cocktail_night.png'},
      {'title': '化妝舞會', 'icon': 'assets/images/party/costume_party.png'},
      {'title': 'DJ電音秀', 'icon': 'assets/images/party/dj_party.png'},
      {'title': 'KTV歡唱', 'icon': 'assets/images/party/ktv_singing.png'},
      {'title': '現場音樂', 'icon': 'assets/images/party/live_music.png'},
      {'title': '假面派對', 'icon': 'assets/images/party/party_madness.png'},
      {'title': '泳池派對', 'icon': 'assets/images/party/pool_party.png'},
    ],
  ];
  bool get _isLoggedIn =>
      _shared.isAuthenticated &&
      _shared.resolveActiveUserIdentity().trim().isNotEmpty;
  String get _currentUid => _shared.resolveActiveUserIdentity().trim();
  int get _maxActiveHostedLimit =>
      _shared.isMonthlyCardActive ? _vipMaxActiveHosted : _freeMaxActiveHosted;
  int get _maxActiveJoinedLimit =>
      _shared.isMonthlyCardActive ? _vipMaxActiveJoined : _freeMaxActiveJoined;
  Future<bool> _ensureLoggedIn(String message) async {
    if (_isLoggedIn) return true;
    _stopAllVideos();
    final ok = await _shared.requireLoginForAction(
      context,
      authPage: const AuthScreen(),
      message: message,
      onAuthorized: () async {
        if (_isDisposed || !mounted) return;
        _lastObservedUid = _currentUid;
        await _bootstrapVideoFeed(forceModeration: true);
      },
    );
    if (!_isDisposed && mounted && !_isPausedByTap) {
      _resumeCurrentVideo();
    }
    return ok;
  }
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _shared.addListener(_onSharedStateChanged);
    _lastObservedUid = _currentUid;
    selectedCity = widget.initialCity;
    selectedDistrict = widget.initialDistrict;
    selectedCategoryIndex = widget.initialCategoryIndex != null
        ? widget.initialCategoryIndex!.clamp(0, 3)
        : null;
    selectedSubCategoryIndex = widget.initialSubCategoryIndex;
    selectedDateFilter = widget.initialDateFilter;
    _bootstrapVideoFeed();
  }
  void _onSharedStateChanged() {
    if (_isDisposed || !mounted) return;
    final String nowUid = _currentUid;
    if (nowUid != _lastObservedUid) {
      _lastObservedUid = nowUid;
      if (nowUid.isEmpty) {
        _bookmarkedGroupIds.clear();
        _reportedGroupIds.clear();
      } else {
        unawaited(_bootstrapVideoFeed(forceModeration: true));
      }
    }
    setState(() {});
  }
  Future<void> _bootstrapVideoFeed({bool forceModeration = false}) async {
    if (_isBootstrapping || _isDisposed) return;
    _isBootstrapping = true;
    try {
      await _shared.syncCurrentUserFromSession();
      if (_isLoggedIn &&
          (forceModeration ||
              (_shared.blockedGroupIds.isEmpty &&
                  _shared.blockedUserIds.isEmpty &&
                  _shared.blacklistedUserIds.isEmpty))) {
        await _shared.hydrateModerationFromSupabase();
      }
      if (_isDisposed || !mounted) return;
      await Future.wait([
        _loadReportedGroupsFromSupabase(),
        _loadGroupsFromSupabase(),
        _loadBookmarksFromSupabase(),
      ]);
      if (!_isDisposed && mounted) setState(() {});
    } finally {
      _isBootstrapping = false;
    }
  }
  void _addReportedVariants(String rawId) {
    final String clean = rawId.trim();
    if (clean.isEmpty) return;
    _reportedGroupIds.add(clean);
    if (clean.startsWith('group_')) {
      final String stripped = clean.replaceFirst('group_', '').trim();
      if (stripped.isNotEmpty) _reportedGroupIds.add(stripped);
    } else {
      _reportedGroupIds.add('group_$clean');
    }
  }
  bool _isGroupReported(String rawGroupId) {
    final String gid = rawGroupId.trim();
    if (gid.isEmpty) return false;
    return _reportedGroupIds.contains(gid) ||
        _reportedGroupIds.contains('group_$gid') ||
        (gid.startsWith('group_') &&
            _reportedGroupIds.contains(gid.replaceFirst('group_', '')));
  }
  Future<void> _loadReportedGroupsFromSupabase() async {
    if (!_isLoggedIn) {
      _reportedGroupIds.clear();
      return;
    }
    final String myUid = _currentUid;
    try {
      final res =
          await _supabase.from('post_reports').select('post_id, reporter_id');
      if (_isDisposed || !mounted) return;
      final Set<String> nextReported = {};
      for (final row in (res as List)) {
        if (row is! Map) continue;
        final String reporter = (row['reporter_id'] ?? '').toString().trim();
        if (myUid.isNotEmpty && reporter.isNotEmpty && reporter != myUid) {
          continue;
        }
        final String clean = (row['post_id'] ?? '').toString().trim();
        if (clean.isEmpty) continue;
        nextReported.add(clean);
        if (clean.startsWith('group_')) {
          final String stripped = clean.replaceFirst('group_', '').trim();
          if (stripped.isNotEmpty) nextReported.add(stripped);
        } else {
          nextReported.add('group_$clean');
        }
      }
      setState(() {
        _reportedGroupIds
          ..clear()
          ..addAll(nextReported);
      });
    } catch (e) {
      debugPrint('ℹ️ 讀取已舉報組局紀錄略過: $e');
    }
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed || !mounted) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _stopAllVideos();
    } else if (state == AppLifecycleState.resumed && !_isPausedByTap) {
      _resumeCurrentVideo();
    }
  }
  @override
  void dispose() {
    _isDisposed = true;
    _shared.removeListener(_onSharedStateChanged);
    WidgetsBinding.instance.removeObserver(this);
    _videoPageController.dispose();
    _disposeAllControllers();
    super.dispose();
  }
  void _disposeControllerAt(int idx) {
    final ctrl = _controllers.remove(idx);
    if (ctrl == null) return;
    try {
      ctrl.pause();
      ctrl.setVolume(0);
      ctrl.dispose();
    } catch (_) {}
  }
  void _disposeAllControllers() {
    final List<VideoPlayerController> snapshot = _controllers.values.toList();
    _controllers.clear();
    _activeVideoUrlInSlot = '';
    _preloadedNextUrl = '';
    _lastSyncedVideoIndex = -1;
    _lastSyncedVideoUrl = '';
    for (final c in snapshot) {
      try {
        c.pause();
        c.setVolume(0);
        c.dispose();
      } catch (_) {}
    }
  }
  void _pruneDistantControllers() {
    final toRemove = [
      for (final key in _controllers.keys)
        if (key != _currentVideoIndex && key != _currentVideoIndex + 1) key,
    ];
    for (final k in toRemove) {
      _disposeControllerAt(k);
    }
  }
  void _stopAllVideos() {
    for (final c in _controllers.values) {
      try {
        c.setVolume(0);
        c.pause();
      } catch (_) {}
    }
  }
  void _resumeCurrentVideo() {
    final existing = _controllers[_currentVideoIndex];
    if (existing != null && existing.value.isInitialized) {
      try {
        existing.setVolume(1);
        existing.setLooping(true);
        existing.play().catchError((_) {});
      } catch (_) {}
    }
  }
  void _togglePlayPauseByTap() {
    final existing = _controllers[_currentVideoIndex];
    if (existing == null || !existing.value.isInitialized) return;
    try {
      setState(() {
        if (existing.value.isPlaying) {
          existing.pause();
          _isPausedByTap = true;
        } else {
          existing.setVolume(1);
          existing.setLooping(true);
          existing.play();
          _isPausedByTap = false;
        }
      });
    } catch (_) {}
  }
  Future _pushPaused(Widget page, {VoidCallback? onAfterReturn}) async {
    _stopAllVideos();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => page),
    );
    if (!_isDisposed && mounted) {
      if (onAfterReturn != null) {
        onAfterReturn();
      } else if (!_isPausedByTap) {
        _resumeCurrentVideo();
      }
    }
    return result;
  }
  VideoPlayerController? _createStreamVideoController(String rawUrl) {
    final clean = rawUrl.trim();
    if (clean.isEmpty) return null;
    final uri = Uri.tryParse(clean);
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
      return null;
    }
    try {
      return VideoPlayerController.networkUrl(Uri.parse(clean));
    } catch (_) {
      return null;
    }
  }
  Future<void> _loadGroupsFromSupabase() async {
    try {
      final res = await _supabase
          .from('groups')
          .select(
              'id, creator_id, group_name, venue_name, address, event_date, start_time, city, district, category_title, sub_category_title, max_members, enrolled_count, fee_description, age_range_text, require_approval, lock_scan_check_in, remark_text, notice_text, created_at, status, is_dismissed, dismissed_at, cover_url, video_url, video_scale, video_offset_x, video_offset_y, group_members, pending_applicants')
          .order('created_at', ascending: false);
      if (!_isDisposed && mounted) {
        final List rows = res as List;
        setState(() => _cloudGroups = rows);
        _fetchCreatorProfiles(rows);
      }
    } catch (e) {
      debugPrint('❌ VideoFeed 讀取 Supabase groups 失敗: $e');
    }
  }
  Future<void> _loadBookmarksFromSupabase() async {
    if (!_isLoggedIn) {
      _bookmarkedGroupIds.clear();
      return;
    }
    final String myUid = _currentUid;
    if (myUid.isEmpty) return;
    try {
      final res = await _supabase
          .from('group_bookmarks')
          .select('group_id')
          .eq('user_id', myUid);
      if (!_isDisposed && mounted) {
        setState(() {
          _bookmarkedGroupIds
            ..clear()
            ..addAll([
              for (final item in (res as List))
                if (item['group_id'] != null) item['group_id'].toString(),
            ]);
        });
      }
    } catch (e) {
      debugPrint('ℹ️ 讀取 group_bookmarks 略過: $e');
    }
  }
  Future<void> _toggleBookmarkForGroup(String rawGroupId) async {
    if (!await _ensureLoggedIn('請先登入或註冊以收藏活動')) return;
    final String gid = rawGroupId.trim();
    final String myUid = _currentUid;
    if (gid.isEmpty || myUid.isEmpty) return;
    final bool isCurrentlyBookmarked = _bookmarkedGroupIds.contains(gid);
    setState(() {
      if (isCurrentlyBookmarked) {
        _bookmarkedGroupIds.remove(gid);
      } else {
        _bookmarkedGroupIds.add(gid);
      }
    });
    try {
      if (isCurrentlyBookmarked) {
        await _supabase
            .from('group_bookmarks')
            .delete()
            .match({'group_id': gid, 'user_id': myUid});
      } else {
        await _supabase.from('group_bookmarks').upsert({
          'group_id': gid,
          'user_id': myUid,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
      if (!_isDisposed && mounted) {
        _shared.showTechBanner(
          !isCurrentlyBookmarked ? '⭐ 已成功收藏此活動組局！' : '已取消收藏此活動',
          accentColor: !isCurrentlyBookmarked ? _neonYellow : _neonCyan,
        );
      }
    } catch (e) {
      debugPrint('❌ 更新 group_bookmarks 失敗: $e');
    }
  }
  Future<void> _fetchCreatorProfiles(List groupRows) async {
    final Set<String> creatorUids = {
      for (final r in groupRows)
        if (r is Map &&
            (r['creator_id'] ?? '').toString().trim().isNotEmpty &&
            !_creatorProfiles
                .containsKey((r['creator_id'] ?? '').toString().trim()))
          (r['creator_id'] ?? '').toString().trim(),
    };
    if (creatorUids.isEmpty) return;
    try {
      final res = await _supabase
          .from('profiles')
          .select(
              'id, nickname, avatar_url, dynamic_avatar_url, active_avatar_type, monthly_card_days, is_monthly_active')
          .inFilter('id', creatorUids.toList());
      if (!_isDisposed && mounted) {
        setState(() {
          for (final p in (res as List)) {
            if (p['id'] != null) {
              _creatorProfiles[p['id'].toString().trim()] =
                  Map<String, dynamic>.from(p);
            }
          }
        });
      }
    } catch (_) {}
  }
  DateTime? _parseEventDateTime(String dateStr, String timeStr) {
    try {
      final parts = dateStr.replaceAll('/', '-').trim().split('-');
      if (parts.length < 3) return null;
      int hour = 20;
      int minute = 0;
      final timeMatch = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(timeStr);
      if (timeMatch != null) {
        hour = int.parse(timeMatch.group(1)!);
        minute = int.parse(timeMatch.group(2)!);
      }
      return DateTime(int.parse(parts[0]), int.parse(parts[1]),
          int.parse(parts[2]), hour, minute);
    } catch (_) {
      return null;
    }
  }
  bool _isGroupActive(Map g) {
    final String statusVal = (g['status'] ?? '').toString().trim();
    if (g['is_dismissed'] == true || statusVal == 'dismissed') return false;
    final dt = _parseEventDateTime(
      (g['event_date'] ?? '').toString().trim(),
      (g['start_time'] ?? '').toString().trim(),
    );
    if (dt != null) {
      return DateTime.now().isBefore(dt.add(const Duration(hours: 6)));
    }
    final String rawCreated = (g['created_at'] ?? '').toString().trim();
    if (rawCreated.isNotEmpty) {
      final createdDt = DateTime.tryParse(rawCreated)?.toLocal();
      if (createdDt != null) {
        return DateTime.now().isBefore(createdDt.add(const Duration(hours: 24)));
      }
    }
    return false;
  }
  bool _isMatchDateFilter(Map g) {
    final dt = _parseEventDateTime(
      (g['event_date'] ?? '').toString().trim(),
      (g['start_time'] ?? '').toString().trim(),
    );
    if (dt == null) return true;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final eventDay = DateTime(dt.year, dt.month, dt.day);
    switch (selectedDateFilter) {
      case '今天':
        return eventDay == today;
      case '明天':
        return eventDay == today.add(const Duration(days: 1));
      case '週末':
        return dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday;
      case '本月':
        return dt.year == now.year && dt.month == now.month;
      default:
        final sixtyDaysLater = today.add(const Duration(days: 60));
        return !eventDay.isBefore(today) && !eventDay.isAfter(sixtyDaysLater);
    }
  }
  bool _matchesGroupRow(
    Map g, {
    String? district,
    String? categoryTitle,
    String? subCategoryTitle,
  }) {
    final String gid = (g['id'] ?? '').toString().trim();
    final String gName = (g['group_name'] ?? '').toString().trim();
    if (_isGroupReported(gid)) return false;
    if ((gid.isNotEmpty && _shared.isGroupBlocked(gid)) ||
        (gName.isNotEmpty && _shared.isGroupBlocked(gName))) {
      return false;
    }
    final String creatorUid = (g['creator_id'] ?? '').toString().trim();
    if (creatorUid.isNotEmpty && _shared.isUserRestricted(creatorUid)) {
      return false;
    }
    if (!_isGroupActive(g) || !_isMatchDateFilter(g)) return false;
    final String rowCity = (g['city'] ?? '').toString().trim();
    if (rowCity.isNotEmpty &&
        !rowCity.contains(selectedCity) &&
        !selectedCity.contains(rowCity)) {
      return false;
    }
    if (district != null && district.isNotEmpty) {
      final String rowDistrict = (g['district'] ?? '').toString().trim();
      if (rowDistrict.isNotEmpty &&
          !rowDistrict.contains(district) &&
          !district.contains(rowDistrict)) {
        return false;
      }
    }
    if (subCategoryTitle != null &&
        subCategoryTitle.isNotEmpty &&
        subCategoryTitle != _allSubCategoryLabel &&
        subCategoryTitle != '不選') {
      return (g['sub_category_title'] ?? '').toString().trim() ==
          subCategoryTitle;
    }
    if (categoryTitle != null &&
        categoryTitle.isNotEmpty &&
        categoryTitle != '全部類別') {
      final String rowCat = (g['category_title'] ?? '').toString().trim();
      return rowCat.contains(categoryTitle) || categoryTitle.contains(rowCat);
    }
    return true;
  }
  bool _isCurrentUserMemberInGroup(Map g, String myUid) {
    final rawMembers = g['group_members'];
    if (rawMembers is! List) return false;
    return rawMembers.any((m) =>
        m is Map &&
        (m['userId'] ?? m['user_id'] ?? '').toString().trim() == myUid &&
        myUid.isNotEmpty);
  }
  int _countMyActiveHostedGroups() {
    if (!_isLoggedIn) return 0;
    final String myUid = _currentUid;
    if (myUid.isEmpty) return 0;
    int count = 0;
    for (final g in _cloudGroups) {
      if (g is! Map || !_isGroupActive(g)) continue;
      if ((g['creator_id'] ?? '').toString().trim() == myUid) count++;
    }
    return count;
  }
  int _countMyActiveJoinedGroups() {
    if (!_isLoggedIn) return 0;
    final String myUid = _currentUid;
    if (myUid.isEmpty) return 0;
    int count = 0;
    for (final g in _cloudGroups) {
      if (g is! Map || !_isGroupActive(g)) continue;
      if ((g['creator_id'] ?? '').toString().trim() == myUid ||
          _isCurrentUserMemberInGroup(g, myUid)) {
        count++;
      }
    }
    return count;
  }
  List<String> _districtsForCity(String city) {
    if (city == '深圳') {
      return const [
        '福田',
        '南山',
        '羅湖',
        '寶安',
        '龍華',
        '龍崗',
        '光明',
        '鹽田',
        '坪山',
        '大鵬'
      ];
    }
    return const ['香港島', '九龍', '新界'];
  }
  String _resolveEffectiveDistrict(Map currentDistrictData) {
    if (currentDistrictData.containsKey(selectedDistrict)) {
      return selectedDistrict;
    }
    return currentDistrictData.keys.first.toString();
  }
  Map _getDynamicDistrictStats(String? activeCatTitle, String? activeSubTitle) {
    final districts = _districtsForCity(selectedCity);
    final Map result = {
      for (final d in districts) d: {'count': 0, 'people': 0},
    };
    for (final g in _cloudGroups) {
      if (g is! Map) continue;
      for (final d in districts) {
        if (_matchesGroupRow(
          g,
          district: d,
          categoryTitle: activeCatTitle,
          subCategoryTitle: activeSubTitle,
        )) {
          final Map cur = result[d] as Map;
          result[d] = {
            'count': ((cur['count'] as int?) ?? 0) + 1,
            'people': ((cur['people'] as int?) ?? 0) +
                ((g['enrolled_count'] as int?) ?? 1),
          };
        }
      }
    }
    return result;
  }
  int _getCloudCountForSubCategory(
    String subTitle,
    String? activeCatTitle,
    String targetDistrict,
  ) {
    int count = 0;
    for (final g in _cloudGroups) {
      if (g is! Map) continue;
      if (_matchesGroupRow(
        g,
        district: targetDistrict,
        categoryTitle: activeCatTitle,
        subCategoryTitle: subTitle,
      )) {
        count++;
      }
    }
    return count;
  }
  List _getActiveSubCategories(
    int? catIndex,
    String? activeCatTitle,
    String targetDistrict,
  ) {
    if (catIndex == null) {
      return const [
        {'title': _allSubCategoryLabel, 'icon': '', 'totalCount': 0}
      ];
    }
    final rawList = subCategoryLists[catIndex];
    return [
      {'title': _allSubCategoryLabel, 'icon': '', 'totalCount': 0},
      for (final item in rawList)
        {
          ...item,
          'totalCount': _getCloudCountForSubCategory(
              item['title'].toString(), activeCatTitle, targetDistrict),
        },
    ];
  }
  int _priorityTier(Map m) {
    final bool ad = m['hasAd'] == true;
    final bool vip = m['hasMonthlyCard'] == true;
    if (ad && vip) return 0;
    if (!ad && vip) return 1;
    return 2;
  }
  List _buildFilteredAndSortedVideos(
    String? catTitle,
    String? subTitle,
    String targetDistrict,
  ) {
    final List pool = [];
    for (final raw in _cloudGroups) {
      if (raw is! Map) continue;
      if (!_matchesGroupRow(
        raw,
        district: targetDistrict,
        categoryTitle: catTitle,
        subCategoryTitle: subTitle,
      )) {
        continue;
      }
      final String creatorUid = (raw['creator_id'] ?? '').toString().trim();
      final Map creatorProfile = _creatorProfiles[creatorUid] ?? {};
      final String hostNickname = (creatorProfile['nickname'] ??
              (creatorUid.isNotEmpty ? creatorUid : '組局發起人'))
          .toString();

      final double scaleVal = (raw['video_scale'] is num)
          ? (raw['video_scale'] as num).toDouble()
          : (double.tryParse((raw['video_scale'] ?? '').toString()) ?? 1.0);
      final double offX = (raw['video_offset_x'] is num)
          ? (raw['video_offset_x'] as num).toDouble()
          : (double.tryParse((raw['video_offset_x'] ?? '').toString()) ?? 0.0);
      final double offY = (raw['video_offset_y'] is num)
          ? (raw['video_offset_y'] as num).toDouble()
          : (double.tryParse((raw['video_offset_y'] ?? '').toString()) ?? 0.0);

      pool.add({
        'id': 'cloud_${raw['id']}',
        'groupId': (raw['id'] ?? '').toString(),
        'title': (raw['group_name'] ?? '精選組局').toString(),
        'hostUid': creatorUid,
        'hostName': hostNickname,
        'hostAvatarUrl': _shared.resolveUserAvatarUrl(creatorProfile),
        'city': (raw['city'] ?? selectedCity).toString(),
        'district': (raw['district'] ?? targetDistrict).toString(),
        'categoryTitle': (raw['category_title'] ?? '').toString().trim(),
        'subCategoryTitle': (raw['sub_category_title'] ?? '').toString().trim(),
        'venueName': (raw['venue_name'] ?? '精選場地').toString(),
        'videoUrl': (raw['video_url'] ?? '').toString(),
        'coverUrl': (raw['cover_url'] ?? '').toString(),
        'videoScale': scaleVal,
        'videoOffset': Offset(offX, offY),
        'hasAd': false,
        'hasMonthlyCard': creatorProfile['is_monthly_active'] == true,
        'isSelectedTarget': false,
        'accentColor': const Color(0xFF141724),
        'rawGroup': raw,
      });
    }
    pool.sort((a, b) => _priorityTier(a as Map).compareTo(_priorityTier(b as Map)));
    return pool;
  }
  void _preloadNextVideoIfNeeded(List videoList, int effectiveIndex) {
    final int nextIdx = effectiveIndex + 1;
    if (nextIdx >= videoList.length) return;
    final Map nextItem = videoList[nextIdx] as Map;
    final String nextUrl = (nextItem['videoUrl'] ?? '').toString().trim();
    if (nextUrl.isEmpty || nextUrl == _activeVideoUrlInSlot) return;
    if (_preloadedNextUrl == nextUrl && _controllers.containsKey(nextIdx)) {
      return;
    }
    _disposeControllerAt(nextIdx);
    _preloadedNextUrl = nextUrl;
    final ctrl = _createStreamVideoController(nextUrl);
    if (ctrl == null || _isDisposed || !mounted) return;
    _controllers[nextIdx] = ctrl;
    ctrl.initialize().then((_) {
      if (_isDisposed || !mounted || !_controllers.containsKey(nextIdx)) {
        try {
          ctrl.dispose();
        } catch (_) {}
        return;
      }
      try {
        ctrl.setVolume(0);
        ctrl.setLooping(true);
      } catch (_) {}
    }).catchError((_) {});
  }
  void _syncVideoForCurrentItem(List videoList, int effectiveIndex) {
    if (_isDisposed ||
        !mounted ||
        videoList.isEmpty ||
        effectiveIndex < 0 ||
        effectiveIndex >= videoList.length) {
      _disposeAllControllers();
      return;
    }
    final Map currentItem = videoList[effectiveIndex] as Map;
    final String currentVideoUrl =
        (currentItem['videoUrl'] ?? '').toString().trim();
    if (_lastSyncedVideoIndex == effectiveIndex &&
        _lastSyncedVideoUrl == currentVideoUrl &&
        (currentVideoUrl.isEmpty || _controllers.containsKey(effectiveIndex))) {
      return;
    }
    _lastSyncedVideoIndex = effectiveIndex;
    _lastSyncedVideoUrl = currentVideoUrl;
    _pruneDistantControllers();
    if (currentVideoUrl.isEmpty) {
      _disposeControllerAt(effectiveIndex);
      _activeVideoUrlInSlot = '';
      _preloadNextVideoIfNeeded(videoList, effectiveIndex);
      return;
    }
    if (_activeVideoUrlInSlot == currentVideoUrl &&
        _controllers.containsKey(effectiveIndex)) {
      final existing = _controllers[effectiveIndex];
      if (existing != null && existing.value.isInitialized) {
        try {
          existing.setVolume(1);
          existing.setLooping(true);
          if (!_isPausedByTap && !existing.value.isPlaying) existing.play();
        } catch (_) {}
      }
      _preloadNextVideoIfNeeded(videoList, effectiveIndex);
      return;
    }
    _disposeControllerAt(effectiveIndex);
    _activeVideoUrlInSlot = currentVideoUrl;
    final int targetIdx = effectiveIndex;
    final ctrl = _createStreamVideoController(currentVideoUrl);
    if (ctrl == null || _isDisposed || !mounted) return;
    _controllers[targetIdx] = ctrl;
    ctrl.initialize().then((_) {
      if (_isDisposed ||
          !mounted ||
          _currentVideoIndex != targetIdx ||
          _activeVideoUrlInSlot != currentVideoUrl) {
        try {
          ctrl.dispose();
        } catch (_) {}
        return;
      }
      setState(() {});
      try {
        ctrl.setVolume(1);
        ctrl.setLooping(true);
        if (!_isPausedByTap) ctrl.play();
      } catch (_) {}
      _preloadNextVideoIfNeeded(videoList, targetIdx);
    }).catchError((e) {
      debugPrint('❌ 短片初始化失敗: $e');
    });
  }
  void _applyFilterChange(VoidCallback updater) {
    _disposeAllControllers();
    setState(() {
      _currentVideoIndex = 0;
      _isPausedByTap = false;
      updater();
    });
    if (_videoPageController.hasClients) _videoPageController.jumpToPage(0);
  }
  void _showLimitDialog({required String title, required String message}) {
    _stopAllVideos();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF151C2B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _neonYellow, width: 1.0),
        ),
        title: Text(title,
            style: const TextStyle(
                color: _neonYellow, fontSize: 16, fontWeight: _thinWeight)),
        content: Text(message,
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.5,
                height: 1.5,
                fontWeight: _thinWeight)),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              if (!_isPausedByTap) _resumeCurrentVideo();
            },
            child: const Text('知道了',
                style:
                    TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF282810),
              side: const BorderSide(color: _neonYellow),
            ),
            onPressed: () {
              Navigator.pop(dialogContext);
              _pushPaused(const WalletScreen(), onAfterReturn: () {
                if (!_isDisposed && mounted) setState(() {});
                if (!_isPausedByTap) _resumeCurrentVideo();
              });
            },
            child: const Text('月卡/續費',
                style: TextStyle(color: _neonYellow, fontWeight: _thinWeight)),
          ),
        ],
      ),
    );
  }
  Future<void> _onTapJoinActivity(BuildContext context, String? catTitle,
      String? subTitle, Map? currentVideo) async {
    if (!await _ensureLoggedIn('請先登入或註冊以參加活動')) return;
    await _loadGroupsFromSupabase();
    if (_isDisposed || !mounted || !context.mounted) return;
    final int activeJoined = _countMyActiveJoinedGroups();
    if (activeJoined >= _maxActiveJoinedLimit) {
      _showLimitDialog(
        title: '已達同時加入活動上限',
        message: _shared.isMonthlyCardActive
            ? '月卡會員同時加入活動上限為 $_maxActiveJoinedLimit 個（目前進行中 $activeJoined 個），請先結束或退出部分活動後再加入。'
            : '無月卡同時加入活動上限為 $_maxActiveJoinedLimit 個（目前進行中 $activeJoined 個），啟用月卡後可提升至 $_vipMaxActiveJoined 個！',
      );
      return;
    }
    _openDetailScreen(context, catTitle, subTitle, targetItem: currentVideo);
  }
  Future<void> _onTapCreateNewGroup() async {
    if (!await _ensureLoggedIn('請先登入或註冊以發起新組局')) return;
    await _loadGroupsFromSupabase();
    if (_isDisposed || !mounted) return;
    final int activeHosted = _countMyActiveHostedGroups();
    if (activeHosted >= _maxActiveHostedLimit) {
      _showLimitDialog(
        title: '已達同時發布活動上限',
        message: _shared.isMonthlyCardActive
            ? '月卡會員同時發布活動上限為 $_maxActiveHostedLimit 個（目前進行中 $activeHosted 個），待活動到期或解散後即可再發布。'
            : '無月卡同時發布活動上限為 $_maxActiveHostedLimit 個（目前進行中 $activeHosted 個），啟用月卡後可同時發布最多 $_vipMaxActiveHosted 個！',
      );
      return;
    }
    _pushPaused(
      const CreateGroupScreen(),
      onAfterReturn: () async {
        await _bootstrapVideoFeed(forceModeration: true);
        if (!_isDisposed && !_isPausedByTap) _resumeCurrentVideo();
      },
    );
  }
  void _openDetailScreen(
      BuildContext context, String? catTitle, String? subTitle,
      {Map? targetItem}) async {
    if (!await _ensureLoggedIn('請先登入或註冊以查看活動詳情')) return;
    final Map? matched =
        (targetItem != null && targetItem['rawGroup'] is Map)
            ? targetItem['rawGroup'] as Map
            : null;
    if (matched == null) return;
    final String gid = (matched['id'] ?? '').toString();
    _pushPaused(
      GroupDetailScreen(
        groupId: gid.isNotEmpty ? gid : null,
        groupName:
            (matched['group_name'] ?? '$selectedCity·$selectedDistrict 精選組局')
                .toString(),
        venueName: (matched['venue_name'] ?? '精選場地').toString(),
        address: (matched['address'] ?? '').toString(),
        date: (matched['event_date'] ?? '').toString(),
        startTime: (matched['start_time'] ?? '').toString(),
        city: (matched['city'] ?? selectedCity).toString(),
        district: (matched['district'] ?? selectedDistrict).toString(),
        categoryTitle:
            (matched['category_title'] ?? catTitle ?? '精選活動').toString(),
        subCategoryTitle:
            (matched['sub_category_title'] ?? subTitle ?? '精選活動').toString(),
        maxMembers: (matched['max_members'] as int?) ?? 53,
        lockScanCheckIn: (matched['lock_scan_check_in'] as bool?) ?? true,
        requireApproval: (matched['require_approval'] as bool?) ?? true,
        feeDescription: (matched['fee_description'] ?? 'AA').toString(),
        ageRangeText: (matched['age_range_text'] ?? '18歲 ~ 不限').toString(),
        remarkText: (matched['remark_text'] ?? '').toString(),
        initialIsMember: false,
        currentActiveJoinedCount: _countMyActiveJoinedGroups(),
      ),
      onAfterReturn: () async {
        await _bootstrapVideoFeed(forceModeration: true);
        if (!_isDisposed && !_isPausedByTap) _resumeCurrentVideo();
      },
    );
  }
  void _openCommentsSheet(
    BuildContext context, {
    required String groupId,
    required String groupTitle,
  }) async {
    if (!await _ensureLoggedIn('請先登入或註冊以參與留言')) return;
    if (_isDisposed || !mounted || !context.mounted) return;
    _stopAllVideos();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF151C2B),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: _neonYellow.withValues(alpha: 0.4)),
      ),
      builder: (sheetContext) =>
          GroupCommentsSheet(groupId: groupId, groupTitle: groupTitle),
    ).whenComplete(() {
      if (!_isDisposed && mounted && !_isPausedByTap) _resumeCurrentVideo();
    });
  }
  Future<void> _blockGroupAuthor(String hostUid, String hostName) async {
    if (!await _ensureLoggedIn('請先登入或註冊以封鎖發起人')) return;
    final String cleanUid = hostUid.trim();
    if (cleanUid.isEmpty) return;
    final bool ok = await _shared.syncBlockRelationToSupabase(
      targetUid: cleanUid,
      targetName: hostName,
      isBlocked: true,
    );
    if (_isDisposed || !mounted) return;
    _applyFilterChange(() {});
    _shared.showTechBanner(
      ok ? '已成功封鎖發起人' : '封鎖同步失敗',
      accentColor: _neonRed,
    );
  }
  Future<void> _blacklistGroupAuthor(String hostUid, String hostName) async {
    if (!await _ensureLoggedIn('請先登入或註冊以拉黑發起人')) return;
    if (_isDisposed || !mounted) return;
    final String cleanUid = hostUid.trim();
    if (cleanUid.isEmpty) return;
    final bool isFriend = _shared.localFriendsList.any((f) =>
        f is Map &&
        (f['id'] == cleanUid || (f['name'] != null && f['name'] == hostName)));
    if (isFriend) {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF151C2B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonRed.withValues(alpha: 0.5)),
          ),
          title: Text('拉黑好友確認 · $hostName',
              style: const TextStyle(
                  color: _neonRed, fontSize: 16, fontWeight: FontWeight.bold)),
          content: const Text(
            '由於對方還是好友，好友的空格會被佔領直到時間刪除，才會移出好友清單，期間雙方不能互發消息。\n\n確定要拉黑對方嗎？',
            style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.5,
                fontWeight: _thinWeight),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消',
                  style: TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _neonRed),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('確定拉黑',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
      if (confirmed != true || _isDisposed || !mounted) return;
    }
    final bool ok = await _shared.syncBlacklistRelationToSupabase(
      targetUid: cleanUid,
      targetName: hostName,
      isBlacklisted: true,
    );
    if (_isDisposed || !mounted) return;
    _applyFilterChange(() {});
    _shared.showTechBanner(
      ok ? '已成功拉黑發起人' : '拉黑同步失敗',
      accentColor: _neonRed,
    );
  }
  Future<void> _reportGroup(
    String groupId,
    String groupTitle,
    String hostUid,
    String hostName,
  ) async {
    if (!await _ensureLoggedIn('請先登入或註冊以舉報活動')) return;
    if (_isDisposed || !mounted) return;
    if (groupId.isEmpty) return;
    const reasons = [
      '虛假活動或欺詐收費',
      '色情低俗或不當內容',
      '違規推廣或垃圾廣告',
      '侵權或其他違規行為',
    ];
    String selectedReason = reasons.first;
    final TextEditingController detailController = TextEditingController();
    final bool? submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF151C2B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(context).viewInsets.bottom + 12,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('舉報活動組局',
                        style: TextStyle(
                            color: _neonYellow,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text('請選擇舉報原因並說明，提交後將為您隱藏本場活動：',
                        style: TextStyle(
                            color: _neonYellow.withValues(alpha: 0.75),
                            fontSize: 12)),
                    const SizedBox(height: 8),
                    ...reasons.map(
                      (r) => RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: r,
                        groupValue: selectedReason,
                        activeColor: _neonYellow,
                        title: Text(r,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 13.5)),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedReason = val);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: detailController,
                      maxLines: 2,
                      maxLength: 200,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration: InputDecoration(
                        hintText: '補充說明（選填）...',
                        hintStyle:
                            const TextStyle(color: Colors.white38, fontSize: 12),
                        filled: true,
                        fillColor: Colors.black38,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                              color: _neonYellow.withValues(alpha: 0.3)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(sheetContext, false),
                          child: Text('取消',
                              style: TextStyle(
                                  color: _neonYellow.withValues(alpha: 0.7),
                                  fontSize: 12)),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: _neonRed),
                          onPressed: () => Navigator.pop(sheetContext, true),
                          child: const Text('確認舉報',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() => detailController.dispose());
    if (submitted != true || _isDisposed || !mounted) return;
    _addReportedVariants(groupId);
    _applyFilterChange(() {});
    final bool ok = await _shared.submitPostReportToSupabase(
      postId: 'group_$groupId',
      reason: selectedReason,
      targetType: 'group',
      targetId: groupId,
      targetName: '$groupTitle (發起人:$hostName)',
      customDetail: detailController.text.trim(),
    );
    if (_isDisposed || !mounted) return;
    _shared.showTechBanner(
      ok ? '已成功提交活動舉報' : '舉報寫入失敗',
      accentColor: ok ? _neonRed : _neonYellow,
    );
  }
  void _showGroupMoreActionsSheet(Map currentVideo) async {
    if (!await _ensureLoggedIn('請先登入或註冊以使用更多操作')) return;
    if (_isDisposed || !mounted) return;
    _stopAllVideos();
    final String groupId = (currentVideo['groupId'] ?? '').toString().trim();
    final String groupTitle = (currentVideo['title'] ?? '活動組局').toString();
    final String hostUid = (currentVideo['hostUid'] ?? '').toString().trim();
    final String hostName = (currentVideo['hostName'] ?? '發起人').toString();
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF151C2B),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: _neonYellow.withValues(alpha: 0.4)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.share_rounded, color: _neonCyan),
                title: const Text('複製活動連結',
                    style: TextStyle(color: _neonCyan, fontSize: 14)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Clipboard.setData(ClipboardData(
                      text: 'https://mysocial.app/group?id=$groupId'));
                  _shared.showTechBanner('已複製活動連結', accentColor: _neonCyan);
                },
              ),
              ListTile(
                leading: const Icon(Icons.block_rounded, color: _neonYellow),
                title: Text('封鎖發起人 ($hostName)',
                    style: const TextStyle(
                        color: _neonYellow,
                        fontSize: 14,
                        fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _blockGroupAuthor(hostUid, hostName);
                },
              ),
              ListTile(
                leading: const Icon(Icons.person_off_outlined, color: _neonRed),
                title: Text('拉黑發起人 ($hostName)',
                    style: const TextStyle(
                        color: _neonRed,
                        fontSize: 14,
                        fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _blacklistGroupAuthor(hostUid, hostName);
                },
              ),
              ListTile(
                leading: const Icon(Icons.flag_outlined, color: _neonYellow),
                title: const Text('舉報此活動',
                    style: TextStyle(
                        color: _neonYellow,
                        fontSize: 14,
                        fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _reportGroup(groupId, groupTitle, hostUid, hostName);
                },
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: Text('取消',
                    style: TextStyle(
                        color: _neonYellow.withValues(alpha: 0.7),
                        fontSize: 13)),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      if (!_isDisposed && mounted && !_isPausedByTap) _resumeCurrentVideo();
    });
  }
  @override
  Widget build(BuildContext context) {
    final String? currentCatTitle = selectedCategoryIndex != null
        ? mainCategories[selectedCategoryIndex!]['title'].toString()
        : null;
    final Map currentDistrictData =
        _getDynamicDistrictStats(currentCatTitle, _allSubCategoryLabel);
    final String effectiveDistrict =
        _resolveEffectiveDistrict(currentDistrictData);
    final List activeSubCategories = _getActiveSubCategories(
      selectedCategoryIndex,
      currentCatTitle,
      effectiveDistrict,
    );
    final int effectiveSubIndex = (selectedSubCategoryIndex >= 0 &&
            selectedSubCategoryIndex < activeSubCategories.length)
        ? selectedSubCategoryIndex
        : 0;
    final Map currentSubMap = activeSubCategories[effectiveSubIndex] as Map;
    final String currentSubTitle =
        (currentSubMap['title'] ?? _allSubCategoryLabel).toString();
    final int currentSubCount = (currentSubMap['totalCount'] as int?) ?? 0;
    final List videoList = _buildFilteredAndSortedVideos(
      currentCatTitle,
      currentSubTitle,
      effectiveDistrict,
    );
    final int effectiveVideoIndex =
        (_currentVideoIndex >= 0 && _currentVideoIndex < videoList.length)
            ? _currentVideoIndex
            : 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed && mounted) {
        _syncVideoForCurrentItem(videoList, effectiveVideoIndex);
      }
    });
    final Map currentVideo =
        (videoList.isNotEmpty ? videoList[effectiveVideoIndex] : {}) as Map;
    final String currentGroupId =
        (currentVideo['groupId'] ?? '').toString().trim();
    final bool isCurrentBookmarked = _isLoggedIn &&
        currentGroupId.isNotEmpty &&
        _bookmarkedGroupIds.contains(currentGroupId);
    final cityItems = const ['香港', '深圳'];
    final districtKeys = _districtsForCity(selectedCity);
    final districtItems = [
      for (final d in districtKeys)
        '$d (${((currentDistrictData[d] as Map?)?['count'] as int?) ?? 0})',
    ];
    final categoryItems = [
      '全部類別',
      for (final c in mainCategories) c['title'].toString(),
    ];
    final subCategoryItems = [
      for (final s in activeSubCategories)
        (s as Map)['title'].toString() == _allSubCategoryLabel
            ? _allSubCategoryLabel
            : '${s['title']} (${s['totalCount'] ?? 0})',
    ];
    final int currentDistCount =
        ((currentDistrictData[effectiveDistrict] as Map?)?['count'] as int?) ??
            0;
    final String displayHeadline = currentVideo.isNotEmpty
        ? '🎤 ${(currentVideo['title'] ?? '$selectedCity·$effectiveDistrict 精選組局').toString()}'
        : '';
    final String displayVenueLine = currentVideo.isNotEmpty
        ? '📍 活動地點：${(currentVideo['city'] ?? selectedCity)} ${(currentVideo['district'] ?? effectiveDistrict)} · ${(currentVideo['venueName'] ?? '精選場地')}'
        : '';
    final String displayHostName =
        (currentVideo['hostName'] ?? '組局發起人').toString();
    final String displayHostUid =
        (currentVideo['hostUid'] ?? displayHostName).toString();
    final String displayHostAvatarUrl =
        (currentVideo['hostAvatarUrl'] ?? '').toString().trim();
    final double topInset = MediaQuery.of(context).padding.top;
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: ClipRect(
                child: videoList.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.event_busy_rounded,
                                color: Colors.white24, size: 54),
                            const SizedBox(height: 12),
                            Text(
                              '「$selectedCity·$effectiveDistrict」目前尚無符合篩選的活動組局',
                              style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 13,
                                  fontWeight: _thinWeight),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF151C2B),
                                side: const BorderSide(color: _neonYellow),
                              ),
                              onPressed: _onTapCreateNewGroup,
                              child: const Text('立即在此發起第一場組局',
                                  style: TextStyle(
                                      color: _neonYellow,
                                      fontWeight: _thinWeight)),
                            ),
                          ],
                        ),
                      )
                    : PageView.builder(
                        controller: _videoPageController,
                        scrollDirection: Axis.vertical,
                        itemCount: videoList.length,
                        onPageChanged: (pageIdx) {
                          _disposeControllerAt(_currentVideoIndex - 1);
                          setState(() {
                            _currentVideoIndex = pageIdx;
                            _isPausedByTap = false;
                          });
                        },
                        itemBuilder: (context, idx) {
                          final Map item = videoList[idx] as Map;
                          final Color baseColor =
                              (item['accentColor'] as Color?) ??
                                  const Color(0xFF141724);
                          final bool hasAd = item['hasAd'] == true;
                          final bool hasVip = item['hasMonthlyCard'] == true;
                          final String videoUrl =
                              (item['videoUrl'] ?? '').toString().trim();
                          final double itemScale =
                              (item['videoScale'] as double?) ?? 1.0;
                          final Offset itemOffset =
                              (item['videoOffset'] as Offset?) ?? Offset.zero;

                          final VideoPlayerController? controller =
                              (idx == effectiveVideoIndex)
                                  ? _controllers[idx]
                                  : null;
                          final bool isVideoReady = controller != null &&
                              controller.value.isInitialized;
                          final bool showPauseOverlay =
                              idx == effectiveVideoIndex &&
                                  isVideoReady &&
                                  _isPausedByTap;
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _togglePlayPauseByTap,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(color: baseColor),
                                if (isVideoReady)
                                  Center(
                                    child: Transform.translate(
                                      offset: itemOffset,
                                      child: Transform.scale(
                                        scale: itemScale,
                                        child: AspectRatio(
                                          aspectRatio:
                                              controller.value.aspectRatio > 0
                                                  ? controller.value.aspectRatio
                                                  : 9 / 16,
                                          child: VideoPlayer(controller),
                                        ),
                                      ),
                                    ),
                                  ),
                                Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.transparent,
                                        Colors.black.withValues(alpha: 0.80),
                                      ],
                                      stops: const [0.0, 0.45, 1.0],
                                    ),
                                  ),
                                ),
                                if (showPauseOverlay)
                                  Center(
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF151C2B)
                                            .withValues(alpha: 0.72),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: _neonYellow, width: 1.2),
                                      ),
                                      child: const Icon(Icons.play_arrow_rounded,
                                          color: _neonYellow, size: 36),
                                    ),
                                  ),
                                if (!isVideoReady)
                                  Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          videoUrl.isNotEmpty
                                              ? Icons.sensors_rounded
                                              : Icons.videocam_off_outlined,
                                          color: _neonYellow,
                                          size: 48,
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          videoUrl.isNotEmpty
                                              ? '載入活動短片中 (${idx + 1} / ${videoList.length})'
                                              : '此活動暫無短片 (${idx + 1} / ${videoList.length})',
                                          style: const TextStyle(
                                              color: _neonYellow,
                                              fontSize: 11.5,
                                              fontWeight: _thinWeight),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (hasAd || hasVip)
                                  Positioned(
                                    top: 90,
                                    left: 16,
                                    child: Wrap(
                                      spacing: 8,
                                      children: [
                                        if (hasAd)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF282810)
                                                  .withValues(alpha: 0.8),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                  color: _neonYellow
                                                      .withValues(alpha: 0.65)),
                                            ),
                                            child: const Text('廣告曝光',
                                                style: TextStyle(
                                                    color: _neonYellow,
                                                    fontSize: 10,
                                                    fontWeight: _thinWeight)),
                                          ),
                                        if (hasVip)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF151C2B)
                                                  .withValues(alpha: 0.8),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                  color: _neonCyan
                                                      .withValues(alpha: 0.65)),
                                            ),
                                            child: const Text('月卡會員',
                                                style: TextStyle(
                                                    color: _neonCyan,
                                                    fontSize: 10,
                                                    fontWeight: _thinWeight)),
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ),
            if (videoList.isNotEmpty) ...[
              Positioned(
                bottom: 30,
                left: 16,
                right: 80,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () => _openDetailScreen(
                        context,
                        currentCatTitle,
                        currentSubTitle,
                        targetItem: currentVideo,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFF151C2B)
                                  .withValues(alpha: 0.85),
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: _neonYellow.withValues(alpha: 0.7)),
                            ),
                            child: const Icon(Icons.hub_outlined,
                                color: _neonYellow, size: 14),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            '活動詳細資料與群組設置',
                            style: TextStyle(
                              color: _neonYellow,
                              fontSize: 13,
                              fontWeight: _thinWeight,
                              shadows: [
                                Shadow(color: Colors.black, blurRadius: 6)
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      displayHeadline,
                      style: const TextStyle(
                        color: _neonYellow,
                        fontSize: 15,
                        fontWeight: _thinWeight,
                        shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      displayVenueLine,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: _thinWeight,
                        shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 34,
                right: 12,
                child: RepaintBoundary(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () async {
                          if (!await _ensureLoggedIn(
                              '請先登入或註冊以查看發起人主頁')) {
                            return;
                          }
                          _pushPaused(
                            OtherUserProfileDetailScreen(
                              userName: displayHostUid.isNotEmpty
                                  ? displayHostUid
                                  : displayHostName,
                            ),
                            onAfterReturn: () {
                              if (!_isDisposed && !_isPausedByTap) {
                                _resumeCurrentVideo();
                              }
                            },
                          );
                        },
                        child: Container(
                          width: 42,
                          height: 42,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: const Color(0xFF151C2B),
                            shape: BoxShape.circle,
                            border: Border.all(color: _neonYellow, width: 1.4),
                            boxShadow: [
                              BoxShadow(
                                  color: _neonYellow.withValues(alpha: 0.35),
                                  blurRadius: 10),
                            ],
                          ),
                          child: _buildHostAvatarImage(displayHostAvatarUrl),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildNeonSideActionButton(
                        icon: isCurrentBookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        label: isCurrentBookmarked ? '已收藏' : '收藏',
                        isHighlighted: isCurrentBookmarked,
                        onTap: () {
                          if (currentGroupId.isNotEmpty) {
                            _toggleBookmarkForGroup(currentGroupId);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildNeonSideActionButton(
                        icon: Icons.forum_outlined,
                        label: '留言',
                        onTap: () => _openCommentsSheet(
                          context,
                          groupId: currentGroupId,
                          groupTitle:
                              (currentVideo['title'] ?? '組局活動').toString(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildNeonSideActionButton(
                        icon: Icons.person_add_alt_1_rounded,
                        label: '參加活動',
                        onTap: () => _onTapJoinActivity(
                          context,
                          currentCatTitle,
                          currentSubTitle,
                          currentVideo,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildNeonSideActionButton(
                        icon: Icons.add_circle_outline_rounded,
                        label: '發起新局',
                        isHighlighted: true,
                        onTap: _onTapCreateNewGroup,
                      ),
                      const SizedBox(height: 12),
                      _buildNeonSideActionButton(
                        icon: Icons.more_horiz_rounded,
                        label: '更多',
                        onTap: () => _showGroupMoreActionsSheet(currentVideo),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            Positioned(
              top: topInset + 8,
              left: 2,
              right: 4,
              child: Row(
                children: [
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 32, minHeight: 36),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        color: _neonYellow, size: 16),
                    onPressed: () {
                      _stopAllVideos();
                      Navigator.pop(context);
                    },
                  ),
                  Expanded(
                    child: _buildPopupDropdown(
                      items: cityItems,
                      selectedText: selectedCity,
                      onSelected: (value) {
                        final String nextCity = value.toString();
                        _applyFilterChange(() {
                          selectedCity = nextCity;
                          selectedDistrict =
                              _districtsForCity(selectedCity).first;
                          selectedSubCategoryIndex = 0;
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: _buildPopupDropdown(
                      items: districtItems,
                      selectedText: '$effectiveDistrict ($currentDistCount)',
                      onSelected: (value) {
                        final districtName = value.toString().split(' (').first;
                        _applyFilterChange(() => selectedDistrict = districtName);
                      },
                    ),
                  ),
                  Expanded(
                    child: _buildPopupDropdown(
                      items: categoryItems,
                      selectedText: currentCatTitle ?? '全部類別',
                      onSelected: (value) {
                        final String valStr = value.toString();
                        _applyFilterChange(() {
                          if (valStr == '全部類別') {
                            selectedCategoryIndex = null;
                            selectedSubCategoryIndex = 0;
                          } else {
                            final index = mainCategories
                                .indexWhere((c) => c['title'] == valStr);
                            if (index != -1) {
                              selectedCategoryIndex = index;
                              selectedSubCategoryIndex = 0;
                            }
                          }
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: _buildPopupDropdown(
                      items: subCategoryItems,
                      selectedText: currentSubTitle == _allSubCategoryLabel
                          ? _allSubCategoryLabel
                          : '$currentSubTitle ($currentSubCount)',
                      onSelected: (value) {
                        final String valStr = value.toString();
                        final targetTitle = valStr == _allSubCategoryLabel
                            ? _allSubCategoryLabel
                            : valStr.split(' (').first;
                        final index = activeSubCategories.indexWhere(
                            (sub) => (sub as Map)['title'] == targetTitle);
                        if (index != -1) {
                          _applyFilterChange(
                              () => selectedSubCategoryIndex = index);
                        }
                      },
                    ),
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 28, minHeight: 36),
                    icon: const Icon(Icons.radar_rounded,
                        color: _neonYellow, size: 18),
                    onPressed: () async {
                      if (!await _ensureLoggedIn('請先登入或註冊以使用搜尋')) {
                        return;
                      }
                      _pushPaused(
                        const SearchScreen(),
                        onAfterReturn: () async {
                          await _bootstrapVideoFeed(forceModeration: true);
                          if (!_isDisposed && !_isPausedByTap) {
                            _resumeCurrentVideo();
                          }
                        },
                      );
                    },
                  ),
                  PopupMenuButton(
                    initialValue: selectedDateFilter,
                    color: const Color(0xFF151C2B),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                          color: _neonYellow.withValues(alpha: 0.45)),
                    ),
                    offset: const Offset(0, 44),
                    onSelected: (value) => _applyFilterChange(
                        () => selectedDateFilter = value.toString()),
                    itemBuilder: (context) {
                      return const ['全部', '今天', '明天', '週末', '本月'].map((opt) {
                        final bool isSel = opt == selectedDateFilter;
                        return PopupMenuItem(
                          value: opt,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(opt,
                                  style: TextStyle(
                                      color:
                                          isSel ? _neonYellow : Colors.white70,
                                      fontSize: 12,
                                      fontWeight: _thinWeight)),
                              if (isSel) ...[
                                const SizedBox(width: 8),
                                const Icon(Icons.check_rounded,
                                    color: _neonYellow, size: 14),
                              ],
                            ],
                          ),
                        );
                      }).toList();
                    },
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.calendar_month_rounded,
                              color: _neonYellow, size: 15),
                          const SizedBox(height: 1),
                          Text(selectedDateFilter,
                              style: const TextStyle(
                                  color: _neonYellow,
                                  fontSize: 8.5,
                                  fontWeight: _thinWeight)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildNeonSideActionButton({
    required IconData icon,
    required String label,
    bool isHighlighted = false,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF151C2B).withValues(alpha: 0.85),
              border: Border.all(
                color: isHighlighted
                    ? _neonYellow
                    : _neonYellow.withValues(alpha: 0.65),
                width: isHighlighted ? 1.3 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: _neonYellow
                      .withValues(alpha: isHighlighted ? 0.35 : 0.18),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Icon(icon, color: _neonYellow, size: 18),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: _neonYellow,
              fontSize: 9.5,
              fontWeight: _thinWeight,
              shadows: [Shadow(color: Colors.black, blurRadius: 5)],
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildPopupDropdown({
    required List items,
    required String selectedText,
    required ValueChanged onSelected,
  }) {
    final validInitialValue =
        items.contains(selectedText) ? selectedText : items.first.toString();
    return PopupMenuButton(
      initialValue: validInitialValue,
      color: const Color(0xFF151C2B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: _neonYellow.withValues(alpha: 0.45)),
      ),
      offset: const Offset(0, 44),
      onOpened: _stopAllVideos,
      onCanceled: () {
        if (!_isDisposed && mounted && !_isPausedByTap) _resumeCurrentVideo();
      },
      onSelected: onSelected,
      itemBuilder: (context) {
        return items.map((item) {
          final strItem = item.toString();
          final bool isSelected = strItem == selectedText;
          return PopupMenuItem(
            value: strItem,
            child: Text(strItem,
                style: TextStyle(
                    color: isSelected ? _neonYellow : Colors.white70,
                    fontSize: 12,
                    fontWeight: _thinWeight)),
          );
        }).toList();
      },
      child: Container(
        height: 40,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: Text(
          selectedText,
          style: const TextStyle(
            color: _neonYellow,
            fontSize: 13.5,
            fontWeight: _thinWeight,
            shadows: [
              Shadow(color: Colors.black, blurRadius: 5, offset: Offset(0, 1))
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildHostAvatarImage(String url) {
    final String clean = url.trim();
    const Widget fallback = Icon(
      Icons.person_outline_rounded,
      color: _neonYellow,
      size: 22,
    );
    if (clean.isEmpty) return fallback;
    final String lower = clean.toLowerCase();
    final bool isAnimated = lower.contains('.gif') ||
        lower.contains('.apng') ||
        lower.contains('_dyn_png') ||
        lower.contains('_dyn/');
    if (kIsWeb) {
      return Image.network(
        clean,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    return CachedNetworkImage(
      imageUrl: clean,
      fit: BoxFit.cover,
      memCacheWidth: isAnimated ? null : 120,
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (_, __) => fallback,
      errorWidget: (_, __, ___) => fallback,
    );
  }
}