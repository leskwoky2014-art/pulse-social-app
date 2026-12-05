import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'app_shared_state.dart';
import 'auth_screen.dart';
import 'create_square_post_screen.dart';
import 'other_user_profile_screen.dart';

final RouteObserver<ModalRoute<void>> squareRouteObserver =
    RouteObserver<ModalRoute<void>>();

class SquareScreen extends StatefulWidget {
  const SquareScreen({super.key});
  @override
  State<SquareScreen> createState() => _SquareScreenState();
}

class _SquareScreenState extends State<SquareScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver, RouteAware {
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _neonRed = Color(0xFFFF4B72);
  static const Color _neonAmber = Color(0xFFFFB84D);
  static const double _bottomSafeOffset = 34.0;

  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  late TabController _tabController;
  final PageController _pageController = PageController();
  final String _searchKeyword = '';
  String? _selectedHashtag;
  int _lastPageIndex = 0;
  bool _hasJumpedToLastReadOnEntry = false;

  final Map _authorProfiles = {};
  final Map<int, VideoPlayerController> _feedVideoControllers = {};
  final Map<int, bool> _initializingIndices = {};
  int _activeFeedVideoIndex = 0;
  String _activeFeedVideoUrl = '';
  bool _isManuallyPaused = false;
  bool _isOnSquareTab = true;
  String _lastSyncedUid = '';
  bool _isLoading = true;
  bool _isLoadingCloudPosts = false;
  bool _isDisposed = false;

  final Set<String> _reportedPostIds = {};
  final List _allPosts = [];
  List _cachedDisplayPosts = [];

  bool get _isLoggedIn =>
      _shared.isAuthenticated &&
      _shared.resolveActiveUserIdentity().trim().isNotEmpty;

  String get _activeUid {
    final resolved = _shared.resolveActiveUserIdentity().trim();
    if (resolved.isNotEmpty) return resolved;
    return '';
  }

  String get _activeDisplayName {
    if (!_isLoggedIn) return '遊客';
    final name = _shared.currentUserName.trim();
    if (name.isNotEmpty) return name;
    return '用戶';
  }

  bool _isValidNetworkMediaUrl(String rawUrl) {
    final clean = rawUrl.trim();
    if (clean.isEmpty) return false;
    final uri = Uri.tryParse(clean);
    if (uri == null) return false;
    return (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.trim().isNotEmpty;
  }

  void _safeDisposeController(VideoPlayerController? ctrl) {
    if (ctrl == null) return;
    try {
      ctrl.setVolume(0.0);
      if (ctrl.value.isPlaying) {
        ctrl.pause();
      }
    } catch (_) {}
    try {
      ctrl.dispose();
    } catch (_) {}
  }

  Future<VideoPlayerController?> _getOrCreateCachedController(
      String rawUrl) async {
    final cleanUrl = rawUrl.trim();
    if (!_isValidNetworkMediaUrl(cleanUrl)) return null;
    if (kIsWeb) {
      try {
        return VideoPlayerController.networkUrl(Uri.parse(cleanUrl));
      } catch (_) {
        return null;
      }
    }
    try {
      final fileInfo = await DefaultCacheManager().getFileFromCache(cleanUrl);
      if (fileInfo != null && fileInfo.file.existsSync()) {
        return VideoPlayerController.file(fileInfo.file);
      }
      unawaited(DefaultCacheManager()
          .getSingleFile(cleanUrl)
          .catchError((_) => throw Exception('cache')));
      return VideoPlayerController.networkUrl(Uri.parse(cleanUrl));
    } catch (e) {
      debugPrint('⚠️ 快取管理器解析失敗，降級為網絡 URL: $e');
      try {
        return VideoPlayerController.networkUrl(Uri.parse(cleanUrl));
      } catch (_) {
        return null;
      }
    }
  }

  Future<bool> _ensureLoggedIn(String message) async {
    if (_isLoggedIn) return true;
    _isOnSquareTab = false;
    _muteAndPauseAllVideos();
    if (mounted && !_isDisposed) setState(() {});
    final ok = await _shared.requireLoginForAction(
      context,
      authPage: const AuthScreen(),
      message: message,
      onAuthorized: () {
        if (!mounted || _isDisposed) return;
        _lastSyncedUid = _activeUid;
        _hasJumpedToLastReadOnEntry = false;
        _loadCloudPostsAndInteractionsSafely();
      },
    );
    if (mounted && !_isDisposed) {
      _isOnSquareTab = true;
      _resumeActiveVideoIfAllowed();
      setState(() {});
    }
    return ok;
  }

  bool _isSameAsActiveUser(String rawId, {String rawName = ''}) {
    if (!_isLoggedIn) return false;
    final String cleanId = rawId.trim();
    final String cleanName = rawName.trim();
    final String meId = _activeUid.trim();
    final String meName = _activeDisplayName.trim();
    if (cleanId.isNotEmpty && meId.isNotEmpty && cleanId == meId) {
      return true;
    }
    if (cleanName.isNotEmpty && meName.isNotEmpty && cleanName == meName) {
      return true;
    }
    return false;
  }

  String _extractAvatarFromMap(Map data) {
    for (final key in const [
      'avatarUrl',
      'avatar_url',
      'dynamic_avatar_url',
      'photoUrl',
      'photo_url',
    ]) {
      final v = data[key];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return _shared.resolveUserAvatarUrl(data).trim();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = TabController(length: 4, vsync: this, initialIndex: 0);
    _tabController.addListener(_handleTabChanged);
    _shared.addListener(_onSharedChanged);
    _lastSyncedUid = _activeUid;
    _loadCloudPostsAndInteractionsSafely();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final modalRoute = ModalRoute.of(context);
    if (modalRoute != null) {
      squareRouteObserver.subscribe(this, modalRoute);
    }
  }

  @override
  void didPushNext() {
    _isOnSquareTab = false;
    _muteAndPauseAllVideos();
    if (mounted && !_isDisposed) setState(() {});
  }

  @override
  void didPopNext() {
    _isOnSquareTab = true;
    _shared.setSquareActive(true);
    _hasJumpedToLastReadOnEntry = false;
    _jumpToLastReadIndexIfNeeded(_cachedDisplayPosts);
    _resumeActiveVideoIfAllowed();
    if (mounted && !_isDisposed) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed || !mounted) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _muteAndPauseAllVideos();
    } else if (state == AppLifecycleState.resumed) {
      _resumeActiveVideoIfAllowed();
    }
  }

  void _muteAndPauseAllVideos() {
    for (final ctrl in _feedVideoControllers.values) {
      try {
        if (ctrl.value.isInitialized) {
          ctrl.setVolume(0.0);
          if (ctrl.value.isPlaying) {
            ctrl.pause();
          }
        }
      } catch (_) {}
    }
  }

  void _resumeActiveVideoIfAllowed() {
    if (_isDisposed || !mounted) return;
    if (!_isOnSquareTab || !_shared.isSquareActive || _isManuallyPaused) {
      if (!_isOnSquareTab || !_shared.isSquareActive) {
        _muteAndPauseAllVideos();
      }
      return;
    }
    final ctrl = _feedVideoControllers[_activeFeedVideoIndex];
    if (ctrl != null && ctrl.value.isInitialized) {
      try {
        ctrl.setVolume(1.0);
        if (!ctrl.value.isPlaying) {
          ctrl.play().catchError((_) {});
        }
      } catch (_) {}
      if (mounted && !_isDisposed) setState(() {});
    }
  }

  void _onSharedChanged() {
    if (!mounted || _isDisposed) return;
    if (!_shared.isSquareActive) {
      _isOnSquareTab = false;
      _muteAndPauseAllVideos();
    } else {
      _isOnSquareTab = true;
      _resumeActiveVideoIfAllowed();
    }
    final currentUid = _activeUid;
    if (currentUid != _lastSyncedUid) {
      _lastSyncedUid = currentUid;
      _hasJumpedToLastReadOnEntry = false;
      unawaited(_loadCloudPostsAndInteractionsSafely());
    }
    setState(() {});
  }

  void _disposeFeedVideos() {
    final List<VideoPlayerController> snapshot =
        _feedVideoControllers.values.toList();
    _feedVideoControllers.clear();
    _initializingIndices.clear();
    _activeFeedVideoIndex = 0;
    _activeFeedVideoUrl = '';
    _isManuallyPaused = false;
    for (final ctrl in snapshot) {
      _safeDisposeController(ctrl);
    }
  }

