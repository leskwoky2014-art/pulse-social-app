import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'features/chahua_avatar/chahua_avatar.dart';
import 'services/location_service.dart';

class AppSharedState extends ChangeNotifier {
  AppSharedState._();
  static final AppSharedState instance = AppSharedState._();
  final SupabaseClient _supabase = Supabase.instance.client;
  static const String _prefsKeyUserId = 'persisted_user_id_v1';
  static const String _prefsKeyUserName = 'persisted_user_name_v1';
  static const String _prefsKeyExplicitLogout = 'persisted_explicit_logout_v1';
  static const String _prefsKeyAvatarPrefix = 'persisted_chahua_avatar_v1_';

  String currentUserId = '';
  String currentUserName = '遊客';
  String currentUserAvatarUrl = '';
  String currentUserCity = '香港';
  int pointsBalance = 0;
  AvatarConfig currentAvatarConfig = const AvatarConfig();
  int fashionPoints = AvatarCatalog.starterFashionPoints;
  final Set<String> ownedAvatarSkus = {...AvatarCatalog.defaultOwnedSkus};
  bool hasLoadedAvatarProfile = false;
  int monthlyCardDays = 0;
  bool isMonthlyCardActive = false;
  bool hasUnlockedStickerPack = false;
  String userMbti = '';
  bool isSquareActive = true;
  bool _hasRestoredSession = false;

  bool notifyAll = true;
  bool notifyFriendRequest = true;
  bool notifyFollow = true;
  bool notifyGroupMessage = true;
  bool notifyDirectMessage = true;
  bool notifyNewActivity = true;
  final List<Map<String, dynamic>> userNotifications = <Map<String, dynamic>>[];
  RealtimeChannel? _notificationChannel;
  String _notificationChannelUid = '';

  bool isNotificationCategoryEnabled(String category) {
    if (!notifyAll) return false;
    switch (category.trim()) {
      case 'friend_request':
        return notifyFriendRequest;
      case 'follow':
        return notifyFollow;
      case 'group_message':
        return notifyGroupMessage;
      case 'direct_message':
        return notifyDirectMessage;
      case 'new_activity':
        return notifyNewActivity;
      default:
        return true;
    }
  }

  int get unreadNotificationCount => userNotifications
      .where((n) =>
          n['is_read'] != true &&
          isNotificationCategoryEnabled((n['category'] ?? '').toString()))
      .length;

  final String sessionGuestId =
      'guest_${DateTime.now().millisecondsSinceEpoch}';
  final Set<String> squareReadPostIds = <String>{};
  // 已解鎖的小表情包 / 短片圖標 ID（neon_main 預設免費）
  final Set<String> unlockedEmojiPackIds = <String>{'neon_main'};
  final List purchaseRecordsList = [];

  bool get isAuthenticated => currentUserId.trim().isNotEmpty;
  bool get isGuestMode => !isAuthenticated;

  List<bool> paidFriendSlotsUnlocked = [false, false, false, false, false];
  final Map<String, DateTime> friendExpiresAtByUid = {};
  final Set<String> blockedUserIds = <String>{};
  final Set<String> blacklistedUserIds = <String>{};
  final Set<String> blockedGroupIds = <String>{};

  void Function(String message, {Duration holdDuration, Color accentColor})?
      onTechBannerRequested;

  void showTechBanner(
    String message, {
    Duration holdDuration = const Duration(seconds: 2),
    Color accentColor = const Color(0xFF00E5FF),
  }) {
    onTechBannerRequested?.call(
      message,
      holdDuration: holdDuration,
      accentColor: accentColor,
    );
  }

  bool isPackUnlocked(String packId) {
    final String clean = packId.trim();
    if (clean.isEmpty || clean == 'neon_main') return true;
    return unlockedEmojiPackIds.contains(clean);
  }

