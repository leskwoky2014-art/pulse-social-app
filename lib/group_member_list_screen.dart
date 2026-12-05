import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';
import 'group_detail_screen.dart';
import 'other_user_profile_screen.dart';
import 'profile_screen.dart';

class FullMemberListScreen extends StatefulWidget {
  final String? groupId;
  final int totalMembers;
  final dynamic currentRole;
  final List members;
  final ValueChanged<List>? onUpdateMembers;
  final VoidCallback? onDismissGroup;

  const FullMemberListScreen({
    super.key,
    this.groupId,
    this.totalMembers = 53,
    this.currentRole = GroupRole.member,
    this.members = const [],
    this.onUpdateMembers,
    this.onDismissGroup,
  });

  @override
  State<FullMemberListScreen> createState() => _FullMemberListScreenState();
}

class _FullMemberListScreenState extends State<FullMemberListScreen> {
  static const Color _bgDark = Color(0xFF0B0E16);
  static const Color _cardDark = Color(0xFF141824);
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _brightCyan = Color(0xFF80F6FF);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const int _maxAdminCount = 2;

  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  late List _localMembers;
  late GroupRole _activeRole;

  String get _currentUserId => _shared.resolveActiveUserIdentity().trim();

  bool get _isHost => _activeRole == GroupRole.host;
  bool get _isAdmin => _activeRole == GroupRole.admin;

  @override
  void initState() {
    super.initState();
    _activeRole = widget.currentRole is GroupRole
        ? widget.currentRole as GroupRole
        : GroupRole.member;

    if (widget.members.isNotEmpty) {
      _localMembers = widget.members
          .where((m) => m is Map)
          .map((m) => Map<String, dynamic>.from(m as Map))
          .toList();
    } else {
      final String uid = _currentUserId;
      if (uid.isNotEmpty) {
        _localMembers = [
          {
            'userId': uid,
            'name': _shared.currentUserName.isNotEmpty
                ? _shared.currentUserName
                : '群主',
            'role': _activeRole == GroupRole.host
                ? '群主 (MASTER)'
                : (_activeRole == GroupRole.admin ? '管理員' : '群友'),
          }
        ];
      } else {
        _localMembers = [];
      }
    }
    _syncRoleFromMembers();
  }

  bool _isHostRoleString(String role) =>
      role.contains('群主') || role.toUpperCase().contains('MASTER');

  bool _isAdminRoleString(String role) => role.contains('管理');

  bool _isCurrentUser(Map member) {
    final String uid =
        (member['userId'] ?? member['user_id'] ?? '').toString().trim();
    if (uid.isNotEmpty && _currentUserId.isNotEmpty) {
      return uid == _currentUserId;
    }
    return false;
  }

  void _syncRoleFromMembers() {
    for (final m in _localMembers) {
      if (m is Map && _isCurrentUser(m)) {
        final String roleText = (m['role'] ?? '').toString();
        if (_isHostRoleString(roleText)) {
          _activeRole = GroupRole.host;
        } else if (_isAdminRoleString(roleText)) {
          _activeRole = GroupRole.admin;
        } else {
          _activeRole = GroupRole.member;
        }
        return;
      }
    }
  }

  int _currentAdminCount() {
    return _localMembers
        .where((m) => m is Map && _isAdminRoleString((m['role'] ?? '').toString()))
        .length;
  }

  Future<void> _syncMembers({String? newCreatorId}) async {
    final List snapshot = _localMembers
        .where((m) => m is Map)
        .map((m) => Map<String, dynamic>.from(m as Map))
        .toList();
    widget.onUpdateMembers?.call(snapshot);

    final String? gid = widget.groupId;
    if (gid != null && gid.trim().isNotEmpty) {
      final String cleanGid = gid.trim();
      final cache = _shared.getOrCreateGroupJoinState(cleanGid);
      cache['members'] = snapshot;
      cache['enrolledCount'] = snapshot.length;

      try {
        final Map<String, dynamic> payload = {
          'group_members': snapshot,
          'enrolled_count': snapshot.length,
        };
        if (newCreatorId != null && newCreatorId.trim().isNotEmpty) {
          payload['creator_id'] = newCreatorId.trim();
        }
        await _supabase.from('groups').update(payload).eq('id', cleanGid);
        debugPrint(
            '✅ [FullMemberListScreen] 已同步群成員與權限至 Supabase ($cleanGid)');
      } catch (e) {
        debugPrint('❌ [FullMemberListScreen] 同步群成員至 Supabase 失敗: $e');
      }
    }
  }

