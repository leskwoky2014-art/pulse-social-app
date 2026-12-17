import 'dart:async';
import 'package:flutter/material.dart';
import 'app_shared_state.dart';
import 'chat_detail_screen.dart';
import 'friends_screen.dart';
import 'group_detail_screen.dart';
import 'other_user_profile_screen.dart';
import 'privacy_settings_screen.dart';

// -----------------------------------------------------------------------------
// 通知中心頁面 (notifications_screen.dart) - 雲端即時同步版
// 支援分類篩選：全部、未讀、好友關注、訊息、新活動；支援一鍵已讀與跳轉設定
// -----------------------------------------------------------------------------
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const Color _bgBlack = Colors.black;
  static const Color _cardBg = Color(0xFF0E1522);
  static const Color _neonBlue = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const Color _neonRed = Color(0xFFFF4B72);
  static const FontWeight _thinWeight = FontWeight.w300;

  static const List<String> _filters = <String>[
    '全部',
    '未讀',
    '好友關注',
    '訊息',
    '新活動',
  ];

  final AppSharedState _shared = AppSharedState.instance;

  String _selectedFilter = '全部';
  bool _isInitialLoading = true;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _shared.addListener(_onSharedStateChanged);
    unawaited(_loadInitialNotifications());
  }

  @override
  void dispose() {
    _isDisposed = true;
    _shared.removeListener(_onSharedStateChanged);
    super.dispose();
  }

  void _onSharedStateChanged() {
    if (_isDisposed || !mounted) return;
    setState(() {});
  }

  Future<void> _loadInitialNotifications() async {
    try {
      await _shared.fetchNotificationsFromSupabase();
    } finally {
      if (!_isDisposed && mounted) {
        setState(() => _isInitialLoading = false);
      }
    }
  }

  Future<void> _handleRefresh() async {
    await _shared.fetchNotificationsFromSupabase();
    if (!_isDisposed && mounted) {
      setState(() {});
    }
  }

  List<Map<String, dynamic>> _getFilteredNotifications() {
    final List<Map<String, dynamic>> result = <Map<String, dynamic>>[];
    for (final Map<String, dynamic> item in _shared.userNotifications) {
      final bool isUnread = item['is_read'] != true;
      final String cat = (item['category'] ?? '').toString().trim();
      if (_selectedFilter == '未讀' && !isUnread) continue;
      if (_selectedFilter == '好友關注' &&
          cat != 'friend_request' &&
          cat != 'follow') {
        continue;
      }
      if (_selectedFilter == '訊息' &&
          cat != 'group_message' &&
          cat != 'direct_message') {
        continue;
      }
      if (_selectedFilter == '新活動' && cat != 'new_activity') continue;
      result.add(item);
    }
    return result;
  }

  void _markAllAsRead() {
    unawaited(_shared.markAllNotificationsRead());
  }

  void _openNotificationSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PrivacySettingsScreen()),
    );
  }

  void _onTapNotification(Map<String, dynamic> item) {
    final String id = (item['id'] ?? '').toString().trim();
    if (id.isNotEmpty && item['is_read'] != true) {
      unawaited(_shared.markNotificationRead(id));
    }
    if (!mounted) return;

    final String targetType = (item['target_type'] ?? '').toString().trim();
    final String targetId = (item['target_id'] ?? '').toString().trim();
    final String targetTitle = (item['target_title'] ?? '').toString().trim();
    final String category = (item['category'] ?? '').toString().trim();
    final String senderId = (item['sender_id'] ?? '').toString().trim();
    final String senderName = (item['sender_name'] ?? '').toString().trim();
    final String city = (item['city'] ?? '').toString().trim();

    if (targetType == 'friends' ||
        (targetType.isEmpty && category == 'friend_request')) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const FriendsListScreen()),
      );
      return;
    }

    if (targetType == 'profile' ||
        (targetType.isEmpty && category == 'follow')) {
      final String userKey = targetId.isNotEmpty
          ? targetId
          : (senderId.isNotEmpty
              ? senderId
              : (targetTitle.isNotEmpty ? targetTitle : senderName));
      if (userKey.isNotEmpty) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OtherUserProfileDetailScreen(
              userName: userKey,
              initialRelation: category == 'follow' ? 'follower' : 'none',
            ),
          ),
        );
      } else {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const FriendsListScreen()),
        );
      }
      return;
    }

    if (targetType == 'chat' ||
        (targetType.isEmpty &&
            (category == 'group_message' || category == 'direct_message'))) {
      final bool isGroupChat =
          category == 'group_message' || targetId.startsWith('grp_');
      if (isGroupChat) {
        final String rawGroupId = targetId.trim();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatDetailScreen(
              groupId: rawGroupId.isNotEmpty ? rawGroupId : null,
              chatTitle: targetTitle.isNotEmpty ? targetTitle : '群組聊天',
              isGroup: true,
            ),
          ),
        );
      } else {
        final String peerUid = targetId.isNotEmpty ? targetId : senderId;
        final String chatTitle = targetTitle.isNotEmpty
            ? targetTitle
            : (senderName.isNotEmpty ? senderName : '私訊聊天');
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatDetailScreen(
              chatTitle: chatTitle,
              targetUid: peerUid,
              isGroup: false,
            ),
          ),
        );
      }
      return;
    }

    if (targetType == 'group' ||
        (targetType.isEmpty && category == 'new_activity')) {
      final String rawGroupId = targetId.trim();
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => GroupDetailScreen(
            groupId: rawGroupId.isNotEmpty ? rawGroupId : null,
            groupName: targetTitle.isNotEmpty ? targetTitle : '組局活動詳情',
            city: city.isNotEmpty ? city : '香港',
          ),
        ),
      );
    }
  }

  String _formatRelativeTime(dynamic rawCreatedAt) {
    if (rawCreatedAt == null) return '';
    final String str = rawCreatedAt.toString().trim();
    if (str.isEmpty) return '';
    DateTime? dt = DateTime.tryParse(str);
    if (dt == null) return str;
    dt = dt.toLocal();
    final Duration diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return '剛剛';
    if (diff.inMinutes < 60) return '${diff.inMinutes} 分鐘前';
    if (diff.inHours < 24) return '${diff.inHours} 小時前';
    if (diff.inDays < 7) return '${diff.inDays} 天前';
    final String mm = dt.month.toString().padLeft(2, '0');
    final String dd = dt.day.toString().padLeft(2, '0');
    final String hh = dt.hour.toString().padLeft(2, '0');
    final String min = dt.minute.toString().padLeft(2, '0');
    return '$mm/$dd $hh:$min';
  }

  ({IconData icon, String label, Color accent}) _categoryMeta(String category) {
    switch (category.trim()) {
      case 'friend_request':
        return (
          icon: Icons.person_add_alt_1_rounded,
          label: '好友申請',
          accent: _neonYellow,
        );
      case 'follow':
        return (
          icon: Icons.favorite_rounded,
          label: '新增關注',
          accent: _neonRed,
        );
      case 'group_message':
        return (
          icon: Icons.groups_rounded,
          label: '群組訊息',
          accent: _neonYellow,
        );
      case 'direct_message':
        return (
          icon: Icons.chat_bubble_rounded,
          label: '私訊聊天',
          accent: _neonBlue,
        );
      case 'new_activity':
        return (
          icon: Icons.local_activity_rounded,
          label: '同城新活動',
          accent: _neonYellow,
        );
      default:
        return (
          icon: Icons.notifications_rounded,
          label: '系統通知',
          accent: _neonBlue,
        );
    }
  }

  Widget _buildNotificationCard(Map<String, dynamic> item) {
    final bool isUnread = item['is_read'] != true;
    final String category = (item['category'] ?? '').toString().trim();
    final String title = (item['title'] ?? '').toString().trim();
    final String body = (item['body'] ?? '').toString().trim();
    final String city = (item['city'] ?? '').toString().trim();
    final String timeText = _formatRelativeTime(item['created_at']);
    final bool categoryEnabled = _shared.isNotificationCategoryEnabled(category);
    final meta = _categoryMeta(category);

    return GestureDetector(
      onTap: () => _onTapNotification(item),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isUnread
                ? meta.accent.withValues(alpha: 0.48)
                : _neonBlue.withValues(alpha: 0.14),
            width: isUnread ? 1.15 : 0.9,
          ),
          boxShadow: isUnread
              ? [
                  BoxShadow(
                    color: meta.accent.withValues(alpha: 0.08),
                    blurRadius: 12,
                    spreadRadius: 0.5,
                  ),
                ]
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: meta.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: meta.accent.withValues(alpha: 0.38),
                ),
              ),
              child: Icon(meta.icon, color: meta.accent, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (isUnread)
                        Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: const BoxDecoration(
                            color: _neonRed,
                            shape: BoxShape.circle,
                          ),
                        ),
                      Expanded(
                        child: Text(
                          title.isNotEmpty ? title : meta.label,
                          style: TextStyle(
                            color: isUnread ? Colors.white : Colors.white70,
                            fontSize: 13.5,
                            fontWeight:
                                isUnread ? FontWeight.w500 : _thinWeight,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: meta.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: meta.accent.withValues(alpha: 0.35),
                            width: 0.7,
                          ),
                        ),
                        child: Text(
                          meta.label,
                          style: TextStyle(
                            color: meta.accent,
                            fontSize: 10,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (body.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      body,
                      style: TextStyle(
                        color: isUnread ? Colors.white70 : Colors.white54,
                        fontSize: 12,
                        height: 1.4,
                        fontWeight: _thinWeight,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (timeText.isNotEmpty)
                        Text(
                          timeText,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 10.5,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      if (city.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Icon(
                          Icons.location_on_outlined,
                          size: 11,
                          color: _neonYellow.withValues(alpha: 0.75),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          city,
                          style: TextStyle(
                            color: _neonYellow.withValues(alpha: 0.8),
                            fontSize: 10.5,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ],
                      if (!categoryEnabled) ...[
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.notifications_off_outlined,
                          size: 11,
                          color: Colors.white30,
                        ),
                      ],
                      const Spacer(),
                      Text(
                        '前往查看 →',
                        style: TextStyle(
                          color: _neonBlue.withValues(alpha: 0.88),
                          fontSize: 11,
                          fontWeight: _thinWeight,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> visibleItems = _getFilteredNotifications();
    final int unreadCount = _shared.unreadNotificationCount;

    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Scaffold(
        backgroundColor: _bgBlack,
        appBar: AppBar(
          backgroundColor: _bgBlack,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: _neonBlue,
              size: 18,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          centerTitle: true,
          title: Text(
            unreadCount > 0 ? '通知中心 ($unreadCount)' : '通知中心',
            style: const TextStyle(
              color: _neonBlue,
              fontSize: 17.5,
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
            TextButton(
              onPressed: _markAllAsRead,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 36),
              ),
              child: const Text(
                '全部已讀',
                style: TextStyle(
                  color: _neonYellow,
                  fontSize: 12,
                  fontWeight: _thinWeight,
                ),
              ),
            ),
            IconButton(
              onPressed: _openNotificationSettings,
              tooltip: '通知與提醒設定',
              icon: const Icon(
                Icons.tune_rounded,
                color: _neonBlue,
                size: 20,
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Column(
          children: [
            if (!_shared.notifyAll)
              GestureDetector(
                onTap: _openNotificationSettings,
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _neonYellow.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _neonYellow.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.notifications_off_outlined,
                        color: _neonYellow,
                        size: 16,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '已關閉即時通知總開關，點擊前往開啟提醒',
                          style: TextStyle(
                            color: _neonYellow,
                            fontSize: 11.5,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: _neonYellow,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: _filters.map((String tab) {
                  final bool active = _selectedFilter == tab;
                  final Color activeAccent =
                      (tab == '新活動') ? _neonYellow : _neonBlue;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedFilter = tab),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? activeAccent.withValues(alpha: 0.16)
                            : _cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: active
                              ? activeAccent
                              : Colors.white.withValues(alpha: 0.12),
                          width: active ? 1.15 : 0.9,
                        ),
                      ),
                      child: Text(
                        tab,
                        style: TextStyle(
                          color: active ? activeAccent : Colors.white70,
                          fontSize: 12,
                          fontWeight: active ? FontWeight.w500 : _thinWeight,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: _neonBlue,
                backgroundColor: _cardBg,
                onRefresh: _handleRefresh,
                child: _isInitialLoading && visibleItems.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: _neonBlue,
                          strokeWidth: 2,
                        ),
                      )
                    : visibleItems.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 80,
                            ),
                            children: [
                              Icon(
                                Icons.notifications_none_rounded,
                                color: _neonBlue.withValues(alpha: 0.35),
                                size: 48,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                '目前沒有相關通知',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 13.5,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                '下拉可重新同步雲端最新通知',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white30,
                                  fontSize: 11.5,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: visibleItems.length,
                            itemBuilder: (context, index) =>
                                _buildNotificationCard(visibleItems[index]),
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
