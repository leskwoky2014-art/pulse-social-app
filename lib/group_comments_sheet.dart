import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';

class GroupCommentsSheet extends StatefulWidget {
  final String groupId;
  final String groupTitle;

  const GroupCommentsSheet({
    super.key,
    required this.groupId,
    required this.groupTitle,
  });

  @override
  State<GroupCommentsSheet> createState() => _GroupCommentsSheetState();
}

class _GroupCommentsSheetState extends State<GroupCommentsSheet> {
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const FontWeight _thinWeight = FontWeight.w300;

  final SupabaseClient _supabase = Supabase.instance.client;
  final AppSharedState _shared = AppSharedState.instance;
  final TextEditingController _commentController = TextEditingController();

  final List _commentsList = [];
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  String _formatLocalClock(dynamic rawIso) {
    if (rawIso == null) return '剛剛';
    final str = rawIso.toString().trim();
    if (str.isEmpty) return '剛剛';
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
        );
      }
      final local = dt.toLocal();
      return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return '剛剛';
    }
  }

  Future<void> _loadComments() async {
    final gid = widget.groupId.trim();
    if (gid.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    try {
      final res = await _supabase
          .from('group_comments')
          .select(
              'id, user_name, nickname, user_id, content, comment, message, created_at, likes_count, dislikes_count')
          .eq('group_id', gid)
          .order('created_at', ascending: true);
      if (mounted) {
        final List loaded = [];
        for (var row in res) {
          loaded.add({
            'id': (row['id'] ?? '').toString(),
            'name': (row['user_name'] ??
                    row['nickname'] ??
                    row['user_id'] ??
                    '團友')
                .toString(),
            'text': (row['content'] ??
                    row['comment'] ??
                    row['message'] ??
                    '')
                .toString(),
            'time': _formatLocalClock(row['created_at']),
            'likes': (row['likes_count'] as int?) ?? 0,
            'dislikes': (row['dislikes_count'] as int?) ?? 0,
            'action': null,
          });
        }
        setState(() {
          _commentsList
            ..clear()
            ..addAll(loaded);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _handleLikeToggle(int index) {
    if (index < 0 || index >= _commentsList.length) return;
    final dynamic raw = _commentsList[index];
    if (raw is! Map) return;
    final Map comment = raw;
    final String currentAction = (comment['action'] ?? '').toString();
    int likes = (comment['likes'] as int?) ?? 0;
    int dislikes = (comment['dislikes'] as int?) ?? 0;

    setState(() {
      if (currentAction == 'like') {
        comment['likes'] = (likes > 0) ? likes - 1 : 0;
        comment['action'] = null;
      } else {
        if (currentAction == 'dislike' && dislikes > 0) {
          comment['dislikes'] = dislikes - 1;
        }
        comment['likes'] = likes + 1;
        comment['action'] = 'like';
      }
    });

    final String commentId = (comment['id'] ?? '').toString().trim();
    if (commentId.isNotEmpty) {
      _supabase.from('group_comments').update({
        'likes_count': comment['likes'],
        'dislikes_count': comment['dislikes'],
      }).eq('id', commentId).catchError((_) {});
    }
  }

  void _handleDislikeToggle(int index) {
    if (index < 0 || index >= _commentsList.length) return;
    final dynamic raw = _commentsList[index];
    if (raw is! Map) return;
    final Map comment = raw;
    final String currentAction = (comment['action'] ?? '').toString();
    int likes = (comment['likes'] as int?) ?? 0;
    int dislikes = (comment['dislikes'] as int?) ?? 0;

    setState(() {
      if (currentAction == 'dislike') {
        comment['dislikes'] = (dislikes > 0) ? dislikes - 1 : 0;
        comment['action'] = null;
      } else {
        if (currentAction == 'like' && likes > 0) {
          comment['likes'] = likes - 1;
        }
        comment['dislikes'] = dislikes + 1;
        comment['action'] = 'dislike';
      }
    });

    final String commentId = (comment['id'] ?? '').toString().trim();
    if (commentId.isNotEmpty) {
      _supabase.from('group_comments').update({
        'likes_count': comment['likes'],
        'dislikes_count': comment['dislikes'],
      }).eq('id', commentId).catchError((_) {});
    }
  }

  Future<void> _sendComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _isSubmitting) return;

    final gid = widget.groupId.trim();
    if (gid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('示範組局無法寫入雲端留言',
              style: TextStyle(fontWeight: _thinWeight)),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final nowLocal = DateTime.now();
    final timeLabel =
        '${nowLocal.hour.toString().padLeft(2, '0')}:${nowLocal.minute.toString().padLeft(2, '0')}';
    final String myUid = _shared.resolveActiveUserIdentity().trim();
    final String myName = _shared.currentUserName.trim().isNotEmpty
        ? _shared.currentUserName.trim()
        : '茶花';

    try {
      final res = await _supabase.from('group_comments').insert({
        'group_id': gid,
        'user_id': myUid,
        'user_name': myName,
        'content': text,
        'likes_count': 0,
        'dislikes_count': 0,
        'created_at': nowLocal.toUtc().toIso8601String(),
      }).select();

      String newId = '';
      if (res.isNotEmpty) {
        final dynamic firstRow = res.first;
        if (firstRow is Map) {
          newId = (firstRow['id'] ?? '').toString();
        }
      }

      if (mounted) {
        setState(() {
          _commentsList.add({
            'id': newId,
            'name': myName,
            'text': text,
            'time': timeLabel,
            'likes': 0,
            'dislikes': 0,
            'action': null,
          });
          _isSubmitting = false;
        });
        _commentController.clear();
      }
    } catch (e) {
      debugPrint('❌ 寫入 group_comments 失敗: $e');
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SizedBox(
          height: 430,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${widget.groupTitle} · 活動留言 (${_commentsList.length})',
                      style: const TextStyle(
                        color: _neonYellow,
                        fontSize: 14,
                        fontWeight: _thinWeight,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: _neonYellow, size: 18),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Divider(color: _neonYellow.withValues(alpha: 0.25)),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: _neonYellow,
                          strokeWidth: 1.5,
                        ),
                      )
                    : _commentsList.isEmpty
                        ? const Center(
                            child: Text(
                              '目前還沒有留言，搶先發問或打招呼吧',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 12.5,
                                fontWeight: _thinWeight,
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: _commentsList.length,
                            itemBuilder: (context, index) {
                              final Map comment =
                                  (_commentsList[index] as Map?) ?? const {};
                              final String action =
                                  (comment['action'] ?? '').toString();
                              final bool isLiked = action == 'like';
                              final bool isDisliked = action == 'dislike';
                              final int likesVal =
                                  (comment['likes'] as int?) ?? 0;
                              final int dislikesVal =
                                  (comment['dislikes'] as int?) ?? 0;

                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: const Color(0xFF282810),
                                        border: Border.all(
                                            color: _neonYellow
                                                .withValues(alpha: 0.6)),
                                      ),
                                      child: const Icon(
                                        Icons.person_outline_rounded,
                                        size: 15,
                                        color: _neonYellow,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment
                                                    .spaceBetween,
                                            children: [
                                              Text(
                                                (comment['name'] ?? '')
                                                    .toString(),
                                                style: const TextStyle(
                                                  color: _neonYellow,
                                                  fontSize: 11.5,
                                                  fontWeight: _thinWeight,
                                                ),
                                              ),
                                              Text(
                                                (comment['time'] ?? '')
                                                    .toString(),
                                                style: const TextStyle(
                                                  color: Colors.white54,
                                                  fontSize: 10,
                                                  fontWeight: _thinWeight,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            (comment['text'] ?? '')
                                                .toString(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: _thinWeight,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => _handleLikeToggle(index),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 2),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  isLiked
                                                      ? Icons.thumb_up_rounded
                                                      : Icons
                                                          .thumb_up_outlined,
                                                  size: 13,
                                                  color: isLiked
                                                      ? _neonYellow
                                                      : Colors.white54,
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  '$likesVal',
                                                  style: TextStyle(
                                                    color: isLiked
                                                        ? _neonYellow
                                                        : Colors.white54,
                                                    fontSize: 10,
                                                    fontWeight: _thinWeight,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () =>
                                              _handleDislikeToggle(index),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 2),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  isDisliked
                                                      ? Icons.thumb_down_rounded
                                                      : Icons
                                                          .thumb_down_outlined,
                                                  size: 13,
                                                  color: isDisliked
                                                      ? const Color(0xFF6BA8FF)
                                                      : Colors.white54,
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  '$dislikesVal',
                                                  style: TextStyle(
                                                    color: isDisliked
                                                        ? const Color(0xFF6BA8FF)
                                                        : Colors.white54,
                                                    fontSize: 10,
                                                    fontWeight: _thinWeight,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: _thinWeight,
                      ),
                      decoration: InputDecoration(
                        hintText: '諮詢活動或留言給發起人...',
                        hintStyle: const TextStyle(
                          color: Colors.white38,
                          fontWeight: _thinWeight,
                        ),
                        filled: true,
                        fillColor: Colors.black54,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                              color: _neonYellow.withValues(alpha: 0.35)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                              color: _neonYellow.withValues(alpha: 0.35)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF282810),
                      side: const BorderSide(color: _neonYellow),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                    onPressed: _isSubmitting ? null : _sendComment,
                    child: const Text(
                      '發送',
                      style: TextStyle(
                        color: _neonYellow,
                        fontSize: 12,
                        fontWeight: _thinWeight,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}