  void _pruneFarControllers(int currentIndex) {
    final List<int> toRemove = [];
    for (final key in _feedVideoControllers.keys) {
      if ((key - currentIndex).abs() > 1) {
        toRemove.add(key);
      }
    }
    for (final key in toRemove) {
      final ctrl = _feedVideoControllers.remove(key);
      _safeDisposeController(ctrl);
    }
    _initializingIndices.removeWhere((k, _) => (k - currentIndex).abs() > 1);
  }

  void _togglePlayPause() {
    if (_isDisposed || !mounted) return;
    final ctrl = _feedVideoControllers[_activeFeedVideoIndex];
    if (ctrl == null || !ctrl.value.isInitialized) return;
    try {
      setState(() {
        if (ctrl.value.isPlaying) {
          ctrl.pause();
          ctrl.setVolume(0.0);
          _isManuallyPaused = true;
        } else {
          _isManuallyPaused = false;
          ctrl.setVolume(1.0);
          ctrl.play().catchError((_) {});
        }
      });
    } catch (_) {}
  }

  Future<void> _preloadVideoAtIndex(int index, List posts) async {
    if (_isDisposed || !mounted) return;
    if (index < 0 || index >= posts.length) return;
    if (_feedVideoControllers.containsKey(index) ||
        _initializingIndices[index] == true) {
      return;
    }
    final Map post = posts[index] as Map;
    final String mediaPath = (post['mediaPath'] ?? '').toString().trim();
    if (!_isValidNetworkMediaUrl(mediaPath)) return;
    _initializingIndices[index] = true;
    final VideoPlayerController? ctrl =
        await _getOrCreateCachedController(mediaPath);
    if (ctrl == null || _isDisposed || !mounted) {
      _initializingIndices.remove(index);
      return;
    }
    try {
      await ctrl.initialize();
      if (!mounted || _isDisposed) {
        _safeDisposeController(ctrl);
        _initializingIndices.remove(index);
        return;
      }
      ctrl.setLooping(true);
      ctrl.setVolume(0.0);
      _feedVideoControllers[index] = ctrl;
    } catch (_) {
      _safeDisposeController(ctrl);
    } finally {
      _initializingIndices.remove(index);
    }
  }

  Future<void> _syncFeedVideoForIndex(int index, List currentPosts) async {
    if (_isDisposed || !mounted || _isLoadingCloudPosts) return;
    if (index < 0 || index >= currentPosts.length) {
      _disposeFeedVideos();
      return;
    }
    final Map post = currentPosts[index] as Map;
    final String mediaPath = (post['mediaPath'] ?? '').toString().trim();
    if (!_isValidNetworkMediaUrl(mediaPath)) {
      _activeFeedVideoIndex = index;
      _activeFeedVideoUrl = '';
      return;
    }
    if (_activeFeedVideoIndex == index &&
        _activeFeedVideoUrl == mediaPath &&
        (_initializingIndices[index] == true ||
            _feedVideoControllers.containsKey(index))) {
      final existing = _feedVideoControllers[index];
      if (existing != null && existing.value.isInitialized) {
        try {
          if (!_isOnSquareTab || !_shared.isSquareActive) {
            existing.setVolume(0.0);
            existing.pause();
          } else if (!_isManuallyPaused) {
            existing.setVolume(1.0);
            if (!existing.value.isPlaying) {
              existing.play().catchError((_) {});
            }
          }
        } catch (_) {}
      }
      return;
    }
    _activeFeedVideoIndex = index;
    _pruneFarControllers(index);
    unawaited(_preloadVideoAtIndex(index + 1, currentPosts));
    unawaited(_preloadVideoAtIndex(index - 1, currentPosts));
    for (final entry in _feedVideoControllers.entries) {
      if (entry.key != index) {
        final vCtrl = entry.value;
        try {
          vCtrl.setVolume(0.0);
          if (vCtrl.value.isPlaying) {
            vCtrl.pause();
          }
        } catch (_) {}
      }
    }
    _activeFeedVideoUrl = mediaPath;
    _isManuallyPaused = false;
    if (!_feedVideoControllers.containsKey(index)) {
      if (_initializingIndices[index] == true) return;
      _initializingIndices[index] = true;
      final VideoPlayerController? createdCtrl =
          await _getOrCreateCachedController(mediaPath);
      if (createdCtrl == null || _isDisposed || !mounted) {
        _initializingIndices.remove(index);
        return;
      }
      try {
        await createdCtrl.initialize();
        if (!mounted ||
            _isDisposed ||
            _activeFeedVideoIndex != index ||
            _activeFeedVideoUrl != mediaPath) {
          _safeDisposeController(createdCtrl);
          _initializingIndices.remove(index);
          return;
        }
        createdCtrl.setLooping(true);
        if (!_isOnSquareTab || !_shared.isSquareActive) {
          createdCtrl.setVolume(0.0);
          createdCtrl.pause();
        } else {
          createdCtrl.setVolume(1.0);
          createdCtrl.play().catchError((_) {});
        }
        _feedVideoControllers[index] = createdCtrl;
      } catch (e) {
        debugPrint('❌ 廣場短片初始化失敗: $e');
        _safeDisposeController(createdCtrl);
      } finally {
        _initializingIndices.remove(index);
        if (mounted && !_isDisposed) setState(() {});
      }
    }
  }

  void _handleTabChanged() {
    if (_tabController.indexIsChanging || _isDisposed || !mounted) return;
    final int newIndex = _tabController.index;
    if (newIndex != 0 && !_isLoggedIn) {
      _tabController.index = 0;
      _ensureLoggedIn('請先登入或註冊以查看關注、好友或群友動態');
      return;
    }
    _disposeFeedVideos();
    _lastPageIndex = 0;
    _hasJumpedToLastReadOnEntry = true;
    _updateCachedDisplayPosts();
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
    setState(() {});
  }

