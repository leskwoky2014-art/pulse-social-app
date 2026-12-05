import 'package:flutter/material.dart';
import 'app_shared_state.dart';

// -----------------------------------------------------------------------------
// 帳號與隱私權限設定頁面 (privacy_settings_screen.dart) - 統一共享狀態版
// -----------------------------------------------------------------------------
class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> {
  final AppSharedState _shared = AppSharedState.instance;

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
                              '平台所有非黑名單用戶均可自由申請（搭配喜好項目禮品送禮加好友）。',
                              style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white10, height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.lock_outline, color: Color(0xFFFFD700), size: 20),
                  title: const Text('非好友時鎖定動態（申請好友後解鎖）', style: TextStyle(color: Colors.white, fontSize: 13)),
                  subtitle: const Text('關閉後，非好友也可瀏覽公開動態', style: TextStyle(color: Colors.white38, fontSize: 10.5)),
                  value: _shared.privateDynamicForNonFriends,
                  activeColor: primaryColor,
                  onChanged: (val) => setState(() => _shared.privateDynamicForNonFriends = val),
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
          const SizedBox(height: 6),
          const Text(
            '💡 禮物廚櫃與四維評分（信用／豪氣／活躍／氣質）為公開對比與群主出席評估依據，維持公開展示。',
            style: TextStyle(color: Color(0xFFFFD700), fontSize: 10.5, height: 1.3),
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
                SwitchListTile(
                  secondary: const Icon(Icons.cake_outlined, color: Colors.white70, size: 20),
                  title: const Text('在主頁展示出生日期、星座、生肖', style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: _shared.showBirthdayConstellation,
                  activeColor: primaryColor,
                  onChanged: (val) => setState(() => _shared.showBirthdayConstellation = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.event_note, color: Colors.white70, size: 20),
                  title: const Text('在主頁公開顯示近期活動與參與紀錄', style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: _shared.showActivityRecord,
                  activeColor: primaryColor,
                  onChanged: (val) => setState(() => _shared.showActivityRecord = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.local_offer_outlined, color: Colors.white70, size: 20),
                  title: const Text('在主頁公開顯示愛好標籤', style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: _shared.showInterestTags,
                  activeColor: primaryColor,
                  onChanged: (val) => setState(() => _shared.showInterestTags = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.tab_outlined, color: Colors.white70, size: 20),
                  title: const Text('在主頁顯示底部四個 Tab（動態/活動/收藏/喜歡）', style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: _shared.showBottomTabs,
                  activeColor: primaryColor,
                  onChanged: (val) => setState(() => _shared.showBottomTabs = val),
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
                SwitchListTile(
                  secondary: const Icon(Icons.search, color: Colors.white70, size: 20),
                  title: const Text('允許透過會員 ID 搜尋到我', style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: _shared.searchById,
                  activeColor: primaryColor,
                  onChanged: (val) => setState(() => _shared.searchById = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.explore_outlined, color: Colors.white70, size: 20),
                  title: const Text('允許將我推薦給附近的人 / 廣場推薦', style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: _shared.recommendToNearby,
                  activeColor: primaryColor,
                  onChanged: (val) => setState(() => _shared.recommendToNearby = val),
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