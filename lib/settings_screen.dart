import 'package:flutter/material.dart';
import 'app_shared_state.dart';
import 'blacklist_screen.dart';
import 'privacy_settings_screen.dart';

// -----------------------------------------------------------------------------
// 系統與帳號設定頁面 (settings_screen.dart) - 邏輯收口完整版
// -----------------------------------------------------------------------------
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AppSharedState _shared = AppSharedState.instance;
  bool _pushNotifications = true;
  bool _privateMode = false;
  int _cacheSizeMb = 128;

  @override
  Widget build(BuildContext context) {
    const Color primaryColor = Color(0xFFFF4B2B);
    const Color darkBg = Colors.black;
    const Color cardBg = Color(0xFF1E1E26);

    return Scaffold(
      backgroundColor: darkBg,
      appBar: AppBar(
        backgroundColor: darkBg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '系統與帳號設定',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // ==================== 1. 帳號與安全 ====================
          const Text(
            '帳號與安全',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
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
                _buildSettingTile(
                  icon: Icons.person_outline,
                  title: '帳號與隱私權限',
                  onTap: () {
                    _shared.pushAndRefresh(
                      context,
                      const PrivacySettingsScreen(),
                      onReturned: () {
                        if (mounted) setState(() {});
                      },
                    );
                  },
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildSettingTile(
                  icon: Icons.block,
                  title: '黑名單管理',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const BlacklistScreen(),
                      ),
                    );
                  },
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildSettingTile(
                  icon: Icons.swap_horiz,
                  title: '切換帳號',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('切換帳號功能建構中...'),
                        backgroundColor: Colors.black87,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // ==================== 2. 通用與偏好 ====================
          const Text(
            '通用與偏好',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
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
                  secondary: const Icon(
                    Icons.notifications_outlined,
                    color: Colors.white70,
                    size: 20,
                  ),
                  title: const Text(
                    '接收推播通知',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  value: _pushNotifications,
                  activeColor: primaryColor,
                  onChanged: (val) => setState(() => _pushNotifications = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                SwitchListTile(
                  secondary: const Icon(
                    Icons.visibility_off_outlined,
                    color: Colors.white70,
                    size: 20,
                  ),
                  title: const Text(
                    '隱私防護模式 (隱藏在線狀態)',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  value: _privateMode,
                  activeColor: primaryColor,
                  onChanged: (val) => setState(() => _privateMode = val),
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildSettingTile(
                  icon: Icons.cleaning_services_outlined,
                  title: '清除緩存快取',
                  trailing: Text(
                    '$_cacheSizeMb MB',
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  onTap: () {
                    setState(() => _cacheSizeMb = 0);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('已成功清除快取！'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // ==================== 3. 關於與支援 ====================
          const Text(
            '關於與支援',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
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
                _buildSettingTile(
                  icon: Icons.info_outline,
                  title: '關於我們與版本',
                  trailing: const Text(
                    'v2.1.0',
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  onTap: () => _showAboutDialog(context),
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildSettingTile(
                  icon: Icons.headset_mic_outlined,
                  title: '線上客服與回報',
                  onTap: () => _showCustomerServiceDialog(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 36),
          // 登出按鈕
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: primaryColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () => _showLogoutConfirmDialog(context),
            child: const Text(
              '登出帳號',
              style: TextStyle(
                color: primaryColor,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.white70, size: 20),
      title: Text(
        title,
        style: const TextStyle(color: Colors.white, fontSize: 13),
      ),
      trailing: trailing ??
          const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 14),
      onTap: onTap,
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E26),
        title: Row(
          children: const [
            Icon(Icons.spa, color: Color(0xFFFF4B2B), size: 22),
            SizedBox(width: 8),
            Text(
              '關於我們',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: const Text(
          '搭子社交 App (My Social App)\n專為香港與大灣區都會男女打造的輕奢社交平台。\n結合實體餐飲、微醺酒吧組局與高品質短視頻互動，讓每一次相遇都充滿質感。\n\n當前版本：v2.1.0 (Build 2026)',
          style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              '了解',
              style: TextStyle(color: Color(0xFFFF4B2B)),
            ),
          ),
        ],
      ),
    );
  }

  void _showCustomerServiceDialog(BuildContext context) {
    String selectedType = '查詢';
    final TextEditingController msgController = TextEditingController();
    bool disposed = false;

    void safeDispose() {
      if (!disposed) {
        disposed = true;
        msgController.dispose();
      }
    }

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E1E26),
            title: const Text(
              '線上客服與意見回報',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '選擇回報類型：',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: ['查詢', '合作', '投訴'].map((type) {
                        final isSelected = selectedType == type;
                        return ChoiceChip(
                          label: Text(
                            type,
                            style: TextStyle(
                              color:
                                  isSelected ? Colors.white : Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: const Color(0xFFFF4B2B),
                          backgroundColor: const Color(0xFF2C2C38),
                          onSelected: (val) =>
                              setDialogState(() => selectedType = type),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '請詳細描述您的問題或需求：',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: msgController,
                      maxLines: 4,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      decoration: InputDecoration(
                        hintText: '請輸入內容...',
                        hintStyle: const TextStyle(color: Colors.white24),
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.white24),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('已成功附加截圖！'),
                            backgroundColor: Colors.black87,
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.camera_alt_outlined,
                        color: Colors.white70,
                        size: 16,
                      ),
                      label: const Text(
                        '上傳相關截圖證明 (選填)',
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '💡 溫馨提示：我們承諾會在收到訊息後的 48小時內透過系統通知回覆您的訴求。',
                      style: TextStyle(
                        color: Color(0xFFFFD700),
                        fontSize: 10.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text(
                  '取消',
                  style: TextStyle(color: Colors.white54),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF4B2B),
                ),
                onPressed: () {
                  Navigator.pop(dialogContext);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('已成功提交！我們將在 48 小時內回覆您。'),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
                child: const Text(
                  '提交回報',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ).whenComplete(safeDispose);
  }

  void _showLogoutConfirmDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E26),
        title: const Text(
          '提示',
          style: TextStyle(color: Colors.white, fontSize: 15),
        ),
        content: const Text(
          '確定要登出當前帳號嗎？',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              '取消',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('已安全登出帳號'),
                  backgroundColor: Color(0xFFFF4B2B),
                ),
              );
            },
            child: const Text(
              '確定登出',
              style: TextStyle(
                color: Color(0xFFFF4B2B),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}