  void _showToast(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: _thinWeight)),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF0E3A4A),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _navigateToProfile(BuildContext context, Map member) {
    final String name = (member['name'] ?? '').toString();
    if (_isCurrentUser(member)) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const MyProfileScreen()),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => OtherUserProfileDetailScreen(userName: name),
        ),
      );
    }
  }

  void _kickMember(int index, Map member) {
    final String name = (member['name'] ?? '').toString();
    final String role = (member['role'] ?? '').toString();
    if (!_isHost && !_isAdmin) {
      _showToast('僅限群主與管理員可踢出群友', isError: true);
      return;
    }
    if (_isCurrentUser(member) || _isHostRoleString(role)) {
      _showToast('無法踢出群主或自己', isError: true);
      return;
    }
    if (_isAdmin && _isAdminRoleString(role)) {
      _showToast('管理員無法踢出其他管理員', isError: true);
      return;
    }
    setState(() {
      _localMembers.removeAt(index);
    });
    _syncMembers();
    _showToast('已將 $name 移出群組');
  }

  void _promoteAdmin(int index, Map member) {
    final String name = (member['name'] ?? '').toString();
    final String role = (member['role'] ?? '').toString();
    if (!_isHost) {
      _showToast('僅限群主可提升管理', isError: true);
      return;
    }
    if (_isAdminRoleString(role) || _isHostRoleString(role)) {
      return;
    }
    if (_currentAdminCount() >= _maxAdminCount) {
      _showToast('管理成員已到上限（最多 $_maxAdminCount 名）', isError: true);
      return;
    }
    setState(() {
      (_localMembers[index] as Map)['role'] = '管理員';
    });
    _syncMembers();
    _showToast('已將 $name 提升為管理員');
  }

  void _demoteAdmin(int index, Map member) {
    final String name = (member['name'] ?? '').toString();
    final String role = (member['role'] ?? '').toString();
    if (!_isHost) {
      _showToast('僅限群主可解除管理', isError: true);
      return;
    }
    if (!_isAdminRoleString(role) || _isHostRoleString(role)) {
      return;
    }
    setState(() {
      (_localMembers[index] as Map)['role'] = '群友';
    });
    _syncMembers();
    _showToast('已解除 $name 的管理員身份');
  }

  void _confirmTransferHost(int targetIndex, Map targetMember) {
    if (!_isHost) {
      _showToast('僅限群主可轉讓群主', isError: true);
      return;
    }
    final String targetName = (targetMember['name'] ?? '該成員').toString();
    final String targetUid =
        (targetMember['userId'] ?? targetMember['user_id'] ?? '')
            .toString()
            .trim();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _neonCyan.withValues(alpha: 0.45)),
        ),
        title: const Text(
          '確認轉讓群主',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: _thinWeight,
          ),
        ),
        content: Text(
          '確定將群主權限轉讓給「$targetName」嗎？轉讓後您將變為一般群友。',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            fontWeight: _thinWeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              '取消',
              style: TextStyle(color: Colors.white54, fontWeight: _thinWeight),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              setState(() {
                for (int i = 0; i < _localMembers.length; i++) {
                  final m = _localMembers[i] as Map;
                  final String r = (m['role'] ?? '').toString();
                  if (_isHostRoleString(r)) {
                    m['role'] = '群友';
                  }
                }
                (_localMembers[targetIndex] as Map)['role'] = '群主 (MASTER)';
                _activeRole = GroupRole.member;
              });
              await _syncMembers(
                newCreatorId: targetUid.isNotEmpty ? targetUid : null,
              );
              _showToast('已將群主轉讓給 $targetName');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF13384C),
              side: const BorderSide(color: _neonCyan),
            ),
            child: const Text(
              '確認轉讓',
              style: TextStyle(color: _brightCyan, fontWeight: _thinWeight),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDismissGroup() {
    if (!_isHost) {
      _showToast('僅限群主可解散本群', isError: true);
      return;
    }
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.55)),
        ),
        title: const Text(
          '確認解散本群',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: _thinWeight,
          ),
        ),
        content: const Text(
          '解散後群組將標記為已解散，成員名單會清空且無法再加入或發送新訊息，確定要解散嗎？',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 13,
            fontWeight: _thinWeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              '取消',
              style: TextStyle(color: Colors.white54, fontWeight: _thinWeight),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              final String? gid = widget.groupId;
              if (gid != null && gid.trim().isNotEmpty) {
                try {
                  await _supabase.from('groups').update({
                    'status': 'dismissed',
                    'is_dismissed': true,
                    'dismissed_at': DateTime.now().toIso8601String(),
                    'enrolled_count': 0,
                    'group_members': [],
                  }).eq('id', gid.trim());
                } catch (e) {
                  debugPrint('❌ [FullMemberListScreen] 解散群組寫入失敗: $e');
                }
              }
              widget.onDismissGroup?.call();
              if (mounted && Navigator.canPop(context)) {
                Navigator.pop(context, true);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text(
              '確認解散',
              style: TextStyle(color: Colors.white, fontWeight: _thinWeight),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildButtonsForRow(int index, Map member) {
    final String role = (member['role'] ?? '').toString();
    final bool isTargetHost = _isHostRoleString(role);
    final bool isTargetAdmin = !isTargetHost && _isAdminRoleString(role);
    final bool isSelf = _isCurrentUser(member);

    if (_isHost) {
      if (isSelf) {
        return [
          _buildActionButton(
            label: '解散本群',
            fgColor: Colors.redAccent,
            borderColor: Colors.redAccent.withValues(alpha: 0.7),
            bgColor: const Color(0xFF2B1419),
            onPressed: _confirmDismissGroup,
          ),
        ];
      }
      if (isTargetAdmin) {
        return [
          _buildActionButton(
            label: '個人資料',
            fgColor: _brightCyan,
            borderColor: _neonCyan.withValues(alpha: 0.5),
            bgColor: const Color(0xFF102433),
            onPressed: () => _navigateToProfile(context, member),
          ),
          _buildActionButton(
            label: '踢出群組',
            fgColor: Colors.redAccent,
            borderColor: Colors.redAccent.withValues(alpha: 0.55),
            bgColor: const Color(0xFF26151C),
            onPressed: () => _kickMember(index, member),
          ),
          _buildActionButton(
            label: '解除管理',
            fgColor: Colors.white70,
            borderColor: Colors.white24,
            bgColor: const Color(0xFF1A202E),
            onPressed: () => _demoteAdmin(index, member),
          ),
          _buildActionButton(
            label: '轉讓群主',
            fgColor: _neonCyan,
            borderColor: _neonCyan.withValues(alpha: 0.65),
            bgColor: const Color(0xFF0F2A3A),
            onPressed: () => _confirmTransferHost(index, member),
          ),
        ];
      }
      return [
        _buildActionButton(
          label: '個人資料',
          fgColor: _brightCyan,
          borderColor: _neonCyan.withValues(alpha: 0.5),
          bgColor: const Color(0xFF102433),
          onPressed: () => _navigateToProfile(context, member),
        ),
        _buildActionButton(
          label: '踢出群組',
          fgColor: Colors.redAccent,
          borderColor: Colors.redAccent.withValues(alpha: 0.55),
          bgColor: const Color(0xFF26151C),
          onPressed: () => _kickMember(index, member),
        ),
        _buildActionButton(
          label: '提升管理',
          fgColor: _neonCyan,
          borderColor: _neonCyan.withValues(alpha: 0.6),
          bgColor: const Color(0xFF102433),
          onPressed: () => _promoteAdmin(index, member),
        ),
        _buildActionButton(
          label: '轉讓群主',
          fgColor: _neonCyan,
          borderColor: _neonCyan.withValues(alpha: 0.65),
          bgColor: const Color(0xFF0F2A3A),
          onPressed: () => _confirmTransferHost(index, member),
        ),
      ];
    }

    if (_isAdmin) {
      if (isSelf) {
        return const [];
      }
      if (isTargetHost) {
        return [
          _buildActionButton(
            label: '個人資料',
            fgColor: _brightCyan,
            borderColor: _neonCyan.withValues(alpha: 0.5),
            bgColor: const Color(0xFF102433),
            onPressed: () => _navigateToProfile(context, member),
          ),
        ];
      }
      if (!isTargetAdmin) {
        return [
          _buildActionButton(
            label: '個人資料',
            fgColor: _brightCyan,
            borderColor: _neonCyan.withValues(alpha: 0.5),
            bgColor: const Color(0xFF102433),
            onPressed: () => _navigateToProfile(context, member),
          ),
          _buildActionButton(
            label: '踢出群組',
            fgColor: Colors.redAccent,
            borderColor: Colors.redAccent.withValues(alpha: 0.55),
            bgColor: const Color(0xFF26151C),
            onPressed: () => _kickMember(index, member),
          ),
        ];
      }
      return const [];
    }

    return [
      _buildActionButton(
        label: '個人資料',
        fgColor: _brightCyan,
        borderColor: _neonCyan.withValues(alpha: 0.45),
        bgColor: const Color(0xFF102433),
        onPressed: () => _navigateToProfile(context, member),
      ),
    ];
  }

  String _roleTagLabel(String role, bool isSelf) {
    if (_isHostRoleString(role)) {
      return isSelf ? '群主 · 自己' : '群主 (MASTER)';
    }
    if (_isAdminRoleString(role)) {
      return isSelf ? '管理員 · 自己' : '管理員';
    }
    return isSelf ? '群友 · 自己' : '群友';
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Scaffold(
        backgroundColor: _bgDark,
        appBar: AppBar(
          backgroundColor: _bgDark,
          elevation: 0,
          leading: IconButton(
            icon: const FaIcon(
              FontAwesomeIcons.arrowLeft,
              color: _neonCyan,
              size: 16,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            '成員與權限 (${_localMembers.length}/${widget.totalMembers})',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: _thinWeight,
            ),
          ),
        ),
        body: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _localMembers.length,
          itemBuilder: (context, index) {
            final member = _localMembers[index] as Map;
            final String name = (member['name'] ?? '').toString();
            final String role = (member['role'] ?? '').toString();
            final bool isSelf = _isCurrentUser(member);
            final bool isTargetHost = _isHostRoleString(role);
            final bool isTargetAdmin = !isTargetHost && _isAdminRoleString(role);
            final List<Widget> actionButtons = _buildButtonsForRow(index, member);

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isSelf
                      ? const [Color(0xFF132638), Color(0xFF0D1522)]
                      : const [Color(0xFF161C2B), _cardDark],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelf
                      ? _neonCyan.withValues(alpha: 0.55)
                      : _neonCyan.withValues(alpha: 0.18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFF102433),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isTargetHost
                                ? _neonCyan
                                : (isTargetAdmin
                                    ? _brightCyan.withValues(alpha: 0.65)
                                    : _neonCyan.withValues(alpha: 0.25)),
                          ),
                        ),
                        child: Icon(
                          isTargetHost
                              ? Icons.workspace_premium_rounded
                              : (isTargetAdmin
                                  ? Icons.shield_rounded
                                  : Icons.person_rounded),
                          color: isTargetHost ? _neonCyan : _brightCyan,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: _thinWeight,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _roleTagLabel(role, isSelf),
                              style: TextStyle(
                                color: isTargetHost || isTargetAdmin
                                    ? _neonCyan
                                    : Colors.white54,
                                fontSize: 11.5,
                                fontWeight: _thinWeight,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (actionButtons.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Divider(
                      color: _neonCyan.withValues(alpha: 0.12),
                      height: 1,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: actionButtons,
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required Color fgColor,
    required Color borderColor,
    required Color bgColor,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 30,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          side: BorderSide(color: borderColor, width: 1.0),
          padding: const EdgeInsets.symmetric(horizontal: 11),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: fgColor,
            fontSize: 11.5,
            fontWeight: _thinWeight,
          ),
        ),
      ),
    );
  }
}