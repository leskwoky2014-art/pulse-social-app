import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';
import 'group_detail_screen.dart';
import 'other_user_profile_screen.dart';
import 'services/location_service.dart';
import 'square_screen.dart';

// -----------------------------------------------------------------------------
// 全能搜尋頁 (search_screen.dart) - 實時連通 Supabase 搜尋（用戶 / 活動組局 / 廣場動態）
// -----------------------------------------------------------------------------
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen>
    with TickerProviderStateMixin {
  static const String _prefsHistoryKey = 'persisted_search_history_v1';
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _primaryColor = Color(0xFFFF4B2B);
  static const Color _darkBg = Colors.black;
  static const Color _cardBg = Color(0xFF141824);

  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();
  late TabController _resultTabController;

  bool _isSearching = false;
  bool _isLoadingResults = false;
  String _searchQuery = '';
  int _searchSeq = 0;

  List<String> _searchHistory = [];
  List<Map<String, dynamic>> _cloudResults = [];

  static const List<String> _quickDiscoverTags = [
    '香港',
    '九龍',
    '美食',
    '派對',
    '運動',
    '旅行',
  ];

  @override
  void initState() {
    super.initState();
    _resultTabController = TabController(length: 4, vsync: this);
    unawaited(_loadSearchHistory());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _resultTabController.dispose();
    super.dispose();
  }

  Future<void> _loadSearchHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> saved = prefs.getStringList(_prefsHistoryKey) ?? [];
      if (!mounted) return;
      setState(() => _searchHistory = saved);
    } catch (_) {}
  }

  Future<void> _saveSearchHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsHistoryKey, _searchHistory);
    } catch (_) {}
  }

  void _setControllerText(String text) {
    _searchController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _performSearch(String query) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _setControllerText(trimmed);
    final int mySeq = ++_searchSeq;
    setState(() {
      _searchQuery = trimmed;
      _isSearching = true;
      _isLoadingResults = true;
      _searchHistory.remove(trimmed);
      _searchHistory.insert(0, trimmed);
      if (_searchHistory.length > 10) {
        _searchHistory.removeLast();
      }
    });
    unawaited(_saveSearchHistory());

    final String qLower = trimmed.toLowerCase();
    final List<Map<String, dynamic>> combined = [];

    try {
      final results = await Future.wait<List<Map<String, dynamic>>>([
        _searchProfilesInSupabase(qLower),
        _searchGroupsInSupabase(qLower),
        _searchPostsInSupabase(qLower),
      ]);
      for (final group in results) {
        combined.addAll(group);
      }
    } catch (e) {
      debugPrint('ℹ️ [SearchScreen] 雲端搜尋異常: $e');
    }

    if (!mounted || mySeq != _searchSeq) return;
    setState(() {
      _cloudResults = combined;
      _isLoadingResults = false;
    });
  }

  Future<List<Map<String, dynamic>>> _searchProfilesInSupabase(
      String qLower) async {
    try {
      final rows = await _supabase
          .from('profiles')
          .select(
              'id, nickname, city, bio, mbti, avatar_url, dynamic_avatar_url, active_avatar_type, monthly_card_days, is_monthly_active, search_by_id')
          .limit(120);
      final List<Map<String, dynamic>> matched = [];
      for (final raw in (rows as List)) {
        if (raw is! Map) continue;
        final String uid = (raw['id'] ?? '').toString().trim();
        if (uid.isEmpty || _shared.isUserRestricted(uid)) continue;
        final String nick = (raw['nickname'] ?? '').toString().trim();
        final String city = (raw['city'] ?? '').toString().trim();
        final String bio = (raw['bio'] ?? '').toString().trim();
        final String mbti = (raw['mbti'] ?? '').toString().trim();
        final bool allowSearchById = raw['search_by_id'] != false;

        final bool matchById = allowSearchById && uid.toLowerCase().contains(qLower);
        final bool matchByProfile = nick.toLowerCase().contains(qLower) ||
            city.toLowerCase().contains(qLower) ||
            bio.toLowerCase().contains(qLower) ||
            mbti.toLowerCase().contains(qLower);
        if (!matchById && !matchByProfile) continue;

        final String avatarUrl = _shared.resolveUserAvatarUrl(raw).trim();
        final List<String> subParts = [
          'ID: $uid',
          if (city.isNotEmpty) city,
          if (mbti.isNotEmpty) mbti,
        ];
        matched.add({
          'id': uid,
          'type': 'user',
          'title': nick.isNotEmpty ? nick : uid,
          'subtitle': subParts.join(' · '),
          'tag': raw['is_monthly_active'] == true ? 'PULSE 會員' : '社群用戶',
          'avatarUrl': avatarUrl,
          'raw': raw,
        });
      }
      return matched;
    } catch (e) {
      debugPrint('ℹ️ [SearchScreen] 搜尋用戶略過: $e');
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> _searchGroupsInSupabase(
      String qLower) async {
    try {
      final rows = await _supabase
          .from('groups')
          .select()
          .order('created_at', ascending: false)
          .limit(120);
      final List<Map<String, dynamic>> matched = [];
      for (final raw in (rows as List)) {
        if (raw is! Map) continue;
        final String gid = (raw['id'] ?? '').toString().trim();
        final String name = (raw['group_name'] ?? '').toString().trim();
        if (gid.isEmpty || name.isEmpty) continue;
        if (raw['is_dismissed'] == true ||
            (raw['status'] ?? '').toString() == 'dismissed') {
          continue;
        }
        if (_shared.isGroupBlocked(gid) || _shared.isGroupBlocked(name)) {
          continue;
        }
        final String creatorId = (raw['creator_id'] ?? '').toString().trim();
        if (creatorId.isNotEmpty && _shared.isUserRestricted(creatorId)) {
          continue;
        }
        final String venue = (raw['venue_name'] ?? '').toString().trim();
        final String address = (raw['address'] ?? '').toString().trim();
        final String city = (raw['city'] ?? '').toString().trim();
        final String district = (raw['district'] ?? '').toString().trim();
        final String cat = (raw['category_title'] ?? '').toString().trim();
        final String subCat = (raw['sub_category_title'] ?? '').toString().trim();
        final String searchable =
            '$name $venue $address $city $district $cat $subCat'.toLowerCase();
        if (!searchable.contains(qLower)) continue;

        final int enrolled = (raw['enrolled_count'] is num)
            ? (raw['enrolled_count'] as num).toInt()
            : 1;
        final String dateStr = (raw['event_date'] ?? '').toString().trim();
        final String timeStr = (raw['start_time'] ?? '').toString().trim();
        final List<String> subParts = [
          if (city.isNotEmpty || district.isNotEmpty) '$city $district'.trim(),
          if (venue.isNotEmpty) venue,
          if (dateStr.isNotEmpty) '$dateStr $timeStr'.trim(),
          '$enrolled 人參與',
        ];
        matched.add({
          'id': gid,
          'type': 'event',
          'title': name,
          'subtitle': subParts.join(' · '),
          'tag': subCat.isNotEmpty ? subCat : (cat.isNotEmpty ? cat : '活動組局'),
          'avatarUrl': (raw['cover_url'] ?? '').toString().trim(),
          'raw': raw,
        });
      }
      return matched;
    } catch (e) {
      debugPrint('ℹ️ [SearchScreen] 搜尋活動略過: $e');
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> _searchPostsInSupabase(
      String qLower) async {
    try {
      final rows = await _supabase
          .from('posts')
          .select()
          .order('created_at', ascending: false)
          .limit(120);
      final List<Map<String, dynamic>> matched = [];
      for (final raw in (rows as List)) {
        if (raw is! Map) continue;
        final String pid = (raw['id'] ?? '').toString().trim();
        final String authorId =
            (raw['user_id'] ?? raw['author_id'] ?? '').toString().trim();
        final String author = (raw['username'] ?? '').toString().trim();
        final String caption = (raw['caption'] ?? '').toString().trim();
        if (pid.isEmpty) continue;
        if ((authorId.isNotEmpty && _shared.isUserRestricted(authorId)) ||
            (author.isNotEmpty && _shared.isUserRestricted(author))) {
          continue;
        }
        if (!caption.toLowerCase().contains(qLower) &&
            !author.toLowerCase().contains(qLower)) {
          continue;
        }
        final int likes = (raw['likes_count'] is num)
            ? (raw['likes_count'] as num).toInt()
            : 0;
        final int comments = (raw['comments_count'] is num)
            ? (raw['comments_count'] as num).toInt()
            : 0;
        matched.add({
          'id': pid,
          'type': 'post',
          'title': caption.isNotEmpty ? caption : '@$author 的動態',
          'subtitle': '@${author.isNotEmpty ? author : '用戶'} · 讚 $likes · 評論 $comments',
          'tag': '廣場動態',
          'avatarUrl': (raw['cover_url'] ?? raw['avatar_url'] ?? '')
              .toString()
              .trim(),
          'raw': raw,
        });
      }
      return matched;
    } catch (e) {
      debugPrint('ℹ️ [SearchScreen] 搜尋動態略過: $e');
      return const [];
    }
  }

  List<Map<String, dynamic>> _getFilteredResults(int tabIndex) {
    if (!_isSearching) return const [];
    if (tabIndex == 0) return _cloudResults;
    final String targetType =
        tabIndex == 1 ? 'event' : (tabIndex == 2 ? 'post' : 'user');
    return _cloudResults.where((item) => item['type'] == targetType).toList();
  }

  Widget _buildResultLeading(String type, String avatarUrl) {
    final IconData fallbackIcon = type == 'user'
        ? Icons.person
        : (type == 'event' ? Icons.local_activity : Icons.video_collection);
    final Color iconColor = type == 'user'
        ? _primaryColor
        : (type == 'event' ? Colors.greenAccent : _neonCyan);
    if (avatarUrl.startsWith('http')) {
      final bool isAnim = avatarUrl.toLowerCase().contains('.gif') ||
          avatarUrl.toLowerCase().contains('.apng') ||
          avatarUrl.toLowerCase().contains('_dyn_png') ||
          avatarUrl.toLowerCase().contains('_dyn/');
      return ClipOval(
        child: SizedBox(
          width: 40,
          height: 40,
          child: kIsWeb
              ? Image.network(
                  avatarUrl,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => CircleAvatar(
                    backgroundColor: iconColor.withValues(alpha: 0.18),
                    child: Icon(fallbackIcon, color: iconColor, size: 20),
                  ),
                )
              : CachedNetworkImage(
                  imageUrl: avatarUrl,
                  fit: BoxFit.cover,
                  memCacheWidth: isAnim ? null : 120,
                  errorWidget: (_, __, ___) => CircleAvatar(
                    backgroundColor: iconColor.withValues(alpha: 0.18),
                    child: Icon(fallbackIcon, color: iconColor, size: 20),
                  ),
                ),
        ),
      );
    }
    return CircleAvatar(
      backgroundColor: iconColor.withValues(alpha: 0.18),
      child: Icon(fallbackIcon, color: iconColor, size: 20),
    );
  }

  void _openSearchResultItem(Map<String, dynamic> item) {
    final String type = (item['type'] ?? '').toString();
    final String title = (item['title'] ?? '').toString();
    final String id = (item['id'] ?? '').toString();
    final Map raw = item['raw'] is Map ? item['raw'] as Map : const {};

    if (type == 'user') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OtherUserProfileDetailScreen(
            userName: id.isNotEmpty ? id : title,
          ),
        ),
      );
    } else if (type == 'event') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => GroupDetailScreen(
            groupId: id,
            groupName: (raw['group_name'] ?? title).toString(),
            venueName: (raw['venue_name'] ?? '精選場地').toString(),
            address: (raw['address'] ?? '').toString(),
            latitude: LocationService.parseCoordinate(raw['latitude']),
            longitude: LocationService.parseCoordinate(raw['longitude']),
            date: (raw['event_date'] ?? '').toString(),
            startTime: (raw['start_time'] ?? '20:00').toString(),
            city: (raw['city'] ?? '香港').toString(),
            district: (raw['district'] ?? '香港島').toString(),
            categoryTitle: (raw['category_title'] ?? '').toString(),
            subCategoryTitle: (raw['sub_category_title'] ?? '').toString(),
            coverUrl: (raw['cover_url'] ?? '').toString(),
            videoUrl: (raw['video_url'] ?? '').toString(),
            maxMembers: (raw['max_members'] is num)
                ? (raw['max_members'] as num).toInt()
                : 20,
            feeDescription: (raw['fee_description'] ?? 'AA').toString(),
            ageRangeText: (raw['age_range_text'] ?? '18歲 ~ 不限').toString(),
            remarkText: (raw['remark_text'] ?? '').toString(),
            requireApproval: raw['require_approval'] != false,
            lockScanCheckIn: raw['lock_scan_check_in'] != false,
          ),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const SquareScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _darkBg,
      appBar: AppBar(
        backgroundColor: _darkBg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 16),
          onPressed: () => Navigator.pop(context),
        ),
        title: Container(
          height: 38,
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _neonCyan.withValues(alpha: 0.28)),
          ),
          child: TextField(
            controller: _searchController,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            textInputAction: TextInputAction.search,
            onSubmitted: (val) => unawaited(_performSearch(val)),
            decoration: InputDecoration(
              hintText: '搜尋真實活動、廣場動態、用戶名稱或 ID...',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
              prefixIcon:
                  const Icon(Icons.search, color: Colors.white54, size: 18),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear,
                          color: Colors.white54, size: 16),
                      onPressed: () {
                        setState(() {
                          ++_searchSeq;
                          _searchController.clear();
                          _isSearching = false;
                          _isLoadingResults = false;
                          _searchQuery = '';
                          _cloudResults = [];
                        });
                      },
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => unawaited(_performSearch(_searchController.text)),
            child: const Text(
              '搜尋',
              style: TextStyle(
                color: _neonCyan,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: !_isSearching
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_searchHistory.isNotEmpty) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '歷史搜尋',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.white38, size: 18),
                            onPressed: () {
                              setState(() => _searchHistory.clear());
                              unawaited(_saveSearchHistory());
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _searchHistory.map((kw) {
                          return ActionChip(
                            backgroundColor: _cardBg,
                            side: BorderSide(
                                color: _neonCyan.withValues(alpha: 0.22)),
                            label: Text(
                              kw,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 11.5),
                            ),
                            onPressed: () => unawaited(_performSearch(kw)),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),
                    ],
                    const Text(
                      '快速探索關鍵字',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _quickDiscoverTags.map((tag) {
                        return ActionChip(
                          backgroundColor: _cardBg,
                          side: BorderSide(
                              color: _neonCyan.withValues(alpha: 0.35)),
                          label: Text(
                            tag,
                            style: const TextStyle(
                                color: _neonCyan, fontSize: 12),
                          ),
                          onPressed: () => unawaited(_performSearch(tag)),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  TabBar(
                    controller: _resultTabController,
                    indicatorColor: _neonCyan,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white54,
                    labelStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.bold),
                    tabs: const [
                      Tab(text: '綜合'),
                      Tab(text: '活動組局'),
                      Tab(text: '廣場動態'),
                      Tab(text: '用戶'),
                    ],
                  ),
                  const Divider(color: Colors.white12, height: 1),
                  Expanded(
                    child: _isLoadingResults
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: _neonCyan,
                              strokeWidth: 2.2,
                            ),
                          )
                        : TabBarView(
                            controller: _resultTabController,
                            children: List.generate(4, (tabIndex) {
                              final results = _getFilteredResults(tabIndex);
                              if (results.isEmpty) {
                                return Center(
                                  child: Text(
                                    '找不到與「$_searchQuery」相關的結果',
                                    style: const TextStyle(
                                        color: Colors.white54, fontSize: 13),
                                  ),
                                );
                              }
                              return ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: results.length,
                                itemBuilder: (context, index) {
                                  final item = results[index];
                                  final String type =
                                      (item['type'] ?? '').toString();
                                  final String title =
                                      (item['title'] ?? '').toString();
                                  final String subtitle =
                                      (item['subtitle'] ?? '').toString();
                                  final String tag =
                                      (item['tag'] ?? '').toString();
                                  final String avatarUrl =
                                      (item['avatarUrl'] ?? '').toString();

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: _cardBg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                          color: _neonCyan
                                              .withValues(alpha: 0.16)),
                                    ),
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading:
                                          _buildResultLeading(type, avatarUrl),
                                      title: Text(
                                        title,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const SizedBox(height: 4),
                                          Text(
                                            subtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                color: Colors.white54,
                                                fontSize: 11),
                                          ),
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.black38,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              tag,
                                              style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 9.5),
                                            ),
                                          ),
                                        ],
                                      ),
                                      trailing: const Icon(
                                        Icons.arrow_forward_ios,
                                        color: Colors.white24,
                                        size: 13,
                                      ),
                                      onTap: () => _openSearchResultItem(item),
                                    ),
                                  );
                                },
                              );
                            }),
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}
