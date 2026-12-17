import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'app_shared_state.dart';
import 'auth_screen.dart';
import 'chat_detail_screen.dart';
import 'notifications_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with TickerProviderStateMixin {
  static const Color _neonBlue = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const Color _neonRed = Color(0xFFFF4B72);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const int _maxLineChars = 13;

  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  String get _currentUserId => _shared.resolveActiveUserIdentity().trim();
  bool get _isLoggedIn => _shared.isAuthenticated && _currentUserId.isNotEmpty;

  bool _isDisposed = false;
  String _activeUidCached = '';
  bool _isBootstrappingChats = false;
  bool _pendingBootstrapChats = false;

  String _filterType = '全部';
  bool _isDismissedSectionExpanded = false;

  late final AnimationController _blinkController;
  String _blinkingFilter = '全部';

  late final AnimationController _flyBannerController;
  Timer? _flyBannerTimer;
  bool _flyBannerVisible = false;
  String _flyBannerLine1 = '';
  String _flyBannerLine2 = '';

  final PageController _bannerPageController = PageController();
  Timer? _autoSlideTimer;
  int _currentBannerIndex = 0;

  VideoPlayerController? _szVideoController;
  VideoPlayerController? _hkVideoController;
  bool _szVideoReady = false;
  bool _hkVideoReady = false;

  final Map _profilesByTarget = {};
  final Map _latestCloudMsgByCardId = {};

  final List _liveRooms = const [
    {
      'key': 'sz',
      'chatTitle': '深圳即時聊天室',
      'onlineCount': 50,
      'videoPath': 'assets/images/SZ_chatroom.mp4',
      'fallbackColors': [Color(0xFF151C2B), Color(0xFF0E131E)],
    },
    {
      'key': 'hk',
      'chatTitle': '香港即時聊天室',
      'onlineCount': 50,
      'videoPath': 'assets/images/Hk_chatroom.mp4',
      'fallbackColors': [Color(0xFF131C2D), Color(0xFF0C101A)],
    },
  ];

  final List _chatCardsData = [];

  String _fitLine13(String raw) {
    final String clean = raw.trim();
    if (clean.length <= _maxLineChars) return clean;
    return clean.substring(0, _maxLineChars);
  }

  bool _isGroupBlockedCard(Map card) {
    if (card['isGroup'] != true) return false;
    final String gid = (card['groupId'] ?? '').toString().trim();
    final String title = (card['title'] ?? '').toString().trim();
    if (gid.isNotEmpty && _shared.isGroupBlocked(gid)) return true;
    if (title.isNotEmpty && _shared.isGroupBlocked(title)) return true;
    return false;
  }

  void _pruneBlockedGroupCards() {
    _chatCardsData.removeWhere((c) => c is Map && _isGroupBlockedCard(c));
  }

  Future<void> _openAuthFromChat() async {
    if (_isDisposed || !mounted) return;
    await _shared.requireLoginForAction(
      context,
      authPage: const AuthScreen(),
      message: '請先登入或註冊以查看聊天',
      onAuthorized: () {
        if (!_isDisposed && mounted) {
          _activeUidCached = _currentUserId;
          _bootstrapActiveUserChats();
        }
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _activeUidCached = _currentUserId;
    _shared.addListener(_onSharedStateChanged);
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _flyBannerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _initBannerVideos();
    _startAutoSlideTimer();
    _bootstrapActiveUserChats();
  }

  void _onSharedStateChanged() {
    if (_isDisposed || !mounted) return;
    final String nowUid = _currentUserId;

    // 登出或進入未登入遊客狀態
    if (nowUid.isEmpty) {
      _activeUidCached = '';
      _chatCardsData.clear();
      _latestCloudMsgByCardId.clear();
      _profilesByTarget.clear();
      setState(() {});
      return;
    }

    // 無論先前是遊客 ('') 還是切換了帳號，只要現在是正式用戶且與快取不同，立刻全量重載
    if (nowUid != _activeUidCached) {
      _activeUidCached = nowUid;
      _chatCardsData.clear();
      _latestCloudMsgByCardId.clear();
      _profilesByTarget.clear();
      _bootstrapActiveUserChats();
      setState(() {});
      return;
    }

    _pruneBlockedGroupCards();
    _loadFriendsToChatCards();
    _consumeLocalLatestMessages();
    setState(() {});
  }

  Future<void> _bootstrapActiveUserChats() async {
    if (_isDisposed || !mounted) return;
    if (_isBootstrappingChats) {
      _pendingBootstrapChats = true;
      return;
    }
    _isBootstrappingChats = true;
    try {
      if (!_isLoggedIn) {
        if (mounted) setState(() {});
        return;
      }
      _activeUidCached = _currentUserId;

      // 若切換進來時本地好友名單為空，先主動向 Supabase 拉取
      if (_shared.localFriendsList.isEmpty) {
        await _shared.fetchFriendsFromSupabase();
        if (_isDisposed || !mounted) return;
      }

      _pruneBlockedGroupCards();
      _loadFriendsToChatCards();
      _consumeLocalLatestMessages();
      if (mounted) setState(() {});

      await _shared.hydrateModerationFromSupabase();
      if (_isDisposed || !mounted) return;

      await Future.wait([
        _loadProfileGroupsToChatCards(),
        _syncLatestMessagesViaAppSharedState(),
      ]);
      if (_isDisposed || !mounted) return;

      _pruneBlockedGroupCards();
      await _loadCardAvatarsFromSupabase();
      if (!_isDisposed && mounted) setState(() {});
    } catch (e) {
      debugPrint('ℹ️ ChatScreen 同步略過: $e');
    } finally {
      _isBootstrappingChats = false;
      if (_pendingBootstrapChats && !_isDisposed && mounted) {
        _pendingBootstrapChats = false;
        _bootstrapActiveUserChats();
      }
    }
  }

  String _cleanUidOnly(String input) {
    String s = input.trim();
    if (s.isEmpty) return '';
    if (s.contains('(')) s = s.split('(')[0].trim();
    if (s.contains('（')) s = s.split('（')[0].trim();
    return s;
  }

  String _cardRoomId(Map card) {
    final bool isGroup = card['isGroup'] == true;
    final String gid = (card['groupId'] ?? '').toString().trim();
    final String title = (card['title'] ?? '').toString().trim();
    if (isGroup) {
      final String norm = _shared.normalizeGroupId(gid, fallbackName: title);
      return norm.isNotEmpty ? 'grp_$norm' : 'grp_$title';
    }
    final String uidA = _cleanUidOnly(_currentUserId);
    final String rawB = (card['targetUid'] ?? '').toString().trim().isNotEmpty
        ? (card['targetUid'] ?? '').toString().trim()
        : title;
    final String uidB = _cleanUidOnly(rawB);
    final List pair = [
      uidA.isNotEmpty ? uidA : 'me',
      uidB.isNotEmpty ? uidB : 'peer',
    ]..sort();
    return 'dm_${pair[0]}_${pair[1]}';
  }

  int _parseClockFallbackToTodayMs(String timeStr) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(timeStr.trim());
    if (match == null) return 0;
    final int hh = int.tryParse(match.group(1)!) ?? 0;
    final int mm = int.tryParse(match.group(2)!) ?? 0;
    if (hh < 0 || hh > 23 || mm < 0 || mm > 59) return 0;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hh, mm)
        .millisecondsSinceEpoch;
  }

  int _extractFullTimestamp(Map? payload, {String fallbackClock = ''}) {
    if (payload != null) {
      final dynamic rawTs = payload['timestamp'];
      if (rawTs is int && rawTs > 0) return rawTs;
      if (rawTs != null) {
        final parsedNum = int.tryParse(rawTs.toString());
        if (parsedNum != null && parsedNum > 0) return parsedNum;
      }
      final dynamic rawIso = payload['created_at'] ?? payload['isoTime'];
      if (rawIso != null && rawIso.toString().trim().isNotEmpty) {
        final dt = DateTime.tryParse(rawIso.toString().trim());
        if (dt != null) return dt.toLocal().millisecondsSinceEpoch;
      }
    }
    return _parseClockFallbackToTodayMs(fallbackClock);
  }

  bool _isCardTargetRestricted(Map card) {
    if (card['isGroup'] == true) return false;
    final String tUid = (card['targetUid'] ?? '').toString().trim();
    final String title = (card['title'] ?? '').toString().trim();
    return _shared.isUserRestricted(tUid) || _shared.isUserRestricted(title);
  }

  void _triggerRestrictedCustomBanner(Map card) {
    final String tUid = _cleanUidOnly((card['targetUid'] ?? '').toString());
    DateTime? expireDt;
    if (tUid.isNotEmpty) {
      expireDt = _shared.friendExpiresAtByUid[tUid];
    }
    int daysLeft = 30;
    if (expireDt != null) {
      final int diffDays = expireDt.difference(DateTime.now()).inDays;
      daysLeft = diffDays > 0 ? diffDays : 1;
    }
    final String line1 = _fitLine13('目前正處封鎖/拉黑階段');
    final String line2 = _fitLine13('需等待${daysLeft}天才解放好友格');
    _flyBannerTimer?.cancel();
    setState(() {
      _flyBannerLine1 = line1;
      _flyBannerLine2 = line2;
      _flyBannerVisible = true;
    });
    _flyBannerController.forward(from: 0.0);
    _flyBannerTimer = Timer(const Duration(milliseconds: 3200), () {
      if (_isDisposed || !mounted) return;
      _flyBannerController.reverse().then((_) {
        if (!_isDisposed && mounted) setState(() => _flyBannerVisible = false);
      });
    });
  }

  void _loadFriendsToChatCards() {
    if (!_isLoggedIn) return;
    final List candidates = List.from(_shared.localFriendsList);
    for (var raw in candidates) {
      if (raw is! Map) continue;
      final String rawUid = (raw['id'] ?? raw['uid'] ?? '').toString().trim();
      final String cleanUid = _cleanUidOnly(rawUid);
      final String nick =
          (raw['name'] ?? raw['nickname'] ?? rawUid).toString().trim();
      final String effectiveUid = cleanUid.isNotEmpty ? cleanUid : rawUid;
      if (effectiveUid.isEmpty && nick.isEmpty) continue;
      bool exists = false;
      for (var c in _chatCardsData) {
        if (c is! Map || c['isGroup'] == true) continue;
        final String existingUid =
            _cleanUidOnly((c['targetUid'] ?? '').toString());
        final String existingTitle = (c['title'] ?? '').toString().trim();
        if ((effectiveUid.isNotEmpty && existingUid == effectiveUid) ||
            (nick.isNotEmpty && existingTitle == nick)) {
          if (nick.isNotEmpty && existingTitle == existingUid) {
            c['title'] = nick;
          }
          exists = true;
          break;
        }
      }
      if (!exists) {
        _chatCardsData.add({
          'id': 'friend_${effectiveUid.isNotEmpty ? effectiveUid : nick}',
          'targetUid': effectiveUid.isNotEmpty ? effectiveUid : nick,
          'title': nick.isNotEmpty ? nick : effectiveUid,
          'subtitle': '',
          'time': '',
          'lastTimestamp': 0,
          'memberCount': '好友',
          'isGroup': false,
          'hasUnread': false,
          'isPinned': false,
          'isMuted': false,
          'isCleared': false,
          'tag': '好友',
        });
      }
    }
  }

  bool _applyLatestMessagePayload({
    required String matchKey,
    required Map payload,
    String peerUid = '',
    String peerName = '',
    bool forceUnread = false,
  }) {
    final String text = (payload['text'] ?? '').toString();
    final String time = (payload['time'] ?? '').toString().trim();
    final int ts = _extractFullTimestamp(payload, fallbackClock: time);
    final String sId = (payload['sender_id'] ?? '').toString().trim();
    final String cleanMe = _cleanUidOnly(_currentUserId);
    final bool isFromPeer = forceUnread ||
        (sId.isNotEmpty && cleanMe.isNotEmpty && _cleanUidOnly(sId) != cleanMe);
    bool cardFound = false;
    for (var c in _chatCardsData) {
      if (c is! Map) continue;
      final String tUid = _cleanUidOnly((c['targetUid'] ?? '').toString());
      final String title = (c['title'] ?? '').toString().trim();
      final String gid = (c['groupId'] ?? '').toString().trim();
      final bool isMatch = matchKey == _cardRoomId(c) ||
          (c['isGroup'] == true &&
              gid.isNotEmpty &&
              (matchKey.contains(gid) || matchKey == 'grp_$gid')) ||
          (c['isGroup'] != true &&
              ((peerUid.isNotEmpty && tUid == _cleanUidOnly(peerUid)) ||
                  (peerName.isNotEmpty && title == peerName)));
      if (isMatch) {
        if (text.isNotEmpty) c['subtitle'] = text;
        if (time.isNotEmpty) c['time'] = time;
        if (ts > 0) c['lastTimestamp'] = ts;
        c['isCleared'] = false;
        if (isFromPeer) c['hasUnread'] = true;
        cardFound = true;
        break;
      }
    }
    if (!cardFound && (peerUid.isNotEmpty || peerName.isNotEmpty)) {
      _chatCardsData.add({
        'id': 'dm_${peerUid.isNotEmpty ? peerUid : peerName}',
        'targetUid': peerUid.isNotEmpty ? peerUid : peerName,
        'title': peerName.isNotEmpty ? peerName : peerUid,
        'subtitle': text,
        'time': time,
        'lastTimestamp': ts,
        'memberCount': '好友',
        'isGroup': false,
        'hasUnread': isFromPeer,
        'isPinned': false,
        'isMuted': false,
        'isCleared': false,
        'tag': '好友',
      });
      return true;
    }
    return cardFound;
  }

  void _consumeLocalLatestMessages() {
    if (!_isLoggedIn) return;
    final Map localLatest = _shared.latestCloudMsgByCardId;
    if (localLatest.isEmpty) return;
    for (var entry in localLatest.entries) {
      final String key = entry.key.toString();
      final Map payload = entry.value as Map;
      _latestCloudMsgByCardId[key] = payload;
      final String peerUid = (payload['peerUid'] ?? '').toString().trim();
      final String peerName = (payload['peerName'] ?? '').toString().trim();
      _applyLatestMessagePayload(
        matchKey: key,
        payload: payload,
        peerUid: peerUid,
        peerName: peerName,
      );
    }
  }

  Future<void> _syncLatestMessagesViaAppSharedState() async {
    if (!_isLoggedIn) return;
    final Map latestByRoom = await _shared.fetchLatestMessagesForOverview();
    if (_isDisposed || !mounted || latestByRoom.isEmpty) return;
    final String cleanMe = _cleanUidOnly(_currentUserId);
    if (cleanMe.isEmpty) return;
    for (var entry in latestByRoom.entries) {
      final String rid = entry.key.toString();
      final Map latestRow = entry.value as Map;
      if (!rid.startsWith('dm_')) continue;
      final String sId = (latestRow['sender_id'] ?? '').toString().trim();
      final String rId = (latestRow['recipient_id'] ?? '').toString().trim();
      final String cleanS = _cleanUidOnly(sId);
      final String cleanR = _cleanUidOnly(rId);
      if (cleanS != cleanMe && cleanR != cleanMe && !rid.contains(cleanMe)) {
        continue;
      }
      String peerUid = '';
      if (cleanS.isNotEmpty && cleanS != cleanMe) {
        peerUid = cleanS;
      } else if (cleanR.isNotEmpty && cleanR != cleanMe) {
        peerUid = cleanR;
      } else {
        final parts = rid.replaceFirst('dm_', '').split('_');
        if (parts.length >= 2) {
          peerUid = parts[0] == cleanMe ? parts[1] : parts[0];
        }
      }
      if (peerUid.isEmpty || peerUid == cleanMe) continue;
      _applyLatestMessagePayload(
        matchKey: rid,
        payload: latestRow,
        peerUid: peerUid,
        peerName: peerUid,
      );
    }
    for (var rawCard in _chatCardsData) {
      if (rawCard is! Map) continue;
      final String cardKey =
          (rawCard['id'] ?? rawCard['title'] ?? '').toString();
      final String rid = _cardRoomId(rawCard);
      Map? matched =
          latestByRoom[rid] is Map ? latestByRoom[rid] as Map : null;
      if (matched == null) {
        if (rawCard['isGroup'] == true) {
          final String gid = (rawCard['groupId'] ?? '').toString().trim();
          final String title = (rawCard['title'] ?? '').toString().trim();
          for (var entry in latestByRoom.entries) {
            final String k = entry.key.toString();
            if ((gid.isNotEmpty && k.contains(gid)) ||
                (title.isNotEmpty && k.contains(title))) {
              matched = entry.value as Map;
              break;
            }
          }
        } else {
          for (var entry in latestByRoom.entries) {
            final String k = entry.key.toString();
            final String cleanTarget =
                _cleanUidOnly((rawCard['targetUid'] ?? '').toString());
            if (cleanTarget.isNotEmpty && k.contains(cleanTarget)) {
              matched = entry.value as Map;
              break;
            }
          }
        }
      }
      if (matched != null) {
        _latestCloudMsgByCardId[cardKey] = matched;
        final String textVal = (matched['text'] ?? '').toString();
        final String timeVal = (matched['time'] ?? '').toString().trim();
        final int ts = _extractFullTimestamp(matched, fallbackClock: timeVal);
        if (ts > 0) {
          rawCard['lastTimestamp'] = ts;
        }
        if (textVal.isNotEmpty) rawCard['subtitle'] = textVal;
        if (timeVal.isNotEmpty) rawCard['time'] = timeVal;
        final String sId = (matched['sender_id'] ?? '').toString().trim();
        if (sId.isNotEmpty && _cleanUidOnly(sId) != cleanMe) {
          rawCard['hasUnread'] = true;
        }
      }
    }
  }

  Future<void> _loadCardAvatarsFromSupabase() async {
    if (!_isLoggedIn) return;
    try {
      final List<String> targetIds = [];
      final List<String> targetNicks = [];
      for (var card in _chatCardsData) {
        if (card is Map && card['isGroup'] != true) {
          final String tUid = (card['targetUid'] ?? '').toString().trim();
          final String title = (card['title'] ?? '').toString().trim();
          if (tUid.isNotEmpty && !targetIds.contains(tUid)) targetIds.add(tUid);
          if (title.isNotEmpty && !targetNicks.contains(title)) {
            targetNicks.add(title);
          }
        }
      }
      if ((targetIds.isEmpty && targetNicks.isEmpty) || _isDisposed) return;
      List<dynamic> res = const [];
      if (targetIds.isNotEmpty) {
        res = await _supabase
            .from('profiles')
            .select(
                'id, nickname, avatar_url, dynamic_avatar_url, active_avatar_type, monthly_card_days, is_monthly_active')
            .inFilter('id', targetIds);
      }
      if (res.isEmpty && targetNicks.isNotEmpty) {
        res = await _supabase
            .from('profiles')
            .select(
                'id, nickname, avatar_url, dynamic_avatar_url, active_avatar_type, monthly_card_days, is_monthly_active')
            .inFilter('nickname', targetNicks);
      }
      if (_isDisposed || !mounted) return;
      for (var p in res) {
        final Map pm = p as Map;
        final String pid = (pm['id'] ?? '').toString().trim();
        final String nick = (pm['nickname'] ?? '').toString().trim();
        if (pid.isNotEmpty) _profilesByTarget[pid] = pm;
        if (nick.isNotEmpty) {
          _profilesByTarget[nick] = pm;
          for (var c in _chatCardsData) {
            if (c is Map && c['isGroup'] != true) {
              if ((c['targetUid'] ?? '').toString().trim() == pid &&
                  (c['title'] ?? '').toString().trim() == pid) {
                c['title'] = nick;
              }
            }
          }
        }
      }
    } catch (_) {}
  }

  String _resolveGroupCardAvatarUrl(Map card) {
    final String direct = (card['groupAvatarUrl'] ??
            card['avatar_url'] ??
            card['cover_url'] ??
            '')
        .toString()
        .trim();
    if (direct.isNotEmpty) return direct;
    final Map raw = (card['rawGroup'] is Map) ? (card['rawGroup'] as Map) : {};
    for (final field in [
      'avatar_url',
      'group_avatar_url',
      'cover_url',
      'image_url',
    ]) {
      final String val = (raw[field] ?? '').toString().trim();
      if (val.isNotEmpty) return val;
    }
    return '';
  }

  String _resolveCardAvatarUrl(Map card) {
    if (card['isGroup'] == true) {
      return _resolveGroupCardAvatarUrl(card);
    }
    final String tUid = (card['targetUid'] ?? '').toString().trim();
    final String title = (card['title'] ?? '').toString().trim();
    if (tUid.isNotEmpty && _profilesByTarget[tUid] is Map) {
      return _shared.resolveUserAvatarUrl(_profilesByTarget[tUid] as Map);
    }
    if (title.isNotEmpty && _profilesByTarget[title] is Map) {
      return _shared.resolveUserAvatarUrl(_profilesByTarget[title] as Map);
    }
    return '';
  }

  Widget _buildFullCardAvatarBackground(Map card) {
    final bool isGroup = card['isGroup'] == true;
    final String avatarUrl = _resolveCardAvatarUrl(card);
    return Positioned.fill(
      child: avatarUrl.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: avatarUrl,
              fit: BoxFit.cover,
              memCacheWidth: 220,
              memCacheHeight: 260,
              fadeInDuration: Duration.zero,
              fadeOutDuration: Duration.zero,
              placeholder: (_, __) => _buildFallbackFullAvatar(isGroup),
              errorWidget: (_, __, ___) => _buildFallbackFullAvatar(isGroup),
            )
          : _buildFallbackFullAvatar(isGroup),
    );
  }

  Widget _buildFallbackFullAvatar(bool isGroup) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isGroup
              ? const [Color(0xFF1E2838), Color(0xFF111520)]
              : const [Color(0xFF151C2B), Color(0xFF0E131E)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Center(
        child: Icon(
          isGroup ? Icons.groups_rounded : Icons.person_rounded,
          color: (isGroup ? _neonYellow : _neonBlue).withValues(alpha: 0.28),
          size: 38,
        ),
      ),
    );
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

  bool _isGroupDismissedOrExpired(Map row) {
    final String statusVal = (row['status'] ?? '').toString();
    if (row['is_dismissed'] == true || statusVal == 'dismissed') {
      return true;
    }
    final String dateStr = (row['event_date'] ?? '').toString();
    final String timeStr = (row['start_time'] ?? '').toString();
    final dt = _parseEventDateTime(dateStr, timeStr);
    if (dt == null) return false;
    final expireTime = dt.add(const Duration(hours: 6));
    return !DateTime.now().isBefore(expireTime);
  }

  bool _isCardDismissed(Map card) {
    if (card['isGroup'] != true) return false;
    if (card['isDismissed'] == true) return true;
    final Map raw = (card['rawGroup'] is Map) ? (card['rawGroup'] as Map) : {};
    if (raw.isNotEmpty) {
      return _isGroupDismissedOrExpired(raw);
    }
    return false;
  }

  bool _isCurrentUserIdMatch(String candidate) {
    if (!_isLoggedIn) return false;
    final String clean = candidate.trim();
    if (clean.isEmpty) return false;
    if (_currentUserId.isNotEmpty && clean == _currentUserId) return true;
    if (_shared.currentUserId.trim().isNotEmpty &&
        clean == _shared.currentUserId.trim()) {
      return true;
    }
    return false;
  }

  bool _isUserInGroupMembers(Map row) {
    if (!_isLoggedIn) return false;
    final String myName = _shared.currentUserName.trim();
    final rawMembers = row['group_members'];
    if (rawMembers is List) {
      for (var m in rawMembers) {
        if (m is Map) {
          final String uid =
              (m['userId'] ?? m['user_id'] ?? '').toString().trim();
          final String name = (m['name'] ?? '').toString().trim();
          if (_isCurrentUserIdMatch(uid) ||
              (uid.isEmpty && myName.isNotEmpty && name == myName)) {
            return true;
          }
        }
      }
    }
    final String gid = (row['id'] ?? '').toString().trim();
    if (gid.isNotEmpty) {
      final cache = _shared.getOrCreateGroupJoinState(gid);
      final List cachedMembers = (cache['members'] as List?) ?? const [];
      for (var m in cachedMembers) {
        if (m is Map) {
          final String uid =
              (m['userId'] ?? m['user_id'] ?? '').toString().trim();
          final String name = (m['name'] ?? '').toString().trim();
          if (_isCurrentUserIdMatch(uid) ||
              (uid.isEmpty && myName.isNotEmpty && name == myName)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  void _mergeLocalKnownGroupsIntoCards(Set<String> activeValidGroupKeys) {
    final latestRow = _shared.getLatestGroupRow('');
    if (latestRow != null) {
      final String gid = (latestRow['id'] ?? '').toString().trim();
      final String gName = (latestRow['group_name'] ?? '').toString().trim();
      if (gName.isNotEmpty &&
          !((gid.isNotEmpty && _shared.isGroupBlocked(gid)) ||
              _shared.isGroupBlocked(gName))) {
        activeValidGroupKeys.add(gid.isNotEmpty ? 'grp_$gid' : 'grp_$gName');
        final bool exists = _chatCardsData.any((c) =>
            c is Map &&
            c['isGroup'] == true &&
            ((gid.isNotEmpty && (c['groupId'] ?? '').toString() == gid) ||
                (c['title'] ?? '').toString() == gName));
        if (!exists) {
          _chatCardsData.add({
            'id': gid.isNotEmpty ? 'grp_$gid' : 'grp_$gName',
            'groupId': gid,
            'groupAvatarUrl': (latestRow['cover_url'] ?? '').toString().trim(),
            'title': gName,
            'subtitle': '歡迎加入群組',
            'time': '',
            'lastTimestamp': DateTime.now().millisecondsSinceEpoch,
            'memberCount': '${(latestRow['enrolled_count'] as int?) ?? 1}人',
            'isGroup': true,
            'isDismissed': false,
            'hasUnread': false,
            'isPinned': false,
            'isMuted': false,
            'isCleared': false,
            'tag': '群組',
            'rawGroup': latestRow,
          });
        }
      }
    }
  }

  Future<void> _loadProfileGroupsToChatCards() async {
    if (!_isLoggedIn) return;
    try {
      final res = await _supabase
          .from('groups')
          .select(
              'id, group_name, creator_id, group_members, enrolled_count, cover_url, event_date, start_time, is_dismissed, status')
          .order('created_at', ascending: false);
      if (_isDisposed || !mounted) return;
      final List rows = res as List;
      final Set<String> activeValidGroupKeys = {};
      for (var item in rows) {
        final Map row = item as Map;
        final String gName = (row['group_name'] ?? '').toString().trim();
        final String gid = (row['id'] ?? '').toString().trim();
        if (gName.isEmpty) continue;
        if ((gid.isNotEmpty && _shared.isGroupBlocked(gid)) ||
            _shared.isGroupBlocked(gName)) {
          _chatCardsData.removeWhere((c) =>
              c is Map &&
              c['isGroup'] == true &&
              ((gid.isNotEmpty && (c['groupId'] ?? '').toString() == gid) ||
                  (c['title'] ?? '').toString() == gName));
          continue;
        }
        final String creator = (row['creator_id'] ?? '').toString().trim();
        final bool isCreator = _isCurrentUserIdMatch(creator);
        final bool isMember = _isUserInGroupMembers(row);
        if (!isCreator && !isMember) continue;
        activeValidGroupKeys.add(gid.isNotEmpty ? 'grp_$gid' : 'grp_$gName');
        final bool dismissed = _isGroupDismissedOrExpired(row);
        final int enrolled = (row['enrolled_count'] as int?) ?? 1;
        final String coverUrl = (row['cover_url'] ?? '').toString().trim();
        Map? existingCard;
        for (var existing in _chatCardsData) {
          final Map m = existing as Map;
          if (m['isGroup'] == true &&
              ((m['title'] ?? '').toString() == gName ||
                  (gid.isNotEmpty && (m['groupId'] ?? '').toString() == gid))) {
            existingCard = m;
            break;
          }
        }
        if (existingCard != null) {
          existingCard['isDismissed'] = dismissed;
          existingCard['groupId'] = gid;
          existingCard['memberCount'] = '$enrolled人';
          existingCard['groupAvatarUrl'] = coverUrl;
          existingCard['rawGroup'] = row;
        } else {
          _chatCardsData.add({
            'id': gid.isNotEmpty ? 'grp_$gid' : 'grp_$gName',
            'groupId': gid,
            'groupAvatarUrl': coverUrl,
            'title': gName,
            'subtitle': dismissed ? '群組已解散，可查看紀錄' : '歡迎加入群組',
            'time': '',
            'lastTimestamp': DateTime.now().millisecondsSinceEpoch,
            'memberCount': '$enrolled人',
            'isGroup': true,
            'isDismissed': dismissed,
            'hasUnread': false,
            'isPinned': false,
            'isMuted': false,
            'isCleared': false,
            'tag': '群組',
            'rawGroup': row,
          });
        }
      }
      _mergeLocalKnownGroupsIntoCards(activeValidGroupKeys);
      _chatCardsData.removeWhere((c) {
        if (c is! Map || c['isGroup'] != true) return false;
        final String cid = (c['id'] ?? '').toString().trim();
        final String gid = (c['groupId'] ?? '').toString().trim();
        final String title = (c['title'] ?? '').toString().trim();
        final String key = gid.isNotEmpty ? 'grp_$gid' : 'grp_$title';
        return !activeValidGroupKeys.contains(cid) &&
            !activeValidGroupKeys.contains(key);
      });
      _pruneBlockedGroupCards();
    } catch (e) {
      debugPrint('❌ 聊天大廳載入群組失敗: $e');
    }
  }

  Future<void> _initBannerVideos() async {
    final szCtrl =
        VideoPlayerController.asset('assets/images/SZ_chatroom.mp4');
    final hkCtrl =
        VideoPlayerController.asset('assets/images/Hk_chatroom.mp4');
    _szVideoController = szCtrl;
    _hkVideoController = hkCtrl;
    try {
      await szCtrl.initialize();
      await szCtrl.setLooping(true);
      await szCtrl.setVolume(0.0);
      if (!_isDisposed && mounted) {
        setState(() => _szVideoReady = true);
        if (_currentBannerIndex == 0) {
          await szCtrl.play();
        }
      }
    } catch (_) {
      if (!_isDisposed && mounted) setState(() => _szVideoReady = false);
    }
    try {
      await hkCtrl.initialize();
      await hkCtrl.setLooping(true);
      await hkCtrl.setVolume(0.0);
      if (!_isDisposed && mounted) {
        setState(() => _hkVideoReady = true);
        if (_currentBannerIndex == 1) {
          await hkCtrl.play();
        }
      }
    } catch (_) {
      if (!_isDisposed && mounted) setState(() => _hkVideoReady = false);
    }
  }

  Future<void> _syncPlaybackForIndex(int activeIndex) async {
    if (_isDisposed) return;
    final sz = _szVideoController;
    if (_szVideoReady && sz != null && sz.value.isInitialized) {
      try {
        await sz.setLooping(true);
        if (activeIndex == 0) {
          if (!sz.value.isPlaying) await sz.play();
        } else {
          if (sz.value.isPlaying) await sz.pause();
        }
      } catch (_) {}
    }
    final hk = _hkVideoController;
    if (_hkVideoReady && hk != null && hk.value.isInitialized) {
      try {
        await hk.setLooping(true);
        if (activeIndex == 1) {
          if (!hk.value.isPlaying) await hk.play();
        } else {
          if (hk.value.isPlaying) await hk.pause();
        }
      } catch (_) {}
    }
  }

  void _startAutoSlideTimer() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (_isDisposed || !mounted || !_bannerPageController.hasClients) return;
      final nextIndex = (_currentBannerIndex + 1) % _liveRooms.length;
      try {
        _bannerPageController.animateToPage(
          nextIndex,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeInOutCubic,
        );
        _syncPlaybackForIndex(nextIndex);
      } catch (_) {}
    });
  }

  void _safeDisposeVideo(VideoPlayerController? ctrl) {
    if (ctrl == null) return;
    try {
      ctrl.setVolume(0.0);
      ctrl.pause();
      ctrl.dispose();
    } catch (_) {}
  }

  @override
  void dispose() {
    _isDisposed = true;
    _shared.removeListener(_onSharedStateChanged);
    _autoSlideTimer?.cancel();
    _flyBannerTimer?.cancel();
    _bannerPageController.dispose();
    _safeDisposeVideo(_szVideoController);
    _safeDisposeVideo(_hkVideoController);
    _blinkController.dispose();
    _flyBannerController.dispose();
    super.dispose();
  }

  void _onSelectFilter(String opt) {
    setState(() {
      _filterType = opt;
      _blinkingFilter = opt;
    });
    _blinkController.forward(from: 0.0);
  }

  String _resolveCardSubtitle(Map item) {
    if (item['isCleared'] == true) {
      return '';
    }
    if (_isCardTargetRestricted(item)) {
      return '封鎖/拉黑鎖格中';
    }
    final String title = item['title'].toString();
    final bool isGroup = item['isGroup'] == true;
    final String cardKey = (item['id'] ?? title).toString();
    if (_latestCloudMsgByCardId[cardKey] is Map) {
      final String cloudText =
          ((_latestCloudMsgByCardId[cardKey] as Map)['text'] ?? '').toString();
      if (cloudText.isNotEmpty) {
        return _shared.formatChatPreviewText(cloudText);
      }
    }
    final List roomMsgs = _shared.getOrCreateRoomMessages(
      chatTitle: title,
      isGroup: isGroup,
    );
    if (roomMsgs.isNotEmpty) {
      final Map lastMsg = roomMsgs.last as Map;
      final String lastText = (lastMsg['text'] ?? '').toString();
      final String lastType =
          (lastMsg['type'] ?? lastMsg['msg_type'] ?? '').toString();
      if (lastText.isNotEmpty) {
        return _shared.formatChatPreviewText(lastText, msgType: lastType);
      }
    }
    return _shared.formatChatPreviewText((item['subtitle'] ?? '').toString());
  }

  String _resolveCardTime(Map item) {
    if (item['isCleared'] == true) {
      return '';
    }
    final String title = item['title'].toString();
    final bool isGroup = item['isGroup'] == true;
    final String cardKey = (item['id'] ?? title).toString();
    if (_latestCloudMsgByCardId[cardKey] is Map) {
      final String cloudTime =
          ((_latestCloudMsgByCardId[cardKey] as Map)['time'] ?? '')
              .toString()
              .trim();
      if (cloudTime.isNotEmpty) {
        return cloudTime;
      }
    }
    final List roomMsgs = _shared.getOrCreateRoomMessages(
      chatTitle: title,
      isGroup: isGroup,
    );
    if (roomMsgs.isNotEmpty) {
      final Map lastMsg = roomMsgs.last as Map;
      final String msgTime = (lastMsg['time'] ?? '').toString().trim();
      if (msgTime.isNotEmpty) {
        return msgTime;
      }
    }
    return (item['time'] ?? '').toString().trim();
  }

  int _effectiveSortTimestamp(Map item) {
    if (item['isCleared'] == true) return 0;
    final int rawTs = (item['lastTimestamp'] as int?) ?? 0;
    if (rawTs > 0) return rawTs;
    final String title = item['title'].toString();
    final bool isGroup = item['isGroup'] == true;
    final String cardKey = (item['id'] ?? title).toString();
    if (_latestCloudMsgByCardId[cardKey] is Map) {
      final int cloudTs = _extractFullTimestamp(
        _latestCloudMsgByCardId[cardKey] as Map,
        fallbackClock: _resolveCardTime(item),
      );
      if (cloudTs > 0) {
        item['lastTimestamp'] = cloudTs;
        return cloudTs;
      }
    }
    final List roomMsgs = _shared.getOrCreateRoomMessages(
      chatTitle: title,
      isGroup: isGroup,
    );
    if (roomMsgs.isNotEmpty && roomMsgs.last is Map) {
      final Map lastMsg = roomMsgs.last as Map;
      final int msgTs = _extractFullTimestamp(
        lastMsg,
        fallbackClock: (lastMsg['time'] ?? '').toString(),
      );
      if (msgTs > 0) {
        item['lastTimestamp'] = msgTs;
        return msgTs;
      }
    }
    final int fallback = _parseClockFallbackToTodayMs(_resolveCardTime(item));
    if (fallback > 0) {
      item['lastTimestamp'] = fallback;
    }
    return fallback;
  }

  List _baseFilteredCards() {
    if (!_isLoggedIn) return const [];
    final List list = [];
    for (var rawItem in _chatCardsData) {
      final Map item = rawItem as Map;
      if (_isGroupBlockedCard(item)) continue;
      final bool isGroup = item['isGroup'] == true;
      final bool hasUnread = item['hasUnread'] == true;
      if (_filterType == '組局群聊' && !isGroup) continue;
      if (_filterType == '私聊搭子' && isGroup) continue;
      if (_filterType == '未讀優先' && !hasUnread) continue;
      list.add(item);
    }
    return list;
  }

  List get _activeSortedCards {
    final List list = [];
    for (var raw in _baseFilteredCards()) {
      final Map item = raw as Map;
      if (!_isCardDismissed(item)) {
        list.add(item);
      }
    }
    list.sort((a, b) {
      final Map mA = a as Map;
      final Map mB = b as Map;
      final int pinA = (mA['isPinned'] == true) ? 1 : 0;
      final int pinB = (mB['isPinned'] == true) ? 1 : 0;
      if (pinA != pinB) return pinB.compareTo(pinA);
      final int tsA = _effectiveSortTimestamp(mA);
      final int tsB = _effectiveSortTimestamp(mB);
      if (tsA != tsB) return tsB.compareTo(tsA);
      return (mA['id'] ?? mA['title'] ?? '')
          .toString()
          .compareTo((mB['id'] ?? mB['title'] ?? '').toString());
    });
    return list;
  }

  List get _dismissedSortedCards {
    final List list = [];
    for (var raw in _baseFilteredCards()) {
      final Map item = raw as Map;
      if (_isCardDismissed(item)) {
        list.add(item);
      }
    }
    list.sort((a, b) {
      final int tsA = _effectiveSortTimestamp(a as Map);
      final int tsB = _effectiveSortTimestamp(b as Map);
      if (tsA != tsB) return tsB.compareTo(tsA);
      return (a['id'] ?? a['title'] ?? '')
          .toString()
          .compareTo((b['id'] ?? b['title'] ?? '').toString());
    });
    return list;
  }

  void _confirmAndDeleteAllDismissedCards(List dismissedList) {
    final int count = dismissedList.length;
    if (count == 0) return;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF151C2B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _neonYellow.withValues(alpha: 0.35)),
        ),
        title: const Text(
          '確認一鍵刪除全部',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: _thinWeight,
          ),
        ),
        content: Text(
          '確定要一次刪除全部 $count 個已解散群組嗎？刪除後將從列表移除。',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12.5,
            height: 1.45,
            fontWeight: _thinWeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消',
                style: TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF282810),
              side: const BorderSide(color: _neonYellow),
            ),
            onPressed: () {
              Navigator.pop(dialogContext);
              setState(() {
                _chatCardsData.removeWhere(
                    (item) => item is Map && _isCardDismissed(item));
                _isDismissedSectionExpanded = false;
              });
              _shared.showTechBanner(
                '已刪除全部已解散群組',
                accentColor: _neonYellow,
              );
            },
            child: const Text(
              '確認全部刪除',
              style: TextStyle(
                color: _neonYellow,
                fontWeight: _thinWeight,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCardActionSheet(Map card) {
    final bool isPinned = card['isPinned'] == true;
    final bool isMuted = card['isMuted'] == true;
    final bool hasUnread = card['hasUnread'] == true;
    final bool dismissed = _isCardDismissed(card);
    final String title = card['title'].toString();
    final String gid = (card['groupId'] ?? '').toString();
    final bool isGroup = card['isGroup'] == true;
    final String targetUid = (card['targetUid'] ?? '').toString();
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
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: _neonBlue.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Text(
                  dismissed ? '已解散群組「$title」' : '管理「$title」對話',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: _thinWeight,
                  ),
                ),
              ),
              Divider(color: _neonBlue.withValues(alpha: 0.18), height: 16),
              if (dismissed) ...[
                ListTile(
                  leading: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: _neonYellow,
                    size: 20,
                  ),
                  title: const Text(
                    '查看群組聊天紀錄',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: _thinWeight),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _openChatDetailWithSync(
                      card: card,
                      groupId: gid.isNotEmpty ? gid : null,
                      chatTitle: title,
                      targetUid: targetUid,
                      isGroup: isGroup,
                      isDismissed: true,
                    );
                  },
                ),
              ] else ...[
                ListTile(
                  leading: Icon(
                    isPinned
                        ? Icons.vertical_align_bottom_rounded
                        : Icons.vertical_align_top_rounded,
                    color: _neonBlue,
                    size: 20,
                  ),
                  title: Text(
                    isPinned ? '取消置頂' : '聊天置頂',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: _thinWeight),
                  ),
                  onTap: () {
                    setState(() => card['isPinned'] = !isPinned);
                    Navigator.pop(context);
                  },
                ),
                ListTile(
                  leading: Icon(
                    isMuted
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_off_rounded,
                    color: _neonYellow,
                    size: 20,
                  ),
                  title: Text(
                    isMuted ? '開啟通知' : '新訊息免打擾',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: _thinWeight),
                  ),
                  onTap: () {
                    setState(() => card['isMuted'] = !isMuted);
                    Navigator.pop(context);
                  },
                ),
                ListTile(
                  leading: Icon(
                    hasUnread
                        ? Icons.mark_chat_read_rounded
                        : Icons.mark_chat_unread_rounded,
                    color: Colors.white70,
                    size: 20,
                  ),
                  title: Text(
                    hasUnread ? '標記為已讀' : '標記為未讀',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: _thinWeight),
                  ),
                  onTap: () {
                    setState(() => card['hasUnread'] = !hasUnread);
                    Navigator.pop(context);
                  },
                ),
                Divider(color: _neonBlue.withValues(alpha: 0.18), height: 12),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  title: const Text(
                    '刪除對話內容（常駐保留並排最後）',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 13.5,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  onTap: () {
                    _shared.clearRoomMessages(
                        chatTitle: title, isGroup: isGroup);
                    final String cardKey = (card['id'] ?? title).toString();
                    _latestCloudMsgByCardId.remove(cardKey);
                    setState(() {
                      card['isCleared'] = true;
                      card['subtitle'] = '';
                      card['time'] = '';
                      card['hasUnread'] = false;
                      card['lastTimestamp'] = 0;
                    });
                    Navigator.pop(context);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openChatDetailWithSync({
    Map? card,
    String? groupId,
    required String chatTitle,
    String targetUid = '',
    required bool isGroup,
    required bool isDismissed,
  }) async {
    if (!_isLoggedIn) {
      await _openAuthFromChat();
      return;
    }
    final popped = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatDetailScreen(
          groupId: groupId,
          chatTitle: chatTitle,
          targetUid: targetUid,
          isGroup: isGroup,
          isDismissed: isDismissed,
        ),
      ),
    );
    if (_isDisposed || !mounted) return;
    if (popped == true && isGroup) {
      _chatCardsData.removeWhere((c) =>
          c is Map &&
          c['isGroup'] == true &&
          (((groupId ?? '').isNotEmpty &&
                  (c['groupId'] ?? '').toString() == groupId) ||
              (c['title'] ?? '').toString() == chatTitle));
      _pruneBlockedGroupCards();
      setState(() {});
      return;
    }
    if (card != null) {
      setState(() {
        card['isCleared'] = false;
        card['hasUnread'] = false;
      });
    }
    _bootstrapActiveUserChats();
  }

  Future<void> _openNotificationsFromChat() async {
    if (_isDisposed || !mounted) return;
    if (!_isLoggedIn) {
      await _openAuthFromChat();
      if (_isDisposed || !mounted || !_isLoggedIn) return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const NotificationsScreen()),
    );
    if (!_isDisposed && mounted) {
      setState(() {});
    }
  }

  Widget _buildNotificationBellButton() {
    final int unread = _isLoggedIn ? _shared.unreadNotificationCount : 0;
    final String badgeText = unread > 99 ? '99+' : '$unread';
    return Tooltip(
      message: '通知中心',
      child: IconButton(
        onPressed: _openNotificationsFromChat,
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              unread > 0
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              color: _neonBlue,
              size: 22,
            ),
            if (unread > 0)
              Positioned(
                right: -6,
                top: -5,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4.5,
                    vertical: 1.5,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  decoration: BoxDecoration(
                    color: _neonRed,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.black, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: _neonRed.withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    badgeText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  double _computeUnderlineOpacity(String opt) {
    final bool isSelected = _filterType == opt;
    if (!isSelected) return 0.0;
    if (_blinkingFilter != opt || !_blinkController.isAnimating) {
      return 1.0;
    }
    final t = _blinkController.value;
    if (t < 0.75) {
      final wave = (t / 0.75) * 6.0;
      return (0.5 + 0.5 * (1.0 - (wave % 2.0 - 1.0).abs())).clamp(0.15, 1.0);
    }
    return 1.0;
  }

  Widget _buildDualCityLiveBanner(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        height: 170,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: _neonBlue.withValues(alpha: 0.18),
              blurRadius: 10,
              spreadRadius: 0.5,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _bannerPageController,
                itemCount: _liveRooms.length,
                onPageChanged: (index) {
                  setState(() => _currentBannerIndex = index);
                  _syncPlaybackForIndex(index);
                  _startAutoSlideTimer();
                },
                itemBuilder: (context, index) {
                  final Map room = _liveRooms[index] as Map;
                  final String key = room['key'].toString();
                  final List colors = room['fallbackColors'] as List;
                  final bool isSz = key == 'sz';
                  final bool ready = isSz ? _szVideoReady : _hkVideoReady;
                  final VideoPlayerController? controller =
                      isSz ? _szVideoController : _hkVideoController;
                  return ready &&
                          controller != null &&
                          controller.value.isInitialized
                      ? SizedBox.expand(
                          child: FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width: controller.value.size.width,
                              height: controller.value.size.height,
                              child: VideoPlayer(controller),
                            ),
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                colors[0] as Color,
                                colors[1] as Color,
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.location_city_rounded,
                              size: 80,
                              color: Colors.white24,
                            ),
                          ),
                        );
                },
              ),
              Positioned(
                bottom: 10,
                right: 14,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(_liveRooms.length, (i) {
                    final bool active = _currentBannerIndex == i;
                    return Container(
                      width: active ? 16 : 6,
                      height: 6,
                      margin: const EdgeInsets.only(left: 5),
                      decoration: BoxDecoration(
                        color: active ? _neonBlue : Colors.white24,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGuestChatPromptCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      decoration: BoxDecoration(
        color: const Color(0xFF151C2B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _neonBlue.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          const Icon(Icons.lock_outline_rounded, color: _neonBlue, size: 32),
          const SizedBox(height: 10),
          const Text(
            '登入後查看你的好友私聊與組局群聊',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              fontWeight: _thinWeight,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '目前為遊客瀏覽模式，可先於廣場與組局短片自由滑動',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11.5,
              fontWeight: _thinWeight,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF102433),
              side: const BorderSide(color: _neonBlue),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
            ),
            onPressed: _openAuthFromChat,
            child: const Text(
              '前往登入 / 註冊',
              style: TextStyle(
                color: _neonBlue,
                fontSize: 13,
                fontWeight: _thinWeight,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDismissedCard(BuildContext context, Map item) {
    final String title = item['title'].toString();
    final String gid = (item['groupId'] ?? '').toString();
    final bool isGroup = item['isGroup'] == true;
    final String time = _resolveCardTime(item);
    return RepaintBoundary(
      child: GestureDetector(
        onTap: () => _openChatDetailWithSync(
          card: item,
          groupId: gid.isNotEmpty ? gid : null,
          chatTitle: title,
          isGroup: isGroup,
          isDismissed: true,
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFF101522),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _neonYellow.withValues(alpha: 0.35),
              width: 1.0,
            ),
          ),
          child: Stack(
            children: [
              _buildFullCardAvatarBackground(item),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withValues(alpha: 0.45),
                        Colors.black.withValues(alpha: 0.85),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '已解散',
                          style: TextStyle(
                            color: _neonYellow,
                            fontSize: 8.5,
                            fontWeight: _thinWeight,
                          ),
                        ),
                        if (time.isNotEmpty)
                          Text(
                            time,
                            style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 8.5,
                                fontWeight: _thinWeight),
                          ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: _thinWeight,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      '已解散（查看紀錄）',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 9.0,
                        height: 1.2,
                        fontWeight: _thinWeight,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDismissedSection(List dismissedList) {
    if (dismissedList.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF151C2B), Color(0xFF111520)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _neonYellow.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _isDismissedSectionExpanded =
                            !_isDismissedSectionExpanded;
                      });
                    },
                    child: Row(
                      children: [
                        const Icon(Icons.folder_off_outlined,
                            color: _neonYellow, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          '已解散群組 (${dismissedList.length})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: _thinWeight,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _isDismissedSectionExpanded ? '收起' : '展開',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 11.5,
                            fontWeight: _thinWeight,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          _isDismissedSectionExpanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          color: Colors.white60,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _confirmAndDeleteAllDismissedCards(dismissedList),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF282810),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: _neonYellow.withValues(alpha: 0.5)),
                    ),
                    child: const Text(
                      '一鍵刪除全部',
                      style: TextStyle(
                        color: _neonYellow,
                        fontSize: 10.5,
                        fontWeight: _thinWeight,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_isDismissedSectionExpanded) ...[
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: dismissedList.length,
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 0.85,
                ),
                itemBuilder: (context, index) {
                  final Map item = dismissedList[index] as Map;
                  return _buildDismissedCard(context, item);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDoubleLineTechBannerOverlay() {
    if (!_flyBannerVisible) return const SizedBox.shrink();
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _flyBannerController,
          builder: (context, _) {
            final double val = _flyBannerController.value;
            final double opacity = val.clamp(0.0, 1.0);
            final double scale = 0.85 + 0.15 * Curves.easeOutBack.transform(val);
            return Center(
              child: Opacity(
                opacity: opacity,
                child: Transform.scale(
                  scale: scale,
                  child: Container(
                    width: MediaQuery.of(context).size.width * 0.88,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF2A1018).withValues(alpha: 0.94),
                          const Color(0xFF151C2B).withValues(alpha: 0.94),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _neonRed.withValues(alpha: 0.85),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _neonRed.withValues(alpha: 0.35),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _flyBannerLine1,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                            shadows: [
                              Shadow(color: _neonRed, blurRadius: 10),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _flyBannerLine2,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFFFD700),
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.6,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 6),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List activeCards = _activeSortedCards;
    final List dismissedCards = _dismissedSortedCards;
    final filterOptions = ['全部', '組局群聊', '私聊搭子', '未讀優先'];
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
          automaticallyImplyLeading: false,
          centerTitle: true,
          title: const Text(
            '聊天',
            style: TextStyle(
              color: _neonBlue,
              fontSize: 18,
              fontWeight: _thinWeight,
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(
              color: _neonBlue.withValues(alpha: 0.25),
              height: 1,
            ),
          ),
          actions: [
            _buildNotificationBellButton(),
            const SizedBox(width: 8),
          ],
        ),
        body: Stack(
          children: [
            SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  AnimatedBuilder(
                    animation: _blinkController,
                    builder: (context, child) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 14),
                        child: Row(
                          children: filterOptions.map((opt) {
                            final bool isSelected = _filterType == opt;
                            final double underlineOpacity =
                                _computeUnderlineOpacity(opt);
                            final bool isGroupTab = opt == '組局群聊';
                            final Color tabColor =
                                isGroupTab ? _neonYellow : _neonBlue;
                            return Padding(
                              padding: const EdgeInsets.only(right: 20),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _onSelectFilter(opt),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.center,
                                  children: [
                                    AnimatedDefaultTextStyle(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      curve: Curves.easeOut,
                                      style: TextStyle(
                                        color: isSelected
                                            ? tabColor
                                            : Colors.white54,
                                        fontSize: isSelected ? 15.0 : 12.5,
                                        fontWeight: _thinWeight,
                                      ),
                                      child: Text(opt),
                                    ),
                                    const SizedBox(height: 5),
                                    Opacity(
                                      opacity: underlineOpacity,
                                      child: Container(
                                        width: isSelected ? 22 : 0,
                                        height: 2,
                                        decoration: BoxDecoration(
                                          color: tabColor,
                                          borderRadius:
                                              BorderRadius.circular(1),
                                          boxShadow: isSelected
                                              ? [
                                                  BoxShadow(
                                                    color: tabColor
                                                        .withValues(
                                                      alpha: 0.75 *
                                                          underlineOpacity,
                                                    ),
                                                    blurRadius: 6,
                                                    spreadRadius: 0.5,
                                                  ),
                                                ]
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      );
                    },
                  ),
                  _buildDualCityLiveBanner(context),
                  const SizedBox(height: 16),
                  if (!_isLoggedIn)
                    _buildGuestChatPromptCard()
                  else if (activeCards.isEmpty && dismissedCards.isEmpty)
                    Container(
                      height: 160,
                      alignment: Alignment.center,
                      child: const Text(
                        '沒有符合條件的對話',
                        style: TextStyle(
                            color: Colors.white38,
                            fontSize: 13,
                            fontWeight: _thinWeight),
                      ),
                    )
                  else if (activeCards.isNotEmpty)
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: activeCards.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: 0.85,
                      ),
                      itemBuilder: (context, index) {
                        final Map item = activeCards[index] as Map;
                        return _buildCompactFourColumnChatCard(context, item);
                      },
                    ),
                  if (_isLoggedIn) _buildDismissedSection(dismissedCards),
                  const SizedBox(height: 40),
                ],
              ),
            ),
            _buildDoubleLineTechBannerOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactFourColumnChatCard(BuildContext context, Map item) {
    final String title = item['title'].toString();
    final String gid = (item['groupId'] ?? '').toString();
    final bool isGroup = item['isGroup'] == true;
    final bool isDismissed = _isCardDismissed(item);
    final bool isRestricted = _isCardTargetRestricted(item);
    final String subtitle =
        isDismissed ? '已解散（點選查看紀錄）' : _resolveCardSubtitle(item);
    final String time = _resolveCardTime(item);
    final String tag = isDismissed
        ? '已解散'
        : (isRestricted ? '封鎖/拉黑' : (item['tag'] ?? '').toString());
    final bool hasUnread = !isRestricted && item['hasUnread'] == true;
    final bool isPinned = !isDismissed && item['isPinned'] == true;
    final bool isMuted = item['isMuted'] == true;
    final String targetUid = (item['targetUid'] ?? '').toString();
    final Color accentColor =
        isGroup ? _neonYellow : (isRestricted ? _neonRed : _neonBlue);

    final Widget cardBody = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDismissed
            ? const Color(0xFF101522)
            : (isPinned ? const Color(0xFF1E2838) : const Color(0xFF151C2B)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDismissed
              ? Colors.white24
              : (isPinned
                  ? _neonYellow.withValues(alpha: 0.65)
                  : accentColor.withValues(alpha: isRestricted ? 0.7 : 0.28)),
          width: (isPinned || isRestricted) ? 1.3 : 1.0,
        ),
      ),
      child: Stack(
        children: [
          _buildFullCardAvatarBackground(item),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.42),
                    Colors.black.withValues(alpha: 0.18),
                    Colors.black.withValues(alpha: 0.84),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4.5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: isRestricted
                            ? _neonRed.withValues(alpha: 0.88)
                            : Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isRestricted
                              ? Colors.white70
                              : accentColor.withValues(alpha: 0.45),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          color: isDismissed
                              ? Colors.white54
                              : (isRestricted ? Colors.white : accentColor),
                          fontSize: isRestricted ? 7.8 : 8.5,
                          fontWeight:
                              isRestricted ? FontWeight.bold : _thinWeight,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (time.isNotEmpty)
                      Text(
                        time,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 8.5,
                          fontWeight: _thinWeight,
                        ),
                      ),
                    if (hasUnread) ...[
                      const SizedBox(width: 4),
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _neonYellow,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.black54, width: 0.8),
                        ),
                      ),
                    ],
                  ],
                ),
                const Spacer(),
                Text(
                  title,
                  style: TextStyle(
                    color: isDismissed ? Colors.white60 : Colors.white,
                    fontSize: 11.5,
                    fontWeight: _thinWeight,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: isRestricted
                        ? _neonRed.withValues(alpha: 0.95)
                        : Colors.white70,
                    fontSize: isRestricted ? 8.5 : 9.2,
                    height: 1.2,
                    fontWeight: _thinWeight,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (isMuted)
                      const Icon(
                        Icons.notifications_off_rounded,
                        color: Colors.white54,
                        size: 11,
                      ),
                    const Spacer(),
                    if (isPinned)
                      const Icon(
                        Icons.push_pin_rounded,
                        color: _neonYellow,
                        size: 11,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return RepaintBoundary(
      child: GestureDetector(
        onTap: () {
          if (isRestricted) {
            _triggerRestrictedCustomBanner(item);
            return;
          }
          _openChatDetailWithSync(
            card: item,
            groupId: gid.isNotEmpty ? gid : null,
            chatTitle: title,
            targetUid: targetUid,
            isGroup: isGroup,
            isDismissed: isDismissed,
          );
        },
        onLongPress: () => _showCardActionSheet(item),
        child: cardBody,
      ),
    );
  }
}