import 'package:flutter/material.dart';
import 'other_user_profile_screen.dart';
import 'video_feed_screen.dart';
import 'square_screen.dart';

// -----------------------------------------------------------------------------
// 全能搜尋頁 (search_screen.dart) - 順手微調收口版
// -----------------------------------------------------------------------------
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen>
    with TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late TabController _resultTabController;
  bool _isSearching = false;
  String _searchQuery = '';

  final List _searchHistory = [
    '香港夜生活',
    '尖沙咀微醺',
    '深圳組局',
    '搭子社交',
    '茶花微醺夜',
  ];

  final List _trendingKeywords = [
    '🔥 尖沙咀暗黑輕奢酒吧',
    '🚀 南山美食旅行局',
    '✨ 賽博龐克社交體驗',
    '🍷 紅酒白酒品鑑會',
    '💡 人性的超越新書分享',
  ];

  final List _mockDatabase = [
    {
      'id': 'target_user_8854210',
      'type': 'user',
      'title': '茶花微醺夜',
      'subtitle': '會員ID: 8854210 | 地區：香港 · 尖沙咀',
      'tag': '優質用戶',
    },
    {
      'id': 'target_user_6632109',
      'type': 'user',
      'title': '深圳組局達人',
      'subtitle': '會員ID: 6632109 | 地區：深圳 · 南山',
      'tag': '達人',
    },
    {
      'id': 'event_tst_chill_01',
      'type': 'event',
      'title': 'Tsim Sha Tsui 清吧微醺之夜',
      'subtitle': 'Commix Bar | 參與人數: 18人',
      'tag': '活動視頻',
    },
    {
      'id': 'post_tst_lounge_01',
      'type': 'post',
      'title': '探索 Tsim Sha Tsui 最新暗黑輕奢酒吧，今晚的局，你來嗎？✨',
      'subtitle': '@茶花微醺夜 · 讚 1.2W · 評論 342',
      'tag': '動態視頻',
    },
    {
      'id': 'post_sz_food_01',
      'type': 'post',
      'title': '南山美食旅行局火熱進行中，尋找懂生活、懂美味的優質搭子！🔥',
      'subtitle': '@深圳組局達人 · 讚 8,560 · 評論 189',
      'tag': '動態視頻',
    },
  ];

  @override
  void initState() {
    super.initState();
    _resultTabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _resultTabController.dispose();
    super.dispose();
  }

  void _setControllerText(String text) {
    _searchController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _performSearch(String query) {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _setControllerText(trimmed);
    setState(() {
      _searchQuery = trimmed;
      _isSearching = true;
      _searchHistory.remove(trimmed);
      _searchHistory.insert(0, trimmed);
      if (_searchHistory.length > 10) {
        _searchHistory.removeLast();
      }
    });
  }

  String _extractSearchableKeyword(String rawTrending) {
    final String cleaned = rawTrending
        .replaceAll(RegExp(r'[^\u4e00-\u9fa5a-zA-Z0-9\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isNotEmpty ? cleaned : rawTrending.trim();
  }

  List _getFilteredResults(int tabIndex) {
    if (!_isSearching) return [];
    final String q = _searchQuery.toLowerCase();

    final List matched = [];
    for (var entry in _mockDatabase) {
      final item = entry as Map;
      final String title = (item['title'] ?? '').toString().toLowerCase();
      final String subtitle = (item['subtitle'] ?? '').toString().toLowerCase();
      final String type = (item['type'] ?? '').toString();

      if (!title.contains(q) && !subtitle.contains(q)) {
        continue;
      }
      if (tabIndex == 1 && type != 'event') continue;
      if (tabIndex == 2 && type != 'post') continue;
      if (tabIndex == 3 && type != 'user') continue;
      matched.add(item);
    }
    return matched;
  }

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
              color: Colors.white, size: 16),
          onPressed: () => Navigator.pop(context),
        ),
        title: Container(
          height: 38,
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white12),
          ),
          child: TextField(
            controller: _searchController,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            textInputAction: TextInputAction.search,
            onSubmitted: (val) => _performSearch(val),
            decoration: InputDecoration(
              hintText: '搜尋活動視頻、動態、用戶名稱或編號...',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
              prefixIcon:
                  const Icon(Icons.search, color: Colors.white54, size: 18),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear,
                          color: Colors.white54, size: 16),
                      onPressed: () {
                        setState(() {
                          _searchController.clear();
                          _isSearching = false;
                          _searchQuery = '';
                        });
                      },
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
            ),
            onChanged: (val) {
              setState(() {});
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => _performSearch(_searchController.text),
            child: const Text(
              '搜尋',
              style: TextStyle(
                color: primaryColor,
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
                              setState(() {
                                _searchHistory.clear();
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _searchHistory.map((historyItem) {
                          final String kw = historyItem.toString();
                          return ActionChip(
                            backgroundColor: cardBg,
                            label: Text(
                              kw,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 11),
                            ),
                            onPressed: () => _performSearch(kw),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),
                    ],
                    const Text(
                      '🔥 大灣區熱門搜尋榜',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _trendingKeywords.length,
                      itemBuilder: (context, index) {
                        final String rawTrend =
                            _trendingKeywords[index].toString();
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Text(
                            '${index + 1}',
                            style: TextStyle(
                              color: index < 3 ? primaryColor : Colors.white54,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          title: Text(
                            rawTrend,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 13),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios,
                              color: Colors.white24, size: 12),
                          onTap: () {
                            final String keyword =
                                _extractSearchableKeyword(rawTrend);
                            _performSearch(keyword);
                          },
                        );
                      },
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  TabBar(
                    controller: _resultTabController,
                    indicatorColor: primaryColor,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white54,
                    labelStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.bold),
                    tabs: const [
                      Tab(text: '綜合'),
                      Tab(text: '活動視頻'),
                      Tab(text: '動態視頻'),
                      Tab(text: '用戶'),
                    ],
                  ),
                  const Divider(color: Colors.white12, height: 1),
                  Expanded(
                    child: TabBarView(
                      controller: _resultTabController,
                      children: List.generate(4, (tabIndex) {
                        final results = _getFilteredResults(tabIndex);
                        if (results.isEmpty) {
                          return const Center(
                            child: Text(
                              '沒有找到相關結果',
                              style: TextStyle(
                                  color: Colors.white54, fontSize: 13),
                            ),
                          );
                        }
                        return ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: results.length,
                          itemBuilder: (context, index) {
                            final item = results[index] as Map;
                            final String type =
                                (item['type'] ?? '').toString();
                            final String title =
                                (item['title'] ?? '').toString();
                            final String subtitle =
                                (item['subtitle'] ?? '').toString();
                            final String tag = (item['tag'] ?? '').toString();

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: type == 'user'
                                      ? primaryColor.withOpacity(0.2)
                                      : (type == 'event'
                                          ? Colors.green.withOpacity(0.2)
                                          : Colors.blue.withOpacity(0.2)),
                                  child: Icon(
                                    type == 'user'
                                        ? Icons.person
                                        : (type == 'event'
                                            ? Icons.local_activity
                                            : Icons.video_collection),
                                    color: type == 'user'
                                        ? primaryColor
                                        : (type == 'event'
                                            ? Colors.greenAccent
                                            : Colors.blueAccent),
                                    size: 20,
                                  ),
                                ),
                                title: Text(
                                  title,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text(
                                      subtitle,
                                      style: const TextStyle(
                                          color: Colors.white54, fontSize: 11),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.black38,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        tag,
                                        style: const TextStyle(
                                            color: Colors.white70, fontSize: 9),
                                      ),
                                    ),
                                  ],
                                ),
                                trailing: const Icon(
                                  Icons.arrow_forward_ios,
                                  color: Colors.white24,
                                  size: 14,
                                ),
                                onTap: () {
                                  if (type == 'user') {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            OtherUserProfileDetailScreen(
                                                userName: title),
                                      ),
                                    );
                                  } else if (type == 'event') {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const VideoFeedScreen(),
                                      ),
                                    );
                                  } else {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const SquareScreen(),
                                      ),
                                    );
                                  }
                                },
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