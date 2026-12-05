import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';
import 'group_detail_screen.dart';
import 'group_member_list_screen.dart';

// -----------------------------------------------------------------------------
// 群組詳情頁彈窗與選單集中收納模組 (group_dialog_helper.dart)
// -----------------------------------------------------------------------------
class GroupDialogHelper {
  GroupDialogHelper._();

  static const Color _bgDialog = Color(0xFF141824);
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _brightCyan = Color(0xFF80F6FF);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const int _maxAdminCount = 2;

  static bool _isAdminRole(String role) => role.contains('管理');

  static int _countAdmins(List members) {
    int count = 0;
    for (final m in members) {
      if (m is Map && _isAdminRole((m['role'] ?? '').toString())) {
        count++;
      }
    }
    return count;
  }

  static void _showSnack(
    BuildContext context,
    String text, {
    bool isError = false,
  }) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text, style: const TextStyle(fontWeight: _thinWeight)),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF0E3A4A),
      ),
    );
  }

  static Future<void> _dismissGroupInSupabase(String? groupId) async {
    final String gid = (groupId ?? '').trim();
    if (gid.isEmpty) return;
    try {
      await Supabase.instance.client.from('groups').update({
        'status': 'dismissed',
        'is_dismissed': true,
        'dismissed_at': DateTime.now().toIso8601String(),
        'enrolled_count': 0,
        'group_members': [],
      }).eq('id', gid);
      debugPrint('✅ [GroupDialogHelper] 已寫入 Supabase groups 解散狀態: $gid');
    } catch (e) {
      debugPrint('❌ [GroupDialogHelper] 解散群組寫入失敗: $e');
    }
  }

  static Future<void> _updateRequireApprovalInSupabase(
    String? groupId,
    bool nextVal,
  ) async {
    final String gid = (groupId ?? '').trim();
    if (gid.isEmpty) return;
    try {
      await Supabase.instance.client.from('groups').update({
        'require_approval': nextVal,
      }).eq('id', gid);
      debugPrint('✅ [GroupDialogHelper] 已同步 require_approval=$nextVal ($gid)');
    } catch (e) {
      debugPrint('❌ [GroupDialogHelper] 同步 require_approval 失敗: $e');
    }
  }

  static Future<void> _syncGroupMembersToSupabase({
    required String? groupId,
    required List members,
    required int enrolledCount,
    String? newCreatorId,
  }) async {
    final String gid = (groupId ?? '').trim();
    if (gid.isEmpty) return;
    final shared = AppSharedState.instance;
    final state = shared.getOrCreateGroupJoinState(gid);
    final List<dynamic> cleanedMembers = members
        .where((e) => e is Map)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    state['members'] = cleanedMembers;
    state['enrolledCount'] = enrolledCount;
    shared.notifyStateChanged();

    try {
      final Map<String, dynamic> payload = {
        'group_members': cleanedMembers,
        'enrolled_count': enrolledCount,
      };
      if (newCreatorId != null && newCreatorId.trim().isNotEmpty) {
        payload['creator_id'] = newCreatorId.trim();
      }
      await Supabase.instance.client.from('groups').update(payload).eq('id', gid);
      debugPrint('✅ [GroupDialogHelper] 已同步群成員至 Supabase ($gid)');
    } catch (e) {
      debugPrint('❌ [GroupDialogHelper] 同步群成員至 Supabase 失敗: $e');
    }
  }

  // 1. 入群申請審核彈窗
  static void showApprovalDialog({
    required BuildContext context,
    String? groupId,
    bool isHostOrAdmin = true,
    required bool requireApproval,
    required List pendingApplicants,
    required int enrolledCount,
    required int currentMaxMembers,
    required List membersList,
    required void Function(int nextCount, List nextApplicants, List nextMembers)
        onApproved,
  }) {
    if (!isHostOrAdmin) {
      _showSnack(context, '入群批核與管理員權限僅限群主與管理員操作', isError: true);
      return;
    }

    final shared = AppSharedState.instance;
    final List<dynamic> workingApplicants = [];

    void addUniqueApplicant(Map raw) {
      final String uid =
          (raw['userId'] ?? raw['user_id'] ?? '').toString().trim();
      final String name = (raw['name'] ?? '').toString().trim();
      final bool exists = workingApplicants.any((w) {
        if (w is! Map) return false;
        final String wUid = (w['userId'] ?? w['user_id'] ?? '').toString().trim();
        final String wName = (w['name'] ?? '').toString().trim();
        if (uid.isNotEmpty && wUid.isNotEmpty) return uid == wUid;
        return name.isNotEmpty && wName == name;
      });
      if (!exists) {
        workingApplicants.add(Map<String, dynamic>.from(raw));
      }
    }

    for (var item in pendingApplicants) {
      if (item is Map) {
        addUniqueApplicant(item);
      }
    }

    final String cleanGid = (groupId ?? '').trim();
    if (cleanGid.isNotEmpty) {
      final state = shared.getOrCreateGroupJoinState(cleanGid);
      final List cachedApps = (state['pendingApplicants'] as List?) ?? [];
      for (var app in cachedApps) {
        if (app is Map) {
          addUniqueApplicant(app);
        }
      }
    }

    final List<dynamic> workingMembers = membersList
        .where((item) => item is Map)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    int workingCount = enrolledCount;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final bool showEmptyState =
              !requireApproval || workingApplicants.isEmpty;
          return DefaultTextStyle.merge(
            style: const TextStyle(fontWeight: _thinWeight),
            child: AlertDialog(
              backgroundColor: _bgDialog,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
              ),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '入群申請審核',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  Text(
                    '$workingCount/$currentMaxMembers',
                    style: const TextStyle(
                      color: _neonCyan,
                      fontSize: 13,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: showEmptyState
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.inbox_outlined,
                              color: Colors.white30,
                              size: 38,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              !requireApproval
                                  ? '目前設置為「超過 5 人可直入」，無待審核申請'
                                  : '目前沒有正在申請加入本群的用戶',
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 12.5,
                                fontWeight: _thinWeight,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '現有管理員：${_countAdmins(workingMembers)}/$_maxAdminCount 名',
                              style: const TextStyle(
                                color: _brightCyan,
                                fontSize: 11.5,
                                fontWeight: _thinWeight,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: workingApplicants.length,
                        itemBuilder: (context, index) {
                          final applicant = workingApplicants[index] as Map;
                          final String name =
                              (applicant['name'] ?? '新用戶').toString();
                          final String uid = (applicant['userId'] ??
                                  applicant['user_id'] ??
                                  'u_${DateTime.now().millisecondsSinceEpoch}')
                              .toString()
                              .trim();
                          final String note =
                              (applicant['note'] ?? '').toString();
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0D131F),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: _neonCyan.withValues(alpha: 0.2)),
                            ),
                            child: Row(
                              children: [
                                const CircleAvatar(
                                  radius: 18,
                                  backgroundColor: Colors.white12,
                                  child: Icon(
                                    Icons.person,
                                    color: Colors.white70,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: _thinWeight,
                                        ),
                                      ),
                                      if (note.isNotEmpty)
                                        Text(
                                          note,
                                          style: const TextStyle(
                                            color: Colors.white54,
                                            fontSize: 11,
                                            fontWeight: _thinWeight,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    workingApplicants.removeAt(index);
                                    if (cleanGid.isNotEmpty) {
                                      final state = shared
                                          .getOrCreateGroupJoinState(cleanGid);
                                      state['pendingApplicants'] =
                                          List.from(workingApplicants);
                                      if (uid ==
                                          shared.resolveActiveUserIdentity()) {
                                        state['hasApplied'] = false;
                                      }
                                      shared.notifyStateChanged();
                                    }
                                    setDialogState(() {});
                                  },
                                  child: const Text(
                                    '拒絕',
                                    style: TextStyle(
                                      color: Colors.white54,
                                      fontSize: 11,
                                      fontWeight: _thinWeight,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                ElevatedButton(
                                  onPressed: () {
                                    if (workingCount >= currentMaxMembers) {
                                      _showSnack(context, '已達群組人數上限，請先調高上限',
                                          isError: true);
                                      return;
                                    }
                                    workingApplicants.removeAt(index);
                                    workingCount += 1;
                                    final bool alreadyMember =
                                        workingMembers.any((m) {
                                      if (m is! Map) return false;
                                      final mUid =
                                          (m['userId'] ?? m['user_id'] ?? '')
                                              .toString()
                                              .trim();
                                      return mUid.isNotEmpty && mUid == uid;
                                    });
                                    if (!alreadyMember) {
                                      workingMembers.add({
                                        'userId': uid,
                                        'name': name,
                                        'role': '群友',
                                      });
                                    }
                                    if (cleanGid.isNotEmpty) {
                                      final state = shared
                                          .getOrCreateGroupJoinState(cleanGid);
                                      state['pendingApplicants'] =
                                          List.from(workingApplicants);
                                      state['members'] =
                                          List.from(workingMembers);
                                      state['enrolledCount'] = workingCount;
                                      if (uid ==
                                          shared.resolveActiveUserIdentity()) {
                                        state['hasApplied'] = false;
                                      }
                                    }
                                    setDialogState(() {});
                                    onApproved(
                                      workingCount,
                                      workingApplicants,
                                      workingMembers,
                                    );
                                    _syncGroupMembersToSupabase(
                                      groupId: cleanGid,
                                      members: workingMembers,
                                      enrolledCount: workingCount,
                                    );
                                    _showSnack(context, '已批准 $name 加入本群');
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF13384C),
                                    foregroundColor: _brightCyan,
                                    side: const BorderSide(color: _neonCyan),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Text(
                                    '批准',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: _thinWeight,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text(
                    '關閉',
                    style: TextStyle(color: _neonCyan, fontWeight: _thinWeight),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // 2. 複製完整活動文案
  static void copyFullGroupInfo({
    required BuildContext context,
    required String groupName,
    required String categoryTitle,
    required String subCategoryTitle,
    required String date,
    required String startTime,
    required String city,
    required String district,
    required String venueName,
    required String address,
    required String feeDescription,
    required int enrolledCount,
    required int maxMembers,
    required String formattedAgeRangeText,
    required String remarkText,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('【組局邀請】$groupName');
    buffer.writeln('類別：$categoryTitle · $subCategoryTitle');
    buffer.writeln('日期：$date');
    buffer.writeln('時間：$startTime');
    buffer.writeln('地點：$city·$district $venueName');
    buffer.writeln('地址：$address');
    buffer.writeln('費用：$feeDescription');
    buffer.writeln('報名進度：$enrolledCount/$maxMembers 人');
    buffer.writeln('年齡限制：$formattedAgeRangeText');
    if (remarkText.isNotEmpty) {
      buffer.writeln('備註：$remarkText');
    }
    buffer.write('點擊加入精彩組局，期待你的出席！');
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    _showSnack(context, '已複製完整組局活動文案，可直接貼上至微信／IG／群組！');
  }

  // 3. 快速編輯活動詳情彈窗
  static void showEditActivityDialog({
    required BuildContext context,
    required String currentGroupName,
    required String currentVenueName,
    required String currentStartTime,
    required String currentRemarkText,
    required void Function(
      String nextName,
      String nextVenue,
      String nextTime,
      String nextRemark,
    ) onSaved,
  }) {
    final nameCtrl = TextEditingController(text: currentGroupName);
    final venueCtrl = TextEditingController(text: currentVenueName);
    final timeCtrl = TextEditingController(text: currentStartTime);
    final remarkCtrl = TextEditingController(text: currentRemarkText);
    bool disposed = false;
    void safeDispose() {
      if (!disposed) {
        disposed = true;
        nameCtrl.dispose();
        venueCtrl.dispose();
        timeCtrl.dispose();
        remarkCtrl.dispose();
      }
    }

    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Text(
            '編輯本次活動詳情',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: _thinWeight,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: _thinWeight),
                  decoration: const InputDecoration(
                    labelText: '活動名稱',
                    labelStyle: TextStyle(
                        color: _neonCyan,
                        fontSize: 12,
                        fontWeight: _thinWeight),
                    filled: true,
                    fillColor: Color(0xFF0D131F),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: venueCtrl,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: _thinWeight),
                  decoration: const InputDecoration(
                    labelText: '地點名稱',
                    labelStyle: TextStyle(
                        color: _neonCyan,
                        fontSize: 12,
                        fontWeight: _thinWeight),
                    filled: true,
                    fillColor: Color(0xFF0D131F),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: timeCtrl,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: _thinWeight),
                  decoration: const InputDecoration(
                    labelText: '開始時間',
                    labelStyle: TextStyle(
                        color: _neonCyan,
                        fontSize: 12,
                        fontWeight: _thinWeight),
                    filled: true,
                    fillColor: Color(0xFF0D131F),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: remarkCtrl,
                  maxLines: 2,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: _thinWeight),
                  decoration: const InputDecoration(
                    labelText: '活動備註',
                    labelStyle: TextStyle(
                        color: _neonCyan,
                        fontSize: 12,
                        fontWeight: _thinWeight),
                    filled: true,
                    fillColor: Color(0xFF0D131F),
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消',
                  style: TextStyle(color: Colors.grey, fontWeight: _thinWeight)),
            ),
            ElevatedButton(
              onPressed: () {
                final nextName = nameCtrl.text.trim().isEmpty
                    ? currentGroupName
                    : nameCtrl.text.trim();
                final nextVenue = venueCtrl.text.trim().isEmpty
                    ? currentVenueName
                    : venueCtrl.text.trim();
                final nextTime = timeCtrl.text.trim().isEmpty
                    ? currentStartTime
                    : timeCtrl.text.trim();
                final nextRemark = remarkCtrl.text.trim();
                onSaved(nextName, nextVenue, nextTime, nextRemark);
                Navigator.pop(dialogContext);
                _showSnack(context, '活動資訊已成功更新！');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF13384C),
                side: const BorderSide(color: _neonCyan),
              ),
              child: const Text('保存修改',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    ).whenComplete(safeDispose);
  }

  // 4. 右上角活動更多操作 ActionSheet
  static void showActivityActionSheet({
    required BuildContext context,
    required bool isHostOrAdmin,
    required String currentGroupName,
    required String categoryTitle,
    required String subCategoryTitle,
    required String date,
    required String currentStartTime,
    required String city,
    required String district,
    required String currentVenueName,
    required String currentAddress,
    required String currentFeeDescription,
    required int enrolledCount,
    required int currentMaxMembers,
    required String formattedAgeRangeText,
    required String currentRemarkText,
    required VoidCallback onOpenVideoFeed,
    required void Function(
      String nextName,
      String nextVenue,
      String nextTime,
      String nextRemark,
    ) onSaveActivityEdit,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _bgDialog,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: _neonCyan.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.play_circle_fill_rounded,
                    color: _neonCyan,
                    size: 22,
                  ),
                  title: const Text(
                    '觀看活動視頻流',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  subtitle: const Text(
                    '跳轉至活動短視頻與篩選流大廳',
                    style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontWeight: _thinWeight),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    onOpenVideoFeed();
                  },
                ),
                ListTile(
                  leading: const FaIcon(
                    FontAwesomeIcons.copy,
                    color: _neonCyan,
                    size: 18,
                  ),
                  title: const Text(
                    '一鍵複製活動文案',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  subtitle: const Text(
                    '將時間、地點、費用等整合成完整邀請文字',
                    style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontWeight: _thinWeight),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    copyFullGroupInfo(
                      context: context,
                      groupName: currentGroupName,
                      categoryTitle: categoryTitle,
                      subCategoryTitle: subCategoryTitle,
                      date: date,
                      startTime: currentStartTime,
                      city: city,
                      district: district,
                      venueName: currentVenueName,
                      address: currentAddress,
                      feeDescription: currentFeeDescription,
                      enrolledCount: enrolledCount,
                      maxMembers: currentMaxMembers,
                      formattedAgeRangeText: formattedAgeRangeText,
                      remarkText: currentRemarkText,
                    );
                  },
                ),
                ListTile(
                  leading: const FaIcon(
                    FontAwesomeIcons.qrcode,
                    color: _brightCyan,
                    size: 18,
                  ),
                  title: const Text(
                    '分享專屬邀請海報',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  subtitle: const Text(
                    '開啟二維碼海報或複製邀請連結',
                    style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontWeight: _thinWeight),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    showInviteQrCode(
                      context: context,
                      groupName: currentGroupName,
                    );
                  },
                ),
                ListTile(
                  leading: const FaIcon(
                    FontAwesomeIcons.mapLocationDot,
                    color: _neonCyan,
                    size: 18,
                  ),
                  title: const Text(
                    '查看定位與開啟導航',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  subtitle: const Text(
                    '複製詳細地址或調用手機地圖導航',
                    style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontWeight: _thinWeight),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    showAddressActionDialog(
                      context: context,
                      city: city,
                      district: district,
                      venueName: currentVenueName,
                      address: currentAddress,
                    );
                  },
                ),
                ListTile(
                  leading: FaIcon(
                    FontAwesomeIcons.penToSquare,
                    color: isHostOrAdmin ? _brightCyan : Colors.white24,
                    size: 18,
                  ),
                  title: Text(
                    '快速編輯本次活動詳情',
                    style: TextStyle(
                      color: isHostOrAdmin ? Colors.white : Colors.white38,
                      fontSize: 14,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  subtitle: Text(
                    isHostOrAdmin ? '修改名稱、時間、地點名稱或備註' : '僅限群主與管理員可使用',
                    style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontWeight: _thinWeight),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    if (!isHostOrAdmin) {
                      _showSnack(context, '快速編輯活動詳情僅限群主與管理員操作',
                          isError: true);
                      return;
                    }
                    showEditActivityDialog(
                      context: context,
                      currentGroupName: currentGroupName,
                      currentVenueName: currentVenueName,
                      currentStartTime: currentStartTime,
                      currentRemarkText: currentRemarkText,
                      onSaved: onSaveActivityEdit,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 5. 群主組局管理中心選單（SingleChildScrollView 防溢出 + 整合超過 5 人需申請入群開關）
  static void showGroupManagementSheet({
    required BuildContext context,
    String? groupId,
    required int currentMaxMembers,
    required int enrolledCount,
    required String currentFeeDescription,
    required RangeValues currentAgeRange,
    required String formattedAgeRangeText,
    required dynamic currentRole,
    required List membersList,
    bool approvalAfterFiveEnabled = true,
    ValueChanged<bool>? onToggleApprovalAfterFive,
    required ValueChanged<List> onUpdateMembers,
    required VoidCallback onOpenEditNotice,
    required void Function(int nextMax, RangeValues nextAge, String nextFee)
        onSaveRules,
    required VoidCallback onDismissGroup,
  }) {
    final bool isHost = currentRole == GroupRole.host;
    final bool isHostOrAdmin =
        currentRole == GroupRole.host || currentRole == GroupRole.admin;
    if (!isHost) {
      _showSnack(context, '群主組局管理中心僅限群主進入', isError: true);
      return;
    }

    bool localApprovalAfterFive = approvalAfterFiveEnabled;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _bgDialog,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => DefaultTextStyle.merge(
          style: const TextStyle(fontWeight: _thinWeight),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: _neonCyan.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    child: Row(
                      children: [
                        FaIcon(
                          FontAwesomeIcons.shieldHalved,
                          color: _neonCyan,
                          size: 16,
                        ),
                        SizedBox(width: 8),
                        Text(
                          '群主組局管理中心',
                          style: TextStyle(
                            color: _neonCyan,
                            fontSize: 15,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(color: Colors.white12, height: 16),
                  ListTile(
                    dense: true,
                    leading: const FaIcon(
                      FontAwesomeIcons.sliders,
                      color: _neonCyan,
                      size: 17,
                    ),
                    title: const Text(
                      '活動規則與限制設置',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: _thinWeight),
                    ),
                    subtitle: Text(
                      '上限: $currentMaxMembers 人 | 費用: $currentFeeDescription | 年齡: $formattedAgeRangeText',
                      style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                          fontWeight: _thinWeight),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      showEditRulesDialog(
                        context: context,
                        currentMaxMembers: currentMaxMembers,
                        currentAgeRange: currentAgeRange,
                        currentFeeDescription: currentFeeDescription,
                        onSave: onSaveRules,
                      );
                    },
                  ),
                  Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D131F),
                      borderRadius: BorderRadius.circular(12),
                      border:
                          Border.all(color: _neonCyan.withValues(alpha: 0.22)),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          dense: true,
                          leading: const FaIcon(
                            FontAwesomeIcons.userCheck,
                            color: _brightCyan,
                            size: 17,
                          ),
                          title: const Text(
                            '入群批核與管理權限',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: _thinWeight),
                          ),
                          subtitle: Text(
                            '管理員 ${_countAdmins(membersList)}/$_maxAdminCount 名 · 轉讓群主 / 升管降管 / 踢人',
                            style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 11,
                                fontWeight: _thinWeight),
                          ),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            if (!isHostOrAdmin) {
                              _showSnack(context, '入群批核與管理員權限僅限群主與管理員進入',
                                  isError: true);
                              return;
                            }
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FullMemberListScreen(
                                  groupId: groupId,
                                  totalMembers: currentMaxMembers,
                                  currentRole: currentRole,
                                  members: membersList,
                                  onUpdateMembers: onUpdateMembers,
                                  onDismissGroup: onDismissGroup,
                                ),
                              ),
                            );
                          },
                        ),
                        Divider(
                          height: 1,
                          color: _neonCyan.withValues(alpha: 0.12),
                          indent: 16,
                          endIndent: 16,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_user_outlined,
                                color: _neonCyan,
                                size: 17,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      '超過 5 人需申請入群',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: _thinWeight,
                                      ),
                                    ),
                                    Text(
                                      localApprovalAfterFive
                                          ? '第 6 人起需提出申請才能進群'
                                          : '第 6 人起可直接入群',
                                      style: const TextStyle(
                                        color: _brightCyan,
                                        fontSize: 10.5,
                                        fontWeight: _thinWeight,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: localApprovalAfterFive,
                                activeThumbColor: _brightCyan,
                                activeTrackColor:
                                    _neonCyan.withValues(alpha: 0.45),
                                inactiveThumbColor: Colors.grey,
                                inactiveTrackColor: Colors.black45,
                                onChanged: (val) {
                                  setSheetState(
                                      () => localApprovalAfterFive = val);
                                  onToggleApprovalAfterFive?.call(val);
                                  _updateRequireApprovalInSupabase(groupId, val);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  ListTile(
                    dense: true,
                    leading: const FaIcon(
                      FontAwesomeIcons.bullhorn,
                      color: _neonCyan,
                      size: 17,
                    ),
                    title: const Text(
                      '快速更新群組公告',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: _thinWeight),
                    ),
                    subtitle: const Text(
                      '編輯顯示在公告欄的所有條例',
                      style: TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                          fontWeight: _thinWeight),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      onOpenEditNotice();
                    },
                  ),
                  const Divider(color: Colors.white12, height: 14),
                  ListTile(
                    dense: true,
                    leading: const FaIcon(
                      FontAwesomeIcons.trashCan,
                      color: Colors.redAccent,
                      size: 17,
                    ),
                    title: const Text(
                      '解散 / 結束此組局',
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13.5,
                        fontWeight: _thinWeight,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      showDismissGroupConfirmDialog(
                        context: context,
                        onConfirmDismiss: () async {
                          await _dismissGroupInSupabase(groupId);
                          onDismissGroup();
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // 6. 編輯活動規則與限制設置
  static void showEditRulesDialog({
    required BuildContext context,
    required int currentMaxMembers,
    required RangeValues currentAgeRange,
    required String currentFeeDescription,
    required void Function(int nextMax, RangeValues nextAge, String nextFee)
        onSave,
  }) {
    int tempMaxMembers = currentMaxMembers;
    RangeValues tempAgeRange = currentAgeRange;
    final feeCtrl = TextEditingController(text: currentFeeDescription);
    bool disposed = false;
    void safeDispose() {
      if (!disposed) {
        disposed = true;
        feeCtrl.dispose();
      }
    }

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final String tempAgeText =
              '${tempAgeRange.start.toInt()} 歲 ~ ${tempAgeRange.end >= 80 ? '不限' : '${tempAgeRange.end.toInt()} 歲'}';
          return DefaultTextStyle.merge(
            style: const TextStyle(fontWeight: _thinWeight),
            child: AlertDialog(
              backgroundColor: _bgDialog,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
              ),
              title: const Text(
                '編輯活動規則與上限',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: _thinWeight,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '人數上限',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: _thinWeight,
                          ),
                        ),
                        Text(
                          '$tempMaxMembers 人',
                          style: const TextStyle(
                            color: _neonCyan,
                            fontSize: 13,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ],
                    ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: _neonCyan,
                        inactiveTrackColor: _neonCyan.withValues(alpha: 0.16),
                        thumbColor: _brightCyan,
                        thumbShape:
                            const RoundSliderThumbShape(enabledThumbRadius: 7.0),
                        overlayColor: _neonCyan.withValues(alpha: 0.24),
                      ),
                      child: Slider(
                        value: tempMaxMembers.toDouble(),
                        min: 8,
                        max: 100,
                        divisions: 92,
                        label: '$tempMaxMembers 人',
                        onChanged: (val) =>
                            setDialogState(() => tempMaxMembers = val.toInt()),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '年齡限制 (差距≥10年)',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: _thinWeight,
                          ),
                        ),
                        Text(
                          tempAgeText,
                          style: const TextStyle(
                            color: _neonCyan,
                            fontSize: 12,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ],
                    ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: _neonCyan,
                        inactiveTrackColor: _neonCyan.withValues(alpha: 0.16),
                        thumbColor: _brightCyan,
                        rangeThumbShape: const RoundRangeSliderThumbShape(
                            enabledThumbRadius: 7.0),
                        overlayColor: _neonCyan.withValues(alpha: 0.24),
                      ),
                      child: RangeSlider(
                        values: tempAgeRange,
                        min: 18,
                        max: 80,
                        divisions: 62,
                        labels: RangeLabels(
                          '${tempAgeRange.start.toInt()}歲',
                          tempAgeRange.end >= 80
                              ? '不限'
                              : '${tempAgeRange.end.toInt()}歲',
                        ),
                        onChanged: (values) {
                          if (values.end - values.start >= 10) {
                            setDialogState(() => tempAgeRange = values);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: feeCtrl,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: _thinWeight),
                      decoration: const InputDecoration(
                        labelText: '費用安排說明',
                        labelStyle: TextStyle(
                          color: _neonCyan,
                          fontSize: 12,
                          fontWeight: _thinWeight,
                        ),
                        filled: true,
                        fillColor: Color(0xFF0D131F),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('取消',
                      style: TextStyle(
                          color: Colors.grey, fontWeight: _thinWeight)),
                ),
                ElevatedButton(
                  onPressed: () {
                    final String nextFee = feeCtrl.text.trim().isEmpty
                        ? currentFeeDescription
                        : feeCtrl.text.trim();
                    onSave(tempMaxMembers, tempAgeRange, nextFee);
                    Navigator.pop(dialogContext);
                    _showSnack(context, '人數上限與活動規則已更新！');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF13384C),
                    side: const BorderSide(color: _neonCyan),
                  ),
                  child: const Text('保存',
                      style: TextStyle(
                          color: Colors.white, fontWeight: _thinWeight)),
                ),
              ],
            ),
          );
        },
      ),
    ).whenComplete(safeDispose);
  }

  // 7. 解散組局確認彈窗
  static void showDismissGroupConfirmDialog({
    required BuildContext context,
    required VoidCallback onConfirmDismiss,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.45)),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Colors.redAccent,
                size: 22,
              ),
              SizedBox(width: 8),
              Text(
                '解散組局確認',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: const Text(
            '解散後，該組局將立即從大廳下架，所有成員將無法繼續在群內互動。此操作無法復原，確定要解散嗎？',
            style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.4,
                fontWeight: _thinWeight),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('暫不解散',
                  style: TextStyle(color: Colors.grey, fontWeight: _thinWeight)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                onConfirmDismiss();
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('確認解散',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  // 8. 修改群組暱稱彈窗
  static void showEditNicknameDialog({
    required BuildContext context,
    required String currentNickname,
    required ValueChanged<String> onSaved,
  }) {
    final nickCtrl = TextEditingController(text: currentNickname);
    bool disposed = false;
    void safeDispose() {
      if (!disposed) {
        disposed = true;
        nickCtrl.dispose();
      }
    }

    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Row(
            children: [
              FaIcon(
                FontAwesomeIcons.signature,
                color: _neonCyan,
                size: 16,
              ),
              SizedBox(width: 8),
              Text(
                '修改我在本群的暱稱',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '此暱稱僅在此組局與聊天室中顯示，不影響個人全站暱稱。',
                style: TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                    fontWeight: _thinWeight),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: nickCtrl,
                autofocus: true,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: _thinWeight),
                decoration: const InputDecoration(
                  hintText: '請輸入專屬暱稱',
                  hintStyle: TextStyle(
                      color: Colors.white30,
                      fontSize: 13,
                      fontWeight: _thinWeight),
                  filled: true,
                  fillColor: Color(0xFF0D131F),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消',
                  style: TextStyle(color: Colors.grey, fontWeight: _thinWeight)),
            ),
            ElevatedButton(
              onPressed: () {
                final newName = nickCtrl.text.trim();
                if (newName.isNotEmpty) {
                  onSaved(newName);
                  Navigator.pop(dialogContext);
                  _showSnack(context, '群組暱稱已更新為：$newName');
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF13384C),
                side: const BorderSide(color: _neonCyan),
              ),
              child: const Text('保存',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    ).whenComplete(safeDispose);
  }

  // 9. 設定群組聊天背景主題彈窗
  static void showSetBackgroundDialog({
    required BuildContext context,
    required String selectedBackgroundTheme,
    required ValueChanged<String> onThemeChanged,
  }) {
    final themes = ['預設暗黑', '霓虹夜影', '深海極光', '從手機相簿自訂'];
    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Row(
            children: [
              FaIcon(FontAwesomeIcons.image, color: _neonCyan, size: 16),
              SizedBox(width: 8),
              Text(
                '設定群組聊天背景圖',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D131F),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: _neonCyan,
                      size: 14,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '僅對您本人的聊天視窗生效，其他群友不會看到。',
                        style: TextStyle(
                            color: _brightCyan,
                            fontSize: 11,
                            fontWeight: _thinWeight),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ...themes.map((theme) {
                final bool isSelected = selectedBackgroundTheme == theme;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    theme,
                    style: TextStyle(
                      color: isSelected ? _neonCyan : Colors.white,
                      fontSize: 13,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  trailing: isSelected
                      ? const Icon(
                          Icons.check,
                          color: _neonCyan,
                          size: 18,
                        )
                      : null,
                  onTap: () {
                    onThemeChanged(theme);
                    Navigator.pop(dialogContext);
                    _showSnack(context, '已套用個人聊天背景主題：$theme');
                  },
                );
              }),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('關閉',
                  style: TextStyle(color: _neonCyan, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  // 10. 查找群組聊天紀錄彈窗
  static void showSearchChatDialog({
    required BuildContext context,
    required String groupName,
    required ValueChanged<String> onOpenChatRoom,
  }) {
    final searchCtrl = TextEditingController();
    bool disposed = false;
    void safeDispose() {
      if (!disposed) {
        disposed = true;
        searchCtrl.dispose();
      }
    }

    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Row(
            children: [
              Icon(Icons.search, color: _neonCyan, size: 20),
              SizedBox(width: 8),
              Text(
                '查找群組聊天紀錄',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: searchCtrl,
                autofocus: true,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: _thinWeight),
                decoration: InputDecoration(
                  hintText: '輸入關鍵字搜尋聊天歷史...',
                  hintStyle: const TextStyle(
                      color: Colors.white30,
                      fontSize: 12,
                      fontWeight: _thinWeight),
                  filled: true,
                  fillColor: const Color(0xFF0D131F),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: _neonCyan,
                    size: 18,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                '快速篩選分類：',
                style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: _thinWeight),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: ['圖片/視頻', '檔案文件', '連結', '群公告'].map((filter) {
                  return ActionChip(
                    label: Text(
                      filter,
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: _thinWeight),
                    ),
                    backgroundColor: const Color(0xFF102433),
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      onOpenChatRoom('($filter)');
                    },
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消',
                  style: TextStyle(color: Colors.grey, fontWeight: _thinWeight)),
            ),
            ElevatedButton(
              onPressed: () {
                final query = searchCtrl.text.trim();
                Navigator.pop(dialogContext);
                onOpenChatRoom(query.isEmpty ? '' : '「$query」');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF13384C),
                side: const BorderSide(color: _neonCyan),
              ),
              child: const Text('搜尋並進入',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    ).whenComplete(safeDispose);
  }

  // 11. 刪除聊天紀錄確認彈窗
  static void showDeleteChatHistoryDialog({
    required BuildContext context,
    required String groupName,
    required VoidCallback onCleared,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.45)),
          ),
          title: const Row(
            children: [
              Icon(Icons.delete_forever_rounded,
                  color: Colors.redAccent, size: 22),
              SizedBox(width: 8),
              Text(
                '刪除聊天紀錄',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: Text(
            '確定要清空「$groupName」群組聊天室的聊天紀錄嗎？\n僅清除此群組聊天室記錄，不會刪除其他群組或個人用戶聊天，此操作不可逆。',
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.4,
                fontWeight: _thinWeight),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消',
                  style: TextStyle(
                      color: Colors.white54, fontWeight: _thinWeight)),
            ),
            ElevatedButton(
              onPressed: () {
                AppSharedState.instance.clearRoomMessages(
                  chatTitle: groupName,
                  isGroup: true,
                );
                Navigator.pop(dialogContext);
                onCleared();
                _showSnack(context, '已清空「$groupName」群組聊天室紀錄');
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('確認清空',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  // 12. 舉報違規彈窗
  static void showReportDialog(BuildContext context) {
    String selectedType = '投訴';
    final reportMsgController = TextEditingController();
    bool disposed = false;
    void safeDispose() {
      if (!disposed) {
        disposed = true;
        reportMsgController.dispose();
      }
    }

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setReportState) {
          return DefaultTextStyle.merge(
            style: const TextStyle(fontWeight: _thinWeight),
            child: AlertDialog(
              backgroundColor: _bgDialog,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
              ),
              title: const Row(
                children: [
                  Icon(
                    Icons.report_problem_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    '檢舉組局與不良行為',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '選擇檢舉類型：',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: _thinWeight),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: ['騷擾', '詐騙', '違規內容', '投訴'].map((type) {
                          final isSelected = selectedType == type;
                          return ChoiceChip(
                            label: Text(
                              type,
                              style: TextStyle(
                                color:
                                    isSelected ? Colors.white : Colors.white70,
                                fontSize: 11,
                                fontWeight: _thinWeight,
                              ),
                            ),
                            selected: isSelected,
                            selectedColor: const Color(0xFF13384C),
                            backgroundColor: const Color(0xFF0D131F),
                            onSelected: (val) =>
                                setReportState(() => selectedType = type),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        '請詳細描述違規事實或附言：',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: _thinWeight),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: reportMsgController,
                        maxLines: 4,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: _thinWeight),
                        decoration: InputDecoration(
                          hintText: '請描述該群組或成員的違規情況...',
                          hintStyle: const TextStyle(
                              color: Colors.white24, fontWeight: _thinWeight),
                          filled: true,
                          fillColor: const Color(0xFF0D131F),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                              color: _neonCyan.withValues(alpha: 0.35)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          _showSnack(context, '已附加聊天截圖證據！');
                        },
                        icon: const Icon(
                          Icons.camera_alt_outlined,
                          color: _neonCyan,
                          size: 16,
                        ),
                        label: const Text(
                          '上傳相關截圖證明 (選填)',
                          style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: _thinWeight),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        '溫馨提示：安全團隊承諾會在收到檢舉後的 48小時內核實並透過系統通知回覆處理進度。',
                        style: TextStyle(
                          color: _brightCyan,
                          fontSize: 10.5,
                          height: 1.3,
                          fontWeight: _thinWeight,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('取消',
                      style: TextStyle(
                          color: Colors.white54, fontWeight: _thinWeight)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF13384C),
                    side: const BorderSide(color: _neonCyan),
                  ),
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    _showSnack(context, '已成功提交檢舉！我們將在 48 小時內調查並嚴正處理。');
                  },
                  child: const Text(
                    '提交檢舉',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ).whenComplete(safeDispose);
  }

  // 13. 退出本群確認彈窗
  static void showLeaveGroupConfirmDialog({
    required BuildContext context,
    required VoidCallback onConfirmLeave,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.45)),
          ),
          title: const Row(
            children: [
              Icon(Icons.exit_to_app_rounded,
                  color: Colors.redAccent, size: 22),
              SizedBox(width: 8),
              Text(
                '退出本群確認',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: const Text(
            '確定要退出此組局群聊嗎？退出後您將不再接收此群新消息，且需重新申請才能再次進入。',
            style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.4,
                fontWeight: _thinWeight),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消',
                  style: TextStyle(
                      color: Colors.white54, fontWeight: _thinWeight)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                onConfirmLeave();
                _showSnack(context, '您已安全退出本群組');
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('確認退出',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  // 14. 專屬邀請海報彈窗
  static void showInviteQrCode({
    required BuildContext context,
    required String groupName,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: Row(
            children: [
              const FaIcon(
                FontAwesomeIcons.qrcode,
                color: _neonCyan,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '「$groupName」專屬邀請海報',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: _thinWeight,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '掃描下方二維碼或分享連結，邀請好友加入組局',
                style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: _thinWeight),
              ),
              const SizedBox(height: 20),
              Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: FaIcon(
                    FontAwesomeIcons.qrcode,
                    color: Colors.black,
                    size: 120,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Cyberpunk Social Pass ID: #8829-FT',
                style: TextStyle(
                    color: Colors.grey, fontSize: 10, fontWeight: _thinWeight),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('關閉',
                  style: TextStyle(color: Colors.grey, fontWeight: _thinWeight)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _showSnack(context, '已成功複製群組邀請連結！');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF13384C),
                side: const BorderSide(color: _neonCyan),
              ),
              child: const Text('複製邀請連結',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  // 15. 線下活動掃碼簽到彈窗
  static void showCheckInQrDialog({
    required BuildContext context,
    required bool isHostOrAdmin,
  }) {
    if (!isHostOrAdmin) {
      _showSnack(context, '線下活動掃碼簽到僅限群主與管理員開啟', isError: true);
      return;
    }
    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Row(
            children: [
              FaIcon(
                FontAwesomeIcons.qrcode,
                color: _neonCyan,
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                '線下活動掃碼簽到',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '請向活動現場管理員或群主出示此簽到二維碼，掃描後將自動解封您在群內獲得的鎖定禮物！',
                style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: _thinWeight),
              ),
              const SizedBox(height: 16),
              Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: FaIcon(
                    FontAwesomeIcons.qrcode,
                    color: Colors.black,
                    size: 110,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D131F),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  '提示：簽到成功後可提升您的活躍度、信用度與真人認證度，並解鎖所有累積獎勵。',
                  style: TextStyle(
                    color: _brightCyan,
                    fontSize: 11,
                    height: 1.3,
                    fontWeight: _thinWeight,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('關閉',
                  style: TextStyle(color: _neonCyan, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  // 16. 簽到解鎖說明彈窗
  static void showCheckInHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Row(
            children: [
              Icon(Icons.help_outline, color: _neonCyan, size: 20),
              SizedBox(width: 8),
              Text(
                '關於掃碼簽到解鎖禮物',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: const Text(
            '1. 為什麼要掃碼簽到？\n為防止假人、機器人或幽靈帳號在群內白白騙取禮物，本平台要求用戶必須親自出席線下活動。\n\n'
            '2. 禮物如何解封？\n當您出席活動並透過群主或管理員的手機成功掃描簽到後，您過去在聊天室收到的所有鎖定禮物將立即解封入帳。\n\n'
            '3. 鎖定規則說明：\n此功能由群主在建立活動時設定。活動開始後或未設定時將受到系統鎖定保護，無法隨意更改，確保活動公平性。',
            style: TextStyle(
                color: Colors.white70,
                fontSize: 12.5,
                height: 1.5,
                fontWeight: _thinWeight),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF13384C),
                side: const BorderSide(color: _neonCyan),
              ),
              child: const Text('我知道了',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  // 17. 編輯群公告彈窗
  static void showEditNoticeDialog({
    required BuildContext context,
    required bool isHostOrAdmin,
    required String noticeText,
    required ValueChanged<String> onSaveNotice,
  }) {
    if (!isHostOrAdmin) {
      _showSnack(context, '編輯群組公告僅限群主與管理員操作', isError: true);
      return;
    }
    final noticeController = TextEditingController(text: noticeText);
    bool disposed = false;
    void safeDispose() {
      if (!disposed) {
        disposed = true;
        noticeController.dispose();
      }
    }

    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Text(
            '編輯群組公告',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: _thinWeight,
            ),
          ),
          content: TextField(
            controller: noticeController,
            maxLines: 6,
            style: const TextStyle(
                color: Colors.white, fontSize: 13, fontWeight: _thinWeight),
            decoration: const InputDecoration(
              filled: true,
              fillColor: Color(0xFF0D131F),
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消',
                  style: TextStyle(color: Colors.grey, fontWeight: _thinWeight)),
            ),
            ElevatedButton(
              onPressed: () {
                final newNotice = noticeController.text;
                onSaveNotice(newNotice);
                Navigator.pop(dialogContext);
                _showSnack(context, '群組公告已更新！');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF13384C),
                side: const BorderSide(color: _neonCyan),
              ),
              child: const Text('保存公告',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    ).whenComplete(safeDispose);
  }

  // 18. 今日積分排行榜彈窗
  static void showPointsRankingDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Row(
            children: [
              FaIcon(FontAwesomeIcons.coins, color: _neonCyan, size: 18),
              SizedBox(width: 8),
              Text(
                '群組積分貢獻榜 & 明細',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              '積分排行榜資料將依群組真實活躍與禮物紀錄同步，目前暫無排行紀錄。',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 12.5,
                height: 1.4,
                fontWeight: _thinWeight,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF13384C),
                side: const BorderSide(color: _neonCyan),
              ),
              child: const Text('關閉',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  // 19. 活動地點導航與複製彈窗
  static void showAddressActionDialog({
    required BuildContext context,
    required String city,
    required String district,
    required String venueName,
    required String address,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Row(
            children: [
              FaIcon(
                FontAwesomeIcons.locationDot,
                color: _neonCyan,
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                '活動地點導航與複製',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$city · $district - $venueName',
                style: const TextStyle(
                  color: _neonCyan,
                  fontSize: 12,
                  fontWeight: _thinWeight,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                address,
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: _thinWeight),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: address));
                        Navigator.pop(dialogContext);
                        _showSnack(context, '已成功複製詳細地址！');
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('一鍵複製地址',
                          style: TextStyle(fontWeight: _thinWeight)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF13384C),
                        side: const BorderSide(color: _neonCyan),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                        _showSnack(context, '正在調用手機地圖導航...');
                      },
                      icon: const Icon(Icons.map, size: 16, color: _brightCyan),
                      label: const Text(
                        '開啟地圖導航',
                        style: TextStyle(
                            color: Colors.white, fontWeight: _thinWeight),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                            color: _neonCyan.withValues(alpha: 0.35)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('關閉',
                  style: TextStyle(color: _neonCyan, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }
}