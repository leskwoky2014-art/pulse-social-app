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

  Widget _buildPrivacySwitch({
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    required bool value,
    required Color activeColor,
    required ValueChanged<bool> onChanged,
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