  void _jumpToLastReadIndexIfNeeded(List posts) {
    if (_hasJumpedToLastReadOnEntry || posts.isEmpty) return;
    _hasJumpedToLastReadOnEntry = true;
    int lastReadIdx = -1;
    for (int i = 0; i < posts.length; i++) {
      final m = posts[i] as Map;
      final pid = (m['id'] ?? '').toString().trim();
      if (m['isRead'] == true || _shared.isSquarePostRead(pid)) {
        lastReadIdx = i;
      }
    }
    if (lastReadIdx >= 0 && lastReadIdx < posts.length) {
      _lastPageIndex = lastReadIdx;
      _activeFeedVideoIndex = lastReadIdx;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _isDisposed) return;
        if (_pageController.hasClients) {
          _pageController.jumpToPage(lastReadIdx);
        }
        unawaited(_syncFeedVideoForIndex(lastReadIdx, posts));
      });
    }
  }

  Future<void> _fetchAuthorProfiles(List rows) async {
    final Set<String> uids = {};
    final Set<String> names = {};
    for (var r in rows) {
      if (r is Map) {
        final String uid = (r['user_id'] ?? '').toString().trim();
        final String uname = (r['username'] ?? '').toString().trim();
        if (uid.isNotEmpty) uids.add(uid);
        if (uname.isNotEmpty) names.add(uname);
      }
    }
    if (uids.isEmpty && names.isEmpty) return;
    try {
      const cols =
          'id, nickname, avatar_url, dynamic_avatar_url, photo_url, active_avatar_type, monthly_card_days, is_monthly_active';
      List<dynamic> res = const [];
      if (uids.isNotEmpty) {
        res = await _supabase
            .from('profiles')
            .select(cols)
            .inFilter('id', uids.toList());
      }
      if (res.isEmpty && names.isNotEmpty) {
        res = await _supabase
            .from('profiles')
            .select(cols)
            .inFilter('nickname', names.toList());
      }
      if (mounted && !_isDisposed && res.isNotEmpty) {
        setState(() {
          for (var p in res) {
            if (p is! Map) continue;
            final mapP = Map<String, dynamic>.from(p);
            final String id = (mapP['id'] ?? '').toString().trim();
            final String nick = (mapP['nickname'] ?? '').toString().trim();
            if (id.isNotEmpty) _authorProfiles[id] = mapP;
            if (nick.isNotEmpty) _authorProfiles['name:$nick'] = mapP;
          }
        });
      }
    } catch (_) {}
  }

  String _resolvePostAvatarUrl(Map post) {
    final String uid = (post['userId'] ?? '').toString().trim();
    final String uname = (post['username'] ?? '').toString().trim();
    if (_isSameAsActiveUser(uid, rawName: uname)) {
      final String meAvatar = _shared.currentUserAvatarUrl.trim();
      if (meAvatar.isNotEmpty) return meAvatar;
    }
    final dynamic rawProfile =
        _authorProfiles[uid] ?? _authorProfiles['name:$uname'];
    final Map profile = rawProfile is Map ? rawProfile : const {};
    final String fromProfile = _extractAvatarFromMap(profile);
    if (fromProfile.isNotEmpty) return fromProfile;
    final String direct = (post['avatarUrl'] ?? '').toString().trim();
    if (direct.isNotEmpty) return direct;
    return '';
  }

  String _resolvePostDisplayName(Map post) {
    final String uid = (post['userId'] ?? '').toString().trim();
    final String uname = (post['username'] ?? '').toString().trim();
    if (_isSameAsActiveUser(uid, rawName: uname)) {
      return _activeDisplayName;
    }
    final dynamic rawProfile =
        _authorProfiles[uid] ?? _authorProfiles['name:$uname'];
    final Map profile = rawProfile is Map ? rawProfile : const {};
    final String nick = (profile['nickname'] ?? '').toString().trim();
    if (nick.isNotEmpty) return nick;
    return uname.isNotEmpty ? uname : '社群用戶';
  }

  bool _isOwnPost(Map post) {
    if (!_isLoggedIn) return false;
    final String postUid = (post['userId'] ?? '').toString().trim();
    final String postUname = (post['username'] ?? '').toString().trim();
    return _isSameAsActiveUser(postUid, rawName: postUname);
  }

  bool _isPostHiddenByModeration(Map post) {
    final String pid = (post['id'] ?? '').toString().trim();
    final String uid = (post['userId'] ?? '').toString().trim();
    if (pid.isNotEmpty && _reportedPostIds.contains(pid)) return true;
    if (uid.isNotEmpty &&
        (_shared.isUserBlacklisted(uid) || _shared.isUserBlocked(uid))) {
      return true;
    }
    return false;
  }

  void _removePostAtCurrentIndex(String postId) {
    if (_isDisposed || !mounted) return;
    _disposeFeedVideos();
    setState(() {
      _allPosts.removeWhere((item) => (item as Map)['id'].toString() == postId);
      _updateCachedDisplayPosts();
      if (_lastPageIndex >= _cachedDisplayPosts.length &&
          _cachedDisplayPosts.isNotEmpty) {
        _lastPageIndex = _cachedDisplayPosts.length - 1;
      } else if (_cachedDisplayPosts.isEmpty) {
        _lastPageIndex = 0;
      }
    });
    if (_pageController.hasClients && _cachedDisplayPosts.isNotEmpty) {
      _pageController.jumpToPage(_lastPageIndex);
    }
  }

  void _removePostsByAuthorUid(String targetUid, String targetName) {
    if (_isDisposed || !mounted) return;
    _disposeFeedVideos();
    setState(() {
      _allPosts.removeWhere((item) {
        if (item is! Map) return false;
        final String u = (item['userId'] ?? '').toString().trim();
        final String n = (item['username'] ?? '').toString().trim();
        return (targetUid.isNotEmpty && u == targetUid) ||
            (targetName.isNotEmpty && n == targetName);
      });
      _updateCachedDisplayPosts();
      if (_lastPageIndex >= _cachedDisplayPosts.length &&
          _cachedDisplayPosts.isNotEmpty) {
        _lastPageIndex = _cachedDisplayPosts.length - 1;
      } else if (_cachedDisplayPosts.isEmpty) {
        _lastPageIndex = 0;
      }
    });
    if (_pageController.hasClients && _cachedDisplayPosts.isNotEmpty) {
      _pageController.jumpToPage(_lastPageIndex);
    }
  }

  Future<void> _deletePostOptimistic(Map post) async {
    if (!await _ensureLoggedIn('請先登入或註冊以刪除動態')) return;
    final String postId = (post['id'] ?? '').toString().trim();
    if (postId.isEmpty) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF0E1622),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _neonCyan.withValues(alpha: 0.5)),
        ),
        title: const Text(
          '刪除動態',
          style: TextStyle(
            color: _neonCyan,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: const Text(
          '確定要刪除這條動態嗎？刪除後無法復原。',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3A121C),
              side: const BorderSide(color: _neonRed),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              '確認刪除',
              style: TextStyle(
                color: _neonRed,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _isDisposed) return;
    _removePostAtCurrentIndex(postId);
    try {
      await _supabase.from('post_likes').delete().eq('post_id', postId);
    } catch (_) {}
    try {
      await _supabase.from('post_comments').delete().eq('post_id', postId);
    } catch (_) {}
    try {
      await _supabase.from('posts').delete().eq('id', postId);
    } catch (e) {
      debugPrint('ℹ️ 刪除 Supabase posts 略過: $e');
    }
    if (!mounted || _isDisposed) return;
    _shared.showTechBanner('已刪除動態', accentColor: _neonCyan);
  }

  Future<void> _reportPost(Map post) async {
    if (!await _ensureLoggedIn('請先登入或註冊以舉報動態')) return;
    final String postId = (post['id'] ?? '').toString().trim();
    if (postId.isEmpty) return;
    final String targetUid = (post['userId'] ?? '').toString().trim();
    final String targetName = _resolvePostDisplayName(post);
    const reasons = [
      '色情或低俗內容',
      '詐騙、廣告或垃圾訊息',
      '騷擾、仇恨或不當言論',
      '侵權或其他違規內容',
    ];
    String selectedReason = reasons.first;
    final TextEditingController detailController = TextEditingController();
    final bool? submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0E1622),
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
                    const Text(
                      '舉報動態',
                      style: TextStyle(
                        color: _neonCyan,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '請選擇舉報原因並補充說明（提交後將隱藏此條動態）：',
                      style: TextStyle(
                        color: _neonCyan.withValues(alpha: 0.75),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...reasons.map(
                      (r) => RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: r,
                        groupValue: selectedReason,
                        activeColor: _neonCyan,
                        title: Text(
                          r,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13.5),
                        ),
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
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration: InputDecoration(
                        hintText: '補充說明（選填）...',
                        hintStyle: const TextStyle(
                            color: Colors.white38, fontSize: 12),
                        filled: true,
                        fillColor: Colors.black38,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                              color: _neonCyan.withValues(alpha: 0.3)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(sheetContext, false),
                          child: Text(
                            '取消',
                            style: TextStyle(
                                color: _neonCyan.withValues(alpha: 0.7),
                                fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _neonRed,
                          ),
                          onPressed: () => Navigator.pop(sheetContext, true),
                          child: const Text(
                            '確認舉報',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold),
                          ),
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
    if (submitted != true || !mounted || _isDisposed) return;
    _reportedPostIds.add(postId);
    _removePostAtCurrentIndex(postId);
    final bool ok = await _shared.submitPostReportToSupabase(
      postId: postId,
      reason: selectedReason,
      targetType: 'post',
      targetId: targetUid.isNotEmpty ? targetUid : postId,
      targetName: targetName,
      customDetail: detailController.text.trim(),
    );
    if (!mounted || _isDisposed) return;
    _shared.showTechBanner(
      ok ? '已成功舉報動態' : '舉報寫入失敗',
      accentColor: ok ? _neonRed : _neonAmber,
    );
  }

  Future<void> _blockPostAuthor(Map post) async {
    if (!await _ensureLoggedIn('請先登入或註冊以封鎖用戶')) return;
    final String targetUid = (post['userId'] ?? '').toString().trim();
    final String targetName = _resolvePostDisplayName(post);
    if (targetUid.isEmpty && targetName.isEmpty) return;
    final bool ok = await _shared.syncBlockRelationToSupabase(
      targetUid: targetUid.isNotEmpty ? targetUid : targetName,
      targetName: targetName,
      isBlocked: true,
    );
    if (!mounted || _isDisposed) return;
    _removePostsByAuthorUid(targetUid, targetName);
    _shared.showTechBanner(
      ok ? '已成功封鎖$targetName' : '封鎖同步失敗',
      accentColor: ok ? _neonRed : _neonAmber,
    );
  }

  Future<void> _blacklistPostAuthor(Map post) async {
    if (!await _ensureLoggedIn('請先登入或註冊以拉黑用戶')) return;
    final String targetUid = (post['userId'] ?? '').toString().trim();
    final String targetName = _resolvePostDisplayName(post);
    if (targetUid.isEmpty && targetName.isEmpty) return;
    final bool isFriendPost = _shared.localFriendsList.any((f) =>
        f is Map &&
        (f['id'] == targetUid || (f['name'] != null && f['name'] == targetName)));
    if (isFriendPost) {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF0E1622),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonRed.withValues(alpha: 0.5)),
          ),
          title: Text(
            '拉黑好友確認 · $targetName',
            style: const TextStyle(
              color: _neonRed,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: const Text(
            '由於對方還是好友，好友的空格會被佔領直到時間刪除，才會移出好友清單，期間雙方不能互發消息。\n\n確定要拉黑對方嗎？',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _neonRed),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                '確定拉黑',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted || _isDisposed) return;
    }
    final bool ok = await _shared.syncBlacklistRelationToSupabase(
      targetUid: targetUid.isNotEmpty ? targetUid : targetName,
      targetName: targetName,
      isBlacklisted: true,
    );
    if (!mounted || _isDisposed) return;
    _removePostsByAuthorUid(targetUid, targetName);
    _shared.showTechBanner(
      ok ? '已成功拉黑$targetName' : '拉黑同步失敗',
      accentColor: ok ? _neonRed : _neonAmber,
    );
  }

  void _showMoreActionsSheet(Map post) async {
    if (!await _ensureLoggedIn('請先登入或註冊以使用更多操作')) return;
    final bool isOwn = _isOwnPost(post);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0E1622),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.share, color: _neonCyan),
                title: const Text(
                  '轉發',
                  style: TextStyle(color: _neonCyan, fontSize: 14),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _shared.showTechBanner('已複製動態連結', accentColor: _neonCyan);
                },
              ),
              if (isOwn)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: _neonRed),
                  title: const Text(
                    '刪除',
                    style: TextStyle(
                      color: _neonRed,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _deletePostOptimistic(post);
                  },
                )
              else ...[
                ListTile(
                  leading: const Icon(Icons.block, color: _neonAmber),
                  title: const Text(
                    '封鎖',
                    style: TextStyle(
                      color: _neonAmber,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _blockPostAuthor(post);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.person_off_outlined, color: _neonRed),
                  title: const Text(
                    '拉黑',
                    style: TextStyle(
                      color: _neonRed,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _blacklistPostAuthor(post);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.flag_outlined, color: _neonAmber),
                  title: const Text(
                    '舉報',
                    style: TextStyle(
                      color: _neonAmber,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _reportPost(post);
                  },
                ),
              ],
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: Text(
                  '取消',
                  style: TextStyle(
                      color: _neonCyan.withValues(alpha: 0.7), fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _hydrateModerationFiltersFromSupabase(String meUid) async {
    if (!_isLoggedIn || meUid.isEmpty) return;
    try {
      final repRes = await _supabase
          .from('post_reports')
          .select('post_id')
          .eq('reporter_id', meUid);
      for (final r in (repRes as List)) {
        if (r is Map) {
          final String pid = (r['post_id'] ?? '').toString().trim();
          if (pid.isNotEmpty) {
            _reportedPostIds.add(pid);
          }
        }
      }
    } catch (_) {}
    try {
      final relRes = await _supabase
          .from('friend_relations')
          .select('to_user_id, relation_type')
          .eq('from_user_id', meUid)
          .inFilter('relation_type', ['block', 'blacklist']);
      for (final rel in (relRes as List)) {
        if (rel is Map) {
          final String toUid = (rel['to_user_id'] ?? '').toString().trim();
          final String rType = (rel['relation_type'] ?? '').toString().trim();
          if (toUid.isNotEmpty) {
            if (rType == 'block') {
              _shared.blockedUserIds.add(toUid);
            } else if (rType == 'blacklist') {
              _shared.blacklistedUserIds.add(toUid);
            }
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _loadCloudPostsAndInteractionsSafely() async {
    if (_isLoadingCloudPosts || _isDisposed || !mounted) return;
    _isLoadingCloudPosts = true;
    try {
      await _shared.syncCurrentUserFromSession();
      if (_isDisposed || !mounted) return;
      final String meUid = _activeUid;
      final String meName = _activeDisplayName;
      if (_isLoggedIn && meUid.isNotEmpty) {
        _authorProfiles[meUid] = {
          'id': meUid,
          'nickname': meName,
          'avatar_url': _shared.currentUserAvatarUrl,
        };
        await _hydrateModerationFiltersFromSupabase(meUid);
      }
      if (_isLoggedIn && meName.isNotEmpty) {
        _authorProfiles['name:$meName'] = {
          'id': meUid,
          'nickname': meName,
          'avatar_url': _shared.currentUserAvatarUrl,
        };
      }
      final res = await _supabase
          .from('posts')
          .select(
              'id, user_id, username, avatar_url, cover_url, video_url, media_scale, media_dx, media_dy, caption, likes_count, comments_count, is_followed, is_friend, is_in_group, has_ad, has_monthly_card, views_count')
          .order('created_at', ascending: false);
      final List rows = res as List;
      if (!mounted || _isDisposed) return;
      if (rows.isEmpty) {
        setState(() {
          _allPosts.clear();
          _updateCachedDisplayPosts();
          _isLoading = false;
        });
        return;
      }
      unawaited(_fetchAuthorProfiles(rows));
      final Map likedUsersByPost = {};
      final Set<String> myLikedPostIds = {};
      try {
        final lRes = await _supabase
            .from('post_likes')
            .select('post_id, user_id, user_name');
        for (var lRaw in (lRes as List)) {
          if (lRaw is! Map) continue;
          final String pId = (lRaw['post_id'] ?? '').toString().trim();
          if (pId.isEmpty) continue;
          final String lUid = (lRaw['user_id'] ?? '').toString().trim();
          final String uname = (lRaw['user_name'] ?? lUid).toString().trim();
          if (uname.isNotEmpty) {
            final existingList = likedUsersByPost[pId] is List
                ? (likedUsersByPost[pId] as List)
                : [];
            existingList.add(uname);
            likedUsersByPost[pId] = existingList;
          }
          if (_isLoggedIn && meUid.isNotEmpty && lUid == meUid) {
            myLikedPostIds.add(pId);
          }
        }
      } catch (_) {}
      final List mapped = [];
      for (int i = 0; i < rows.length; i++) {
        final Map r = rows[i] as Map;
        final String pid = (r['id'] ?? 'cloud_$i').toString();
        if (_reportedPostIds.contains(pid)) continue;
        final String uid = (r['user_id'] ?? '').toString().trim();
        final String rawUsername = (r['username'] ?? '').toString().trim();
        final bool isMe = _isSameAsActiveUser(uid, rawName: rawUsername);
        final String resolvedUid = isMe && meUid.isNotEmpty ? meUid : uid;
        final String resolvedUsername = isMe && meName.isNotEmpty
            ? meName
            : (rawUsername.isNotEmpty ? rawUsername : '社群用戶');
        final String resolvedAvatar =
            isMe && _shared.currentUserAvatarUrl.isNotEmpty
                ? _shared.currentUserAvatarUrl
                : (r['avatar_url'] ?? '').toString();
        if (resolvedUid.isNotEmpty &&
            (_shared.isUserBlacklisted(resolvedUid) ||
                _shared.isUserBlocked(resolvedUid))) {
          continue;
        }
        final String videoUrl = (r['video_url'] ?? '').toString().trim();
        final String coverUrl = (r['cover_url'] ?? '').toString().trim();
        if (!_isValidNetworkMediaUrl(videoUrl)) continue;
        final List likedUsers = likedUsersByPost[pid] is List
            ? (likedUsersByPost[pid] as List)
            : const [];
        final bool myLiked = myLikedPostIds.contains(pid);
        final bool alreadyRead = _shared.isSquarePostRead(pid);
        mapped.add({
          'id': pid,
          'userId': resolvedUid,
          'username': resolvedUsername,
          'avatarUrl': resolvedAvatar,
          'coverPath': coverUrl,
          'mediaPath': videoUrl,
          'mediaType': 'video',
          'mediaScale': (r['media_scale'] as num?)?.toDouble() ?? 1.0,
          'mediaDx': (r['media_dx'] as num?)?.toDouble() ?? 0.0,
          'mediaDy': (r['media_dy'] as num?)?.toDouble() ?? 0.0,
          'showMask': false,
          'caption':
              (r['caption'] ?? r['title'] ?? r['content'] ?? '').toString(),
          'likesCount': (r['likes_count'] as int?) ?? likedUsers.length,
          'commentsCount': (r['comments_count'] as int?) ?? 0,
          'likedByUsers': likedUsers,
          'commentsList': null,
          'isLiked': myLiked,
          'isFollowed': r['is_followed'] == true,
          'isFriend': r['is_friend'] == true,
          'isInGroup': r['is_in_group'] == true,
          'hasAd': r['has_ad'] == true,
          'hasMonthlyCard': r['has_monthly_card'] == true,
          'views': (r['views_count'] as int?) ?? 0,
          'isRead': alreadyRead,
        });
      }
      if (mounted && !_isDisposed) {
        _disposeFeedVideos();
        setState(() {
          _allPosts
            ..clear()
            ..addAll(mapped);
          _lastPageIndex = 0;
          _isLoading = false;
          _updateCachedDisplayPosts();
        });
        _jumpToLastReadIndexIfNeeded(_cachedDisplayPosts);
      }
    } catch (e) {
      debugPrint('ℹ️ Square 讀取雲端動態略過: $e');
      if (mounted && !_isDisposed) setState(() => _isLoading = false);
    } finally {
      _isLoadingCloudPosts = false;
    }
  }

  Future<void> _openCreatePostPage() async {
    if (!await _ensureLoggedIn('請先登入或註冊以發布動態')) return;
    _isOnSquareTab = false;
    _disposeFeedVideos();
    if (mounted && !_isDisposed) setState(() {});
    final dynamic res = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CreateSquarePostScreen()),
    );
    if (!mounted || _isDisposed) return;
    _isOnSquareTab = true;
    if (res is Map && res['post'] is Map) {
      final Map createdPost = Map.from(res['post'] as Map);
      createdPost['showMask'] = false;
      createdPost['userId'] = _activeUid;
      createdPost['username'] = _activeDisplayName;
      if (_shared.currentUserAvatarUrl.trim().isNotEmpty) {
        createdPost['avatarUrl'] = _shared.currentUserAvatarUrl.trim();
      }
      final bool cloudSaved = res['cloudSaved'] == true;
      final bool videoUploaded = res['videoUploaded'] == true;
      final String vUrl = (createdPost['mediaPath'] ?? '').toString().trim();
      setState(() {
        _tabController.index = 0;
        _selectedHashtag = null;
        if (_isValidNetworkMediaUrl(vUrl)) {
          _allPosts.removeWhere(
              (p) => (p as Map)['id'].toString() == createdPost['id'].toString());
          _allPosts.insert(0, createdPost);
        }
        _lastPageIndex = 0;
        _hasJumpedToLastReadOnEntry = true;
        _updateCachedDisplayPosts();
      });
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
      _shared.showTechBanner(
        cloudSaved
            ? (videoUploaded ? '短片已發布' : '動態已發布')
            : '發布同步失敗',
        accentColor: cloudSaved ? _neonCyan : _neonRed,
      );
      if (cloudSaved) {
        await _loadCloudPostsAndInteractionsSafely();
      }
    } else if (_cachedDisplayPosts.isNotEmpty) {
      unawaited(_syncFeedVideoForIndex(
        _lastPageIndex.clamp(0, _cachedDisplayPosts.length - 1),
        _cachedDisplayPosts,
      ));
    }
  }

  Future<void> _syncLikeToSupabase(Map post, bool liked) async {
    if (!_isLoggedIn) return;
    final String postId = (post['id'] ?? '').toString();
    final String uid = _activeUid;
    final String uname = _activeDisplayName;
    if (postId.isEmpty || uid.isEmpty) return;
    try {
      if (liked) {
        await _supabase.from('post_likes').upsert({
          'post_id': postId,
          'user_id': uid,
          'user_name': uname,
        });
      } else {
        await _supabase
            .from('post_likes')
            .delete()
            .eq('post_id', postId)
            .eq('user_id', uid);
      }
      await _supabase
          .from('posts')
          .update({'likes_count': post['likesCount'] ?? 0}).eq('id', postId);
    } catch (_) {}
  }

  Future<List> _fetchCommentsForPost(String postId) async {
    if (postId.trim().isEmpty) return const [];
    try {
      final cRes = await _supabase
          .from('post_comments')
          .select('user_id, user_name, content, likes_count, dislikes_count')
          .eq('post_id', postId.trim())
          .order('created_at', ascending: true);
      final List loaded = [];
      for (var cRaw in (cRes as List)) {
        if (cRaw is! Map) continue;
        loaded.add({
          'userId': (cRaw['user_id'] ?? '').toString(),
          'name': (cRaw['user_name'] ?? '用戶').toString(),
          'text': (cRaw['content'] ?? '').toString(),
          'likes': (cRaw['likes_count'] as int?) ?? 0,
          'dislikes': (cRaw['dislikes_count'] as int?) ?? 0,
          'action': null,
        });
      }
      return loaded;
    } catch (e) {
      debugPrint('ℹ️ 載入單則貼文留言略過: $e');
      return const [];
    }
  }

  Future<void> _syncCommentToSupabase(Map post, Map commentItem) async {
    if (!_isLoggedIn) return;
    final String postId = (post['id'] ?? '').toString();
    if (postId.isEmpty) return;
    try {
      await _supabase.from('post_comments').insert({
        'post_id': postId,
        'user_id': (commentItem['userId'] ?? _activeUid).toString(),
        'user_name': (commentItem['name'] ?? _activeDisplayName).toString(),
        'content': (commentItem['text'] ?? '').toString(),
        'likes_count': (commentItem['likes'] as int?) ?? 0,
        'dislikes_count': (commentItem['dislikes'] as int?) ?? 0,
      });
      final int currentLen = ((post['commentsList'] as List?) ?? []).length;
      post['commentsCount'] = currentLen;
      await _supabase
          .from('posts')
          .update({'comments_count': currentLen}).eq('id', postId);
    } catch (_) {}
  }

  @override
  void dispose() {
    _isDisposed = true;
    squareRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _shared.removeListener(_onSharedChanged);
    _disposeFeedVideos();
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  String _formatLikesCount(int count) {
    if (count >= 10000) {
      final w = (count / 10000).toStringAsFixed(1);
      return w.endsWith('.0') ? '${w.substring(0, w.length - 2)}W' : '${w}W';
    }
    return count.toString();
  }

  void _updateCachedDisplayPosts() {
    final int currentTab = _tabController.index;
    final filtered = _allPosts.where((item) {
      final p = item as Map;
      if (_isPostHiddenByModeration(p)) return false;
      if (currentTab == 1 && p['isFollowed'] != true) return false;
      if (currentTab == 2 && p['isFriend'] != true) return false;
      if (currentTab == 3 && p['isInGroup'] != true) return false;
      if (_selectedHashtag != null && _selectedHashtag!.isNotEmpty) {
        if (!p['caption'].toString().contains(_selectedHashtag!)) return false;
      }
      if (_searchKeyword.isNotEmpty) {
        final key = _searchKeyword.toLowerCase();
        if (!p['username'].toString().toLowerCase().contains(key) &&
            !p['caption'].toString().toLowerCase().contains(key)) {
          return false;
        }
      }
      return true;
    }).toList();
    filtered.sort((a, b) {
      final ma = a as Map;
      final mb = b as Map;
      int score(Map m) {
        final ad = m['hasAd'] == true;
        final vip = m['hasMonthlyCard'] == true;
        if (ad && vip) return 3;
        if (!ad && vip) return 2;
        return 1;
      }
      final sa = score(ma);
      final sb = score(mb);
      if (sa != sb) return sb.compareTo(sa);
      return ((mb['views'] as int?) ?? 0).compareTo((ma['views'] as int?) ?? 0);
    });
    _cachedDisplayPosts = filtered;
  }

  void _togglePostLikeOptimistic(Map post) async {
    if (!await _ensureLoggedIn('請先登入或註冊以點讚')) return;
    if (_isDisposed || !mounted) return;
    final bool prevLiked = post['isLiked'] == true;
    final int prevCount = (post['likesCount'] as int?) ?? 0;
    final bool nextLiked = !prevLiked;
    final int nextCount =
        nextLiked ? prevCount + 1 : (prevCount > 0 ? prevCount - 1 : 0);
    final List likedUsers = List.from((post['likedByUsers'] as List?) ?? []);
    final String meName = _activeDisplayName;
    if (nextLiked) {
      if (!likedUsers.contains(meName)) likedUsers.add(meName);
    } else {
      likedUsers.remove(meName);
    }
    setState(() {
      post['isLiked'] = nextLiked;
      post['likesCount'] = nextCount;
      post['likedByUsers'] = likedUsers;
    });
    _syncLikeToSupabase(post, nextLiked);
  }

  void _togglePostFollowOptimistic(Map post) async {
    if (!await _ensureLoggedIn('請先登入或註冊以關注用戶')) return;
    if (_isDisposed || !mounted) return;
    final bool nextFollowed = !(post['isFollowed'] == true);
    final String targetUid = (post['userId'] ?? '').toString().trim();
    final String targetName = _resolvePostDisplayName(post);
    final String avatarUrl = _resolvePostAvatarUrl(post);
    setState(() => post['isFollowed'] = nextFollowed);
    if (targetUid.isNotEmpty) {
      await _shared.syncFollowRelationToSupabase(
        targetUid: targetUid,
        targetName: targetName,
        isFollowed: nextFollowed,
        avatarUrl: avatarUrl,
      );
    }
    if (!mounted || _isDisposed) return;
    _shared.showTechBanner(
      nextFollowed ? '已關注 $targetName' : '已取消關注',
      accentColor: _neonCyan,
    );
  }

  Future<void> _sendGiftOptimistic(
    BuildContext context,
    String authorName,
    String giftName,
    int currentSelfCount,
  ) async {
    if (!await _ensureLoggedIn('請先登入或註冊以送禮')) return;
    if (_isDisposed || !mounted) return;
    final bool ok = _shared.consumeSelfCardForGift(giftName, quantity: 1);
    if (!ok) {
      _shared.showTechBanner('自充庫存不足', accentColor: _neonRed);
      return;
    }
    await _shared.syncGiftCountsToSupabase();
    if (!mounted || _isDisposed) return;
    setState(() {});
    Navigator.pop(context);
    _shared.showTechBanner('已贈送1張$giftName', accentColor: _neonCyan);
  }

  void _markAsReadOnScrollDown(String id) {
    if (id.trim().isEmpty) return;
    _shared.markSquarePostRead(id);
    for (var post in _allPosts) {
      final m = post as Map;
      if (m['id'].toString() == id) {
        m['isRead'] = true;
        break;
      }
    }
  }

  Widget _buildGiftCardThumbnail(String imagePath, String emoji) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.black38,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _neonCyan.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        imagePath,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) =>
            Center(child: Text(emoji, style: const TextStyle(fontSize: 22))),
      ),
    );
  }

  Widget _buildVideoAuthorAvatarButton(Map post) {
    final String displayName = _resolvePostDisplayName(post);
    final String avatarUrl = _resolvePostAvatarUrl(post);
    final String initialChar =
        displayName.isNotEmpty ? displayName.substring(0, 1) : 'U';
    return RepaintBoundary(
      child: GestureDetector(
        onTap: () async {
          if (!await _ensureLoggedIn('請先登入或註冊以查看個人主頁')) return;
          if (_isDisposed || !mounted) return;
          _isOnSquareTab = false;
          _muteAndPauseAllVideos();
          setState(() {});
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  OtherUserProfileDetailScreen(userName: displayName),
            ),
          ).then((_) {
            if (_isDisposed || !mounted) return;
            _isOnSquareTab = true;
            _resumeActiveVideoIfAllowed();
            setState(() {});
          });
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF152232),
                border: Border.all(color: _neonCyan, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: _isValidNetworkMediaUrl(avatarUrl)
                  ? CachedNetworkImage(
                      imageUrl: avatarUrl,
                      fit: BoxFit.cover,
                      memCacheWidth: 120,
                      memCacheHeight: 120,
                      fadeInDuration: Duration.zero,
                      fadeOutDuration: Duration.zero,
                      placeholder: (context, url) => Center(
                        child: Text(
                          initialChar,
                          style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 14,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                      errorWidget: (context, url, error) => Center(
                        child: Text(
                          initialChar,
                          style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 14,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    )
                  : Center(
                      child: Text(
                        initialChar,
                        style: const TextStyle(
                            color: _neonCyan,
                            fontSize: 14,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
            ),
            const SizedBox(height: 2.5),
            const Text(
              '主頁',
              style: TextStyle(
                color: _neonCyan,
                fontSize: 9,
                fontWeight: FontWeight.w500,
                shadows: [Shadow(color: Colors.black, blurRadius: 4)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostMediaLayer({
    required Map post,
    VideoPlayerController? videoController,
  }) {
    final String mediaPath = (post['mediaPath'] ?? '').toString().trim();
    final double scale =
        ((post['mediaScale'] as num?)?.toDouble() ?? 1.0).clamp(0.8, 2.0);
    final double dx = ((post['mediaDx'] as num?)?.toDouble() ?? 0.0);
    final double dy = ((post['mediaDy'] as num?)?.toDouble() ?? 0.0);
    final bool videoReady = videoController != null &&
        videoController.value.isInitialized &&
        !videoController.value.hasError;
    final bool isVideoPaused =
        videoReady && (!videoController.value.isPlaying || _isManuallyPaused);
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: Colors.black),
          if (videoReady)
            Transform.translate(
              offset: Offset(dx, dy),
              child: Transform.scale(
                scale: scale,
                child: SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: videoController.value.size.width > 0
                          ? videoController.value.size.width
                          : 16,
                      height: videoController.value.size.height > 0
                          ? videoController.value.size.height
                          : 9,
                      child: VideoPlayer(videoController),
                    ),
                  ),
                ),
              ),
            )
          else if (_isValidNetworkMediaUrl(mediaPath))
            const Center(
              child: CircularProgressIndicator(color: _neonCyan),
            )
          else
            Center(
              child: Icon(
                Icons.videocam_off_outlined,
                color: _neonCyan.withValues(alpha: 0.22),
                size: 80,
              ),
            ),
          if (isVideoPaused)
            Center(
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.6),
                    border: Border.all(color: _neonCyan, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: _neonCyan,
                    size: 42,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentPosts = _cachedDisplayPosts;
    final tabTitles = ['熱門', '關注', '好友', '群友'];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isDisposed || _isLoadingCloudPosts) return;
      if (currentPosts.isNotEmpty) {
        unawaited(_syncFeedVideoForIndex(_lastPageIndex, currentPosts));
      }
    });
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: _neonCyan),
                )
              : (currentPosts.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.movie_filter_outlined,
                              color: Colors.white24, size: 64),
                          const SizedBox(height: 12),
                          const Text(
                            '廣場目前尚無短片動態，點右上角 ＋ 發布第一條吧！',
                            style: TextStyle(color: _neonCyan, fontSize: 13),
                          ),
                          const SizedBox(height: 10),
                          if (_selectedHashtag != null)
                            TextButton(
                              onPressed: () => setState(() {
                                _selectedHashtag = null;
                                _updateCachedDisplayPosts();
                              }),
                              child: const Text(
                                '清除話題篩選',
                                style: TextStyle(
                                  color: _neonCyan,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                    )
                  : PageView.builder(
                      controller: _pageController,
                      scrollDirection: Axis.vertical,
                      itemCount: currentPosts.length,
                      onPageChanged: (index) {
                        if (_isDisposed || !mounted) return;
                        if (index > _lastPageIndex &&
                            _lastPageIndex < currentPosts.length) {
                          final prevItem = currentPosts[_lastPageIndex] as Map;
                          _markAsReadOnScrollDown(prevItem['id'].toString());
                        }
                        _lastPageIndex = index;
                        unawaited(_syncFeedVideoForIndex(index, currentPosts));
                        setState(() {});
                      },
                      itemBuilder: (context, index) {
                        final post = currentPosts[index] as Map;
                        final String displayName = _resolvePostDisplayName(post);
                        final int likesNum = (post['likesCount'] as int?) ?? 0;
                        final int commentBadgeCount = post['commentsList'] is List
                            ? (post['commentsList'] as List).length
                            : ((post['commentsCount'] as int?) ?? 0);
                        final VideoPlayerController? ctrl =
                            (index == _activeFeedVideoIndex)
                                ? _feedVideoControllers[index]
                                : null;
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            _buildPostMediaLayer(
                                post: post, videoController: ctrl),
                            Positioned.fill(
                              right: 90,
                              top: 80,
                              bottom: 80,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _togglePlayPause,
                                child: Container(color: Colors.transparent),
                              ),
                            ),
                            Positioned(
                              left: 16,
                              bottom: _bottomSafeOffset,
                              right: 88,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    onTap: () async {
                                      if (!await _ensureLoggedIn(
                                          '請先登入或註冊以查看個人主頁')) {
                                        return;
                                      }
                                      if (_isDisposed || !mounted) return;
                                      _isOnSquareTab = false;
                                      _muteAndPauseAllVideos();
                                      setState(() {});
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              OtherUserProfileDetailScreen(
                                                  userName: displayName),
                                        ),
                                      ).then((_) {
                                        if (_isDisposed || !mounted) return;
                                        _isOnSquareTab = true;
                                        _resumeActiveVideoIfAllowed();
                                        setState(() {});
                                      });
                                    },
                                    child: Row(
                                      children: [
                                        Text(
                                          '@$displayName',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.5,
                                            shadows: [
                                              Shadow(
                                                  color: Colors.black,
                                                  blurRadius: 6)
                                            ],
                                          ),
                                        ),
                                        if (post['hasMonthlyCard'] == true) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: _neonCyan
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                  color: _neonCyan
                                                      .withValues(alpha: 0.55)),
                                            ),
                                            child: const Text(
                                              '月卡會員',
                                              style: TextStyle(
                                                  color: _neonCyan,
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                        ],
                                        if (post['isRead'] == true) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.grey
                                                  .withValues(alpha: 0.2),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: const Text('已讀',
                                                style: TextStyle(
                                                    color: _neonCyan,
                                                    fontSize: 9)),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _buildCaptionWithHashtags(
                                      post['caption'].toString()),
                                ],
                              ),
                            ),
                            Positioned(
                              right: 12,
                              bottom: _bottomSafeOffset,
                              child: RepaintBoundary(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildSideActionButton(
                                      icon: Icons.card_giftcard,
                                      label: '送禮',
                                      color: _neonCyan,
                                      onTap: () async {
                                        if (!await _ensureLoggedIn(
                                            '請先登入或註冊以送禮')) {
                                          return;
                                        }
                                        if (_isDisposed || !mounted) return;
                                        _showGiftSelectionDialog(
                                            context, displayName);
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    _buildSideActionButton(
                                      icon: post['isLiked'] == true
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      label: _formatLikesCount(likesNum),
                                      color: post['isLiked'] == true
                                          ? _neonRed
                                          : _neonCyan,
                                      onTap: () =>
                                          _togglePostLikeOptimistic(post),
                                    ),
                                    const SizedBox(height: 12),
                                    _buildSideActionButton(
                                      icon: Icons.comment,
                                      label: commentBadgeCount.toString(),
                                      color: _neonCyan,
                                      onTap: () async {
                                        if (!await _ensureLoggedIn(
                                            '請先登入或註冊以發表評論')) {
                                          return;
                                        }
                                        if (_isDisposed || !mounted) return;
                                        _showCommentBottomSheet(context, post);
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    _buildVideoAuthorAvatarButton(post),
                                    const SizedBox(height: 12),
                                    _buildSideActionButton(
                                      icon: post['isFollowed'] == true
                                          ? Icons.star
                                          : Icons.star_border,
                                      label: post['isFollowed'] == true
                                          ? '已關注'
                                          : '關注',
                                      color: _neonCyan,
                                      onTap: () =>
                                          _togglePostFollowOptimistic(post),
                                    ),
                                    const SizedBox(height: 12),
                                    _buildSideActionButton(
                                      icon: Icons.more_horiz,
                                      label: '更多',
                                      color: _neonCyan,
                                      onTap: () => _showMoreActionsSheet(post),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    )),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.75),
                    Colors.black.withValues(alpha: 0.2),
                    Colors.transparent,
                  ],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (Navigator.canPop(context))
                        IconButton(
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(),
                          icon: const Icon(Icons.arrow_back_ios_new,
                              color: _neonCyan, size: 18),
                          onPressed: () {
                            _isOnSquareTab = false;
                            _muteAndPauseAllVideos();
                            Navigator.pop(context);
                          },
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          '廣場',
                          style: TextStyle(
                            color: _neonCyan.withValues(alpha: 0.05),
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(tabTitles.length, (i) {
                          final bool selected = _tabController.index == i;
                          return Padding(
                            padding: EdgeInsets.only(
                                right: i < tabTitles.length - 1 ? 12 : 0),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                if (i != 0 && !_isLoggedIn) {
                                  _ensureLoggedIn('請先登入或註冊以查看關注、好友或群友動態');
                                  return;
                                }
                                _tabController.animateTo(i);
                              },
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    tabTitles[i],
                                    style: TextStyle(
                                      color: selected
                                          ? _neonCyan
                                          : _neonCyan.withValues(alpha: 0.55),
                                      fontSize: 13,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      shadows: const [
                                        Shadow(
                                            color: Colors.black,
                                            blurRadius: 4,
                                            offset: Offset(0, 1))
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    width: selected ? 18 : 0,
                                    height: 2,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? _neonCyan
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(1),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                      const Spacer(),
                      IconButton(
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.add_box_outlined,
                            color: _neonCyan, size: 21),
                        onPressed: _openCreatePostPage,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_selectedHashtag != null)
            Positioned(
              top: 85,
              left: 16,
              right: 16,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A2230).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _neonCyan.withValues(alpha: 0.6)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '正在篩選話題: $_selectedHashtag',
                      style: const TextStyle(
                          color: _neonCyan,
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                    ),
                    GestureDetector(
                      onTap: () => setState(() {
                        _selectedHashtag = null;
                        _updateCachedDisplayPosts();
                      }),
                      child: const Text(
                        '清除篩選 ✕',
                        style: TextStyle(
                            color: _neonCyan,
                            fontSize: 11,
                            decoration: TextDecoration.underline),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_isOnSquareTab && _shared.isSquareActive)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 72,
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (_) {
                  if (_isDisposed || !mounted) return;
                  _isOnSquareTab = false;
                  _muteAndPauseAllVideos();
                  setState(() {});
                },
                child: const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCaptionWithHashtags(String caption) {
    if (caption.trim().isEmpty) return const SizedBox.shrink();
    final words = caption.split(' ');
    final List spans = [];
    for (var word in words) {
      if (word.startsWith('#')) {
        spans.add(
          WidgetSpan(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedHashtag = word;
                  _updateCachedDisplayPosts();
                });
                _shared.showTechBanner('已過濾話題: $word', accentColor: _neonCyan);
              },
              child: Text(
                '$word ',
                style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 13,
                    fontWeight: FontWeight.bold),
              ),
            ),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: '$word ',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w400,
                shadows: [Shadow(color: Colors.black, blurRadius: 4)]),
          ),
        );
      }
    }
    return RichText(
      text: TextSpan(children: spans.cast<InlineSpan>()),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildSideActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(7.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black.withValues(alpha: 0.45),
              border: Border.all(color: _neonCyan.withValues(alpha: 0.3)),
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          const SizedBox(height: 2.5),
          Text(
            label,
            style: const TextStyle(
              color: _neonCyan,
              fontSize: 9,
              fontWeight: FontWeight.w500,
              shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            ),
          ),
        ],
      ),
    );
  }

  void _showGiftSelectionDialog(BuildContext context, String authorName) {
    final availableGifts = [];
    for (var item in _shared.giftAssets) {
      final m = item as Map;
      final int selfCount = (m['self'] as int?) ?? 0;
      if (selfCount > 0) {
        availableGifts.add({
          'name': m['title'].toString(),
          'image': m['image'].toString(),
          'emoji': m['emoji'].toString(),
          'selfCount': selfCount,
        });
      }
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0E1622),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '向 @$authorName 尊榮送禮（自充可用）',
                style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 16,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              availableGifts.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          '您的倉庫中目前沒有可贈送的自充禮物卡！',
                          style: TextStyle(
                              color: _neonCyan.withValues(alpha: 0.7),
                              fontSize: 12),
                        ),
                      ),
                    )
                  : ConstrainedBox(
                      constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.36),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: availableGifts.length,
                        separatorBuilder: (context, index) => Divider(
                            color: _neonCyan.withValues(alpha: 0.15),
                            height: 1),
                        itemBuilder: (context, index) {
                          final gift = availableGifts[index] as Map;
                          final String giftName = gift['name'].toString();
                          final String giftImage = gift['image'].toString();
                          final String giftEmoji = gift['emoji'].toString();
                          final int giftCount =
                              (gift['selfCount'] as int?) ?? 0;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                vertical: 4, horizontal: 4),
                            leading:
                                _buildGiftCardThumbnail(giftImage, giftEmoji),
                            title: Text(
                              giftName,
                              style: const TextStyle(
                                  color: _neonCyan,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              '自充剩餘可用數量: $giftCount',
                              style: TextStyle(
                                  color: _neonCyan.withValues(alpha: 0.7),
                                  fontSize: 11),
                            ),
                            trailing: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0A2535),
                                side: const BorderSide(color: _neonCyan),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18)),
                              ),
                              onPressed: () => _sendGiftOptimistic(
                                  sheetContext, authorName, giftName, giftCount),
                              child: const Text(
                                '贈送',
                                style: TextStyle(
                                    color: _neonCyan,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text('關閉',
                      style: TextStyle(
                          color: _neonCyan.withValues(alpha: 0.7),
                          fontSize: 12)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCommentBottomSheet(BuildContext context, Map post) {
    final TextEditingController commentController = TextEditingController();
    final String postId = (post['id'] ?? '').toString().trim();
    final List likedUsers = (post['likedByUsers'] as List?) ?? [];
    final bool needsInitialLoad = post['commentsList'] is! List;
    final List commentsList =
        post['commentsList'] is List ? (post['commentsList'] as List) : [];
    bool isLoadingComments = needsInitialLoad;
    bool hasStartedFetch = false;
    bool disposed = false;

    void safeDispose() {
      if (!disposed) {
        disposed = true;
        commentController.dispose();
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0E1622),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) {
          if (needsInitialLoad && !hasStartedFetch) {
            hasStartedFetch = true;
            _fetchCommentsForPost(postId).then((loaded) {
              post['commentsList'] = List.from(loaded);
              post['commentsCount'] = loaded.length;
              if (disposed || !context.mounted) return;
              setModalState(() {
                isLoadingComments = false;
              });
              if (!_isDisposed && mounted) {
                setState(() {});
              }
            });
          }
          final List activeComments = post['commentsList'] is List
              ? (post['commentsList'] as List)
              : commentsList;
          final List sortedComments = List.from(activeComments);
          sortedComments.sort((a, b) => (((b as Map)['likes'] as int?) ?? 0)
              .compareTo(((a as Map)['likes'] as int?) ?? 0));
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            child: SizedBox(
              height: 400,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '全部評論 (${activeComments.length})',
                        style: const TextStyle(
                            color: _neonCyan,
                            fontSize: 14,
                            fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close,
                            color: _neonCyan, size: 18),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                  if (likedUsers.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      '已點讚用戶：${likedUsers.join('、')}',
                      style: const TextStyle(color: _neonCyan, fontSize: 10.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  Divider(color: _neonCyan.withValues(alpha: 0.2)),
                  Expanded(
                    child: isLoadingComments
                        ? const Center(
                            child: CircularProgressIndicator(color: _neonCyan),
                          )
                        : (sortedComments.isEmpty
                            ? Center(
                                child: Text(
                                  '暫無留言，快來搶頭香吧！',
                                  style: TextStyle(
                                      color: _neonCyan.withValues(alpha: 0.6),
                                      fontSize: 12),
                                ),
                              )
                            : ListView.builder(
                                itemCount: sortedComments.length,
                                itemBuilder: (context, index) {
                                  final comment = sortedComments[index] as Map;
                                  return Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const CircleAvatar(
                                          radius: 14,
                                          backgroundColor: Color(0xFF152232),
                                          child: Icon(Icons.person,
                                              size: 16, color: _neonCyan),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                comment['name'].toString(),
                                                style: TextStyle(
                                                    color: _neonCyan
                                                        .withValues(alpha: 0.85),
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                comment['text'].toString(),
                                                style: const TextStyle(
                                                    color: _neonCyan,
                                                    fontSize: 12),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            GestureDetector(
                                              onTap: () {
                                                setModalState(() {
                                                  if (comment['action'] ==
                                                      'like') {
                                                    comment['likes'] =
                                                        ((comment['likes']
                                                                    as int?) ??
                                                                1) -
                                                            1;
                                                    comment['action'] = null;
                                                  } else {
                                                    if (comment['action'] ==
                                                        'dislike') {
                                                      comment['dislikes'] =
                                                          ((comment['dislikes']
                                                                      as int?) ??
                                                                  1) -
                                                              1;
                                                    }
                                                    comment['likes'] =
                                                        ((comment['likes']
                                                                    as int?) ??
                                                                0) +
                                                            1;
                                                    comment['action'] = 'like';
                                                  }
                                                });
                                              },
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    comment['action'] == 'like'
                                                        ? Icons.thumb_up
                                                        : Icons
                                                            .thumb_up_outlined,
                                                    size: 14,
                                                    color: _neonCyan,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '${comment['likes'] ?? 0}',
                                                    style: const TextStyle(
                                                        color: _neonCyan,
                                                        fontSize: 11),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            GestureDetector(
                                              onTap: () {
                                                setModalState(() {
                                                  if (comment['action'] ==
                                                      'dislike') {
                                                    comment['dislikes'] =
                                                        ((comment['dislikes']
                                                                    as int?) ??
                                                                1) -
                                                            1;
                                                    comment['action'] = null;
                                                  } else {
                                                    if (comment['action'] ==
                                                        'like') {
                                                      comment['likes'] =
                                                          ((comment['likes']
                                                                      as int?) ??
                                                                  1) -
                                                              1;
                                                    }
                                                    comment['dislikes'] =
                                                        ((comment['dislikes']
                                                                    as int?) ??
                                                                0) +
                                                            1;
                                                    comment['action'] =
                                                        'dislike';
                                                  }
                                                });
                                              },
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    comment['action'] ==
                                                            'dislike'
                                                        ? Icons.thumb_down
                                                        : Icons
                                                            .thumb_down_outlined,
                                                    size: 14,
                                                    color: _neonCyan,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '${comment['dislikes'] ?? 0}',
                                                    style: const TextStyle(
                                                        color: _neonCyan,
                                                        fontSize: 11),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              )),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: commentController,
                          style:
                              const TextStyle(color: _neonCyan, fontSize: 12),
                          decoration: InputDecoration(
                            hintText: '說點什麼吧...',
                            hintStyle: TextStyle(
                                color: _neonCyan.withValues(alpha: 0.45)),
                            filled: true,
                            fillColor: Colors.black54,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            border: const OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.all(Radius.circular(8)),
                                borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0A2535),
                          side: const BorderSide(color: _neonCyan),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                        ),
                        onPressed: () {
                          final text = commentController.text.trim();
                          if (text.isEmpty) return;
                          final Map newComment = {
                            'userId': _activeUid,
                            'name': _activeDisplayName,
                            'text': text,
                            'likes': 0,
                            'dislikes': 0,
                            'action': null,
                          };
                          final List targetList = post['commentsList'] is List
                              ? (post['commentsList'] as List)
                              : [];
                          targetList.add(newComment);
                          post['commentsList'] = targetList;
                          post['commentsCount'] = targetList.length;
                          setModalState(() {});
                          if (!_isDisposed && mounted) {
                            setState(() {});
                          }
                          _syncCommentToSupabase(post, newComment);
                          commentController.clear();
                        },
                        child: const Text(
                          '發布',
                          style: TextStyle(
                              color: _neonCyan,
                              fontSize: 12,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(safeDispose);
  }
}