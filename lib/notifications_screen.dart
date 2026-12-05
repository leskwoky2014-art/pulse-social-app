import 'package:flutter/material.dart';
import 'app_shared_state.dart';
import 'friends_screen.dart';
import 'group_detail_screen.dart';

// -----------------------------------------------------------------------------
// 通知中心頁面 (notifications_screen.dart)
// 集中顯示：48h 自動退禮、好友申請/月卡格位解鎖、門檻調整、組局與6h解散動態
// -----------------------------------------------------------------------------
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final AppSharedState _shared = AppSharedState.instance;
  String _selectedFilter = '全部'; // 全部、未讀、退禮、好友/組局

  late List _notifications;

  @override
  void initState() {
    super.initState();
    _notifications = _buildInitialNotifications();
  }

  List _buildInitialNotifications() {
    return [
      {
        'id': 'n_1',
        'category': '退禮',
        'title': '48 小時未批自動退回禮物',
        'body': '「阿江」的好友申請逾 48 小時未批核，已自動退回廣告卡 x1。',
        'time': '剛剛',
        'unread': true,
        'target': 'friends',
      },
      {
        'id': 'n_2',
        'category': '退禮',
        'title': '被申請逾時退禮提醒',
        'body': '「阿森」的被申請逾 48 小時未批核，附帶外賣卡 x1 已自動退回。',
        'time': '15 分鐘前',
        'unread': true,
        'target': 'friends',
      },
      {
        'id': 'n_3',
        'category': '好友/組局',
        'title': '被申請門檻與好友格位說明',
        'body': '目前被申請門檻為「${_shared.favoriteGift}」；好友前 5 格免費，第 6~10 格各 1 張月卡開啟。',
        'time': '1 小時前',
        'unread': false,
        'target': 'friends',
      },
      {
        'id': 'n_4',
        'category': '好友/組局',
        'title': '組局 6 小時自動解散規則生效中',
        'body': '組局開始後滿 6 小時將自動解散下架，大廳與短視頻流同步更新。',
        'time': '2 小時前',
        'unread': false,
        'target': 'group',
      },
    ];
  }

  List _getFilteredNotifications() {
    final List result = [];
    for (var item in _notifications) {
      final Map m = item as Map;
      final bool isUnread = m['unread'] == true;
      final String cat = (m['category'] ?? '').toString();

      if (_selectedFilter == '未讀' && !isUnread) continue;
      if (_selectedFilter == '退禮' && cat != '退禮') continue;
      if (_selectedFilter == '好友/組局' && cat != '好友/組局') continue;
      result.add(m);
    }
    return result;
  }

  void _markAllAsRead() {
    setState(() {
      for (var item in _notifications) {
        if (item is Map) {
          item['unread'] = false;
        }
      }
    });
  }

  void _onTapNotification(Map item) {
    setState(() {
      item['unread'] = false;
    });
    final String target = (item['target'] ?? '').toString();
    if (target == 'friends') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const FriendsListScreen()),
      );
    } else if (target == 'group') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const GroupDetailScreen(
            groupName: '組局活動詳情',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final List visibleItems = _getFilteredNotifications();
    int unreadCount = 0;
    for (var item in _notifications) {
      if (item is Map && item['unread'] == true) unreadCount++;
    }

    return Scaffold(
      backgroundColor: const Color(0xFF121214),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121214),
        elevation: 0,
        title: Text(
          unreadCount > 0 ? '通知中心 ($unreadCount)' : '通知中心',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _markAllAsRead,
            child: const Text(
              '全部已讀',
              style: TextStyle(color: Color(0xFFFFD200), fontSize: 12),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // 分類篩選列
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: ['全部', '未讀', '退禮', '好友/組局'].map((tab) {
                final bool active = _selectedFilter == tab;
                return GestureDetector(
                  onTap: () => setState(() => _selectedFilter = tab),
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: active
                          ? const Color(0xFFFF4B2B)
                          : const Color(0xFF1E1E26),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: active
                            ? const Color(0xFFFF4B2B)
                            : Colors.white12,
                      ),
                    ),
                    child: Text(
                      tab,
                      style: TextStyle(
                        color: active ? Colors.white : Colors.white70,
                        fontSize: 12,
                        fontWeight:
                            active ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: visibleItems.isEmpty
                ? const Center(
                    child: Text(
                      '目前沒有相關通知',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: visibleItems.length,
                    itemBuilder: (context, index) {
                      final Map m = visibleItems[index] as Map;
                      final bool isUnread = m['unread'] == true;
                      final String title = (m['title'] ?? '').toString();
                      final String body = (m['body'] ?? '').toString();
                      final String time = (m['time'] ?? '').toString();
                      final String cat = (m['category'] ?? '').toString();

                      return GestureDetector(
                        onTap: () => _onTapNotification(m),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E1E26),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isUnread
                                  ? const Color(0xFFFF4B2B).withOpacity(0.55)
                                  : Colors.white10,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (isUnread) ...[
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(right: 6),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFFF4B2B),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ],
                                  Expanded(
                                    child: Text(
                                      title,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    cat,
                                    style: const TextStyle(
                                      color: Color(0xFFFFD200),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                body,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    time,
                                    style: const TextStyle(
                                      color: Colors.white38,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                  const Text(
                                    '點擊前往查看 →',
                                    style: TextStyle(
                                      color: Color(0xFF5FA8FF),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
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
          ),
        ],
      ),
    );
  }
}