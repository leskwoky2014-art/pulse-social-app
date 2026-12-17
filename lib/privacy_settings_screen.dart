import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';

// -----------------------------------------------------------------------------
// 帳號與隱私權限設定頁面 (privacy_settings_screen.dart) - 雲端同步完整版
// -----------------------------------------------------------------------------
class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> {
  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<void> _syncPrivacyToSupabase() async {
    final String uid = _shared.resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return;
    try {
      await _supabase.from('profiles').update({
        'show_birthday_constellation': _shared.showBirthdayConstellation,
        'show_activity_record': _shared.showActivityRecord,
        'show_interest_tags': _shared.showInterestTags,
        'show_bottom_tabs': _shared.showBottomTabs,
        'private_dynamic_for_non_friends': _shared.privateDynamicForNonFriends,
        'search_by_id': _shared.searchById,
        'recommend_to_nearby': _shared.recommendToNearby,
      }).eq('id', uid);
      _shared.notifyStateChanged();
    } catch (e) {
      debugPrint('❌ 同步隱私設定至 Supabase 失敗: $e');
    }
  }

  void _onTogglePrivacy(VoidCallback applyLocal) {
    setState(applyLocal);
    _syncPrivacyToSupabase();
  }

  void _onToggleNotification(VoidCallback applyLocal) {
    setState(applyLocal);
    unawaited(_shared.syncNotificationPrefsToSupabase());
  }

