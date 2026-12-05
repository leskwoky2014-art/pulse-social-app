import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';
import 'auth_screen.dart';
import 'chat_detail_screen.dart';
import 'group_detail_screen.dart';
import 'other_user_profile_screen.dart';
import 'ranking_screen.dart';

class FriendsListScreen extends StatefulWidget {
  const FriendsListScreen({super.key});
  @override
  State<FriendsListScreen> createState() => _FriendsListScreenState();
}

class _FriendsListScreenState extends State<FriendsListScreen>
    with WidgetsBindingObserver {
  static const Color _neonBlue = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const int _friendTermDays = 30;
  static const int _visibleLimitBeforeCollapse = 5;
  static const int _autoRefundHours = 48;
  static const int _freeFollowingLimit = 30;
  static const int _vipFollowingLimit = 100;
  static const int _freeFriendSlots = 5;
  static const int _maxFriendSlots = 10;

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  String get _currentUserId => _shared.resolveActiveUserIdentity().trim();
  bool get _isLoggedIn => _shared.isAuthenticated && _currentUserId.isNotEmpty;

  bool _isLoadingRelations = false;
  bool _pendingReloadAfterLock = false;
  bool _isUnlockingSlot = false;
  bool _isDisposed = false;
  bool _isSearching = false;
  String _searchKeyword = '';
  int _selectedCategoryIndex = 2;
  String _lastTrackedUid = '';
  late String _applicationThresholdGift;

  final Map _profilesByUid = {};
  final Map<String, DateTime> _friendExpiresAtByUid = {};
  final Map _sectionCollapsedExtra = {
    'group': true,
    'following': true,
    'follower': true,
    'deleted': true,
    'exited_group': true,
  };
  final Map<int, GlobalKey> _categoryKeys = {
    for (int i = 0; i < 8; i++) i: GlobalKey(),
  };

  static const List<String> _giftOptions = [
    '無需求',
    '搭子月卡',
    '廣告卡',
    '奶茶卡',
    '外賣卡',
    '名錶卡',
    '超跑卡',
    '手袋卡',
  ];

  List _friendsList = [];
  List _appliedList = [];
  List _receivedList = [];
  List _followingList = [];
  List _followersList = [];
  List _joinedGroupsList = [];
  List _deletedList = [];
  List _exitedGroupsList = [];

  List<bool> get _paidSlotsUnlocked => _shared.paidFriendSlotsUnlocked;

  int get _currentFollowingLimit =>
      _shared.isMonthlyCardActive ? _vipFollowingLimit : _freeFollowingLimit;

  int get _currentFriendCapacity {
    final int paidCount = _paidSlotsUnlocked.where((u) => u == true).length;
    return (_freeFriendSlots + paidCount).clamp(_freeFriendSlots, _maxFriendSlots);
  }

  void _clearGuestFriendsState() {
    _friendsList = [];
    _appliedList = [];
    _receivedList = [];
    _followingList = [];
    _followersList = [];
    _joinedGroupsList = [];
    _deletedList = [];
    _exitedGroupsList = [];
    _profilesByUid.clear();
    _friendExpiresAtByUid.clear();
  }

  Future<bool> _ensureLoggedIn(String message) async {
    if (_isLoggedIn) return true;
    return _shared.requireLoginForAction(
      context,
      authPage: const AuthScreen(),
      message: message,
      onAuthorized: () {
        if (!_isDisposed && mounted) {
          _lastTrackedUid = _currentUserId;
          _seedFromLocalCache();
          _loadRelationsFromSupabase(force: true);
          _loadGroupsFromSupabase();
        }
      },
    );
  }

  void _notifyTech(String message, {Color accentColor = _neonBlue}) {
    if (_isDisposed || !mounted) return;
    _shared.showTechBanner(
      message,
      holdDuration: const Duration(seconds: 2),
      accentColor: accentColor,
    );
  }

  bool _isGroupHiddenByBlock(Map grp) {
    final String gid = (grp['id'] ?? '').toString().trim();
    final String gName =
        (grp['name'] ?? grp['group_name'] ?? '').toString().trim();
    return (gid.isNotEmpty && _shared.isGroupBlocked(gid)) ||
        (gName.isNotEmpty && _shared.isGroupBlocked(gName));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _shared.addListener(_onSharedStateUpdated);
    _lastTrackedUid = _currentUserId;
    _applicationThresholdGift = _shared.favoriteGift;
    if (_isLoggedIn &&
        _shared.isMonthlyCardActive &&
        !_paidSlotsUnlocked.contains(true)) {
      _paidSlotsUnlocked[0] = true;
    }
    if (_isLoggedIn) {
      _seedFromLocalCache();
      _loadRelationsFromSupabase(force: true);
      _loadGroupsFromSupabase();
    } else {
      _clearGuestFriendsState();
    }
  }

  void _onSharedStateUpdated() {
    if (_isDisposed || !mounted) return;
    _applicationThresholdGift = _shared.favoriteGift;
    final String nowUid = _currentUserId;
    if (!_isLoggedIn || nowUid.isEmpty) {
      _lastTrackedUid = '';
      _clearGuestFriendsState();
      setState(() {});
      return;
    }
    if (nowUid != _lastTrackedUid) {
      _lastTrackedUid = nowUid;
      _clearGuestFriendsState();
      _seedFromLocalCache();
      _loadRelationsFromSupabase(force: true);
      _loadGroupsFromSupabase();
      setState(() {});
      return;
    }
    _seedFromLocalCache();
    _joinedGroupsList.removeWhere((g) => g is Map && _isGroupHiddenByBlock(g));
    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isDisposed && mounted) {
      _applicationThresholdGift = _shared.favoriteGift;
      if (_isLoggedIn) {
        _seedFromLocalCache();
      } else {
        _clearGuestFriendsState();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed || !mounted || state != AppLifecycleState.resumed) return;
    _applicationThresholdGift = _shared.favoriteGift;
    if (!_isLoggedIn) {
      _clearGuestFriendsState();
      setState(() {});
      return;
    }
    _seedFromLocalCache();
    _loadRelationsFromSupabase(force: true);
    _loadGroupsFromSupabase();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _shared.removeListener(_onSharedStateUpdated);
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  DateTime _parseCreatedAt(dynamic rawVal) {
    if (rawVal is DateTime) return rawVal;
    if (rawVal != null) {
      final parsed = DateTime.tryParse(rawVal.toString());
      if (parsed != null) return parsed;
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  void _sortPeopleListFixed(List targetList) {
    targetList.sort((a, b) {
      if (a is! Map || b is! Map) return 0;
      final DateTime dtA = _parseCreatedAt(a['createdAt'] ?? a['created_at']);
      final DateTime dtB = _parseCreatedAt(b['createdAt'] ?? b['created_at']);
      final int timeCmp = dtB.compareTo(dtA);
      if (timeCmp != 0) return timeCmp;
      return (a['id'] ?? '').toString().compareTo((b['id'] ?? '').toString());
    });
  }

  DateTime _resolveFriendExpiryDate(Map row) {
    final String uid = (row['id'] ?? '').toString().trim();
    if (uid.isNotEmpty) {
      final cached =
          _shared.friendExpiresAtByUid[uid] ?? _friendExpiresAtByUid[uid];
      if (cached != null) return cached;
    }
    final rawExpiry = row['expires_at'] ?? row['friend_expires_at'];
    if (rawExpiry != null) {
      final parsedExp = DateTime.tryParse(rawExpiry.toString());
      if (parsedExp != null) return parsedExp;
    }
    return _parseCreatedAt(row['updated_at'] ?? row['created_at'])
        .add(const Duration(days: _friendTermDays));
  }

  int _remainingFriendDays(Map friend) {
    final int hoursLeft =
        _resolveFriendExpiryDate(friend).difference(DateTime.now()).inHours;
    return hoursLeft <= 0 ? 0 : (hoursLeft / 24).ceil();
  }

  String _friendHoverTooltipText(Map friend, String displayName) {
    final int daysLeft = _remainingFriendDays(friend);
    return daysLeft <= 0
        ? '$displayName：好友效期已到期（30天自動刪除）'
        : '$displayName：好友效期剩餘 $daysLeft 天（30天制）';
  }

  Future<void> _renewFriendWithMonthlyCard(Map friend, String displayName) async {
    if (!await _ensureLoggedIn('請先登入或註冊以續約好友效期')) return;
    final String uid = (friend['id'] ?? '').toString().trim();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF151C2B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _neonYellow.withValues(alpha: 0.5)),
        ),
        title: const Text('好友效期續約 +30 天',
            style: TextStyle(
                color: _neonYellow, fontSize: 16, fontWeight: _thinWeight)),
        content: Text(
          '與「$displayName」的好友效期即將到期，是否消耗 1 張搭子月卡，為這段好友關係續約 +30 天？',
          style: const TextStyle(
              color: Colors.white70,
              fontSize: 12.5,
              height: 1.5,
              fontWeight: _thinWeight),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('稍後再說',
                style:
                    TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF282810),
              side: const BorderSide(color: _neonYellow),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('立即續約 +30天',
                style:
                    TextStyle(color: _neonYellow, fontWeight: _thinWeight)),
          ),
        ],
      ),
    );
    if (confirmed != true || _isDisposed || !mounted) return;
    if (!_shared.consumeCardForSelfUse('搭子月卡', quantity: 1)) {
      _notifyTech('月卡庫存不足', accentColor: _neonYellow);
      return;
    }
    final DateTime currentExpiry = _resolveFriendExpiryDate(friend);
    final DateTime base =
        currentExpiry.isAfter(DateTime.now()) ? currentExpiry : DateTime.now();
    final DateTime nextExpiry = base.add(const Duration(days: _friendTermDays));
    if (uid.isNotEmpty) {
      _friendExpiresAtByUid[uid] = nextExpiry;
      _shared.friendExpiresAtByUid[uid] = nextExpiry;
    }
    friend['expires_at'] = nextExpiry.toIso8601String();
    await _shared.syncGiftCountsToSupabase();
    if (uid.isNotEmpty) {
      await _shared.syncFriendRenewalToSupabase(
        peerUid: uid,
        nextExpiry: nextExpiry,
      );
    }
    if (!_isDisposed && mounted) {
      setState(() {});
      _notifyTech('已續約 +30 天', accentColor: _neonBlue);
    }
  }

  String _resolveDisplayNameForUid(String uid, {String fallbackName = ''}) {
    final String cleanUid = uid.trim();
    if (cleanUid.isNotEmpty && _profilesByUid[cleanUid] is Map) {
      final String nick =
          ((_profilesByUid[cleanUid] as Map)['nickname'] ?? '').toString().trim();
      if (nick.isNotEmpty) return nick;
    }
    return fallbackName.trim().isNotEmpty ? fallbackName.trim() : cleanUid;
  }

  String _extractAvatarUrlFromMap(Map? source) {
    if (source == null) return '';
    final String fromShared = _shared.resolveUserAvatarUrl(source).trim();
    if (fromShared.isNotEmpty) return fromShared;
    for (final key in [
      'avatar_url',
      'avatarUrl',
      'photo_url',
      'photoUrl',
      'user_avatar',
      'avatar',
      'image_url',
    ]) {
      final String val = (source[key] ?? '').toString().trim();
      if (val.isNotEmpty) return val;
    }
    return '';
  }

  String _resolvePersonAvatarUrl(Map person) {
    final String uid = (person['id'] ?? '').toString().trim();
    if (uid.isNotEmpty && _profilesByUid[uid] is Map) {
      final String fromProfile =
          _extractAvatarUrlFromMap(_profilesByUid[uid] as Map);
      if (fromProfile.isNotEmpty) return fromProfile;
    }
    return _extractAvatarUrlFromMap(person);
  }

  List _mergePeopleLists(List primary, List secondary,
      {bool resolveAvatar = false}) {
    final Map<String, Map> byUid = {};
    for (final list in [primary, secondary]) {
      for (final raw in list) {
        if (raw is! Map) continue;
        final String uid = (raw['id'] ?? '').toString().trim();
        if (uid.isEmpty || uid.startsWith('grp_') || byUid.containsKey(uid)) {
          continue;
        }
        final copy = Map.from(raw);
        copy['name'] = _resolveDisplayNameForUid(uid,
            fallbackName: (copy['name'] ?? '').toString());
        if (resolveAvatar) {
          final String av = _resolvePersonAvatarUrl(copy);
          if (av.isNotEmpty) copy['avatar_url'] = av;
        }
        byUid[uid] = copy;
      }
    }
    final List merged = byUid.values.toList();
    _sortPeopleListFixed(merged);
    return merged;
  }

  void _seedFromLocalCache() {
    if (!_isLoggedIn) {
      _clearGuestFriendsState();
      return;
    }
    final Map<String, Map> exitedMap = {};
    for (final list in [_shared.localExitedGroupsList, _exitedGroupsList]) {
      for (final it in list) {
        if (it is! Map) continue;
        final String key = (it['id'] ?? it['name'] ?? '').toString().trim();
        if (key.isNotEmpty && !exitedMap.containsKey(key)) {
          exitedMap[key] = Map.from(it);
        }
      }
    }
    if (_isDisposed || !mounted) return;
    setState(() {
      _appliedList = _mergePeopleLists(
          _shared.localAppliedList, _appliedList,
          resolveAvatar: true);
      _receivedList = _mergePeopleLists(_shared.localReceivedList, _receivedList);
      _friendsList = _mergePeopleLists(_shared.localFriendsList, _friendsList);
      _followingList =
          _mergePeopleLists(_shared.localFollowingList, _followingList);
      _followersList =
          _mergePeopleLists(_shared.localFollowersList, _followersList);
      _deletedList = _mergePeopleLists(_shared.localDeletedList, _deletedList);
      _exitedGroupsList = exitedMap.values.toList();
    });
  }

  Widget _buildCachedCardImage(
    String imageUrl, {
    required Widget fallback,
    int memCacheWidth = 180,
    int memCacheHeight = 240,
  }) {
    final String clean = imageUrl.trim();
    if (clean.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: clean,
      fit: BoxFit.cover,
      memCacheWidth: memCacheWidth,
      memCacheHeight: memCacheHeight,
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (_, __) => fallback,
      errorWidget: (_, __, ___) => fallback,
    );
  }

  Widget _buildPersonAvatarBox(Map person, {double iconSize = 28}) {
    final String avatarUrl = _resolvePersonAvatarUrl(person);
    return _buildCachedCardImage(
      avatarUrl,
      fallback: Center(
        child: Icon(Icons.person,
            color: _neonBlue.withValues(alpha: 0.5), size: iconSize),
      ),
    );
  }

  void _classifyRelationRow({
    required Map row,
    required String activeUid,
    required String peerUid,
    required bool isOutgoing,
    required List outFollowing,
    required List outFollowers,
    required List outFriends,
    required List outApplied,
    required List outReceived,
    required List outDeleted,
    required Set<String> seenFriends,
    required Set<String> seenDeleted,
  }) {
    final String relRowId = (row['id'] ?? '').toString().trim();
    final String rType = (row['relation_type'] ?? '').toString().trim();
    final String st = (row['status'] ?? '').toString().trim();
    final String gift = (row['gift_name'] ?? '無需求').toString().trim();
    final bool former = row['was_former_friend'] == true;
    final DateTime createdAt = _parseCreatedAt(row['created_at']);
    final String peerName = _resolveDisplayNameForUid(peerUid);
    final String avatarUrl = _profilesByUid[peerUid] is Map
        ? _extractAvatarUrlFromMap(_profilesByUid[peerUid] as Map)
        : _extractAvatarUrlFromMap(row);
    if (rType == 'follow') {
      final entry = {
        'id': peerUid,
        'name': peerName,
        'role': isOutgoing ? '已關注' : '粉絲',
        'avatar_url': avatarUrl,
        'relId': relRowId,
        'createdAt': createdAt,
      };
      if (isOutgoing) {
        outFollowing.add(entry);
      } else {
        outFollowers.add(entry);
      }
      return;
    }
    if (st == 'accepted' || rType == 'friend') {
      final DateTime expiryDate = _resolveFriendExpiryDate(row);
      final bool isExpired = DateTime.now().isAfter(expiryDate);
      if (isExpired) {
        _friendExpiresAtByUid.remove(peerUid);
        _shared.friendExpiresAtByUid.remove(peerUid);
        if (seenDeleted.add(peerUid)) {
          outDeleted.add({
            'id': peerUid,
            'name': peerName,
            'role': '曾是好友',
            'avatar_url': avatarUrl,
            'relId': relRowId,
            'createdAt': createdAt,
          });
        }
      } else {
        _friendExpiresAtByUid[peerUid] = expiryDate;
        _shared.friendExpiresAtByUid[peerUid] = expiryDate;
        if (seenFriends.add(peerUid)) {
          outFriends.add({
            'id': peerUid,
            'name': peerName,
            'role': '好友',
            'avatar_url': avatarUrl,
            'relId': relRowId,
            'createdAt': createdAt,
            'expires_at': expiryDate.toIso8601String(),
          });
        }
      }
      return;
    }
    if (st == 'pending') {
      final entry = {
        'id': peerUid,
        'name': peerName,
        'status': isOutgoing ? '待通過' : '待確認',
        'gift': gift.isNotEmpty ? gift : '無需求',
        'avatar_url': avatarUrl,
        'createdAt': createdAt,
        'relId': relRowId,
        'wasFormerFriend': former,
      };
      if (isOutgoing) {
        outApplied.add(entry);
      } else {
        outReceived.add(entry);
      }
      return;
    }
    if ((st == 'deleted' || former) && seenDeleted.add(peerUid)) {
      outDeleted.add({
        'id': peerUid,
        'name': peerName,
        'role': '曾是好友',
        'avatar_url': avatarUrl,
        'relId': relRowId,
        'createdAt': createdAt,
      });
    }
  }

  Future<void> _loadRelationsFromSupabase({bool force = false}) async {
    if (!_isLoggedIn) {
      _clearGuestFriendsState();
      return;
    }
    final String activeUid = _currentUserId;
    if (activeUid.isEmpty || _isDisposed) return;
    if (_isLoadingRelations) {
      if (force) _pendingReloadAfterLock = true;
      return;
    }
    _isLoadingRelations = true;
    try {
      final relRes = await _supabase
          .from('friend_relations')
          .select()
          .or('from_user_id.eq.$activeUid,to_user_id.eq.$activeUid')
          .order('created_at', ascending: false);
      if (_isDisposed || !mounted) return;
      final List relRows = relRes as List;
      final Set<String> involvedUids = {};
      for (final item in relRows) {
        if (item is! Map) continue;
        for (final field in ['from_user_id', 'to_user_id']) {
          final String uid = (item[field] ?? '').toString().trim();
          if (uid.isNotEmpty && uid != activeUid && !uid.startsWith('grp_')) {
            involvedUids.add(uid);
          }
        }
      }
      if (involvedUids.isNotEmpty) {
        final profileRes = await _supabase
            .from('profiles')
            .select(
                'id, nickname, avatar_url, dynamic_avatar_url, active_avatar_type, monthly_card_days, is_monthly_active')
            .inFilter('id', involvedUids.toList());
        if (_isDisposed || !mounted) return;
        for (final p in (profileRes as List)) {
          if (p is! Map) continue;
          final String pid = (p['id'] ?? '').toString().trim();
          if (pid.isNotEmpty) _profilesByUid[pid] = p;
        }
      }
      final List nextApplied = [];
      final List nextReceived = [];
      final List nextFollowing = [];
      final List nextFriends = [];
      final List nextFollowers = [];
      final List nextDeleted = [];
      final Set<String> seenFriends = {};
      final Set<String> seenDeleted = {};
      for (final item in relRows) {
        if (item is! Map) continue;
        final String fromUid = (item['from_user_id'] ?? '').toString().trim();
        final String toUid = (item['to_user_id'] ?? '').toString().trim();
        final String rType = (item['relation_type'] ?? '').toString().trim();
        if (rType == 'block_group' ||
            fromUid.startsWith('grp_') ||
            toUid.startsWith('grp_')) {
          continue;
        }
        if (fromUid == activeUid && toUid.isNotEmpty) {
          _classifyRelationRow(
            row: item,
            activeUid: activeUid,
            peerUid: toUid,
            isOutgoing: true,
            outFollowing: nextFollowing,
            outFollowers: nextFollowers,
            outFriends: nextFriends,
            outApplied: nextApplied,
            outReceived: nextReceived,
            outDeleted: nextDeleted,
            seenFriends: seenFriends,
            seenDeleted: seenDeleted,
          );
        } else if (toUid == activeUid && fromUid.isNotEmpty) {
          _classifyRelationRow(
            row: item,
            activeUid: activeUid,
            peerUid: fromUid,
            isOutgoing: false,
            outFollowing: nextFollowing,
            outFollowers: nextFollowers,
            outFriends: nextFriends,
            outApplied: nextApplied,
            outReceived: nextReceived,
            outDeleted: nextDeleted,
            seenFriends: seenFriends,
            seenDeleted: seenDeleted,
          );
        }
      }
      _sortPeopleListFixed(nextApplied);
      _sortPeopleListFixed(nextReceived);
      _sortPeopleListFixed(nextFollowing);
      _sortPeopleListFixed(nextFriends);
      _sortPeopleListFixed(nextFollowers);
      _sortPeopleListFixed(nextDeleted);
      if (!_isDisposed && mounted) {
        setState(() {
          _appliedList = _mergePeopleLists(
              _shared.localAppliedList, nextApplied,
              resolveAvatar: true);
          _receivedList = nextReceived;
          _followingList = nextFollowing;
          _friendsList = nextFriends;
          _followersList = nextFollowers;
          _deletedList = nextDeleted;
        });
        _processExpiredRequests48Hours();
      }
    } catch (e) {
      debugPrint('❌ FriendsList 讀取 friend_relations 失敗: $e');
    } finally {
      _isLoadingRelations = false;
      if (_pendingReloadAfterLock && !_isDisposed) {
        _pendingReloadAfterLock = false;
        _loadRelationsFromSupabase(force: false);
      }
    }
  }

  Future<void> _upsertFriendRelationAction({
    required Map item,
    required String status,
    required bool isOutgoing,
    required String toastText,
    bool refundGift = false,
  }) async {
    if (!await _ensureLoggedIn('請先登入或註冊以處理好友申請')) return;
    final String activeUid = _currentUserId;
    final String peerUid = (item['id'] ?? '').toString().trim();
    final String gift = (item['gift'] ?? '無需求').toString().trim();
    final bool former = item['wasFormerFriend'] == true;
    final String relId = (item['relId'] ?? '').toString().trim();
    if (activeUid.isEmpty || peerUid.isEmpty) return;
    if (refundGift && gift.isNotEmpty && gift != '無需求') {
      _shared.refundSelfCard(gift, quantity: 1);
    }
    try {
      final String senderId = isOutgoing ? activeUid : peerUid;
      final String receiverId = isOutgoing ? peerUid : activeUid;
      final String targetKeyId =
          relId.isNotEmpty ? relId : 'fr_${senderId}_$receiverId';
      final String relType = status == 'friend'
          ? 'friend'
          : (status == 'deleted' ? 'deleted' : 'friend_request');
      await _supabase.from('friend_relations').upsert({
        'id': targetKeyId,
        'from_user_id': senderId,
        'to_user_id': receiverId,
        'relation_type': relType,
        'status': status,
        'gift_name': gift.isNotEmpty ? gift : '無需求',
        'was_former_friend': former,
        'updated_at': DateTime.now().toIso8601String(),
      });
      await _loadRelationsFromSupabase(force: true);
      if (!_isDisposed && mounted) {
        _notifyTech(toastText, accentColor: _neonBlue);
      }
    } catch (e) {
      debugPrint('❌ 更新好友關係失敗: $e');
    }
  }

  Future<void> _acceptReceivedApplication(Map item) async {
    if (!await _ensureLoggedIn('請先登入或註冊以接受好友申請')) return;
    final String applicantUid = (item['id'] ?? '').toString().trim();
    if (applicantUid.isEmpty) return;
    if (_friendsList.length >= _currentFriendCapacity) {
      _notifyTech('好友格位已滿', accentColor: _neonYellow);
      return;
    }
    _shared.recordAcceptFriendRequest(
      applicantUid: applicantUid,
      applicantName: _resolveDisplayNameForUid(applicantUid,
          fallbackName: (item['name'] ?? '').toString()),
      giftName: (item['gift'] ?? '無需求').toString().trim(),
      avatarUrl: _resolvePersonAvatarUrl(item),
    );
    _seedFromLocalCache();
    await _upsertFriendRelationAction(
      item: item,
      status: 'accepted',
      isOutgoing: false,
      toastText: '已成為好友(30天)',
    );
  }

  Future<void> _rejectReceivedApplication(Map item) async {
    if (!await _ensureLoggedIn('請先登入或註冊以退回好友申請')) return;
    final String applicantUid = (item['id'] ?? '').toString().trim();
    if (applicantUid.isEmpty) return;
    final bool former = item['wasFormerFriend'] == true;
    _shared.recordRejectFriendRequest(
      applicantUid: applicantUid,
      applicantName: _resolveDisplayNameForUid(applicantUid,
          fallbackName: (item['name'] ?? '').toString()),
      wasFormerFriend: former,
    );
    _seedFromLocalCache();
    await _upsertFriendRelationAction(
      item: item,
      status: former ? 'deleted' : 'rejected',
      isOutgoing: false,
      toastText: '已退回好友申請',
    );
  }

  Future<void> _cancelSentApplication(Map item) async {
    if (!await _ensureLoggedIn('請先登入或註冊以撤回好友申請')) return;
    final String targetUid = (item['id'] ?? '').toString().trim();
    if (targetUid.isEmpty) return;
    final bool former = item['wasFormerFriend'] == true;
    final String gift = (item['gift'] ?? '無需求').toString().trim();
    _shared.recordCancelFriendRequest(
      targetUid,
      targetName: _resolveDisplayNameForUid(targetUid,
          fallbackName: (item['name'] ?? '').toString()),
      wasFormerFriend: former,
    );
    _seedFromLocalCache();
    await _upsertFriendRelationAction(
      item: item,
      status: former ? 'deleted' : 'cancelled',
      isOutgoing: true,
      refundGift: true,
      toastText: (gift.isNotEmpty && gift != '無需求')
          ? '已撤回並退回$gift'
          : '已撤回好友申請',
    );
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

  bool _isGroupDismissedOrExpired(Map row) {
    if (row['is_dismissed'] == true ||
        (row['status'] ?? '').toString() == 'dismissed') {
      return true;
    }
    final dt = _parseEventDateTime(
      (row['event_date'] ?? '').toString(),
      (row['start_time'] ?? '').toString(),
    );
    if (dt == null) return false;
    return !DateTime.now().isBefore(dt.add(const Duration(hours: 6)));
  }

  bool _isRelatedCreator(String creator) {
    if (!_isLoggedIn) return false;
    final c = creator.trim();
    if (c.isEmpty) return false;
    if (_currentUserId.isNotEmpty && c == _currentUserId) return true;
    if (_shared.currentUserId.trim().isNotEmpty &&
        c == _shared.currentUserId.trim()) {
      return true;
    }
    return false;
  }

  bool _isUserInGroupMembers(Map row) {
    if (!_isLoggedIn) return false;
    final String myName = _shared.currentUserName.trim();
    bool matchesMember(Map m) {
      final String uid = (m['userId'] ?? m['user_id'] ?? '').toString().trim();
      final String name = (m['name'] ?? '').toString().trim();
      return _isRelatedCreator(uid) ||
          (uid.isEmpty && myName.isNotEmpty && name == myName);
    }
    if (row['group_members'] is List) {
      for (final m in (row['group_members'] as List)) {
        if (m is Map && matchesMember(m)) return true;
      }
    }
    final String gid = (row['id'] ?? '').toString().trim();
    if (gid.isNotEmpty) {
      final cache = _shared.getOrCreateGroupJoinState(gid);
      for (final m in ((cache['members'] as List?) ?? const [])) {
        if (m is Map && matchesMember(m)) return true;
      }
    }
    return false;
  }

  void _processExpiredRequests48Hours() {
    final now = DateTime.now();
    bool hasRefunded = false;
    List filterExpired(List source, {required bool refund}) {
      final List kept = [];
      for (final item in source) {
        if (item is! Map) continue;
        final DateTime createdAt = (item['createdAt'] as DateTime?) ?? now;
        final String gift = (item['gift'] ?? '').toString();
        if (now.difference(createdAt).inHours >= _autoRefundHours) {
          if (refund && gift.isNotEmpty && gift != '無需求') {
            _shared.refundExpiredGift(gift, quantity: 1);
            hasRefunded = true;
          }
        } else {
          kept.add(item);
        }
      }
      return kept;
    }
    _appliedList = filterExpired(_appliedList, refund: true);
    _receivedList = filterExpired(_receivedList, refund: false);
    if (hasRefunded && !_isDisposed && mounted) {
      _notifyTech('逾48h已退禮', accentColor: _neonYellow);
    }
  }

  String _formatRemaining48hText(Map item) {
    final DateTime? createdAt = item['createdAt'] as DateTime?;
    if (createdAt == null) return '48h內有效';
    final int remainingHours = (_autoRefundHours -
            DateTime.now().difference(createdAt).inHours)
        .clamp(0, _autoRefundHours);
    return '剩 ${remainingHours}h 退禮';
  }

  Future<void> _loadGroupsFromSupabase() async {
    if (!_isLoggedIn) {
      _joinedGroupsList = [];
      _exitedGroupsList = [];
      return;
    }
    if (_isDisposed) return;
    try {
      final res = await _supabase
          .from('groups')
          .select(
              'id, group_name, creator_id, group_members, cover_url, district, event_date, start_time, is_dismissed, status')
          .order('created_at', ascending: false);
      if (_isDisposed || !mounted) return;
      final List activeList = [];
      final List dismissedList = [];
      for (final item in (res as List)) {
        if (item is! Map) continue;
        final String gid = (item['id'] ?? '').toString().trim();
        final String gName = (item['group_name'] ?? '').toString().trim();
        if (gName.isEmpty) continue;
        if ((gid.isNotEmpty && _shared.isGroupBlocked(gid)) ||
            _shared.isGroupBlocked(gName)) {
          continue;
        }
        final bool isCreator =
            _isRelatedCreator((item['creator_id'] ?? '').toString());
        final bool isMember = _isUserInGroupMembers(item);
        if (!isCreator && !isMember) continue;
        final bool dismissed = _isGroupDismissedOrExpired(item);
        final entry = {
          'id': gid,
          'name': gName,
          'coverUrl': (item['cover_url'] ?? '').toString().trim(),
          'badge': dismissed ? '已解散' : (item['district'] ?? '進行中').toString(),
          'isDismissed': dismissed,
          'rawGroup': item,
        };
        if (dismissed) {
          dismissedList.add(entry);
        } else {
          activeList.add(entry);
        }
      }
      final Map<String, Map> exitedMap = {};
      for (final list in [_shared.localExitedGroupsList, dismissedList]) {
        for (final it in list) {
          if (it is! Map) continue;
          final String key = (it['id'] ?? it['name'] ?? '').toString().trim();
          if (key.isNotEmpty && !exitedMap.containsKey(key)) {
            exitedMap[key] = Map.from(it);
          }
        }
      }
      if (!_isDisposed && mounted) {
        setState(() {
          _joinedGroupsList = activeList;
          _exitedGroupsList = exitedMap.values.toList();
        });
      }
    } catch (e) {
      debugPrint('❌ FriendsList 讀取 groups 失敗: $e');
    }
  }

  void _scrollToCategory(int index) {
    if (_isDisposed || !mounted) return;
    setState(() => _selectedCategoryIndex = index);
    final ctx = _categoryKeys[index]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  void _navigateToRanking(BuildContext context) async {
    if (!await _ensureLoggedIn('請先登入或註冊以查看排行榜')) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const RankingScreen()),
    );
  }

  void _openDirectChat(BuildContext context, String targetName) async {
    if (!await _ensureLoggedIn('請先登入或註冊以發起私聊')) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatDetailScreen(
          chatTitle: targetName,
          isGroup: false,
        ),
      ),
    ).then((_) {
      if (!_isDisposed && mounted) _seedFromLocalCache();
    });
  }

  void _openUserProfile(
      BuildContext context, String targetKeyOrName, String relation) async {
    if (!await _ensureLoggedIn('請先登入或註冊以查看個人主頁')) return;
    _seedFromLocalCache();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OtherUserProfileDetailScreen(
          userName: targetKeyOrName,
          initialRelation: relation,
        ),
      ),
    ).then((_) {
      if (!_isDisposed && mounted) {
        _seedFromLocalCache();
        _loadRelationsFromSupabase(force: true);
      }
    });
  }

  void _openGroupItemDetail(BuildContext context, Map grp) async {
    if (!await _ensureLoggedIn('請先登入或註冊以查看群組詳情')) return;
    final String grpName = (grp['name'] ?? '群組').toString();
    final Map raw = (grp['rawGroup'] is Map) ? (grp['rawGroup'] as Map) : {};
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => raw.isNotEmpty
            ? GroupDetailScreen(
                groupId: (raw['id'] ?? '').toString().isNotEmpty
                    ? (raw['id'] ?? '').toString()
                    : null,
                groupName: (raw['group_name'] ?? grpName).toString(),
                venueName: (raw['venue_name'] ?? '精選場地').toString(),
                address: (raw['address'] ?? '').toString(),
                date: (raw['event_date'] ?? '').toString(),
                startTime: (raw['start_time'] ?? '').toString(),
                city: (raw['city'] ?? '香港').toString(),
                district: (raw['district'] ?? '九龍').toString(),
                categoryTitle: (raw['category_title'] ?? '派對節慶').toString(),
                subCategoryTitle:
                    (raw['sub_category_title'] ?? 'KTV歡唱').toString(),
                maxMembers: (raw['max_members'] as int?) ?? 53,
                lockScanCheckIn: (raw['lock_scan_check_in'] as bool?) ?? true,
                requireApproval: (raw['require_approval'] as bool?) ?? true,
                feeDescription: (raw['fee_description'] ?? 'AA').toString(),
                ageRangeText: (raw['age_range_text'] ?? '18歲 ~ 不限').toString(),
                remarkText: (raw['remark_text'] ?? '').toString(),
              )
            : GroupDetailScreen(groupName: grpName),
      ),
    ).then((_) => _loadGroupsFromSupabase());
  }

  void _showApplicationThresholdDialog() async {
    if (!await _ensureLoggedIn('請先登入或註冊以設置好友門檻')) return;
    String tempGift = _applicationThresholdGift;
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF151C2B),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: _neonBlue.withValues(alpha: 0.35)),
            ),
            title: const Text('被申請門檻設置',
                style: TextStyle(
                    color: _neonBlue, fontSize: 16, fontWeight: _thinWeight)),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '調整他人向您提出好友申請時的禮品門檻。\n若申請提出後 48 小時內未批核，系統將自動退回禮物。',
                      style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                          height: 1.5,
                          fontWeight: _thinWeight),
                    ),
                    const SizedBox(height: 12),
                    Divider(color: _neonBlue.withValues(alpha: 0.2), height: 1),
                    const SizedBox(height: 6),
                    for (final option in _giftOptions)
                      RadioListTile<String>(
                        title: Text(
                          option,
                          style: TextStyle(
                            color:
                                tempGift == option ? _neonYellow : Colors.white,
                            fontSize: 13,
                            fontWeight: _thinWeight,
                          ),
                        ),
                        value: option,
                        groupValue: tempGift,
                        activeColor: _neonYellow,
                        dense: true,
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => tempGift = val);
                          }
                        },
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('取消',
                    style:
                        TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF102433),
                  side: const BorderSide(color: _neonBlue),
                ),
                onPressed: () {
                  setState(() {
                    _applicationThresholdGift = tempGift;
                    _shared.favoriteGift = tempGift;
                  });
                  _shared.saveFavoriteGiftToSupabase(tempGift);
                  Navigator.pop(dialogContext);
                  _notifyTech('門檻已設為$tempGift', accentColor: _neonBlue);
                },
                child: const Text('完成',
                    style:
                        TextStyle(color: _neonBlue, fontWeight: _thinWeight)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _onTapPaidFriendSlot(int paidIndex) async {
    if (!await _ensureLoggedIn('請先登入或註冊以開啟好友格位')) return;
    if (_isUnlockingSlot || _isDisposed || _paidSlotsUnlocked[paidIndex] == true) {
      return;
    }
    final int slotNumber = paidIndex + 6;
    final bool isFirstPaidCard = !_paidSlotsUnlocked.contains(true);
    bool showSlotRuleDetail = false;
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF151C2B),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: _neonYellow.withValues(alpha: 0.35)),
            ),
            title: Row(
              children: [
                const Icon(Icons.lock_rounded, color: _neonYellow, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('開啟第 $slotNumber 格好友位',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: _thinWeight)),
                ),
                GestureDetector(
                  onTap: () => setDialogState(
                      () => showSlotRuleDetail = !showSlotRuleDetail),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: showSlotRuleDetail
                          ? _neonYellow.withValues(alpha: 0.2)
                          : const Color(0xFF102433),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: showSlotRuleDetail
                            ? _neonYellow
                            : _neonBlue.withValues(alpha: 0.7),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '?',
                      style: TextStyle(
                        color: showSlotRuleDetail ? _neonYellow : _neonBlue,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '確定現在要消耗一張月卡，開啟這個好友格位嗎？',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.45,
                      fontWeight: _thinWeight),
                ),
                if (showSlotRuleDetail) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C1018),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: _neonYellow.withValues(alpha: 0.35)),
                    ),
                    child: const Text(
                      '開啟這個好友格位後，你會多出 1 個可使用 30 天的專屬好友格。如果之後格位效期先到了，但格子裡這位好友的 30 天效期還沒結束，格位會先轉為「封鎖狀態」（不能再收新朋友補位），不過這位好友依然會留在你的名單裡，直到他的好友效期正式到期為止。',
                      style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                          height: 1.5,
                          fontWeight: _thinWeight),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('取消',
                    style:
                        TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF282810),
                  side: const BorderSide(color: _neonYellow),
                ),
                onPressed: () async {
                  if (_isUnlockingSlot || _isDisposed) return;
                  _isUnlockingSlot = true;
                  Navigator.pop(dialogContext);
                  final int prevDays = _shared.monthlyCardDays;
                  final bool prevActive = _shared.isMonthlyCardActive;
                  final monthlyAsset = _shared.findAssetByTitle('搭子月卡');
                  final int prevSelf = (monthlyAsset?['self'] as int?) ?? 0;
                  final int prevGifted = (monthlyAsset?['gifted'] as int?) ?? 0;
                  try {
                    if (!_shared.consumeCardForSelfUse('搭子月卡', quantity: 1)) {
                      _notifyTech('月卡庫存不足', accentColor: _neonYellow);
                      return;
                    }
                    _shared.setPaidFriendSlotUnlocked(paidIndex, true);
                    if (isFirstPaidCard) {
                      _shared.isMonthlyCardActive = true;
                      _shared.monthlyCardDays += 30;
                    }
                    await _shared.syncGiftCountsToSupabase();
                    await _shared.syncPaidFriendSlotsToSupabase();
                    if (!_isDisposed && mounted) {
                      setState(() {});
                      _notifyTech(
                        isFirstPaidCard
                            ? '已開啟第$slotNumber格+月卡'
                            : '已開啟第$slotNumber格好友位',
                        accentColor: _neonYellow,
                      );
                    }
                  } catch (e) {
                    debugPrint('❌ 開啟好友格同步失敗，還原狀態: $e');
                    if (monthlyAsset != null) {
                      monthlyAsset['self'] = prevSelf;
                      monthlyAsset['gifted'] = prevGifted;
                    }
                    _shared.setPaidFriendSlotUnlocked(paidIndex, false);
                    _shared.monthlyCardDays = prevDays;
                    _shared.isMonthlyCardActive = prevActive;
                    if (!_isDisposed && mounted) {
                      setState(() {});
                      _notifyTech('同步失敗已還原', accentColor: _neonYellow);
                    }
                  } finally {
                    _isUnlockingSlot = false;
                  }
                },
                child: const Text('用月卡開啟',
                    style:
                        TextStyle(color: _neonYellow, fontWeight: _thinWeight)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _onTapFreeFriendSlot(BuildContext context, int slotIdx) async {
    if (!await _ensureLoggedIn('請先登入或註冊以使用好友格位')) return;
    if (_friendsList.length >= _currentFriendCapacity) {
      _notifyTech('好友格位已滿', accentColor: _neonYellow);
      return;
    }
    _notifyTech('免費格#${slotIdx + 1}可用', accentColor: _neonBlue);
  }

  void _showFriendQuickSheet(
      BuildContext context, String targetKeyOrName, String relation) async {
    if (!await _ensureLoggedIn('請先登入或註冊以管理好友')) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF151C2B),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: _neonBlue.withValues(alpha: 0.3)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(targetKeyOrName,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: _thinWeight)),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.person_rounded, color: _neonYellow),
                title: const Text('查看個人主頁',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: _thinWeight)),
                onTap: () {
                  Navigator.pop(context);
                  _openUserProfile(context, targetKeyOrName, relation);
                },
              ),
              ListTile(
                leading: const Icon(Icons.chat_bubble_rounded, color: _neonBlue),
                title: const Text('發起私聊',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: _thinWeight)),
                onTap: () {
                  Navigator.pop(context);
                  _openDirectChat(context, targetKeyOrName);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  List _filterPeopleByKeyword(List source) {
    if (!_isLoggedIn) return const [];
    if (_searchKeyword.isEmpty) return source;
    final q = _searchKeyword.toLowerCase();
    return [
      for (final item in source)
        if (item is Map &&
            ((item['name'] ?? '').toString().toLowerCase().contains(q) ||
                (item['role'] ?? '').toString().toLowerCase().contains(q) ||
                (item['id'] ?? '').toString().toLowerCase().contains(q)))
          item,
    ];
  }

  bool _supportsExtraCollapse(String sectionKey) {
    return sectionKey == 'group' ||
        sectionKey == 'following' ||
        sectionKey == 'follower' ||
        sectionKey == 'deleted' ||
        sectionKey == 'exited_group';
  }

  BoxDecoration _techBoxDecoration() {
    return BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF151C2B), Color(0xFF111520)],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _neonBlue.withValues(alpha: 0.22), width: 1.0),
    );
  }

  Widget _buildFriendCardWithTermHint({
    required Map friend,
    required String displayName,
    required Widget child,
  }) {
    final int daysLeft = _remainingFriendDays(friend);
    return Column(
      children: [
        Tooltip(
          message: _friendHoverTooltipText(friend, displayName),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF151C2B),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _neonBlue.withValues(alpha: 0.5)),
          ),
          textStyle: const TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: _thinWeight),
          child: MouseRegion(cursor: SystemMouseCursors.click, child: child),
        ),
        if (daysLeft <= 3) ...[
          const SizedBox(height: 3),
          GestureDetector(
            onTap: () => _renewFriendWithMonthlyCard(friend, displayName),
            child: Text(
              daysLeft <= 0 ? '已到期·續約+30天' : '剩$daysLeft天·續約+30天',
              style: const TextStyle(
                color: _neonYellow,
                fontSize: 9,
                fontWeight: _thinWeight,
                decoration: TextDecoration.underline,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCornerChatBadge(BuildContext context, String name) {
    return Positioned(
      right: 4,
      bottom: 4,
      child: GestureDetector(
        onTap: () => _openDirectChat(context, name),
        child: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: const Color(0xFF102433),
            shape: BoxShape.circle,
            border: Border.all(color: _neonBlue, width: 1.2),
          ),
          child: const Icon(Icons.chat_bubble_rounded,
              color: _neonBlue, size: 9),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredApplied = _filterPeopleByKeyword(_appliedList);
    final filteredReceived = _filterPeopleByKeyword(_receivedList);
    final filteredFriends = _filterPeopleByKeyword(_friendsList);
    final filteredGroups = _filterPeopleByKeyword(_joinedGroupsList
        .where((g) => g is! Map || !_isGroupHiddenByBlock(g))
        .toList());
    final filteredFollowing = _filterPeopleByKeyword(_followingList);
    final filteredFollowers = _filterPeopleByKeyword(_followersList);
    final filteredDeleted = _filterPeopleByKeyword(_deletedList);
    final filteredExitedGroups = _filterPeopleByKeyword(_exitedGroupsList);
    final int followingLimit = _currentFollowingLimit;
    final int friendCapacity = _currentFriendCapacity;

    const categoryButtons = [
      ('🌸', '群組'),
      ('⬇️', '被申請'),
      ('⭐', '好友'),
      ('⬆️', '已申請'),
      ('💖', '關注'),
      ('🍃', '粉絲'),
      ('🗑️', '已刪除'),
      ('🚪', '已退出群組'),
    ];

    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
          centerTitle: true,
          title: const Text('好友列表',
              style: TextStyle(
                  color: _neonBlue, fontSize: 18, fontWeight: _thinWeight)),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(
                color: _neonBlue.withValues(alpha: 0.25), height: 1),
          ),
          actions: [
            IconButton(
              onPressed: () => _navigateToRanking(context),
              icon: const FaIcon(FontAwesomeIcons.trophy,
                  color: _neonYellow, size: 18),
              tooltip: '四大排行榜',
            ),
            IconButton(
              onPressed: () async {
                if (!await _ensureLoggedIn('請先登入或註冊以搜尋好友')) return;
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) {
                    _searchKeyword = '';
                    _searchController.clear();
                  }
                });
              },
              icon: Icon(
                  _isSearching ? Icons.close_rounded : Icons.search_rounded,
                  color: _neonBlue),
              tooltip: '快速搜查好友',
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(
          children: [
            if (_isSearching && _isLoggedIn)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                color: Colors.black,
                child: Container(
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF151C2B),
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: _neonBlue.withValues(alpha: 0.45)),
                  ),
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: _thinWeight),
                    decoration: InputDecoration(
                      hintText: '搜尋暱稱、身份或群組...',
                      hintStyle: TextStyle(
                          color: _neonBlue.withValues(alpha: 0.35),
                          fontSize: 12,
                          fontWeight: _thinWeight),
                      prefixIcon:
                          const Icon(Icons.search, color: _neonBlue, size: 18),
                      suffixIcon: _searchKeyword.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear,
                                  color: Colors.white38, size: 16),
                              onPressed: () {
                                setState(() {
                                  _searchKeyword = '';
                                  _searchController.clear();
                                });
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                    onChanged: (val) =>
                        setState(() => _searchKeyword = val.trim()),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (int i = 0; i < categoryButtons.length; i++)
                      _CategoryFlashPillButton(
                        index: i,
                        emoji: categoryButtons[i].$1,
                        label: categoryButtons[i].$2,
                        isSelected: _selectedCategoryIndex == i,
                        onTap: () => _scrollToCategory(i),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!_isLoggedIn) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(18),
                        decoration: _techBoxDecoration(),
                        child: Column(
                          children: [
                            const Icon(Icons.people_outline_rounded,
                                color: _neonBlue, size: 30),
                            const SizedBox(height: 8),
                            const Text(
                              '登入後管理你的好友、關注、申請與群組',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: _thinWeight,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF102433),
                                side: const BorderSide(color: _neonBlue),
                              ),
                              onPressed: () =>
                                  _ensureLoggedIn('請先登入或註冊以管理好友列表'),
                              child: const Text(
                                '前往登入 / 註冊',
                                style: TextStyle(
                                  color: _neonBlue,
                                  fontSize: 12.5,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    _buildSectionContainer(
                      key: _categoryKeys[0]!,
                      sectionKey: 'group',
                      titleIcon: '🌸',
                      title: '群組',
                      titleColor: _neonYellow,
                      countText: '${filteredGroups.length} 個進行中',
                      totalItemCount: filteredGroups.length,
                      child: _buildFiveColumnGroupsRow(
                          context, filteredGroups, 'group'),
                    ),
                    const SizedBox(height: 16),
                    _buildSectionContainer(
                      key: _categoryKeys[1]!,
                      sectionKey: 'received',
                      titleIcon: '⬇️',
                      title: '被申請',
                      countText: '${filteredReceived.length} 人 · 48h退禮',
                      totalItemCount: filteredReceived.length,
                      showThresholdButton: true,
                      child: _buildFiveColumnPeopleRow(
                        context,
                        filteredReceived,
                        sectionKey: 'received',
                        relation: 'received',
                        showChatBadge: false,
                        showExpireTag: true,
                        showAcceptRejectActions: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildSectionContainer(
                      key: _categoryKeys[2]!,
                      sectionKey: 'friend',
                      titleIcon: '⭐',
                      title: '好友',
                      countText:
                          '${filteredFriends.length} / $friendCapacity 格 (上限$_maxFriendSlots)',
                      totalItemCount: _maxFriendSlots,
                      child: _buildTwoRowFriendSlots(context, filteredFriends),
                    ),
                    const SizedBox(height: 16),
                    _buildSectionContainer(
                      key: _categoryKeys[3]!,
                      sectionKey: 'applied',
                      titleIcon: '⬆️',
                      title: '已申請',
                      countText: '${filteredApplied.length} 人 · 48h退禮',
                      totalItemCount: filteredApplied.length,
                      child: _buildFiveColumnPeopleRow(
                        context,
                        filteredApplied,
                        sectionKey: 'applied',
                        relation: 'applied',
                        showChatBadge: false,
                        showExpireTag: true,
                        showWithdrawAction: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildSectionContainer(
                      key: _categoryKeys[4]!,
                      sectionKey: 'following',
                      titleIcon: '💖',
                      title: '關注',
                      countText:
                          '${filteredFollowing.length} / $followingLimit (月卡上限$followingLimit)',
                      totalItemCount: filteredFollowing.length,
                      child: _buildFiveColumnPeopleRow(
                        context,
                        filteredFollowing,
                        sectionKey: 'following',
                        relation: 'following',
                        showChatBadge: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildSectionContainer(
                      key: _categoryKeys[5]!,
                      sectionKey: 'follower',
                      titleIcon: '🍃',
                      title: '粉絲',
                      countText: '${filteredFollowers.length} 人',
                      totalItemCount: filteredFollowers.length,
                      child: _buildFiveColumnPeopleRow(
                        context,
                        filteredFollowers,
                        sectionKey: 'follower',
                        relation: 'follower',
                        showChatBadge: false,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildSectionContainer(
                      key: _categoryKeys[6]!,
                      sectionKey: 'deleted',
                      titleIcon: '🗑️',
                      title: '已刪除',
                      countText: '${filteredDeleted.length} 人',
                      totalItemCount: filteredDeleted.length,
                      child: _buildFiveColumnPeopleRow(
                        context,
                        filteredDeleted,
                        sectionKey: 'deleted',
                        relation: 'deleted',
                        showChatBadge: false,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildSectionContainer(
                      key: _categoryKeys[7]!,
                      sectionKey: 'exited_group',
                      titleIcon: '🚪',
                      title: '已退出群組',
                      titleColor: _neonYellow,
                      countText: '${filteredExitedGroups.length} 個',
                      totalItemCount: filteredExitedGroups.length,
                      child: _buildFiveColumnGroupsRow(
                          context, filteredExitedGroups, 'exited_group'),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionContainer({
    required Key key,
    required String sectionKey,
    required String titleIcon,
    required String title,
    required String countText,
    required int totalItemCount,
    Color titleColor = _neonBlue,
    bool showThresholdButton = false,
    required Widget child,
  }) {
    final bool hasExtraItems = _supportsExtraCollapse(sectionKey) &&
        totalItemCount > _visibleLimitBeforeCollapse;
    final bool isExtraCollapsed =
        hasExtraItems && (_sectionCollapsedExtra[sectionKey] == true);
    final int extraCount = totalItemCount - _visibleLimitBeforeCollapse;
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: _techBoxDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(titleIcon, style: const TextStyle(fontSize: 17)),
              const SizedBox(width: 6),
              Text(title,
                  style: TextStyle(
                      color: titleColor,
                      fontSize: 15.5,
                      fontWeight: _thinWeight)),
              if (showThresholdButton) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _showApplicationThresholdDialog,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF102433),
                      borderRadius: BorderRadius.circular(8),
                      border:
                          Border.all(color: _neonBlue.withValues(alpha: 0.6)),
                    ),
                    child: Text('門檻: $_applicationThresholdGift',
                        style: const TextStyle(
                            color: _neonYellow,
                            fontSize: 10,
                            fontWeight: _thinWeight)),
                  ),
                ),
              ],
              const Spacer(),
              Text(countText,
                  style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11.5,
                      fontWeight: _thinWeight)),
              if (hasExtraItems) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => setState(() =>
                      _sectionCollapsedExtra[sectionKey] = !isExtraCollapsed),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E2838),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: _neonYellow.withValues(alpha: 0.45)),
                    ),
                    child: Text(
                      isExtraCollapsed ? '展開+$extraCount' : '收起',
                      style: const TextStyle(
                          color: _neonYellow,
                          fontSize: 10.5,
                          fontWeight: _thinWeight),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildTwoRowFriendSlots(BuildContext context, List friends) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(5, (idx) {
            final bool hasFriend = _isLoggedIn && idx < friends.length;
            final Map? fMap = hasFriend ? friends[idx] as Map : null;
            final String fId =
                hasFriend ? (fMap?['id'] ?? '').toString().trim() : '';
            final String fName = hasFriend
                ? _resolveDisplayNameForUid(fId,
                    fallbackName: (fMap?['name'] ?? '好友').toString())
                : '';
            final String avatarUrl =
                hasFriend ? _resolvePersonAvatarUrl(fMap!) : '';
            final Widget cardContent = Column(
              children: [
                GestureDetector(
                  onTap: () => hasFriend
                      ? _openUserProfile(context, fId, 'friend')
                      : _onTapFreeFriendSlot(context, idx),
                  onLongPress: hasFriend
                      ? () => _showFriendQuickSheet(context, fId, 'friend')
                      : null,
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: Stack(
                      children: [
                        Container(
                          width: double.infinity,
                          height: double.infinity,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: hasFriend
                                ? const Color(0xFF101522)
                                : const Color(0xFF121A28),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: hasFriend
                                  ? _neonBlue.withValues(alpha: 0.35)
                                  : _neonBlue.withValues(alpha: 0.2),
                            ),
                          ),
                          child: hasFriend
                              ? _buildCachedCardImage(
                                  avatarUrl,
                                  fallback: const Center(
                                    child: Icon(Icons.person_rounded,
                                        color: Colors.white54, size: 26),
                                  ),
                                )
                              : Center(
                                  child: Icon(Icons.add_rounded,
                                      color: _neonBlue.withValues(alpha: 0.7),
                                      size: 26),
                                ),
                        ),
                        if (hasFriend) _buildCornerChatBadge(context, fName),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  hasFriend ? fName : '免費格 #${idx + 1}',
                  style: TextStyle(
                      color: hasFriend ? Colors.white : Colors.white54,
                      fontSize: 10.5,
                      fontWeight: _thinWeight),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            );
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: RepaintBoundary(
                  child: hasFriend
                      ? _buildFriendCardWithTermHint(
                          friend: fMap!, displayName: fName, child: cardContent)
                      : cardContent,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(5, (paidIdx) {
            final int slotNumber = paidIdx + 6;
            final bool unlocked =
                _isLoggedIn && _paidSlotsUnlocked[paidIdx] == true;
            final int friendIdx = 5 + paidIdx;
            final bool hasFriend =
                _isLoggedIn && unlocked && friendIdx < friends.length;
            final Map? fMap = hasFriend ? friends[friendIdx] as Map : null;
            final String fId =
                hasFriend ? (fMap?['id'] ?? '').toString().trim() : '';
            final String fName = hasFriend
                ? _resolveDisplayNameForUid(fId,
                    fallbackName: (fMap?['name'] ?? '好友').toString())
                : '';
            final String avatarUrl =
                hasFriend ? _resolvePersonAvatarUrl(fMap!) : '';
            final Widget paidCardContent = Column(
              children: [
                GestureDetector(
                  onTap: () {
                    if (!unlocked) {
                      _onTapPaidFriendSlot(paidIdx);
                    } else if (hasFriend) {
                      _openUserProfile(context, fId, 'friend');
                    }
                  },
                  onLongPress: hasFriend
                      ? () => _showFriendQuickSheet(context, fId, 'friend')
                      : null,
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: Stack(
                      children: [
                        Container(
                          width: double.infinity,
                          height: double.infinity,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: unlocked
                                ? const Color(0xFF151C2B)
                                : const Color(0xFF0C1018),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: unlocked
                                  ? _neonYellow.withValues(alpha: 0.5)
                                  : Colors.white12,
                            ),
                          ),
                          child: hasFriend && avatarUrl.isNotEmpty
                              ? _buildCachedCardImage(
                                  avatarUrl,
                                  fallback: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.person_rounded,
                                          color: _neonYellow, size: 22),
                                      const SizedBox(height: 4),
                                      Text(fName,
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 9.5,
                                              fontWeight: _thinWeight),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                    ],
                                  ),
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      unlocked
                                          ? Icons.person_rounded
                                          : Icons.lock_rounded,
                                      color: unlocked
                                          ? _neonYellow
                                          : Colors.white38,
                                      size: 22,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      unlocked
                                          ? (hasFriend ? fName : '已開啟')
                                          : '月卡 #$slotNumber',
                                      style: TextStyle(
                                          color: unlocked
                                              ? Colors.white
                                              : Colors.white54,
                                          fontSize: 9.5,
                                          fontWeight: _thinWeight),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                        ),
                        if (hasFriend) _buildCornerChatBadge(context, fName),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  hasFriend
                      ? fName
                      : (unlocked ? '格 #$slotNumber' : '封鎖中'),
                  style: TextStyle(
                      color: hasFriend
                          ? Colors.white
                          : (unlocked ? _neonYellow : Colors.white38),
                      fontSize: 10.5,
                      fontWeight: _thinWeight),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            );
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: RepaintBoundary(
                  child: hasFriend
                      ? _buildFriendCardWithTermHint(
                          friend: fMap!,
                          displayName: fName,
                          child: paidCardContent)
                      : paidCardContent,
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildFiveColumnPeopleRow(
    BuildContext context,
    List friends, {
    required String sectionKey,
    required String relation,
    required bool showChatBadge,
    bool showExpireTag = false,
    bool showAcceptRejectActions = false,
    bool showWithdrawAction = false,
  }) {
    if (!_isLoggedIn || friends.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('暫無成員',
            style: TextStyle(
                color: Colors.white38, fontSize: 12, fontWeight: _thinWeight)),
      );
    }
    final bool hasExtra = _supportsExtraCollapse(sectionKey) &&
        friends.length > _visibleLimitBeforeCollapse;
    final bool isCollapsed =
        hasExtra && (_sectionCollapsedExtra[sectionKey] == true);
    final List itemsToShow = isCollapsed
        ? friends.take(_visibleLimitBeforeCollapse).toList()
        : friends;
    final int rowCount = (itemsToShow.length / 5).ceil();
    return Column(
      children: List.generate(rowCount, (rIdx) {
        final int start = rIdx * 5;
        return Padding(
          padding: EdgeInsets.only(bottom: rIdx < rowCount - 1 ? 10 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(5, (slotIdx) {
              final int dataIdx = start + slotIdx;
              if (dataIdx >= itemsToShow.length) {
                return const Expanded(child: SizedBox());
              }
              final friend = itemsToShow[dataIdx] as Map;
              final String uid = (friend['id'] ?? '').toString().trim();
              final String name = _resolveDisplayNameForUid(uid,
                  fallbackName: (friend['name'] ?? '').toString());
              final String expireText =
                  showExpireTag ? _formatRemaining48hText(friend) : '';
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: RepaintBoundary(
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: () => _openUserProfile(context, uid, relation),
                          onLongPress: () =>
                              _showFriendQuickSheet(context, uid, relation),
                          child: AspectRatio(
                            aspectRatio: 3 / 4,
                            child: Stack(
                              children: [
                                Container(
                                  width: double.infinity,
                                  height: double.infinity,
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF101522),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                        color:
                                            _neonBlue.withValues(alpha: 0.25)),
                                  ),
                                  child: _buildPersonAvatarBox(friend),
                                ),
                                if (showChatBadge)
                                  _buildCornerChatBadge(context, name),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          name,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: _thinWeight),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                        if (expireText.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            expireText,
                            style: const TextStyle(
                                color: _neonYellow,
                                fontSize: 8.5,
                                fontWeight: _thinWeight),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (showAcceptRejectActions) ...[
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () =>
                                      _acceptReceivedApplication(friend),
                                  child: Container(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF102433),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                          color: _neonBlue
                                              .withValues(alpha: 0.6)),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Text('接受',
                                        style: TextStyle(
                                            color: _neonBlue,
                                            fontSize: 9.5,
                                            fontWeight: _thinWeight)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () =>
                                      _rejectReceivedApplication(friend),
                                  child: Container(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.white10,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Text('退回',
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 9.5,
                                            fontWeight: _thinWeight)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ] else if (showWithdrawAction) ...[
                          const SizedBox(height: 5),
                          GestureDetector(
                            onTap: () => _cancelSentApplication(friend),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E2838),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color:
                                        _neonYellow.withValues(alpha: 0.45)),
                              ),
                              alignment: Alignment.center,
                              child: const Text('退回',
                                  style: TextStyle(
                                      color: _neonYellow,
                                      fontSize: 9.5,
                                      fontWeight: _thinWeight)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      }),
    );
  }

  Widget _buildFiveColumnGroupsRow(
      BuildContext context, List groups, String sectionKey) {
    if (!_isLoggedIn || groups.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('暫無群組',
            style: TextStyle(
                color: Colors.white38, fontSize: 12, fontWeight: _thinWeight)),
      );
    }
    final bool hasExtra = _supportsExtraCollapse(sectionKey) &&
        groups.length > _visibleLimitBeforeCollapse;
    final bool isCollapsed =
        hasExtra && (_sectionCollapsedExtra[sectionKey] == true);
    final List itemsToShow = isCollapsed
        ? groups.take(_visibleLimitBeforeCollapse).toList()
        : groups;
    final int rowCount = (itemsToShow.length / 5).ceil();
    return Column(
      children: List.generate(rowCount, (rIdx) {
        final int start = rIdx * 5;
        return Padding(
          padding: EdgeInsets.only(bottom: rIdx < rowCount - 1 ? 10 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(5, (slotIdx) {
              final int dataIdx = start + slotIdx;
              if (dataIdx >= itemsToShow.length) {
                return const Expanded(child: SizedBox());
              }
              final grp = itemsToShow[dataIdx] as Map;
              final String grpName = (grp['name'] ?? '').toString();
              final String coverUrl = (grp['coverUrl'] ?? '').toString().trim();
              final bool isDismissed = grp['isDismissed'] == true;
              final String badge =
                  isDismissed ? '已解散' : (grp['badge'] ?? '').toString();
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: RepaintBoundary(
                    child: GestureDetector(
                      onTap: () => _openGroupItemDetail(context, grp),
                      child: AspectRatio(
                        aspectRatio: 3 / 4,
                        child: Container(
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: const Color(0xFF101522),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDismissed
                                  ? Colors.white24
                                  : _neonYellow.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _buildCachedCardImage(
                                coverUrl,
                                fallback: Center(
                                  child: Icon(Icons.groups_rounded,
                                      color: isDismissed
                                          ? Colors.white38
                                          : _neonYellow,
                                      size: 24),
                                ),
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.12),
                                      Colors.black.withValues(alpha: 0.78),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(5),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(grpName,
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: _thinWeight),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center),
                                    if (badge.isNotEmpty) ...[
                                      const SizedBox(height: 1),
                                      Text(badge,
                                          style: TextStyle(
                                              color: isDismissed
                                                  ? Colors.white38
                                                  : _neonYellow,
                                              fontSize: 9,
                                              fontWeight: _thinWeight),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                    ],
                                  ],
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
            }),
          ),
        );
      }),
    );
  }
}

class _CategoryFlashPillButton extends StatefulWidget {
  final int index;
  final String emoji;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  const _CategoryFlashPillButton({
    required this.index,
    required this.emoji,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });
  @override
  State<_CategoryFlashPillButton> createState() =>
      _CategoryFlashPillButtonState();
}

class _CategoryFlashPillButtonState extends State<_CategoryFlashPillButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _flashController;
  late Animation _flashValue;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _flashValue = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.85), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 0.15), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0.15, end: 0.95), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.95, end: 0.0), weight: 30),
    ]).animate(CurvedAnimation(parent: _flashController, curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(covariant _CategoryFlashPillButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isSelected && widget.isSelected) {
      _flashController.forward(from: 0.0);
    } else if (!widget.isSelected) {
      _flashController.stop();
      _flashController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _flashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const Color neonBlue = Color(0xFF00E5FF);
    final bool isYellowGroup = widget.index == 0 || widget.index == 7;
    final Color accentColor = isYellowGroup ? const Color(0xFFFFF01F) : neonBlue;
    return RepaintBoundary(
      child: GestureDetector(
        onTap: () {
          widget.onTap();
          _flashController.forward(from: 0.0);
        },
        child: AnimatedBuilder(
          animation: _flashValue,
          builder: (context, child) {
            final double flash = (_flashValue.value as double).clamp(0.0, 1.0);
            return Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: flash > 0.02
                    ? accentColor.withValues(
                        alpha: (flash * 0.25).clamp(0.0, 0.35))
                    : (widget.isSelected
                        ? accentColor.withValues(alpha: 0.12)
                        : Colors.transparent),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: widget.isSelected || flash > 0.05
                      ? accentColor
                      : Colors.white12,
                  width: widget.isSelected || flash > 0.05 ? 1.2 : 1.0,
                ),
                boxShadow: widget.isSelected || flash > 0.05
                    ? [
                        BoxShadow(
                          color: accentColor.withValues(alpha: 0.35),
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ]
                    : [],
              ),
              child: Column(
                children: [
                  Text(widget.emoji, style: const TextStyle(fontSize: 21)),
                  const SizedBox(height: 3),
                  Text(
                    widget.label,
                    style: TextStyle(
                      color: widget.isSelected || flash > 0.1
                          ? accentColor
                          : Colors.white54,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}