  Future<bool> recordPurchaseAndUnlockPack({
    required String itemType, // 例如 'emoji_pack' 或 'video_sticker'
    required String itemId,
    required String itemName,
    required int pointsCost,
  }) async {
    final String cleanId = itemId.trim();
    final String cleanName = itemName.trim();
    final int safeCost = pointsCost < 0 ? 0 : pointsCost;
    if (cleanId.isEmpty) return false;
    if (pointsBalance < safeCost) return false;

    pointsBalance -= safeCost;
    unlockedEmojiPackIds.add(cleanId);

    final Map<String, dynamic> recordItem = {
      'id': 'pur_${DateTime.now().microsecondsSinceEpoch}',
      'item_type': itemType.trim().isNotEmpty ? itemType.trim() : 'emoji_pack',
      'item_id': cleanId,
      'item_name': cleanName.isNotEmpty ? cleanName : cleanId,
      'points_cost': safeCost,
      'created_at': DateTime.now().toIso8601String(),
    };
    purchaseRecordsList.insert(0, recordItem);
    _safeNotifyListeners();

    final String uid = resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return true;

    try {
      await _supabase.from('profiles').update({
        'points': pointsBalance,
        'unlocked_emoji_packs': unlockedEmojiPackIds.toList(),
      }).eq('id', uid);
    } catch (_) {
      try {
        await _supabase
            .from('profiles')
            .update({'points': pointsBalance}).eq('id', uid);
      } catch (e) {
        debugPrint('ℹ️ [AppSharedState] 更新點數略過: $e');
      }
    }

    try {
      await _supabase.from('purchase_records').insert({
        'id': recordItem['id'],
        'user_id': uid,
        'item_type': recordItem['item_type'],
        'item_id': cleanId,
        'item_name': recordItem['item_name'],
        'points_cost': safeCost,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 寫入 purchase_records 略過: $e');
    }
    return true;
  }

  Future<void> fetchPurchaseRecordsFromSupabase() async {
    final String uid = resolveActiveUserIdentity().trim();
    if (uid.isEmpty) {
      purchaseRecordsList.clear();
      _safeNotifyListeners();
      return;
    }
    try {
      final rows = await _supabase
          .from('purchase_records')
          .select()
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(60);
      purchaseRecordsList
        ..clear()
        ..addAll(
          (rows as List)
              .whereType()
              .map((r) => Map<String, dynamic>.from(r)),
        );
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 讀取 purchase_records 略過: $e');
    }
  }

  Future<void> persistLoginSession({
    required String uid,
    required String name,
    bool explicitLogout = false,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String cleanUid = uid.trim();
      final String cleanName = name.trim();
      if (cleanUid.isEmpty || explicitLogout) {
        await prefs.remove(_prefsKeyUserId);
        await prefs.remove(_prefsKeyUserName);
        await prefs.setBool(_prefsKeyExplicitLogout, explicitLogout);
      } else {
        await prefs.setString(_prefsKeyUserId, cleanUid);
        if (cleanName.isNotEmpty) {
          await prefs.setString(_prefsKeyUserName, cleanName);
        }
        await prefs.setBool(_prefsKeyExplicitLogout, false);
      }
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 儲存登入狀態略過: $e');
    }
  }

  Future<void> clearPersistedLoginSession() async {
    await persistLoginSession(uid: '', name: '', explicitLogout: true);
  }

  Future<void> restoreLastLoginSession() async {
    if (_hasRestoredSession && isAuthenticated) {
      await initOrSyncWithSupabase(currentUserId, newName: currentUserName);
      return;
    }
    _hasRestoredSession = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool wasExplicitLogout =
          prefs.getBool(_prefsKeyExplicitLogout) ?? false;
      final String savedUid = (prefs.getString(_prefsKeyUserId) ?? '').trim();
      final String savedName = (prefs.getString(_prefsKeyUserName) ?? '').trim();
      final String authUid = (_supabase.auth.currentUser?.id ?? '').trim();
      final String targetUid =
          savedUid.isNotEmpty ? savedUid : (!wasExplicitLogout ? authUid : '');
      if (targetUid.isNotEmpty) {
        currentUserId = targetUid;
        if (savedName.isNotEmpty) {
          currentUserName = savedName;
        }
        await initOrSyncWithSupabase(
          targetUid,
          newName: savedName.isNotEmpty ? savedName : currentUserName,
        );
        _safeNotifyListeners();
      }
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 還原登入會話略過: $e');
    }
  }

  Future<bool> requireLoginForAction(
    BuildContext context, {
    required Widget authPage,
    String message = '請先登入或註冊帳號',
    VoidCallback? onAuthorized,
  }) async {
    if (isAuthenticated) {
      onAuthorized?.call();
      return true;
    }
    showTechBanner(message, accentColor: const Color(0xFFFFF01F));
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => authPage),
    );
    if (!context.mounted) return false;
    if (isAuthenticated || result == true) {
      await syncCurrentUserFromSession();
      onAuthorized?.call();
      return true;
    }
    return false;
  }

  void markSquarePostRead(String postId) {
    final cleanId = postId.trim();
    if (cleanId.isEmpty) return;
    if (squareReadPostIds.add(cleanId)) {
      _safeNotifyListeners();
    }
  }

  bool isSquarePostRead(String postId) {
    final cleanId = postId.trim();
    if (cleanId.isEmpty) return false;
    return squareReadPostIds.contains(cleanId);
  }

  Future<bool> syncFollowRelationToSupabase({
    required String targetUid,
    required String targetName,
    required bool isFollowed,
    String avatarUrl = '',
  }) async {
    final cleanUid = targetUid.trim();
    final cleanName = targetName.trim().isNotEmpty ? targetName.trim() : cleanUid;
    if (cleanUid.isEmpty) return false;
    recordFollowToggle(
      targetUid: cleanUid,
      targetName: cleanName,
      isNowFollowing: isFollowed,
      avatarUrl: avatarUrl,
    );
    final activeUid = resolveActiveUserIdentity().trim();
    if (activeUid.isEmpty) return true;
    try {
      if (isFollowed) {
        await _supabase.from('friend_relations').upsert({
          'id': 'fol_${activeUid}_$cleanUid',
          'from_user_id': activeUid,
          'to_user_id': cleanUid,
          'relation_type': 'follow',
          'status': 'accepted',
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
        final String myName = currentUserName.trim().isNotEmpty
            ? currentUserName.trim()
            : '用戶';
        unawaited(sendUserNotification(
          recipientId: cleanUid,
          category: 'follow',
          title: '$myName 關注了你',
          body: '點擊查看 $myName 的個人主頁',
          targetType: 'profile',
          targetId: activeUid,
          targetTitle: myName,
        ));
      } else {
        await _supabase
            .from('friend_relations')
            .delete()
            .eq('from_user_id', activeUid)
            .eq('to_user_id', cleanUid)
            .eq('relation_type', 'follow');
      }
      return true;
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 同步關注狀態至 Supabase 略過: $e');
      return false;
    }
  }

  Future<String> optimizeSquareVideoForUpload(String sourcePath) async {
    final clean = sourcePath.trim();
    if (clean.isEmpty || clean.startsWith('http') || kIsWeb) {
      return clean;
    }
    try {
      final f = File(clean);
      if (!await f.exists()) return clean;
      return clean;
    } catch (_) {
      return clean;
    }
  }

  void _safeNotifyListeners() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        notifyListeners();
      } catch (e) {
        debugPrint('ℹ️ [AppSharedState] notifyListeners 略過: $e');
      }
    });
  }

  String normalizeGroupId(String rawId, {String fallbackName = ''}) {
    String clean = rawId.trim();
    if (clean.startsWith('grp_')) {
      clean = clean.replaceFirst('grp_', '').trim();
    }
    if (clean.isNotEmpty) return clean;
    return fallbackName.trim();
  }

  String buildGroupRoomId(String rawId, {String fallbackName = ''}) {
    final String clean = normalizeGroupId(rawId, fallbackName: fallbackName);
    return clean.isEmpty ? '' : 'grp_$clean';
  }

  bool isUserBlocked(String targetUid) {
    final String clean = targetUid.trim();
    return clean.isNotEmpty && blockedUserIds.contains(clean);
  }

  bool isUserBlacklisted(String targetUid) {
    final String clean = targetUid.trim();
    return clean.isNotEmpty && blacklistedUserIds.contains(clean);
  }

  bool isUserRestricted(String targetUid) {
    final String clean = targetUid.trim();
    return clean.isNotEmpty &&
        (blockedUserIds.contains(clean) || blacklistedUserIds.contains(clean));
  }

  bool isGroupBlocked(String groupId) {
    final String norm = normalizeGroupId(groupId);
    if (norm.isEmpty) return false;
    if (blockedGroupIds.contains(norm) ||
        blockedGroupIds.contains('grp_$norm')) {
      return true;
    }
    return localExitedGroupsList.any((item) {
      if (item is! Map) return false;
      final String exNorm = normalizeGroupId((item['id'] ?? '').toString(),
          fallbackName: (item['name'] ?? '').toString());
      return exNorm.isNotEmpty && exNorm == norm;
    });
  }

  Future<void> hydrateModerationFromSupabase() async {
    final String viewerUid = resolveActiveUserIdentity().trim();
    if (viewerUid.isEmpty) {
      blockedUserIds.clear();
      blacklistedUserIds.clear();
      blockedGroupIds.clear();
      _safeNotifyListeners();
      return;
    }
    try {
      final relRes = await _supabase
          .from('friend_relations')
          .select('from_user_id, to_user_id, relation_type')
          .or('from_user_id.eq.$viewerUid,to_user_id.eq.$viewerUid')
          .inFilter('relation_type', ['block', 'blacklist', 'block_group']);
      blockedUserIds.clear();
      blacklistedUserIds.clear();
      blockedGroupIds.clear();
      for (final rel in (relRes as List)) {
        if (rel is! Map) continue;
        final String fromUid = (rel['from_user_id'] ?? '').toString().trim();
        final String toUid = (rel['to_user_id'] ?? '').toString().trim();
        final String rType = (rel['relation_type'] ?? '').toString().trim();
        if (rType == 'block_group') {
          if (fromUid == viewerUid && toUid.isNotEmpty) {
            final String normGid = normalizeGroupId(toUid);
            if (normGid.isNotEmpty) blockedGroupIds.add(normGid);
          }
        } else {
          final String peerUid = (fromUid == viewerUid) ? toUid : fromUid;
          if (peerUid.isNotEmpty) {
            if (rType == 'block') blockedUserIds.add(peerUid);
            if (rType == 'blacklist') blacklistedUserIds.add(peerUid);
          }
        }
      }
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 雙向同步封鎖與拉黑名單略過: $e');
    }
  }

  Future<bool> syncBlockGroupRelationToSupabase({
    required String groupId,
    String groupName = '',
    required bool isBlocked,
  }) async {
    final String normGid = normalizeGroupId(groupId, fallbackName: groupName);
    if (normGid.isEmpty) return false;
    final String viewerUid = resolveActiveUserIdentity().trim();
    if (isBlocked) {
      blockedGroupIds.add(normGid);
    } else {
      blockedGroupIds.remove(normGid);
      blockedGroupIds.remove('grp_$normGid');
    }
    _safeNotifyListeners();
    if (viewerUid.isEmpty) return true;
    try {
      if (isBlocked) {
        await _supabase.from('friend_relations').upsert({
          'id': 'blk_grp_${viewerUid}_$normGid',
          'from_user_id': viewerUid,
          'to_user_id': normGid,
          'relation_type': 'block_group',
          'status': 'accepted',
          'was_former_friend': false,
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      } else {
        await _supabase
            .from('friend_relations')
            .delete()
            .eq('from_user_id', viewerUid)
            .eq('to_user_id', normGid)
            .eq('relation_type', 'block_group');
      }
      return true;
    } catch (e) {
      debugPrint('❌ [AppSharedState] 群組封鎖狀態同步 Supabase 失敗: $e');
      return false;
    }
  }

  Future<bool> blockAndExitGroup({
    required String groupId,
    String groupName = '',
  }) async {
    final String cleanGid = groupId.trim();
    final String cleanName = groupName.trim();
    final String normId = normalizeGroupId(cleanGid, fallbackName: cleanName);
    if (normId.isEmpty) return false;
    recordExitGroup({
      'id': normId,
      'name': cleanName.isNotEmpty ? cleanName : normId,
      'badge': '已封鎖退出',
      'isDismissed': true,
    });
    if (cleanName.isNotEmpty) {
      _chatMessagesByRoom.remove(
        buildChatRoomKey(chatTitle: cleanName, isGroup: true),
      );
    }
    for (final key in [cleanGid, normId, 'grp_$normId']) {
      if (key.isNotEmpty) {
        _groupJoinStateByGroupId.remove(key);
        _latestGroupRowById.remove(key);
        _lastGroupSnapshotSigById.remove(key);
      }
    }
    final bool ok = await syncBlockGroupRelationToSupabase(
      groupId: normId,
      groupName: cleanName,
      isBlocked: true,
    );
    _safeNotifyListeners();
    return ok;
  }

  void setSquareActive(bool active) {
    if (isSquareActive == active) return;
    isSquareActive = active;
    _safeNotifyListeners();
  }

  void setPaidFriendSlotUnlocked(int paidIndex, bool unlocked) {
    if (paidIndex < 0 || paidIndex >= paidFriendSlotsUnlocked.length) return;
    paidFriendSlotsUnlocked[paidIndex] = unlocked;
    _safeNotifyListeners();
  }

  Future<void> syncPaidFriendSlotsToSupabase() async {
    final String uid = resolveActiveUserIdentity();
    if (uid.isEmpty) return;
    try {
      await _supabase.from('profiles').update({
        'paid_friend_slots': paidFriendSlotsUnlocked,
      }).eq('id', uid);
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 同步 paid_friend_slots 略過: $e');
    }
  }

  Future<bool> syncFriendRenewalToSupabase({
    required String peerUid,
    required DateTime nextExpiry,
  }) async {
    final String cleanPeer = peerUid.trim();
    if (cleanPeer.isEmpty) return false;
    friendExpiresAtByUid[cleanPeer] = nextExpiry;
    for (final item in localFriendsList) {
      if (item is Map && (item['id'] ?? '').toString().trim() == cleanPeer) {
        item['expires_at'] = nextExpiry.toIso8601String();
      }
    }
    _safeNotifyListeners();
    final String activeUid = resolveActiveUserIdentity().trim();
    if (activeUid.isEmpty) return true;
    try {
      final String isoUtc = nextExpiry.toUtc().toIso8601String();
      await _supabase
          .from('friend_relations')
          .update({'updated_at': isoUtc})
          .or('and(from_user_id.eq.$activeUid,to_user_id.eq.$cleanPeer),and(from_user_id.eq.$cleanPeer,to_user_id.eq.$activeUid)')
          .eq('relation_type', 'friend');
      return true;
    } catch (e) {
      debugPrint('❌ [AppSharedState] 同步好友續約效期至 Supabase 失敗: $e');
      return false;
    }
  }

  RealtimeChannel? _monitoredGroupChannel;
  String _monitoredGroupId = '';
  final Map<String, Map<String, dynamic>> _latestGroupRowById = {};
  final Map<String, String> _lastGroupSnapshotSigById = {};

  Future<bool> submitPostReportToSupabase({
    required String postId,
    required String reason,
    String targetType = 'user',
    String targetId = '',
    String targetName = '',
    String customDetail = '',
  }) async {
    final String cleanPostId = postId.trim();
    final String cleanReason = reason.trim();
    final String cleanDetail = customDetail.trim();
    final String cleanTargetType =
        targetType.trim().isNotEmpty ? targetType.trim() : 'user';
    final String cleanTargetId =
        targetId.trim().isNotEmpty ? targetId.trim() : cleanPostId;
    final String cleanTargetName = targetName.trim();
    if ((cleanPostId.isEmpty && cleanTargetId.isEmpty) ||
        (cleanReason.isEmpty && cleanDetail.isEmpty)) {
      return false;
    }
    final String rawReporter = resolveActiveUserIdentity().trim();
    final String finalReporterId = rawReporter.isNotEmpty
        ? rawReporter
        : (currentUserId.trim().isNotEmpty
            ? currentUserId.trim()
            : 'anonymous');
    final String targetLabel = cleanTargetName.isNotEmpty
        ? '$cleanTargetType:$cleanTargetId($cleanTargetName)'
        : '$cleanTargetType:$cleanTargetId';
    final String reasonSummary = cleanDetail.isNotEmpty
        ? '[$targetLabel] $cleanReason｜補充：$cleanDetail'
        : '[$targetLabel] $cleanReason';
    final String resolvedPostId =
        cleanPostId.isNotEmpty ? cleanPostId : cleanTargetId;
    try {
      await _supabase.from('post_reports').insert({
        'post_id': resolvedPostId,
        'reporter_id': finalReporterId,
        'reporter_name': currentUserName.trim(),
        'target_type': cleanTargetType,
        'target_id': cleanTargetId,
        'target_name': cleanTargetName,
        'reason': reasonSummary,
        'custom_detail': cleanDetail,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      return true;
    } catch (_) {
      try {
        await _supabase.from('post_reports').insert({
          'post_id': resolvedPostId,
          'reporter_id': finalReporterId,
          'reason': reasonSummary,
        });
        return true;
      } catch (e) {
        debugPrint('❌ [AppSharedState] 寫入 post_reports 失敗: $e');
        return false;
      }
    }
  }

  Future<bool> syncBlockRelationToSupabase({
    required String targetUid,
    String targetName = '',
    required bool isBlocked,
  }) async {
    final String cleanTargetUid = targetUid.trim();
    if (cleanTargetUid.isEmpty) return false;
    final String cleanTargetName =
        targetName.trim().isNotEmpty ? targetName.trim() : cleanTargetUid;
    final String viewerUid = resolveActiveUserIdentity().trim();
    if (isBlocked) {
      blockedUserIds.add(cleanTargetUid);
      localFollowingList.removeWhere((item) =>
          item is Map &&
          (item['id'] == cleanTargetUid || item['name'] == cleanTargetName));
    } else {
      blockedUserIds.remove(cleanTargetUid);
    }
    _safeNotifyListeners();
    if (viewerUid.isEmpty) return true;
    try {
      if (isBlocked) {
        await _supabase.from('friend_relations').upsert({
          'id': 'blk_${viewerUid}_$cleanTargetUid',
          'from_user_id': viewerUid,
          'to_user_id': cleanTargetUid,
          'relation_type': 'block',
          'status': 'accepted',
          'was_former_friend': false,
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      } else {
        await _supabase
            .from('friend_relations')
            .delete()
            .eq('from_user_id', viewerUid)
            .eq('to_user_id', cleanTargetUid)
            .eq('relation_type', 'block');
      }
      return true;
    } catch (e) {
      debugPrint('❌ [AppSharedState] 封鎖狀態同步 Supabase 失敗: $e');
      return false;
    }
  }

  Future<bool> syncBlacklistRelationToSupabase({
    required String targetUid,
    String targetName = '',
    required bool isBlacklisted,
  }) async {
    final String cleanTargetUid = targetUid.trim();
    if (cleanTargetUid.isEmpty) return false;
    final String cleanTargetName =
        targetName.trim().isNotEmpty ? targetName.trim() : cleanTargetUid;
    final String viewerUid = resolveActiveUserIdentity().trim();
    if (isBlacklisted) {
      blacklistedUserIds.add(cleanTargetUid);
      localFollowingList.removeWhere((item) =>
          item is Map &&
          (item['id'] == cleanTargetUid || item['name'] == cleanTargetName));
    } else {
      blacklistedUserIds.remove(cleanTargetUid);
    }
    for (final item in localFriendsList) {
      if (item is Map &&
          (item['id'] == cleanTargetUid || item['name'] == cleanTargetName)) {
        item['isBlacklisted'] = isBlacklisted;
        item['canChat'] = !isBlacklisted;
      }
    }
    _safeNotifyListeners();
    if (viewerUid.isEmpty) return true;
    try {
      if (isBlacklisted) {
        await _supabase.from('friend_relations').upsert({
          'id': 'blklist_${viewerUid}_$cleanTargetUid',
          'from_user_id': viewerUid,
          'to_user_id': cleanTargetUid,
          'relation_type': 'blacklist',
          'status': 'accepted',
          'was_former_friend': false,
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      } else {
        await _supabase
            .from('friend_relations')
            .delete()
            .eq('from_user_id', viewerUid)
            .eq('to_user_id', cleanTargetUid)
            .eq('relation_type', 'blacklist');
      }
      return true;
    } catch (e) {
      debugPrint('❌ [AppSharedState] 拉黑狀態同步 Supabase 失敗: $e');
      return false;
    }
  }

  void notifyStateChanged() => _safeNotifyListeners();

  Map<String, dynamic>? getLatestGroupRow(String groupId) {
    final String gid = groupId.trim();
    if (gid.isNotEmpty) return _latestGroupRowById[gid];
    if (_latestGroupRowById.isEmpty) return null;
    return _latestGroupRowById.values.last;
  }

  void injectLocallyCreatedGroup(Map<String, dynamic> groupRow) {
    final String gid = (groupRow['id'] ?? '').toString().trim();
    if (gid.isEmpty) return;
    _applyGroupRowToCache(gid, groupRow);
    _safeNotifyListeners();
  }

  void startGroupJoinMonitor(String groupId) {
    final String gid = groupId.trim();
    if (gid.isEmpty) return;
    if (_monitoredGroupId == gid && _monitoredGroupChannel != null) {
      fetchGroupLatestFromSupabase(gid);
      return;
    }
    stopGroupJoinMonitor();
    _monitoredGroupId = gid;
    fetchGroupLatestFromSupabase(gid);
    try {
      _monitoredGroupChannel = _supabase
          .channel('public:groups:join_monitor:$gid')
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
              if (_monitoredGroupId != gid) return;
              final row = Map<String, dynamic>.from(payload.newRecord);
              if (row.isNotEmpty) _applyGroupRowToCache(gid, row);
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 啟動入群 Realtime 監測略過: $e');
    }
  }

  void stopGroupJoinMonitor() {
    _monitoredGroupChannel?.unsubscribe();
    _monitoredGroupChannel = null;
    _monitoredGroupId = '';
  }

  String _buildGroupSnapshotSig(Map<String, dynamic> row) {
    return jsonEncode({
      'creator_id': (row['creator_id'] ?? '').toString(),
      'enrolled_count': row['enrolled_count'],
      'max_members': row['max_members'],
      'status': (row['status'] ?? '').toString(),
      'is_dismissed': row['is_dismissed'] == true,
      'group_members':
          row['group_members'] is List ? row['group_members'] : const [],
      'pending_applicants': row['pending_applicants'] is List
          ? row['pending_applicants']
          : const [],
    });
  }

  void _applyGroupRowToCache(String gid, Map<String, dynamic> row) {
    final String nextSig = _buildGroupSnapshotSig(row);
    final String prevSig = _lastGroupSnapshotSigById[gid] ?? '';
    _latestGroupRowById[gid] = row;
    final state = getOrCreateGroupJoinState(gid);
    if (row['group_members'] is List) {
      state['members'] = (row['group_members'] as List)
          .where((e) => e is Map)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    if (row['enrolled_count'] != null) {
      final int? countVal = row['enrolled_count'] is int
          ? row['enrolled_count'] as int
          : int.tryParse(row['enrolled_count'].toString());
      if (countVal != null) state['enrolledCount'] = countVal;
    }
    if (row['pending_applicants'] is List) {
      state['pendingApplicants'] = (row['pending_applicants'] as List)
          .where((a) => a is Map)
          .map((a) => Map<String, dynamic>.from(a as Map))
          .toList();
    }
    final String myUid = resolveActiveUserIdentity();
    final List members = (state['members'] as List?) ?? const [];
    final bool alreadyJoined = members.any((m) =>
        m is Map &&
        (m['userId'] ?? m['user_id'] ?? '').toString().trim() == myUid &&
        myUid.isNotEmpty);
    final List apps = (state['pendingApplicants'] as List?) ?? [];
    if (alreadyJoined) {
      state['hasApplied'] = false;
      apps.removeWhere((a) =>
          a is Map &&
          (a['userId'] ?? a['user_id'] ?? '').toString().trim() == myUid);
      state['pendingApplicants'] = apps;
    } else if (row['pending_applicants'] is List) {
      state['hasApplied'] = apps.any((a) =>
          a is Map &&
          (a['userId'] ?? a['user_id'] ?? '').toString().trim() == myUid);
    }
    if (nextSig != prevSig) {
      _lastGroupSnapshotSigById[gid] = nextSig;
      _safeNotifyListeners();
    }
  }

  String resolveActiveUserIdentity({String fallbackUid = ''}) {
    if (currentUserId.trim().isNotEmpty) {
      return currentUserId.trim();
    }
    final String authUid = (_supabase.auth.currentUser?.id ?? '').trim();
    if (authUid.isNotEmpty) {
      currentUserId = authUid;
      return authUid;
    }
    if (fallbackUid.trim().isNotEmpty) {
      currentUserId = fallbackUid.trim();
      return fallbackUid.trim();
    }
    return '';
  }

  Future<String> syncCurrentUserFromSession() async {
    if (!_hasRestoredSession && currentUserId.trim().isEmpty) {
      await restoreLastLoginSession();
    }
    final String resolvedUid = resolveActiveUserIdentity();
    if (resolvedUid.isEmpty) {
      return '';
    }
    await initOrSyncWithSupabase(resolvedUid);
    return currentUserId.trim();
  }

  String resolveUserAvatarUrl(Map profile) {
    final int days = (profile['monthly_card_days'] as int?) ?? 0;
    final bool isMonthlyActive =
        (profile['is_monthly_active'] == true) || (days > 0);
    final String activeType =
        (profile['active_avatar_type'] ?? 'static').toString();
    final String dynamicUrl =
        (profile['dynamic_avatar_url'] ?? '').toString().trim();
    final String staticUrl = (profile['avatar_url'] ?? '').toString().trim();
    if (isMonthlyActive && activeType == 'dynamic' && dynamicUrl.isNotEmpty) {
      return dynamicUrl;
    }
    if (staticUrl.isNotEmpty) return staticUrl;
    final String uid = (profile['id'] ?? '').toString().trim();
    if (uid.isNotEmpty &&
        uid == currentUserId.trim() &&
        currentUserAvatarUrl.trim().isNotEmpty) {
      return currentUserAvatarUrl.trim();
    }
    return '';
  }

  Future<String> uploadSquareMedia({
    required XFile? file,
    required Uint8List? cachedBytes,
    required String fallbackPath,
    required bool isVideo,
  }) async {
    if (fallbackPath.startsWith('http')) return fallbackPath;
    if (file == null && (cachedBytes == null || cachedBytes.isEmpty)) return '';
    final String uid = resolveActiveUserIdentity().trim();
    final String folder = uid.isNotEmpty ? uid : 'guest';
    final String lower = '${file?.name ?? ''} $fallbackPath'.toLowerCase();
    String ext = isVideo ? 'mp4' : 'png';
    for (final e in ['jpg', 'jpeg', 'png', 'webp', 'mp4', 'mov', 'webm']) {
      if (lower.contains('.$e')) {
        ext = e;
        break;
      }
    }
    final String path = '$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';
    final List<String> buckets = isVideo
        ? const ['group-videos', 'post-media', 'group-covers']
        : const ['group-covers', 'post-media', 'group-videos'];
    for (final bucket in buckets) {
      try {
        if (kIsWeb) {
          final Uint8List data = (cachedBytes != null && cachedBytes.isNotEmpty)
              ? cachedBytes
              : await file!.readAsBytes();
          if (data.isEmpty) return '';
          await _supabase.storage.from(bucket).uploadBinary(
                path,
                data,
                fileOptions: const FileOptions(upsert: true),
              );
        } else {
          final String p = file?.path ?? fallbackPath;
          if (p.isEmpty) return '';
          final f = File(p);
          if (!await f.exists()) return '';
          await _supabase.storage.from(bucket).upload(
                path,
                f,
                fileOptions: const FileOptions(upsert: true),
              );
        }
        return _supabase.storage.from(bucket).getPublicUrl(path);
      } catch (e) {
        debugPrint('ℹ️ Bucket [$bucket] 上傳嘗試略過: $e');
      }
    }
    return '';
  }

  /// Uploads a chat photo to an existing public Supabase Storage bucket.
  Future<String> uploadChatPhotoToSupabase(
    XFile file, {
    String roomId = '',
  }) async {
    final String uid = resolveActiveUserIdentity().trim();
    final String safeRoom = roomId
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .trim();
    final String folder = safeRoom.isNotEmpty
        ? 'chat_photos/$safeRoom'
        : 'chat_photos/${uid.isNotEmpty ? uid : 'guest'}';
    final String lower = '${file.name} ${file.path}'.toLowerCase();
    String ext = 'jpg';
    for (final e in ['jpg', 'jpeg', 'png', 'webp']) {
      if (lower.contains('.$e')) {
        ext = e;
        break;
      }
    }
    final String path = '$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';
    const List<String> buckets = ['avatars', 'group-covers', 'post-media'];

    Uint8List? webBytes;
    if (kIsWeb) {
      try {
        webBytes = await file.readAsBytes();
      } catch (e) {
        debugPrint('ℹ️ 聊天照片讀取位元組失敗: $e');
        return '';
      }
      if (webBytes.isEmpty) return '';
    }

    for (final bucket in buckets) {
      try {
        if (kIsWeb) {
          await _supabase.storage.from(bucket).uploadBinary(
                path,
                webBytes!,
                fileOptions: const FileOptions(upsert: true),
              );
        } else {
          final File localFile = File(file.path);
          if (await localFile.exists()) {
            await _supabase.storage.from(bucket).upload(
                  path,
                  localFile,
                  fileOptions: const FileOptions(upsert: true),
                );
          } else {
            final bytes = await file.readAsBytes();
            if (bytes.isEmpty) return '';
            await _supabase.storage.from(bucket).uploadBinary(
                  path,
                  bytes,
                  fileOptions: const FileOptions(upsert: true),
                );
          }
        }
        return _supabase.storage.from(bucket).getPublicUrl(path);
      } catch (e) {
        debugPrint('ℹ️ 聊天照片 Bucket [$bucket] 上傳嘗試略過: $e');
      }
    }
    return '';
  }

  String formatChatPreviewText(String rawText, {String? msgType}) {
    final String type = (msgType ?? '').trim();
    final String clean = rawText.trim();
    if (type == 'photo') {
      return clean.startsWith('http') || clean.isEmpty ? '[圖片]' : clean;
    }
    if (clean.startsWith('http') &&
        (clean.contains('/chat_photos/') ||
            RegExp(r'\.(jpg|jpeg|png|webp)(\?.*)?$', caseSensitive: false)
                .hasMatch(clean))) {
      return '[圖片]';
    }
    return PickedLocation.formatPreviewText(rawText, msgType: msgType);
  }

  Future<bool> insertSquarePostSafely(Map<String, dynamic> payload) async {
    final Map<String, dynamic> current = Map<String, dynamic>.from(payload);
    for (int attempt = 0; attempt < 8; attempt++) {
      try {
        await _supabase.from('posts').insert(current);
        return true;
      } on PostgrestException catch (e) {
        final match =
            RegExp(r"Could not find the '([^']+)' column").firstMatch(e.message);
        if (e.code == 'PGRST204' && match != null) {
          final missingCol = match.group(1)!;
          if (current.containsKey(missingCol)) {
            current.remove(missingCol);
            continue;
          }
        }
        return false;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  List userInterestTags = ['探店', '微醺酒吧', '茶飲咖啡'];

  void updateUserMbti(String mbti) {
    userMbti = mbti.trim().toUpperCase();
  }

  void updateUserInterestTags(List tags) {
    final List cleaned = [];
    for (final item in tags) {
      final String t = item.toString().trim();
      if (t.isNotEmpty && !cleaned.contains(t)) {
        cleaned.add(t);
        if (cleaned.length >= 8) break;
      }
    }
    userInterestTags = cleaned;
  }

  Future<void> fetchFriendsFromSupabase() async {
    final String myUid = resolveActiveUserIdentity().trim();
    if (myUid.isEmpty) {
      localFriendsList.clear();
      friendExpiresAtByUid.clear();
      _safeNotifyListeners();
      return;
    }
    try {
      final res = await _supabase
          .from('friend_relations')
          .select(
              'id, from_user_id, to_user_id, status, relation_type, created_at, updated_at')
          .or('from_user_id.eq.$myUid,to_user_id.eq.$myUid')
          .eq('status', 'accepted')
          .eq('relation_type', 'friend');
      final now = DateTime.now();
      final List loadedFriends = [];
      final Set<String> activeFriendUids = <String>{};
      for (final row in (res as List)) {
        if (row is! Map) continue;
        final String fromUid = (row['from_user_id'] ?? '').toString().trim();
        final String toUid = (row['to_user_id'] ?? '').toString().trim();
        final String peerUid = (fromUid == myUid) ? toUid : fromUid;
        if (peerUid.isEmpty) continue;
        final rawCreated = row['created_at'];
        final DateTime createdDt =
            (rawCreated != null && rawCreated.toString().isNotEmpty)
                ? (DateTime.tryParse(rawCreated.toString())?.toLocal() ?? now)
                : now;
        final rawUpdated = row['updated_at'] ?? row['created_at'];
        final DateTime baseDt =
            (rawUpdated != null && rawUpdated.toString().isNotEmpty)
                ? (DateTime.tryParse(rawUpdated.toString())?.toLocal() ?? createdDt)
                : createdDt;
        final DateTime expireDt = baseDt.add(const Duration(days: 30));
        if (now.isAfter(expireDt)) {
          friendExpiresAtByUid.remove(peerUid);
          continue;
        }
        activeFriendUids.add(peerUid);
        friendExpiresAtByUid[peerUid] = expireDt;
        final bool isRestricted = blockedUserIds.contains(peerUid) ||
            blacklistedUserIds.contains(peerUid);
        loadedFriends.add({
          'id': peerUid,
          'name': peerUid,
          'role': '好友',
          'canChat': !isRestricted,
          'isBlacklisted': blacklistedUserIds.contains(peerUid),
          'isBlocked': blockedUserIds.contains(peerUid),
          'avatar_url': '',
          'relId': (row['id'] ?? '').toString(),
          'createdAt': createdDt,
          'expires_at': expireDt.toIso8601String(),
        });
      }
      friendExpiresAtByUid.removeWhere((k, _) => !activeFriendUids.contains(k));
      localFriendsList
        ..clear()
        ..addAll(loadedFriends);
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 讀取好友真實 30 天週期略過: $e');
    }
  }

  Future initOrSyncWithSupabase(String uid, {String newName = ''}) async {
    final String cleanUid = uid.trim().isNotEmpty
        ? uid.trim()
        : resolveActiveUserIdentity();
    if (cleanUid.isEmpty) {
      switchUserCleanRelationCache('', newName: '遊客');
      return;
    }
    final bool isSwitchingUser = currentUserId.trim() != cleanUid;
    currentUserId = cleanUid;
    if (newName.trim().isNotEmpty) {
      currentUserName = newName.trim();
    } else if (currentUserName.trim().isEmpty || currentUserName == '遊客') {
      currentUserName = '用戶';
    }
    if (isSwitchingUser) {
      _clearPerUserCachesOnly();
    }
    await persistLoginSession(
      uid: cleanUid,
      name: currentUserName,
      explicitLogout: false,
    );
    try {
      final data = await _supabase
          .from('profiles')
          .select()
          .eq('id', cleanUid)
          .maybeSingle();
      if (data != null) {
        userMbti = (data['mbti'] ?? '').toString().trim().toUpperCase();
        if (data['points'] != null) {
          final dynamic rawPts = data['points'];
          pointsBalance = rawPts is int
              ? rawPts
              : (int.tryParse(rawPts.toString()) ?? pointsBalance);
        }
        if (data['monthly_card_days'] != null) {
          monthlyCardDays =
              (data['monthly_card_days'] as int?) ?? monthlyCardDays;
          isMonthlyCardActive = monthlyCardDays > 0;
        }
        if (data['has_unlocked_stickers'] != null) {
          hasUnlockedStickerPack = data['has_unlocked_stickers'] == true;
        }
        if (data['unlocked_emoji_packs'] is List) {
          unlockedEmojiPackIds
            ..clear()
            ..add('neon_main');
          for (final p in (data['unlocked_emoji_packs'] as List)) {
            final String cleanPack = p.toString().trim();
            if (cleanPack.isNotEmpty) unlockedEmojiPackIds.add(cleanPack);
          }
        }
        if (data['paid_friend_slots'] is List &&
            (data['paid_friend_slots'] as List).isNotEmpty) {
          final List rawSlots = data['paid_friend_slots'] as List;
          for (int i = 0;
              i < paidFriendSlotsUnlocked.length && i < rawSlots.length;
              i++) {
            paidFriendSlotsUnlocked[i] = rawSlots[i] == true;
          }
        }
        if (data['interest_tags'] is List) {
          updateUserInterestTags(data['interest_tags'] as List);
        }
        if (data['show_birthday_constellation'] != null) {
          showBirthdayConstellation =
              data['show_birthday_constellation'] == true;
        }
        if (data['show_activity_record'] != null) {
          showActivityRecord = data['show_activity_record'] == true;
        }
        if (data['show_interest_tags'] != null) {
          showInterestTags = data['show_interest_tags'] == true;
        }
        if (data['show_bottom_tabs'] != null) {
          showBottomTabs = data['show_bottom_tabs'] == true;
        }
        if (data['private_dynamic_for_non_friends'] != null) {
          privateDynamicForNonFriends =
              data['private_dynamic_for_non_friends'] == true;
        }
        if (data['search_by_id'] != null) {
          searchById = data['search_by_id'] == true;
        }
        if (data['recommend_to_nearby'] != null) {
          recommendToNearby = data['recommend_to_nearby'] == true;
        }
        final String dbCity = (data['city'] ?? '').toString().trim();
        if (dbCity.isNotEmpty) {
          currentUserCity = dbCity;
        }
        notifyAll =
            data['notify_all'] == null ? true : data['notify_all'] == true;
        notifyFriendRequest = data['notify_friend_request'] == null
            ? true
            : data['notify_friend_request'] == true;
        notifyFollow = data['notify_follow'] == null
            ? true
            : data['notify_follow'] == true;
        notifyGroupMessage = data['notify_group_message'] == null
            ? true
            : data['notify_group_message'] == true;
        notifyDirectMessage = data['notify_direct_message'] == null
            ? true
            : data['notify_direct_message'] == true;
        notifyNewActivity = data['notify_new_activity'] == null
            ? true
            : data['notify_new_activity'] == true;
        final String nickname = (data['nickname'] ?? '').toString().trim();
        if (nickname.isNotEmpty) {
          currentUserName = nickname;
          await persistLoginSession(uid: cleanUid, name: nickname);
        }
        final String resolvedAvatar = resolveUserAvatarUrl(data).trim();
        if (resolvedAvatar.isNotEmpty) currentUserAvatarUrl = resolvedAvatar;
        hydrateCurrentAvatarFromProfileRow(data);
        if (data['avatar_config'] == null) {
          await _hydrateAvatarFromLocalPrefs(cleanUid);
        }
      }
      await hydrateModerationFromSupabase();
      await fetchFriendsFromSupabase();
      await fetchPurchaseRecordsFromSupabase();
      unawaited(fetchNotificationsFromSupabase());
      startNotificationRealtime();
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('❌ AppSharedState 同步 Supabase 失敗: $e');
    }
  }

  Future<void> savePrivacySettingsToSupabase() async {
    final String uid = resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return;
    try {
      await _supabase.from('profiles').update({
        'show_birthday_constellation': showBirthdayConstellation,
        'show_activity_record': showActivityRecord,
        'show_interest_tags': showInterestTags,
        'show_bottom_tabs': showBottomTabs,
        'private_dynamic_for_non_friends': privateDynamicForNonFriends,
        'search_by_id': searchById,
        'recommend_to_nearby': recommendToNearby,
      }).eq('id', uid);
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('❌ [AppSharedState] 寫入隱私設定至 Supabase 失敗: $e');
    }
  }

  Future saveMbtiToSupabase(String mbti) async {
    final String cleanMbti = mbti.trim().toUpperCase();
    updateUserMbti(cleanMbti);
    final String uid = resolveActiveUserIdentity();
    if (uid.isEmpty) return;
    try {
      await _supabase.from('profiles').update({'mbti': cleanMbti}).eq('id', uid);
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('❌ 寫入 MBTI 至 Supabase 失敗: $e');
    }
  }

  Future saveInterestTagsToSupabase(List tags) async {
    updateUserInterestTags(tags);
    final String uid = resolveActiveUserIdentity();
    if (uid.isEmpty) return;
    try {
      await _supabase
          .from('profiles')
          .update({'interest_tags': userInterestTags}).eq('id', uid);
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('❌ 寫入愛好標籤至 Supabase 失敗: $e');
    }
  }

  final List friendSlotsUnlocked = [false, false, false, false, false];
  final List friendSlotsData = [null, null, null, null, null];
  final List localAppliedList = [];
  final List localReceivedList = [];
  final List localFriendsList = [];
  final List localFollowingList = [];
  final List localFollowersList = [];
  final List localDeletedList = [];
  final List localExitedGroupsList = [];
  final Map _latestCloudMsgByCardId = {};
  final Map _groupJoinStateByGroupId = {};

  Map get latestCloudMsgByCardId => _latestCloudMsgByCardId;

  Map getOrCreateGroupJoinState(String groupId) {
    final String gid = groupId.trim();
    return _groupJoinStateByGroupId.putIfAbsent(
      gid,
      () => {
        'hasApplied': false,
        'pendingApplicants': [],
        'members': [],
        'enrolledCount': null,
      },
    ) as Map;
  }

  void markGroupAppliedLocal(
    String groupId, {
    String applicantName = '',
    int? activeJoinedCount,
    bool? isMonthlyCardActive,
  }) {
    final String gid = groupId.trim();
    if (gid.isEmpty) return;
    final state = getOrCreateGroupJoinState(gid);
    state['hasApplied'] = true;
    final List apps = (state['pendingApplicants'] as List?) ?? [];
    final String uid = resolveActiveUserIdentity();
    final String name = applicantName.trim().isNotEmpty
        ? applicantName.trim()
        : currentUserName;
    final bool exists = apps.any((a) =>
        a is Map &&
        (((a['userId'] ?? a['user_id'] ?? '').toString().trim().isNotEmpty &&
                (a['userId'] ?? a['user_id'] ?? '').toString().trim() ==
                    uid) ||
            (name.isNotEmpty && (a['name'] ?? '').toString().trim() == name)));
    if (!exists) {
      apps.insert(0, {
        'userId': uid,
        'name': name,
        'note': '申請加入本組局',
        'activeJoinedCount': activeJoinedCount,
        'isMonthlyCardActive': isMonthlyCardActive ?? this.isMonthlyCardActive,
        'appliedAt': DateTime.now().toIso8601String(),
      });
    }
    state['pendingApplicants'] = apps;
    _safeNotifyListeners();
  }

  Future<void> submitGroupApplicationToSupabase({
    required String groupId,
    required String applicantName,
    String note = '申請加入本組局',
    int? activeJoinedCount,
    bool? isMonthlyCardActive,
  }) async {
    final String gid = groupId.trim();
    if (gid.isEmpty) return;
    final String uid = resolveActiveUserIdentity();
    final String name = applicantName.trim().isNotEmpty
        ? applicantName.trim()
        : currentUserName;
    markGroupAppliedLocal(
      gid,
      applicantName: name,
      activeJoinedCount: activeJoinedCount,
      isMonthlyCardActive: isMonthlyCardActive,
    );
    try {
      final currentRow = await _supabase
          .from('groups')
          .select('pending_applicants')
          .eq('id', gid)
          .maybeSingle();
      final List merged = [
        if (currentRow != null && currentRow['pending_applicants'] is List)
          for (final item in (currentRow['pending_applicants'] as List))
            if (item is Map &&
                (item['userId'] ?? item['user_id'] ?? '').toString().trim() !=
                    uid)
              Map<String, dynamic>.from(item),
      ]..insert(0, {
          'userId': uid,
          'name': name,
          'note': note,
          'activeJoinedCount': activeJoinedCount,
          'isMonthlyCardActive':
              isMonthlyCardActive ?? this.isMonthlyCardActive,
          'appliedAt': DateTime.now().toIso8601String(),
        });
      final state = getOrCreateGroupJoinState(gid);
      state['pendingApplicants'] = merged;
      state['hasApplied'] = true;
      _safeNotifyListeners();
      await _supabase
          .from('groups')
          .update({'pending_applicants': merged}).eq('id', gid);
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 寫入申請入群至 Supabase 略過: $e');
    }
  }

  Future<void> syncGroupPendingApplicantsToSupabase({
    required String groupId,
    required List pendingApplicants,
  }) async {
    final String gid = groupId.trim();
    if (gid.isEmpty) return;
    final List cleanedApps = pendingApplicants
        .where((a) => a is Map)
        .map((a) => Map<String, dynamic>.from(a as Map))
        .toList();
    final state = getOrCreateGroupJoinState(gid);
    state['pendingApplicants'] = cleanedApps;
    _safeNotifyListeners();
    try {
      await _supabase
          .from('groups')
          .update({'pending_applicants': cleanedApps}).eq('id', gid);
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 同步待審核申請名單略過: $e');
    }
  }

  Future<void> syncDirectJoinToSupabase({
    required String groupId,
    required List members,
    required int enrolledCount,
  }) async {
    final String gid = groupId.trim();
    if (gid.isEmpty) return;
    final state = getOrCreateGroupJoinState(gid);
    final List cleanedMembers = members
        .where((e) => e is Map)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    state['members'] = cleanedMembers;
    state['enrolledCount'] = enrolledCount;
    state['hasApplied'] = false;
    _safeNotifyListeners();
    try {
      await _supabase.from('groups').update({
        'group_members': cleanedMembers,
        'enrolled_count': enrolledCount,
      }).eq('id', gid);
    } catch (e) {
      debugPrint('❌ [AppSharedState] 同步即時入群至 Supabase 失敗: $e');
    }
  }

  Future fetchGroupLatestFromSupabase(String groupId) async {
    final String gid = groupId.trim();
    if (gid.isEmpty) return null;
    try {
      final row = await _supabase
          .from('groups')
          .select()
          .eq('id', gid)
          .maybeSingle();
      if (row != null) {
        _applyGroupRowToCache(gid, Map<String, dynamic>.from(row));
      }
      return row;
    } catch (e) {
      debugPrint('❌ [AppSharedState] 提取群組最新資料失敗: $e');
      return null;
    }
  }

  void hydrateCurrentAvatarFromProfileRow(Map<dynamic, dynamic>? row) {
    if (row == null) return;
    currentAvatarConfig = AvatarCatalog.parseAvatarConfigFromProfile(row);
    fashionPoints = AvatarCatalog.parseFashionPointsFromProfile(row);
    ownedAvatarSkus
      ..clear()
      ..addAll(AvatarCatalog.parseOwnedSkusFromProfile(row));
    hasLoadedAvatarProfile = true;
  }

  Future<void> _hydrateAvatarFromLocalPrefs(String uid) async {
    final String cleanUid = uid.trim();
    if (cleanUid.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString('$_prefsKeyAvatarPrefix$cleanUid');
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      if (currentUserId.trim() != cleanUid) return;
      if (decoded['config'] is Map) {
        currentAvatarConfig = AvatarConfig.fromJson(
          Map<String, dynamic>.from(decoded['config'] as Map),
        );
      }
      if (decoded['points'] is num) {
        final int p = (decoded['points'] as num).toInt();
        fashionPoints = p < 0 ? 0 : p;
      }
      if (decoded['ownedSkus'] is List) {
        ownedAvatarSkus
          ..clear()
          ..addAll(AvatarCatalog.defaultOwnedSkus)
          ..addAll(
            (decoded['ownedSkus'] as List)
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty),
          );
      }
      hasLoadedAvatarProfile = true;
    } catch (_) {}
  }

  Future<bool> saveCurrentAvatarToSupabase({
    required AvatarConfig config,
    required int remainingPoints,
    required Set<String> ownedSkus,
  }) async {
    final int safePoints = remainingPoints < 0 ? 0 : remainingPoints;
    final Set<String> mergedSkus = {
      ...AvatarCatalog.defaultOwnedSkus,
      ...ownedSkus,
    };
    currentAvatarConfig = config;
    fashionPoints = safePoints;
    ownedAvatarSkus
      ..clear()
      ..addAll(mergedSkus);
    hasLoadedAvatarProfile = true;
    _safeNotifyListeners();

    final String uid = resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return false;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_prefsKeyAvatarPrefix$uid',
        jsonEncode({
          'config': config.toJson(),
          'points': safePoints,
          'ownedSkus': mergedSkus.toList(),
        }),
      );
    } catch (_) {}

    final String legacyCover =
        AvatarCatalog.legacyAssetFromStageTheme(config.stageTheme);
    try {
      await _supabase.from('profiles').update({
        'avatar_config': config.toJson(),
        'fashion_points': safePoints,
        'owned_avatar_skus': mergedSkus.toList(),
        'fashion_cover': legacyCover,
      }).eq('id', uid);
      return true;
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 2.5D 造型雲端欄位尚未建立，先同步封面並保留本地快取: $e');
      try {
        await _supabase
            .from('profiles')
            .update({'fashion_cover': legacyCover}).eq('id', uid);
      } catch (_) {}
      return false;
    }
  }

  void _clearPerUserCachesOnly() {
    stopNotificationRealtime();
    userNotifications.clear();
    currentUserCity = '香港';
    currentAvatarConfig = const AvatarConfig();
    fashionPoints = AvatarCatalog.starterFashionPoints;
    ownedAvatarSkus
      ..clear()
      ..addAll(AvatarCatalog.defaultOwnedSkus);
    hasLoadedAvatarProfile = false;
    notifyAll = true;
    notifyFriendRequest = true;
    notifyFollow = true;
    notifyGroupMessage = true;
    notifyDirectMessage = true;
    notifyNewActivity = true;
    currentUserAvatarUrl = '';
    userMbti = '';
    userInterestTags = [];
    pointsBalance = 0;
    monthlyCardDays = 0;
    isMonthlyCardActive = false;
    hasUnlockedStickerPack = false;
    unlockedEmojiPackIds
      ..clear()
      ..add('neon_main');
    purchaseRecordsList.clear();
    blockedUserIds.clear();
    blacklistedUserIds.clear();
    blockedGroupIds.clear();
    friendExpiresAtByUid.clear();
    squareReadPostIds.clear();
    localAppliedList.clear();
    localReceivedList.clear();
    localFriendsList.clear();
    localFollowingList.clear();
    localFollowersList.clear();
    localDeletedList.clear();
    localExitedGroupsList.clear();
    _chatMessagesByRoom.clear();
    _latestCloudMsgByCardId.clear();
    _groupJoinStateByGroupId.clear();
    _latestGroupRowById.clear();
    _lastGroupSnapshotSigById.clear();
  }

  void switchUserCleanRelationCache(String newUid, {String newName = ''}) {
    final String cleanUid = newUid.trim();
    currentUserId = cleanUid;
    currentUserName = newName.trim().isNotEmpty
        ? newName.trim()
        : (cleanUid.isEmpty ? '遊客' : '用戶');
    _clearPerUserCachesOnly();
    if (cleanUid.isEmpty) {
      unawaited(clearPersistedLoginSession());
    } else {
      unawaited(persistLoginSession(
        uid: cleanUid,
        name: currentUserName,
        explicitLogout: false,
      ));
    }
    _safeNotifyListeners();
  }

  void recordDirectMessageSent({
    required String roomId,
    required String peerUid,
    required String peerName,
    required String messageText,
    required String timeText,
    bool isFromMe = true,
  }) {
    final String cleanRoom = roomId.trim();
    final String cleanPeerUid = peerUid.trim();
    final String cleanPeerName =
        peerName.trim().isNotEmpty ? peerName.trim() : cleanPeerUid;
    final String displayText = formatChatPreviewText(messageText);
    final summaryPayload = {
      'text': displayText,
      'time': timeText,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'sender_id': isFromMe ? resolveActiveUserIdentity() : cleanPeerUid,
      'recipient_id': isFromMe ? cleanPeerUid : resolveActiveUserIdentity(),
      'peerUid': cleanPeerUid,
      'peerName': cleanPeerName,
    };
    if (cleanRoom.isNotEmpty) _latestCloudMsgByCardId[cleanRoom] = summaryPayload;
    if (cleanPeerUid.isNotEmpty) {
      _latestCloudMsgByCardId['dm_$cleanPeerUid'] = summaryPayload;
      _latestCloudMsgByCardId[cleanPeerUid] = summaryPayload;
    }
    if (cleanPeerName.isNotEmpty) {
      _latestCloudMsgByCardId[cleanPeerName] = summaryPayload;
    }
    _safeNotifyListeners();
  }

  void _removeMatchingEntries(List targetList, String uid, String name) {
    targetList.removeWhere((item) =>
        item is Map &&
        (item['id'] == uid || (name.isNotEmpty && item['name'] == name)));
  }

  void recordSentFriendRequest({
    required String targetUid,
    required String targetName,
    bool wasFormerFriend = false,
    String avatarUrl = '',
  }) {
    final String cleanUid = targetUid.trim();
    final String cleanName =
        targetName.trim().isNotEmpty ? targetName.trim() : cleanUid;
    _removeMatchingEntries(localDeletedList, cleanUid, cleanName);
    _removeMatchingEntries(localAppliedList, cleanUid, cleanName);
    localAppliedList.insert(0, {
      'id': cleanUid,
      'name': cleanName,
      'status': '待通過',
      'avatar_url': avatarUrl,
      'createdAt': DateTime.now(),
      'wasFormerFriend': wasFormerFriend,
      'relId': 'fr_${currentUserId}_$cleanUid',
    });
    _safeNotifyListeners();
  }

  void recordCancelFriendRequest(String targetUid,
      {String targetName = '', bool wasFormerFriend = false}) {
    final String cleanUid = targetUid.trim();
    final String cleanName = targetName.trim();
    _removeMatchingEntries(localAppliedList, cleanUid, cleanName);
    if (wasFormerFriend) {
      _removeMatchingEntries(localDeletedList, cleanUid, cleanName);
      localDeletedList.insert(0, {
        'id': cleanUid,
        'name': cleanName,
        'role': '曾是好友',
        'relId': 'fr_${currentUserId}_$cleanUid',
      });
    }
    _safeNotifyListeners();
  }

  void recordAcceptFriendRequest({
    required String applicantUid,
    required String applicantName,
    String avatarUrl = '',
  }) {
    final String cleanUid = applicantUid.trim();
    final String cleanName =
        applicantName.trim().isNotEmpty ? applicantName.trim() : cleanUid;
    _removeMatchingEntries(localReceivedList, cleanUid, cleanName);
    _removeMatchingEntries(localDeletedList, cleanUid, cleanName);
    _removeMatchingEntries(localFriendsList, cleanUid, cleanName);
    final DateTime newCreatedAt = DateTime.now();
    final DateTime expireDt = newCreatedAt.add(const Duration(days: 30));
    localFriendsList.insert(0, {
      'id': cleanUid,
      'name': cleanName,
      'role': '好友',
      'canChat': !blacklistedUserIds.contains(cleanUid) &&
          !blockedUserIds.contains(cleanUid),
      'isBlacklisted': blacklistedUserIds.contains(cleanUid),
      'avatar_url': avatarUrl,
      'relId': 'fr_${cleanUid}_$currentUserId',
      'createdAt': newCreatedAt,
      'expires_at': expireDt.toIso8601String(),
    });
    friendExpiresAtByUid[cleanUid] = expireDt;
    _safeNotifyListeners();
    _supabase.from('friend_relations').upsert({
      'id': 'fr_${cleanUid}_$currentUserId',
      'from_user_id': cleanUid,
      'to_user_id': currentUserId,
      'relation_type': 'friend',
      'status': 'accepted',
      'was_former_friend': false,
      'created_at': newCreatedAt.toUtc().toIso8601String(),
      'updated_at': newCreatedAt.toUtc().toIso8601String(),
    }).catchError((_) {});
  }

  void recordRejectFriendRequest({
    required String applicantUid,
    required String applicantName,
    bool wasFormerFriend = false,
  }) {
    final String cleanUid = applicantUid.trim();
    final String cleanName =
        applicantName.trim().isNotEmpty ? applicantName.trim() : cleanUid;
    _removeMatchingEntries(localReceivedList, cleanUid, cleanName);
    if (wasFormerFriend) {
      _removeMatchingEntries(localDeletedList, cleanUid, cleanName);
      localDeletedList.insert(0, {
        'id': cleanUid,
        'name': cleanName,
        'role': '曾是好友',
        'relId': 'fr_${cleanUid}_$currentUserId',
      });
    }
    _safeNotifyListeners();
  }

  void recordFollowToggle({
    required String targetUid,
    required String targetName,
    required bool isNowFollowing,
    String avatarUrl = '',
  }) {
    final String cleanUid = targetUid.trim();
    final String cleanName =
        targetName.trim().isNotEmpty ? targetName.trim() : cleanUid;
    _removeMatchingEntries(localFollowingList, cleanUid, cleanName);
    if (isNowFollowing &&
        !blockedUserIds.contains(cleanUid) &&
        !blacklistedUserIds.contains(cleanUid)) {
      localFollowingList.insert(0, {
        'id': cleanUid,
        'name': cleanName,
        'role': '已關注',
        'avatar_url': avatarUrl,
        'relId': 'fol_${currentUserId}_$cleanUid',
      });
    }
    _safeNotifyListeners();
  }

  void recordExitGroup(Map groupData) {
    final String gid = normalizeGroupId((groupData['id'] ?? '').toString(),
        fallbackName: (groupData['name'] ?? '').toString());
    final String gname = (groupData['name'] ?? '群組').toString().trim();
    if (gid.isEmpty && gname.isEmpty) return;
    localExitedGroupsList.removeWhere((item) {
      if (item is! Map) return false;
      final String itemGid = normalizeGroupId((item['id'] ?? '').toString(),
          fallbackName: (item['name'] ?? '').toString());
      return (gid.isNotEmpty && itemGid == gid) ||
          (gname.isNotEmpty && (item['name'] ?? '').toString().trim() == gname);
    });
    localExitedGroupsList.insert(0, {
      'id': gid,
      'name': gname,
      'badge': '已退出',
      'isDismissed': true,
      'rawGroup': groupData['rawGroup'] ?? groupData,
      'exitedAt': DateTime.now().toIso8601String(),
    });
    _safeNotifyListeners();
  }

  final List notificationsList = [];

  Future<void> syncNotificationPrefsToSupabase() async {
    _safeNotifyListeners();
    final String uid = resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return;
    try {
      await _supabase.from('profiles').update({
        'notify_all': notifyAll,
        'notify_friend_request': notifyFriendRequest,
        'notify_follow': notifyFollow,
        'notify_group_message': notifyGroupMessage,
        'notify_direct_message': notifyDirectMessage,
        'notify_new_activity': notifyNewActivity,
      }).eq('id', uid);
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('❌ [AppSharedState] 寫入通知設定至 Supabase 失敗: $e');
    }
  }

  Future<void> fetchNotificationsFromSupabase() async {
    final String uid = resolveActiveUserIdentity().trim();
    if (uid.isEmpty) {
      userNotifications.clear();
      _safeNotifyListeners();
      return;
    }
    try {
      final rows = await _supabase
          .from('user_notifications')
          .select()
          .eq('recipient_id', uid)
          .order('created_at', ascending: false)
          .limit(60);
      if (resolveActiveUserIdentity().trim() != uid) return;
      final List<Map<String, dynamic>> loaded = <Map<String, dynamic>>[];
      for (final r in (rows as List)) {
        if (r is Map) {
          loaded.add(Map<String, dynamic>.from(r));
        }
      }
      userNotifications
        ..clear()
        ..addAll(loaded);
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 讀取 user_notifications 略過: $e');
    }
  }

  void startNotificationRealtime() {
    final String uid = resolveActiveUserIdentity().trim();
    if (uid.isEmpty) {
      stopNotificationRealtime();
      return;
    }
    if (_notificationChannelUid == uid && _notificationChannel != null) {
      return;
    }
    stopNotificationRealtime();
    _notificationChannelUid = uid;
    try {
      _notificationChannel = _supabase
          .channel('public:user_notifications:$uid')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'user_notifications',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'recipient_id',
              value: uid,
            ),
            callback: (payload) {
              if (_notificationChannelUid != uid) return;
              final Map<String, dynamic> row =
                  Map<String, dynamic>.from(payload.newRecord);
              if (row.isEmpty) return;
              final String rowId = (row['id'] ?? '').toString().trim();
              final bool alreadyExists = rowId.isNotEmpty &&
                  userNotifications.any(
                    (item) => (item['id'] ?? '').toString().trim() == rowId,
                  );
              if (alreadyExists) return;
              userNotifications.insert(0, row);
              if (userNotifications.length > 80) {
                userNotifications.removeRange(80, userNotifications.length);
              }
              _safeNotifyListeners();
              final String category = (row['category'] ?? '').toString().trim();
              if (isNotificationCategoryEnabled(category)) {
                final String title = (row['title'] ?? '').toString().trim();
                final String body = (row['body'] ?? '').toString().trim();
                final String bannerText = title.isNotEmpty
                    ? title
                    : (body.isNotEmpty ? body : '收到一則新通知');
                final Color accentColor = (category == 'friend_request' ||
                        category == 'new_activity')
                    ? const Color(0xFFFFF01F)
                    : const Color(0xFF00E5FF);
                showTechBanner(bannerText, accentColor: accentColor);
              }
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 啟動通知 Realtime 訂閱略過: $e');
    }
  }

  void stopNotificationRealtime() {
    final RealtimeChannel? ch = _notificationChannel;
    _notificationChannel = null;
    _notificationChannelUid = '';
    if (ch != null) {
      unawaited(_supabase.removeChannel(ch));
    }
  }

  Future<void> markNotificationRead(String notificationId) async {
    final String cleanId = notificationId.trim();
    if (cleanId.isEmpty) return;
    bool changed = false;
    for (final item in userNotifications) {
      if ((item['id'] ?? '').toString().trim() == cleanId) {
        if (item['is_read'] != true) {
          item['is_read'] = true;
          changed = true;
        }
      }
    }
    if (changed) {
      _safeNotifyListeners();
    }
    final String uid = resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return;
    try {
      await _supabase
          .from('user_notifications')
          .update({'is_read': true})
          .eq('id', cleanId)
          .eq('recipient_id', uid);
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 標記單則通知已讀略過: $e');
    }
  }

  Future<void> markAllNotificationsRead() async {
    bool changed = false;
    for (final item in userNotifications) {
      if (item['is_read'] != true) {
        item['is_read'] = true;
        changed = true;
      }
    }
    for (final item in notificationsList) {
      if (item is Map && item['unread'] == true) {
        item['unread'] = false;
        changed = true;
      }
    }
    if (changed) {
      _safeNotifyListeners();
    }
    final String uid = resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return;
    try {
      await _supabase
          .from('user_notifications')
          .update({'is_read': true})
          .eq('recipient_id', uid)
          .eq('is_read', false);
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 標記全部通知已讀略過: $e');
    }
  }

  Future<void> sendUserNotification({
    required String recipientId,
    required String category,
    required String title,
    required String body,
    String targetType = '',
    String targetId = '',
    String targetTitle = '',
    String city = '',
  }) async {
    final String cleanRecipient = recipientId.trim();
    final String myUid = resolveActiveUserIdentity().trim();
    if (cleanRecipient.isEmpty || cleanRecipient == myUid) return;
    final String senderName = currentUserName.trim().isNotEmpty
        ? currentUserName.trim()
        : (myUid.isNotEmpty ? myUid : '系統');
    final String cleanCategory =
        category.trim().isNotEmpty ? category.trim() : 'new_activity';
    final String nowIso = DateTime.now().toUtc().toIso8601String();
    final String notifId =
        'ntf_${DateTime.now().microsecondsSinceEpoch}_${myUid.isNotEmpty ? myUid : 'sys'}_$cleanRecipient';
    try {
      await _supabase.from('user_notifications').insert({
        'id': notifId,
        'recipient_id': cleanRecipient,
        'sender_id': myUid,
        'sender_name': senderName,
        'category': cleanCategory,
        'title': title.trim(),
        'body': body.trim(),
        'target_type': targetType.trim(),
        'target_id': targetId.trim(),
        'target_title': targetTitle.trim(),
        'city': city.trim(),
        'is_read': false,
        'created_at': nowIso,
      });
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 發送用戶通知略過: $e');
    }
  }

  Future<void> sendSameCityActivityNotification({
    required String groupId,
    required String groupName,
    required String city,
    String district = '',
  }) async {
    final String cleanGroupId = groupId.trim();
    final String cleanGroupName =
        groupName.trim().isNotEmpty ? groupName.trim() : '新組局活動';
    final String cleanCity = city.trim();
    final String cleanDistrict = district.trim();
    if (cleanGroupId.isEmpty || cleanCity.isEmpty) return;
    final String myUid = resolveActiveUserIdentity().trim();
    final String senderName = currentUserName.trim().isNotEmpty
        ? currentUserName.trim()
        : (myUid.isNotEmpty ? myUid : '群主');
    try {
      final rows = await _supabase
          .from('profiles')
          .select('id, notify_all, notify_new_activity')
          .eq('city', cleanCity)
          .limit(120);
      final List<Map<String, dynamic>> batch = <Map<String, dynamic>>[];
      final int baseMicros = DateTime.now().microsecondsSinceEpoch;
      final String nowIso = DateTime.now().toUtc().toIso8601String();
      final String locText =
          cleanDistrict.isNotEmpty ? '$cleanCity · $cleanDistrict' : cleanCity;
      int idx = 0;
      for (final row in (rows as List)) {
        if (row is! Map) continue;
        final String targetUid = (row['id'] ?? '').toString().trim();
        if (targetUid.isEmpty || targetUid == myUid) continue;
        if (row['notify_all'] == false || row['notify_new_activity'] == false) {
          continue;
        }
        batch.add({
          'id': 'ntf_act_${baseMicros}_${idx}_$targetUid',
          'recipient_id': targetUid,
          'sender_id': myUid,
          'sender_name': senderName,
          'category': 'new_activity',
          'title': '$locText 有新活動：$cleanGroupName',
          'body': '$senderName 發起了新組局，點擊查看詳情並報名參加',
          'target_type': 'group',
          'target_id': cleanGroupId,
          'target_title': cleanGroupName,
          'city': cleanCity,
          'is_read': false,
          'created_at': nowIso,
        });
        idx++;
      }
      if (batch.isEmpty) return;
      await _supabase.from('user_notifications').insert(batch);
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 發送同城新活動通知略過: $e');
    }
  }

  void addNotification({
    required String category,
    required String title,
    required String body,
    String time = '剛剛',
    String target = 'friends',
    bool unread = true,
  }) {
    notificationsList.insert(0, {
      'id': 'n_${DateTime.now().millisecondsSinceEpoch}_${notificationsList.length}',
      'category': category,
      'title': title,
      'body': body,
      'time': time,
      'unread': unread,
      'target': target,
    });
    _safeNotifyListeners();
  }

  void markAllNotificationsAsRead() {
    unawaited(markAllNotificationsRead());
  }

  bool showBirthdayConstellation = true;
  bool showActivityRecord = true;
  bool showInterestTags = true;
  bool showBottomTabs = true;
  bool privateDynamicForNonFriends = false;
  bool searchById = true;
  bool recommendToNearby = true;

  final Map _chatMessagesByRoom = {};
  final Map hongkongDistrictStats = {
    '香港島': {'count': 45, 'people': 890},
    '九龍': {'count': 60, 'people': 1250},
    '新界': {'count': 30, 'people': 520},
  };
  final Map shenzhenDistrictStats = {
    '福田': {'count': 38, 'people': 715},
    '南山': {'count': 55, 'people': 1020},
    '羅湖': {'count': 35, 'people': 660},
    '寶安': {'count': 15, 'people': 180},
    '龍華': {'count': 90, 'people': 1050},
    '龍崗': {'count': 14, 'people': 210},
    '光明': {'count': 15, 'people': 180},
    '鹽田': {'count': 9, 'people': 135},
    '坪山': {'count': 12, 'people': 160},
    '大鵬': {'count': 8, 'people': 110},
  };

  String buildChatRoomKey({required String chatTitle, required bool isGroup}) {
    final String uid = resolveActiveUserIdentity();
    final String prefix = isGroup ? 'group' : 'dm';
    return '$uid::$prefix::$chatTitle';
  }

  List getOrCreateRoomMessages(
      {required String chatTitle, required bool isGroup}) {
    final String key = buildChatRoomKey(chatTitle: chatTitle, isGroup: isGroup);
    return _chatMessagesByRoom.putIfAbsent(key, () => []) as List;
  }

  void clearRoomMessages({required String chatTitle, required bool isGroup}) {
    _chatMessagesByRoom[buildChatRoomKey(
        chatTitle: chatTitle, isGroup: isGroup)] = [];
    _safeNotifyListeners();
  }

  bool hasRoomMessages({required String chatTitle, required bool isGroup}) {
    final list = _chatMessagesByRoom[
        buildChatRoomKey(chatTitle: chatTitle, isGroup: isGroup)];
    return list is List && list.isNotEmpty;
  }

  DateTime? _parseIsoDateTime(dynamic rawVal) {
    if (rawVal == null) return null;
    final str = rawVal.toString().trim();
    if (str.isEmpty) return null;
    try {
      DateTime dt = DateTime.parse(str);
      if (!str.endsWith('Z') &&
          !str.contains('+') &&
          !RegExp(r'-\d{2}:').hasMatch(str)) {
        dt = DateTime.utc(
          dt.year,
          dt.month,
          dt.day,
          dt.hour,
          dt.minute,
          dt.second,
          dt.millisecond,
          dt.microsecond,
        );
      }
      return dt.toLocal();
    } catch (_) {
      return null;
    }
  }

  Future syncRoomMessagesWithSupabase({
    required String roomId,
    required String chatTitle,
    required bool isGroup,
  }) async {
    final String activeUid = resolveActiveUserIdentity();
    if (activeUid.isEmpty) return [];
    final String key = buildChatRoomKey(chatTitle: chatTitle, isGroup: isGroup);
    final String cleanRoom = roomId.trim();
    if (cleanRoom.isEmpty) {
      return getOrCreateRoomMessages(chatTitle: chatTitle, isGroup: isGroup);
    }
    try {
      final rows = await _supabase
          .from('chat_messages')
          .select(
              'id, sender_id, recipient_id, message, msg_type, read_by, created_at')
          .eq('room_id', cleanRoom)
          .order('created_at', ascending: true);
      if (rows.isNotEmpty) {
        final List converted = [
          for (final row in rows) ...[
            () {
              final String sId = (row['sender_id'] ?? '').toString().trim();
              final bool isMe = activeUid.isNotEmpty && sId == activeUid;
              final dt = _parseIsoDateTime(row['created_at']);
              final String timeDisplay = dt != null
                  ? '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}'
                  : '';
              final List readByList = row['read_by'] is List
                  ? List.from(row['read_by'] as List)
                  : const [];
              return {
                'id': (row['id'] ?? '').toString(),
                'sender': isMe ? 'me' : 'other',
                'senderId': sId,
                'senderName': isMe ? currentUserName : chatTitle,
                'recipientId': (row['recipient_id'] ?? '').toString(),
                'time': timeDisplay,
                'text': (row['message'] ?? '').toString(),
                'type': (row['msg_type'] ?? 'text').toString(),
                'readBy': readByList,
              };
            }(),
          ],
        ];
        _chatMessagesByRoom[key] = converted;
        _safeNotifyListeners();
        return converted;
      }
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 同步房間訊息略過: $e');
    }
    return getOrCreateRoomMessages(chatTitle: chatTitle, isGroup: isGroup);
  }

  Future sendAndSaveMessageToSupabase({
    required String roomId,
    required String chatTitle,
    required bool isGroup,
    required Map messagePayload,
  }) async {
    final String activeUid = resolveActiveUserIdentity();
    if (activeUid.isEmpty) return;
    final String key = buildChatRoomKey(chatTitle: chatTitle, isGroup: isGroup);
    (_chatMessagesByRoom.putIfAbsent(key, () => []) as List).add(messagePayload);
    final String text = (messagePayload['text'] ?? '').toString();
    final String timeStr = (messagePayload['time'] ?? '').toString();
    final String sId =
        (messagePayload['senderId'] ?? activeUid).toString().trim();
    final String rId =
        (messagePayload['recipientId'] ?? '').toString().trim();
    if (roomId.trim().isNotEmpty) {
      recordDirectMessageSent(
        roomId: roomId,
        peerUid: rId.isNotEmpty ? rId : chatTitle,
        peerName: chatTitle,
        messageText: text,
        timeText: timeStr,
        isFromMe: true,
      );
    }
    final String cleanRoom = roomId.trim();
    if (cleanRoom.isEmpty) return;
    try {
      await _supabase.from('chat_messages').insert({
        'id': (messagePayload['id'] ??
                'msg_${DateTime.now().microsecondsSinceEpoch}')
            .toString(),
        'room_id': cleanRoom,
        'sender_id': sId.isNotEmpty ? sId : activeUid,
        'recipient_id': rId,
        'message': text,
        'msg_type': (messagePayload['type'] ?? 'text').toString(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 寫入 Supabase chat_messages 略過: $e');
    }
  }

  Future fetchLatestMessagesForOverview() async {
    final Map result = {};
    final String myUid = resolveActiveUserIdentity().trim();
    if (myUid.isEmpty) return result;
    try {
      final rows = await _supabase
          .from('chat_messages')
          .select('room_id, message, msg_type, created_at, sender_id, recipient_id')
          .or('sender_id.eq.$myUid,recipient_id.eq.$myUid')
          .order('created_at', ascending: false)
          .limit(80);
      for (final row in rows) {
        final String roomId = (row['room_id'] ?? '').toString().trim();
        if (roomId.isEmpty || result.containsKey(roomId)) continue;
        final dt = _parseIsoDateTime(row['created_at']);
        final String rawMsg = (row['message'] ?? '').toString();
        final String rawType = (row['msg_type'] ?? '').toString();
        result[roomId] = {
          'text': formatChatPreviewText(rawMsg, msgType: rawType),
          'time': dt != null
              ? '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}'
              : '',
          'timestamp': dt?.millisecondsSinceEpoch ?? 0,
          'sender_id': (row['sender_id'] ?? '').toString(),
          'recipient_id': (row['recipient_id'] ?? '').toString(),
        };
      }
    } catch (e) {
      debugPrint('ℹ️ [AppSharedState] 撈取最新訊息總覽略過: $e');
    }
    return result;
  }

  Future pushAndRefresh(
    BuildContext context,
    Widget page, {
    required VoidCallback onReturned,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => page),
    );
    if (context.mounted) onReturned();
  }
}