  Widget _buildPrivacySwitch({
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    required bool value,
    required Color activeColor,
    required ValueChanged<bool>? onChanged,
  }) {
    return Material(
      color: Colors.transparent,
      child: SwitchListTile(
        secondary: Icon(icon, color: iconColor, size: 20),
        title: Text(
          title,
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
        subtitle: subtitle != null
            ? Text(
                subtitle,
                style: const TextStyle(color: Colors.white38, fontSize: 10.5),
              )
            : null,
        value: value,
        activeTrackColor: activeColor.withValues(alpha: 0.55),
        activeThumbColor: activeColor,
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color darkBg = Colors.black;
    const Color cardBg = Color(0xFF1E1E26);
    const Color primaryColor = Color(0xFFFF4B2B);
    const Color neonBlue = Color(0xFF00E5FF);
    final bool notifyAllOn = _shared.notifyAll;

    return Scaffold(
      backgroundColor: darkBg,
      appBar: AppBar(
        backgroundColor: darkBg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '帳號與隱私權限',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // ==================== 0. 通知與提醒設定 ====================
          const Text(
            '通知與提醒設定',
            style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: notifyAllOn
                    ? neonBlue.withValues(alpha: 0.25)
                    : Colors.white10,
              ),
            ),
            child: Column(
              children: [
                _buildPrivacySwitch(
                  icon: notifyAllOn
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                  iconColor: notifyAllOn ? neonBlue : Colors.white38,
                  title: '接收 App 即時通知總開關',
                  subtitle: notifyAllOn
                      ? '已開啟所有即時通知與未讀紅點提醒'
                      : '已暫停接收所有即時通知提醒',
                  value: _shared.notifyAll,
                  activeColor: neonBlue,
                  onChanged: (val) =>
                      _onToggleNotification(() => _shared.notifyAll = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                AnimatedOpacity(
                  opacity: notifyAllOn ? 1.0 : 0.42,
                  duration: const Duration(milliseconds: 180),
                  child: Column(
                    children: [
                      _buildPrivacySwitch(
                        icon: Icons.person_add_alt_1_outlined,
                        iconColor: const Color(0xFFFFD700),
                        title: '好友申請通知',
                        value: _shared.notifyFriendRequest,
                        activeColor: neonBlue,
                        onChanged: notifyAllOn
                            ? (val) => _onToggleNotification(
                                () => _shared.notifyFriendRequest = val)
                            : null,
                      ),
                      const Divider(color: Colors.white10, height: 1),
                      _buildPrivacySwitch(
                        icon: Icons.favorite_border_rounded,
                        iconColor: const Color(0xFFFF4B72),
                        title: '新增關注通知',
                        value: _shared.notifyFollow,
                        activeColor: neonBlue,
                        onChanged: notifyAllOn
                            ? (val) => _onToggleNotification(
                                () => _shared.notifyFollow = val)
                            : null,
                      ),
                      const Divider(color: Colors.white10, height: 1),
                      _buildPrivacySwitch(
                        icon: Icons.groups_outlined,
                        iconColor: const Color(0xFFFFF01F),
                        title: '群組訊息通知',
                        value: _shared.notifyGroupMessage,
                        activeColor: neonBlue,
                        onChanged: notifyAllOn
                            ? (val) => _onToggleNotification(
                                () => _shared.notifyGroupMessage = val)
                            : null,
                      ),
                      const Divider(color: Colors.white10, height: 1),
                      _buildPrivacySwitch(
                        icon: Icons.chat_bubble_outline_rounded,
                        iconColor: neonBlue,
                        title: '私訊聊天通知',
                        value: _shared.notifyDirectMessage,
                        activeColor: neonBlue,
                        onChanged: notifyAllOn
                            ? (val) => _onToggleNotification(
                                () => _shared.notifyDirectMessage = val)
                            : null,
                      ),
                      const Divider(color: Colors.white10, height: 1),
                      _buildPrivacySwitch(
                        icon: Icons.local_activity_outlined,
                        iconColor: const Color(0xFFFFF01F),
                        title: '同城新活動通知',
                        value: _shared.notifyNewActivity,
                        activeColor: neonBlue,
                        onChanged: notifyAllOn
                            ? (val) => _onToggleNotification(
                                () => _shared.notifyNewActivity = val)
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // ==================== 1. 好友與互動隱私 ====================
          const Text(
            '好友與互動隱私',
            style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Icon(Icons.people_outline, color: Color(0xFFFFD700), size: 20),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '誰可以向我發送好友申請',
                              style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                            SizedBox(height: 4),
                            Text(
                              '平台所有非黑名單用戶均可自由申請成為 30 天好友。',
                              style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildPrivacySwitch(
                  icon: Icons.lock_outline,
                  iconColor: const Color(0xFFFFD700),
                  title: '非好友時鎖定動態（申請好友後解鎖）',
                  subtitle: '關閉後，非好友也可瀏覽公開動態',
                  value: _shared.privateDynamicForNonFriends,
                  activeColor: primaryColor,
                  onChanged: (val) =>
                      _onTogglePrivacy(() => _shared.privateDynamicForNonFriends = val),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // ==================== 2. 個人主頁展示隱私 ====================
          const Text(
            '個人主頁展示隱私',
            style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                _buildPrivacySwitch(
                  icon: Icons.cake_outlined,
                  iconColor: Colors.white70,
                  title: '在主頁展示出生日期、星座、生肖',
                  value: _shared.showBirthdayConstellation,
                  activeColor: primaryColor,
                  onChanged: (val) =>
                      _onTogglePrivacy(() => _shared.showBirthdayConstellation = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildPrivacySwitch(
                  icon: Icons.event_note,
                  iconColor: Colors.white70,
                  title: '在主頁公開顯示近期活動與參與紀錄',
                  value: _shared.showActivityRecord,
                  activeColor: primaryColor,
                  onChanged: (val) =>
                      _onTogglePrivacy(() => _shared.showActivityRecord = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildPrivacySwitch(
                  icon: Icons.local_offer_outlined,
                  iconColor: Colors.white70,
                  title: '在主頁公開顯示愛好標籤',
                  value: _shared.showInterestTags,
                  activeColor: primaryColor,
                  onChanged: (val) =>
                      _onTogglePrivacy(() => _shared.showInterestTags = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildPrivacySwitch(
                  icon: Icons.tab_outlined,
                  iconColor: Colors.white70,
                  title: '在主頁顯示底部四個 Tab（動態/活動/收藏/喜歡）',
                  value: _shared.showBottomTabs,
                  activeColor: primaryColor,
                  onChanged: (val) =>
                      _onTogglePrivacy(() => _shared.showBottomTabs = val),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // ==================== 3. 搜尋與曝光隱私 ====================
          const Text(
            '搜尋與曝光隱私',
            style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                _buildPrivacySwitch(
                  icon: Icons.search,
                  iconColor: Colors.white70,
                  title: '允許透過會員 ID 搜尋到我',
                  value: _shared.searchById,
                  activeColor: primaryColor,
                  onChanged: (val) =>
                      _onTogglePrivacy(() => _shared.searchById = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildPrivacySwitch(
                  icon: Icons.explore_outlined,
                  iconColor: Colors.white70,
                  title: '允許將我推薦給附近的人 / 廣場推薦',
                  value: _shared.recommendToNearby,
                  activeColor: primaryColor,
                  onChanged: (val) =>
                      _onTogglePrivacy(() => _shared.recommendToNearby = val),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}