import 'package:flutter/material.dart';

// -----------------------------------------------------------------------------
// 黑名單管理頁面 (blacklist_screen.dart)
// -----------------------------------------------------------------------------
class BlacklistScreen extends StatefulWidget {
  const BlacklistScreen({super.key});

  @override
  State<BlacklistScreen> createState() => _BlacklistScreenState();
}

class _BlacklistScreenState extends State<BlacklistScreen> {
  // 💡 修正泛型宣告：完整寫出 List>
  final _blacklistUsers = [
{'id': '1', 'name': '推銷達人小明', 'reason': '發送廣告騷擾訊息', 'date': '2026-03-15'},
    {'id': '2', 'name': '某某夜行客', 'reason': '言語不當與不禮貌行為', 'date': '2026-04-02'},
    {'id': '3', 'name': '假冒組局者', 'reason': '惡意爽約未出席', 'date': '2026-04-10'},
  ];

  void _unblockUser(String id, String name) {
    setState(() {
      _blacklistUsers.removeWhere((user) => user['id'] == id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已成功將 "$name" 解除封鎖'), backgroundColor: Colors.green),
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
          '黑名單管理',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: _blacklistUsers.isEmpty
          ? const Center(
              child: Text(
                '目前沒有被封鎖的用戶',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: _blacklistUsers.length,
              itemBuilder: (context, index) {
                final user = _blacklistUsers[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 22,
                        backgroundColor: Color(0xFF2C2C38),
                        child: Icon(Icons.person_off, color: Colors.white54, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user['name']!,
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '原因：${user['reason']}',
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '封鎖時間：${user['date']}',
                              style: const TextStyle(color: Colors.white38, fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: primaryColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        ),
                        onPressed: () => _unblockUser(user['id']!, user['name']!),
                        child: const Text(
                          '解除封鎖',
                          style: TextStyle(color: primaryColor, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}