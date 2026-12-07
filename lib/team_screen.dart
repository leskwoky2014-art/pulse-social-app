import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';
import 'auth_screen.dart';
import 'create_group_screen.dart';
import 'video_feed_screen.dart';
import 'search_screen.dart';
import 'wallet_screen.dart';

class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});
  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  static const int _freeMaxActiveHosted = 1;
  static const int _vipMaxActiveHosted = 3;
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _goldColor = Color(0xFFFFD200);
  static const FontWeight _thinWeight = FontWeight.w300;
  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  String get currentUserId => _shared.resolveActiveUserIdentity().trim();
  bool get _isLoggedIn => _shared.isAuthenticated && currentUserId.isNotEmpty;
  List _cloudGroups = [];
  bool _isLoadingGroups = false;
  String selectedCity = '香港';
  int? selectedCategoryIndex;
  int? selectedSubCategoryIndex;
  String selectedDistrict = '香港島';
  String selectedDateFilter = '全部';
  late final AnimationController _mapStreamController;
  int get _maxActiveHostedLimit =>
      _shared.isMonthlyCardActive ? _vipMaxActiveHosted : _freeMaxActiveHosted;

  final Map<String, Alignment> shenzhenAlignments = const {
    '光明': Alignment(-0.75, -0.65),
    '寶安': Alignment(-0.95, -0.05),
    '龍華': Alignment(-0.45, -0.25),
    '南山': Alignment(-0.80, 0.45),
    '福田': Alignment(-0.25, 0.72),
    '羅湖': Alignment(0.15, 0.55),
    '鹽田': Alignment(0.65, 0.60),
    '龍崗': Alignment(0.55, -0.20),
    '坪山': Alignment(0.95, 0.05),
    '大鵬': Alignment(0.95, 0.35),
  };

  final Map<String, Alignment> hongkongAlignments = const {
    '新界': Alignment(-0.05, -0.45),
    '九龍': Alignment(0.40, 0.15),
    '香港島': Alignment(0.55, 0.72),
  };

  final mainCategories = const [
    {
      'title': '美食旅行',
      'subtitle': 'FOOD & TRIP',
      'stats': '全區聯動',
      'image': 'assets/images/food_travel.jpg',
    },
    {
      'title': '運動修練',
      'subtitle': 'SPORTS',
      'stats': '全區聯動',
      'image': 'assets/images/sport_training.jpg',
    },
    {
      'title': '休閒娛樂',
      'subtitle': 'LEISURE',
      'stats': '全區聯動',
      'image': 'assets/images/relax_fun.jpg',
    },
    {
      'title': '派對節慶',
      'subtitle': 'PARTY',
      'stats': '全區聯動',
      'image': 'assets/images/parties_festival.jpg',
    },
  ];

  final subCategoryLists = const [
    [
      {'title': '燒烤派對', 'icon': 'assets/images/food/bbq_grill.png'},
      {'title': '漢堡披薩', 'icon': 'assets/images/food/burger_and_pizza.png'},
      {'title': '精緻點心', 'icon': 'assets/images/food/chinese_dim_sum.png'},
      {'title': '浪漫西餐', 'icon': 'assets/images/food/fine_western_food.png'},
      {'title': '日式料理', 'icon': 'assets/images/food/japanese_cuisine.png'},
      {'title': '海鮮品味', 'icon': 'assets/images/food/seafood_tasting.png'},
      {'title': '川味川菜', 'icon': 'assets/images/food/sichuan_cuisine.png'},
      {'title': '特色火鍋', 'icon': 'assets/images/food/special_hotpot.png'},
      {'title': '特色串燒', 'icon': 'assets/images/food/special_skewers.png'},
      {'title': '茶飲咖啡', 'icon': 'assets/images/food/tea_and_coffee.png'},
    ],
    [
      {'title': '體態雕塑', 'icon': 'assets/images/training/body_sculpting.png'},
      {'title': '拳擊訓練', 'icon': 'assets/images/training/boxing_training.png'},
      {'title': '呼吸冥想', 'icon': 'assets/images/training/breathwork_session.png'},
      {'title': '核心訓練', 'icon': 'assets/images/training/core_training.png'},
      {'title': '室內健身', 'icon': 'assets/images/training/indoor_fitness.png'},
      {'title': '靜心冥想', 'icon': 'assets/images/training/mindfulness_meditation.png'},
      {'title': '晨間瑜伽', 'icon': 'assets/images/training/morning_yoga.png'},
      {'title': '綜合訓練', 'icon': 'assets/images/training/other_training.png'},
      {'title': '拉伸放鬆', 'icon': 'assets/images/training/stretching_relax.png'},
      {'title': '太極修練', 'icon': 'assets/images/training/tai_chi_practice.png'},
    ],
    [
      {'title': '烘焙體驗', 'icon': 'assets/images/leisure/baking_experience.png'},
      {'title': '桌遊派對', 'icon': 'assets/images/leisure/board_games.png'},
      {'title': '密室逃脫', 'icon': 'assets/images/leisure/escape_room.png'},
      {'title': '休閒釣魚', 'icon': 'assets/images/leisure/fishing_leisure.png'},
      {'title': '驚悚密室', 'icon': 'assets/images/leisure/haunted_house.png'},
      {'title': '麻將棋牌', 'icon': 'assets/images/leisure/mahjong_game.png'},
      {'title': '陶藝手作', 'icon': 'assets/images/leisure/pottery_craft.png'},
      {'title': '劇本殺局', 'icon': 'assets/images/leisure/script_murder.png'},
      {'title': '電競遊戲', 'icon': 'assets/images/leisure/video_games.png'},
      {'title': '狼人殺局', 'icon': 'assets/images/leisure/werewolf_game.png'},
    ],
    [
      {'title': '樂隊現場', 'icon': 'assets/images/party/band_show.png'},
      {'title': '生日慶典', 'icon': 'assets/images/party/birthday_party.png'},
      {'title': '微醺酒吧', 'icon': 'assets/images/party/chill_bar.png'},
      {'title': '雞尾酒夜', 'icon': 'assets/images/party/cocktail_night.png'},
      {'title': '化妝舞會', 'icon': 'assets/images/party/costume_party.png'},
      {'title': 'DJ電音秀', 'icon': 'assets/images/party/dj_party.png'},
      {'title': 'KTV歡唱', 'icon': 'assets/images/party/ktv_singing.png'},
      {'title': '現場音樂', 'icon': 'assets/images/party/live_music.png'},
      {'title': '假面派對', 'icon': 'assets/images/party/party_madness.png'},
      {'title': '泳池派對', 'icon': 'assets/images/party/pool_party.png'},
    ],
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _mapStreamController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat();
    _bootstrapTeamScreen();
  }

  Future<void> _bootstrapTeamScreen() async {
    await _shared.syncCurrentUserFromSession();
    await _loadGroupsFromSupabase();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _bootstrapTeamScreen();
    }
  }

  @override
  void dispose() {
    _mapStreamController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadGroupsFromSupabase() async {
    if (_isLoadingGroups) return;
    _isLoadingGroups = true;
    try {
      final res = await _supabase.from('groups').select(
          'id, group_name, creator_id, enrolled_count, city, district, category_title, sub_category_title, event_date, start_time, status, is_dismissed, created_at');
      if (mounted) {
        setState(() {
          _cloudGroups = res as List;
        });
      }
    } catch (e) {
      debugPrint('❌ TeamScreen 讀取 Supabase groups 失敗: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingGroups = false;
        });
      }
    }
  }

  DateTime? _parseEventDateTime(String dateStr, String timeStr) {
    try {
      final cleanDate = dateStr.replaceAll('/', '-').trim();
      final dateParts = cleanDate.split('-');
      if (dateParts.length < 3) return null;
      final int year = int.parse(dateParts[0]);
      final int month = int.parse(dateParts[1]);
      final int day = int.parse(dateParts[2]);
      int hour = 20;
      int minute = 0;
      final timeMatches = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(timeStr);
      if (timeMatches != null) {
        hour = int.parse(timeMatches.group(1)!);
        minute = int.parse(timeMatches.group(2)!);
      }
      return DateTime(year, month, day, hour, minute);
    } catch (_) {
      return null;
    }
  }

  bool _isGroupActive(Map g) {
    final String statusVal = (g['status'] ?? '').toString().trim();
    if (g['is_dismissed'] == true || statusVal == 'dismissed') {
      return false;
    }
    final String dateStr = (g['event_date'] ?? '').toString().trim();
    final String timeStr = (g['start_time'] ?? '').toString().trim();
    final dt = _parseEventDateTime(dateStr, timeStr);
    if (dt != null) {
      final now = DateTime.now();
      final expireTime = dt.add(const Duration(hours: 6));
      return now.isBefore(expireTime);
    }
    final String rawCreated = (g['created_at'] ?? '').toString().trim();
    if (rawCreated.isNotEmpty) {
      final createdDt = DateTime.tryParse(rawCreated)?.toLocal();
      if (createdDt != null) {
        final expireTime = createdDt.add(const Duration(hours: 24));
        return DateTime.now().isBefore(expireTime);
      }
    }
    return false;
  }

  bool _isMatchDateFilter(Map g) {
    final String dateStr = (g['event_date'] ?? '').toString().trim();
    final String timeStr = (g['start_time'] ?? '').toString().trim();
    final dt = _parseEventDateTime(dateStr, timeStr);
    if (dt == null) return true;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final eventDay = DateTime(dt.year, dt.month, dt.day);
    if (selectedDateFilter == '今天') {
      return eventDay == today;
    } else if (selectedDateFilter == '明天') {
      final tomorrow = today.add(const Duration(days: 1));
      return eventDay == tomorrow;
    } else if (selectedDateFilter == '週末') {
      return dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday;
    } else if (selectedDateFilter == '本月') {
      return dt.year == now.year && dt.month == now.month;
    } else {
      final sixtyDaysLater = today.add(const Duration(days: 60));
      return (eventDay.isAtSameMomentAs(today) || eventDay.isAfter(today)) &&
          (eventDay.isBefore(sixtyDaysLater) ||
              eventDay.isAtSameMomentAs(sixtyDaysLater));
    }
  }

  bool _matchesGroupRow(
    Map g, {
    String? district,
    String? categoryTitle,
    String? subCategoryTitle,
  }) {
    if (!_isGroupActive(g)) return false;
    if (!_isMatchDateFilter(g)) return false;
    final String rowCity = (g['city'] ?? '').toString().trim();
    final String rowDistrict = (g['district'] ?? '').toString().trim();
    final String rowCat = (g['category_title'] ?? '').toString().trim();
    final String rowSub = (g['sub_category_title'] ?? '').toString().trim();
    final bool cityMatch = rowCity.isEmpty ||
        rowCity.contains(selectedCity) ||
        selectedCity.contains(rowCity);
    if (!cityMatch) return false;
    if (district != null && district.isNotEmpty) {
      final bool districtMatch = rowDistrict.isEmpty ||
          rowDistrict.contains(district) ||
          district.contains(rowDistrict);
      if (!districtMatch) return false;
    }
    if (subCategoryTitle != null &&
        subCategoryTitle.isNotEmpty &&
        subCategoryTitle != '不選') {
      return rowSub == subCategoryTitle;
    }
    if (categoryTitle != null && categoryTitle.isNotEmpty) {
      return rowCat.contains(categoryTitle) || categoryTitle.contains(rowCat);
    }
    return true;
  }

  int _countMyActiveHostedGroups() {
    if (!_isLoggedIn) return 0;
    int count = 0;
    final String uid = currentUserId;
    if (uid.isEmpty) return 0;
    for (var g in _cloudGroups) {
      if (g is! Map) continue;
      if (!_isGroupActive(g)) continue;
      final String creator = (g['creator_id'] ?? '').toString().trim();
      if (creator == uid) {
        count++;
      }
    }
    return count;
  }

  void _showLimitDialog({
    required String title,
    required String message,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: _thinWeight,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12.5,
            fontWeight: _thinWeight,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('知道了',
                style:
                    TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF4B2B),
            ),
            onPressed: () {
              Navigator.pop(dialogContext);
              _shared.pushAndRefresh(
                context,
                const WalletScreen(),
                onReturned: () {
                  if (mounted) {
                    setState(() {});
                    _loadGroupsFromSupabase();
                  }
                },
              );
            },
            child: const Text(
              '月卡/續費',
              style: TextStyle(color: Colors.white, fontWeight: _thinWeight),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onTapCreateNewGroup() async {
    final bool isAuthed = await _shared.requireLoginForAction(
      context,
      authPage: const AuthScreen(),
      message: '請先登入或註冊後再發起組局',
      onAuthorized: () {
        if (mounted) _loadGroupsFromSupabase();
      },
    );
    if (!isAuthed || !mounted) return;
    await _loadGroupsFromSupabase();
    if (!mounted) return;
    final int activeHosted = _countMyActiveHostedGroups();
    if (activeHosted >= _maxActiveHostedLimit) {
      _showLimitDialog(
        title: '已達同時發布活動上限',
        message: _shared.isMonthlyCardActive
            ? '月卡會員同時發布活動上限為 $_maxActiveHostedLimit 個（目前進行中 $activeHosted 個），待活動到期或解散後即可再發布。'
            : '無月卡同時發布活動上限為 $_maxActiveHostedLimit 個（目前進行中 $activeHosted 個），啟用月卡後可同時發布最多 $_vipMaxActiveHosted 個！',
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CreateGroupScreen()),
    ).then((_) {
      if (mounted) _loadGroupsFromSupabase();
    });
  }

  List _districtsForCity(String city) {
    if (city == '深圳') {
      return const [
        '福田',
        '南山',
        '羅湖',
        '寶安',
        '龍華',
        '龍崗',
        '光明',
        '鹽田',
        '坪山',
        '大鵬'
      ];
    }
    return const ['香港島', '九龍', '新界'];
  }

  int _getCloudCountForSubCategory(String subTitle) {
    final String? activeCatTitle = selectedCategoryIndex != null
        ? mainCategories[selectedCategoryIndex!]['title'].toString()
        : null;
    int count = 0;
    for (var g in _cloudGroups) {
      if (g is! Map) continue;
      if (_matchesGroupRow(
        g,
        district: selectedDistrict,
        categoryTitle: activeCatTitle,
        subCategoryTitle: subTitle,
      )) {
        count++;
      }
    }
    return count;
  }

  List _getActiveSubCategories(int catIndex) {
    final rawList = subCategoryLists[catIndex] as List;
    final List result = [];
    for (var item in rawList) {
      final Map copy = Map.from(item as Map);
      final String title = copy['title'].toString();
      final int cloudCount = _getCloudCountForSubCategory(title);
      copy['totalCount'] = cloudCount;
      result.add(copy);
    }
    result.sort((a, b) {
      final int cA = (a['totalCount'] as int?) ?? 0;
      final int cB = (b['totalCount'] as int?) ?? 0;
      return cB.compareTo(cA);
    });
    return result;
  }

  int _resolveOriginalSubCategoryIndex(int catIndex, int activeSubIndex) {
    final activeSubs = _getActiveSubCategories(catIndex);
    if (activeSubIndex < 0 || activeSubIndex >= activeSubs.length) return 0;
    final selectedTitle = activeSubs[activeSubIndex]['title'].toString();
    final rawList = subCategoryLists[catIndex] as List;
    for (int i = 0; i < rawList.length; i++) {
      if ((rawList[i] as Map)['title'].toString() == selectedTitle) {
        return i + 1;
      }
    }
    return 0;
  }

  Map _getDynamicDistrictStats() {
    final List districts = _districtsForCity(selectedCity);
    final String? activeCatTitle = selectedCategoryIndex != null
        ? mainCategories[selectedCategoryIndex!]['title'].toString()
        : null;
    final activeSubs = selectedCategoryIndex != null
        ? _getActiveSubCategories(selectedCategoryIndex!)
        : [];
    final String? activeSubTitle = (selectedCategoryIndex != null &&
            selectedSubCategoryIndex != null &&
            selectedSubCategoryIndex! < activeSubs.length)
        ? activeSubs[selectedSubCategoryIndex!]['title'].toString()
        : null;
    final Map result = {};
    for (var dKey in districts) {
      final String district = dKey.toString();
      int realCount = 0;
      int realPeople = 0;
      for (var g in _cloudGroups) {
        if (g is! Map) continue;
        if (_matchesGroupRow(
          g,
          district: district,
          categoryTitle: activeCatTitle,
          subCategoryTitle: activeSubTitle,
        )) {
          realCount += 1;
          realPeople += ((g['enrolled_count'] as int?) ?? 1);
        }
      }
      result[district] = {
        'count': realCount,
        'people': realPeople,
      };
    }
    return result;
  }

  void _switchCity(String city) {
    setState(() {
      selectedCity = city;
      selectedCategoryIndex = null;
      selectedSubCategoryIndex = null;
      selectedDistrict = city == '深圳' ? '福田' : '香港島';
    });
    _loadGroupsFromSupabase();
  }

  void _openVideoFeedWithCurrentFilters() {
    final int originalSubIdx =
        (selectedCategoryIndex != null && selectedSubCategoryIndex != null)
            ? _resolveOriginalSubCategoryIndex(
                selectedCategoryIndex!, selectedSubCategoryIndex!)
            : 0;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VideoFeedScreen(
          initialCity: selectedCity,
          initialDistrict: selectedDistrict,
          initialCategoryIndex: selectedCategoryIndex,
          initialSubCategoryIndex: originalSubIdx,
          initialDateFilter: selectedDateFilter,
        ),
      ),
    ).then((_) {
      if (mounted) _loadGroupsFromSupabase();
    });
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E26),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '組局快速篩選',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        selectedCategoryIndex = null;
                        selectedSubCategoryIndex = null;
                        selectedDateFilter = '全部';
                      });
                      Navigator.pop(sheetContext);
                    },
                    child: const Text('重置全部',
                        style: TextStyle(
                            color: Color(0xFFFF4B2B),
                            fontWeight: _thinWeight)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text('快速進入流覽：',
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: _thinWeight)),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.video_library_outlined,
                    color: _neonCyan),
                title: const Text('打開活動短視頻大廳',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: _thinWeight)),
                subtitle: const Text('直接查看所有正在熱門組局的現場動態片',
                    style: TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                        fontWeight: _thinWeight)),
                trailing: const Icon(Icons.arrow_forward_ios,
                    color: Colors.white24, size: 14),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _openVideoFeedWithCurrentFilters();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeamBottomButtons(BuildContext context, Map selectedInfo) {
    const double buttonHeight = 52.0;
    return SizedBox(
      width: double.infinity,
      height: buttonHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 11,
            child: _FuturisticTechButton(
              height: buttonHeight,
              isPrimary: false,
              flowSeconds: 6,
              onBeforeConfirm: () async {
                await Future.wait([
                  if (_isLoggedIn) _shared.hydrateModerationFromSupabase(),
                  _loadGroupsFromSupabase(),
                ]);
              },
              onConfirmed: _openVideoFeedWithCurrentFilters,
              child: Text(
                '查看「$selectedDistrict」${selectedInfo['count']} 個活動',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.0,
                  fontWeight: _thinWeight,
                  color: Colors.white,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 8,
            child: _FuturisticTechButton(
              height: buttonHeight,
              isPrimary: true,
              flowSeconds: 5,
              onConfirmed: _onTapCreateNewGroup,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FaIcon(FontAwesomeIcons.plus, size: 12, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    '新增組局',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.0,
                      fontWeight: _thinWeight,
                      color: Colors.white,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Map currentDistrictData = _getDynamicDistrictStats();
    final Map<String, Alignment> currentAlignments =
        selectedCity == '深圳' ? shenzhenAlignments : hongkongAlignments;
    if (!currentDistrictData.containsKey(selectedDistrict)) {
      selectedDistrict = currentDistrictData.keys.first.toString();
    }
    final Map selectedInfo = (currentDistrictData[selectedDistrict] as Map?) ??
        {'count': 0, 'people': 0};
    int cityTotalCount = 0;
    int cityTotalPeople = 0;
    currentDistrictData.forEach((_, v) {
      final Map d = v as Map;
      cityTotalCount += ((d['count'] as int?) ?? 0);
      cityTotalPeople += ((d['people'] as int?) ?? 0);
    });
    final activeSubCategories = selectedCategoryIndex != null
        ? _getActiveSubCategories(selectedCategoryIndex!)
        : [];
    final String currentCategoryLabel = selectedCategoryIndex != null
        ? mainCategories[selectedCategoryIndex!]['title'].toString()
        : '全部類別';
    final String currentSubLabel = (selectedCategoryIndex != null &&
            selectedSubCategoryIndex != null &&
            selectedSubCategoryIndex! < activeSubCategories.length)
        ? activeSubCategories[selectedSubCategoryIndex!]['title'].toString()
        : '全部';
    final mapImagePath = selectedCity == '深圳'
        ? 'assets/images/shenzhen_map.png'
        : 'assets/images/hong_kong_map.png';
    final double districtNameSize = selectedCity == '香港' ? 16.0 : 14.0;
    final double districtInfoSize = selectedCity == '香港' ? 12.5 : 11.0;

    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Scaffold(
        backgroundColor: const Color(0xFF121214),
        appBar: AppBar(
          backgroundColor: const Color(0xFF121214),
          elevation: 0,
          title: const Text(
            '組局 (Groups) 精彩活動',
            style: TextStyle(
                color: Colors.white, fontSize: 17, fontWeight: _thinWeight),
          ),
          actions: [
            IconButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SearchScreen()),
                ).then((_) {
                  if (mounted) _loadGroupsFromSupabase();
                });
              },
              icon: const FaIcon(FontAwesomeIcons.magnifyingGlass,
                  color: Colors.white70, size: 16),
            ),
            TextButton.icon(
              onPressed: showCityPicker,
              icon: const FaIcon(FontAwesomeIcons.locationDot,
                  color: _neonCyan, size: 14),
              label: Text(
                selectedCity,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: _thinWeight),
              ),
            ),
            IconButton(
              onPressed: _showFilterBottomSheet,
              icon: const FaIcon(FontAwesomeIcons.filter,
                  color: Colors.white70, size: 16),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 115,
                child: Row(
                  children: List.generate(mainCategories.length, (index) {
                    final cat = mainCategories[index] as Map;
                    final bool isSelected = selectedCategoryIndex == index;
                    return Expanded(
                      child: _CategoryGlowCard(
                        title: cat['title'].toString(),
                        subtitle: cat['subtitle'].toString(),
                        stats: cat['stats'].toString(),
                        imagePath: cat['image'].toString(),
                        isSelected: isSelected,
                        hasRightMargin: index != mainCategories.length - 1,
                        onTap: () {
                          setState(() {
                            if (selectedCategoryIndex == index) {
                              selectedCategoryIndex = null;
                              selectedSubCategoryIndex = null;
                            } else {
                              selectedCategoryIndex = index;
                              selectedSubCategoryIndex = null;
                            }
                          });
                        },
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 70,
                width: double.infinity,
                child: activeSubCategories.isNotEmpty
                    ? ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: activeSubCategories.length,
                        itemBuilder: (context, index) {
                          final subItem = activeSubCategories[index] as Map;
                          final bool isSubSelected =
                              selectedSubCategoryIndex == index;
                          return _SubCategoryFlickerIcon(
                            title: subItem['title'].toString(),
                            iconPath: subItem['icon'].toString(),
                            isSelected: isSubSelected,
                            onTap: () {
                              setState(() {
                                if (selectedSubCategoryIndex == index) {
                                  selectedSubCategoryIndex = null;
                                } else {
                                  selectedSubCategoryIndex = index;
                                }
                              });
                            },
                          );
                        },
                      )
                    : Container(
                        height: 70,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '目前展示「$selectedCity」真實活動總覽，可點上方主題篩選細項',
                          style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 13.5,
                              fontWeight: _thinWeight),
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              AnimatedBuilder(
                animation: _mapStreamController,
                builder: (context, child) {
                  final double angle = _mapStreamController.value * 2 * math.pi;
                  return Container(
                    padding: const EdgeInsets.all(1.8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(21),
                      color: Colors.white24,
                      gradient: SweepGradient(
                        center: Alignment.center,
                        startAngle: 0.0,
                        endAngle: math.pi * 2,
                        transform: GradientRotation(angle),
                        colors: const [
                          Colors.white24,
                          Colors.white24,
                          _neonCyan,
                          Color(0xFF7DF9FF),
                          Colors.white24,
                          Colors.white24,
                        ],
                        stops: const [0.0, 0.72, 0.80, 0.86, 0.94, 1.0],
                      ),
                    ),
                    child: Container(
                      height: 420,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFF16161C),
                        borderRadius: BorderRadius.circular(19.5),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(19.5),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(
                              child: Image.asset(
                                mapImagePath,
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                                gaplessPlayback: true,
                                errorBuilder: (c, e, s) =>
                                    Container(color: Colors.grey.shade900),
                              ),
                            ),
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.4),
                                      Colors.black.withValues(alpha: 0.2),
                                      Colors.black.withValues(alpha: 0.6),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 14,
                              left: 16,
                              right: 16,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Text(
                                          selectedCity,
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 18,
                                              fontWeight: _thinWeight),
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            '· $currentCategoryLabel${currentSubLabel != '全部' ? ' - $currentSubLabel' : ''}',
                                            style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 12,
                                                fontWeight: _thinWeight),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                          color: _neonCyan.withValues(alpha: 0.6)),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.circle,
                                          size: 6,
                                          color: _neonCyan,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          '即時雲端同步',
                                          style: TextStyle(
                                            color: _neonCyan,
                                            fontSize: 9,
                                            fontWeight: _thinWeight,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ...currentDistrictData.keys.map((districtKey) {
                              final String districtName =
                                  districtKey.toString();
                              final Map info =
                                  currentDistrictData[districtName] as Map;
                              final bool isSelected =
                                  selectedDistrict == districtName;
                              final alignment = currentAlignments[districtName] ??
                                  Alignment.center;
                              return Align(
                                alignment: alignment,
                                child: _DistrictRippleLabel(
                                  districtName: districtName,
                                  statsText:
                                      '${info['count']}局 / ${info['people']}人',
                                  isSelected: isSelected,
                                  districtNameSize: districtNameSize,
                                  districtInfoSize: districtInfoSize,
                                  onTap: () => setState(
                                      () => selectedDistrict = districtName),
                                ),
                              );
                            }),
                            Positioned(
                              bottom: 12,
                              left: 12,
                              right: 12,
                              child: Row(
                                children: [
                                  const FaIcon(FontAwesomeIcons.calendarDays,
                                      color: _neonCyan, size: 12),
                                  const SizedBox(width: 5),
                                  const Text('日期：',
                                      style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10,
                                          fontWeight: _thinWeight)),
                                  ...['全部', '今天', '明天', '週末', '本月']
                                      .map((dateOption) {
                                    final bool isDateActive =
                                        selectedDateFilter == dateOption;
                                    return GestureDetector(
                                      onTap: () => setState(
                                          () => selectedDateFilter = dateOption),
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(
                                            horizontal: 2.5),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: isDateActive
                                              ? _neonCyan.withValues(alpha: 0.16)
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(5),
                                          border: isDateActive
                                              ? Border.all(
                                                  color: _neonCyan, width: 1.0)
                                              : null,
                                        ),
                                        child: Text(
                                          dateOption,
                                          style: TextStyle(
                                            color: isDateActive
                                                ? _neonCyan
                                                : Colors.white70,
                                            fontSize: 10,
                                            fontWeight: _thinWeight,
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                  const Spacer(),
                                  Text(
                                    '$selectedCity: $cityTotalCount局 / $cityTotalPeople人',
                                    style: const TextStyle(
                                        color: _neonCyan,
                                        fontSize: 9.5,
                                        fontWeight: _thinWeight),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
              _buildTeamBottomButtons(context, selectedInfo),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  void showCityPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E26),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('選擇營運城市',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: _thinWeight)),
            const SizedBox(height: 10),
            ListTile(
              leading: const FaIcon(FontAwesomeIcons.city,
                  color: _neonCyan, size: 18),
              title: const Text('香港 (Hong Kong)',
                  style: TextStyle(
                      color: Colors.white, fontWeight: _thinWeight)),
              onTap: () {
                _switchCity('香港');
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const FaIcon(FontAwesomeIcons.city,
                  color: _neonCyan, size: 18),
              title: const Text('深圳 (Shenzhen)',
                  style: TextStyle(
                      color: Colors.white, fontWeight: _thinWeight)),
              onTap: () {
                _switchCity('深圳');
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FuturisticTechButton extends StatefulWidget {
  final double height;
  final bool isPrimary;
  final int flowSeconds;
  final Future<void> Function()? onBeforeConfirm;
  final VoidCallback onConfirmed;
  final Widget child;

  const _FuturisticTechButton({
    required this.height,
    required this.isPrimary,
    required this.flowSeconds,
    this.onBeforeConfirm,
    required this.onConfirmed,
    required this.child,
  });

  @override
  State<_FuturisticTechButton> createState() => _FuturisticTechButtonState();
}

class _FuturisticTechButtonState extends State<_FuturisticTechButton>
    with TickerProviderStateMixin {
  late final AnimationController _lampController;
  late final Animation<double> _lampPulse;
  late final AnimationController _flowController;
  bool _isTriggering = false;

  @override
  void initState() {
    super.initState();
    _lampController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _lampPulse = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.85), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 0.08), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.08, end: 0.95), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.95, end: 0.0), weight: 25),
    ]).animate(CurvedAnimation(parent: _lampController, curve: Curves.easeOut));
    _flowController = AnimationController(
      vsync: this,
      duration: Duration(seconds: widget.flowSeconds),
    )..repeat();
  }

  @override
  void dispose() {
    _lampController.dispose();
    _flowController.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (_isTriggering) return;
    _isTriggering = true;
    try {
      await Future.wait([
        _lampController.forward(from: 0.0),
        if (widget.onBeforeConfirm != null) widget.onBeforeConfirm!(),
      ]);
    } finally {
      _isTriggering = false;
    }
    if (!mounted) return;
    widget.onConfirmed();
  }

  @override
  Widget build(BuildContext context) {
    final Color borderBase = widget.isPrimary
        ? const Color(0xFF00E5FF).withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.24);
    final List<Color> bgColors = widget.isPrimary
        ? const [Color(0xFF102A38), Color(0xFF0B1924)]
        : const [Color(0xFF1D1E26), Color(0xFF14151B)];

    return GestureDetector(
      onTap: _handleTap,
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AnimatedBuilder(
            animation: Listenable.merge([_lampController, _flowController]),
            builder: (context, _) {
              final double lamp = _lampPulse.value.clamp(0.0, 1.0);
              final double flowT = _flowController.value;
              final bool showFlow = flowT < 0.22;
              final double sweepX = -1.4 + (flowT / 0.22) * 2.8;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: bgColors,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: lamp > 0.05
                            ? Color.lerp(
                                borderBase, const Color(0xFF80F6FF), lamp)!
                            : borderBase,
                        width: lamp > 0.05 ? 1.6 : 1.0,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    top: 8,
                    bottom: 8,
                    child: Container(
                      width: 2,
                      decoration: BoxDecoration(
                        color: widget.isPrimary
                            ? const Color(0xFF00E5FF).withValues(alpha: 0.65)
                            : Colors.white38,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  if (showFlow)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment(sweepX - 0.35, -0.2),
                            end: Alignment(sweepX + 0.35, 0.2),
                            colors: [
                              Colors.transparent,
                              const Color(0xFF80F6FF).withValues(alpha: 0.14),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (lamp > 0.01)
                    IgnorePointer(
                      child: Container(
                        color: const Color(0xFF80F6FF)
                            .withValues(alpha: (lamp * 0.28).clamp(0.0, 0.32)),
                      ),
                    ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: widget.child,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CategoryGlowCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final String stats;
  final String imagePath;
  final bool isSelected;
  final bool hasRightMargin;
  final VoidCallback onTap;

  const _CategoryGlowCard({
    required this.title,
    required this.subtitle,
    required this.stats,
    required this.imagePath,
    required this.isSelected,
    required this.hasRightMargin,
    required this.onTap,
  });

  @override
  State<_CategoryGlowCard> createState() => _CategoryGlowCardState();
}

class _CategoryGlowCardState extends State<_CategoryGlowCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _flickerController;
  late Animation _flickerOpacity;

  @override
  void initState() {
    super.initState();
    _flickerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _flickerOpacity = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.72), weight: 15),
      TweenSequenceItem(tween: Tween(begin: 0.72, end: 0.05), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 0.05, end: 0.85), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 0.08), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 0.08, end: 0.65), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 0.65, end: 0.0), weight: 25),
    ]).animate(CurvedAnimation(parent: _flickerController, curve: Curves.linear));
  }

  @override
  void didUpdateWidget(covariant _CategoryGlowCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isSelected && widget.isSelected) {
      _flickerController.forward(from: 0.0);
    } else if (!widget.isSelected) {
      _flickerController.stop();
      _flickerController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _flickerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _flickerOpacity,
        builder: (context, child) {
          final double flashAlpha =
              widget.isSelected ? (_flickerOpacity.value as double) : 0.0;
          final bool isFlashing = flashAlpha > 0.05;
          return Container(
            margin: EdgeInsets.only(right: widget.hasRightMargin ? 8 : 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isFlashing
                    ? Colors.white.withValues(alpha: 0.95)
                    : Colors.white
                        .withValues(alpha: widget.isSelected ? 0.28 : 0.1),
                width: isFlashing ? 1.8 : 1,
              ),
              boxShadow: widget.isSelected
                  ? [
                      if (flashAlpha > 0.01)
                        BoxShadow(
                          color: Colors.white.withValues(
                              alpha: (flashAlpha * 0.75).clamp(0.0, 0.85)),
                          blurRadius: 18,
                          spreadRadius: 2,
                        ),
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.14),
                        blurRadius: 14,
                        spreadRadius: 1,
                      ),
                    ]
                  : [],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    widget.imagePath,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (c, e, s) =>
                        Container(color: Colors.grey.shade900),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: widget.isSelected
                          ? Colors.black.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.55),
                    ),
                  ),
                  if (flashAlpha > 0.0)
                    IgnorePointer(
                      child: Container(
                        color: Colors.white
                            .withValues(alpha: flashAlpha.clamp(0.0, 0.85)),
                      ),
                    ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            widget.subtitle,
                            style: TextStyle(
                              color: widget.isSelected
                                  ? Colors.white70
                                  : Colors.white60,
                              fontSize: 7.5,
                              fontWeight: _TeamScreenState._thinWeight,
                              letterSpacing: 0.8,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: _TeamScreenState._thinWeight,
                              letterSpacing: 0.8,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.isSelected ? '已選定 · 即時同步' : widget.stats,
                            style: const TextStyle(
                              color: _TeamScreenState._goldColor,
                              fontSize: 8.5,
                              fontWeight: _TeamScreenState._thinWeight,
                              letterSpacing: 0.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SubCategoryFlickerIcon extends StatefulWidget {
  final String title;
  final String iconPath;
  final bool isSelected;
  final VoidCallback onTap;

  const _SubCategoryFlickerIcon({
    required this.title,
    required this.iconPath,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_SubCategoryFlickerIcon> createState() =>
      _SubCategoryFlickerIconState();
}

class _SubCategoryFlickerIconState extends State<_SubCategoryFlickerIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _borderFlickerController;
  late Animation _borderFlash;

  @override
  void initState() {
    super.initState();
    _borderFlickerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _borderFlash = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 15),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.1), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 0.1, end: 1.0), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.1), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 0.1, end: 0.85), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 0.0), weight: 25),
    ]).animate(
        CurvedAnimation(parent: _borderFlickerController, curve: Curves.linear));
  }

  @override
  void didUpdateWidget(covariant _SubCategoryFlickerIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isSelected && widget.isSelected) {
      _borderFlickerController.forward(from: 0.0);
    } else if (!widget.isSelected) {
      _borderFlickerController.stop();
      _borderFlickerController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _borderFlickerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _borderFlash,
        builder: (context, child) {
          final double flash =
              widget.isSelected ? (_borderFlash.value as double) : 0.0;
          final bool showWhiteFrame = flash > 0.04;
          return Container(
            margin: const EdgeInsets.only(right: 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: showWhiteFrame
                        ? Border.all(
                            color: _TeamScreenState._neonCyan
                                .withValues(alpha: flash.clamp(0.0, 1.0)),
                            width: 1.6,
                          )
                        : null,
                    boxShadow: showWhiteFrame
                        ? [
                            BoxShadow(
                              color: _TeamScreenState._neonCyan.withValues(
                                  alpha: (flash * 0.50).clamp(0.0, 0.65)),
                              blurRadius: 10,
                              spreadRadius: 1,
                            ),
                          ]
                        : [],
                  ),
                  child: Image.asset(
                    widget.iconPath,
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (c, e, s) => const Icon(Icons.star,
                        color: _TeamScreenState._neonCyan, size: 30),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.title,
                  style: TextStyle(
                    color: widget.isSelected ? Colors.white : Colors.white70,
                    fontSize: 10,
                    fontWeight: _TeamScreenState._thinWeight,
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  height: 2,
                  width: widget.isSelected ? 22 : 0,
                  decoration: BoxDecoration(
                    color: _TeamScreenState._neonCyan,
                    borderRadius: BorderRadius.circular(1),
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

class _DistrictRippleLabel extends StatefulWidget {
  final String districtName;
  final String statsText;
  final bool isSelected;
  final double districtNameSize;
  final double districtInfoSize;
  final VoidCallback onTap;

  const _DistrictRippleLabel({
    required this.districtName,
    required this.statsText,
    required this.isSelected,
    required this.districtNameSize,
    required this.districtInfoSize,
    required this.onTap,
  });

  @override
  State<_DistrictRippleLabel> createState() => _DistrictRippleLabelState();
}

class _DistrictRippleLabelState extends State<_DistrictRippleLabel>
    with SingleTickerProviderStateMixin {
  late AnimationController _rippleController;
  late Animation _centerFlash;
  late Animation _ringProgress;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _centerFlash = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.35, end: 0.88), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 0.88, end: 0.45), weight: 24),
      TweenSequenceItem(tween: Tween(begin: 0.45, end: 0.35), weight: 58),
    ]).animate(
        CurvedAnimation(parent: _rippleController, curve: Curves.easeInOut));
    _ringProgress = Tween(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _rippleController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOutCubic),
      ),
    );
    if (widget.isSelected) {
      _rippleController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _DistrictRippleLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected) {
      if (!_rippleController.isAnimating) {
        _rippleController.repeat();
      }
    } else {
      _rippleController.stop();
      _rippleController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _rippleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.translucent,
      child: AnimatedBuilder(
        animation: _rippleController,
        builder: (context, child) {
          final bool active = widget.isSelected;
          final double flash = active ? (_centerFlash.value as double) : 0.0;
          final double progress = active ? (_ringProgress.value as double) : 0.0;
          final bool showRing = active && progress > 0.01 && progress < 0.99;
          final double ringOpacity = ((1.0 - progress) * 0.85).clamp(0.0, 0.9);
          final double ringSize = 78.0 + progress * 102.0;
          return SizedBox(
            width: 64,
            height: 36,
            child: OverflowBox(
              maxWidth: 220,
              maxHeight: 160,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (active)
                    Positioned(
                      top: -32,
                      child: IgnorePointer(
                        child: Container(
                          width: 174,
                          height: 90,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                Colors.white
                                    .withValues(alpha: flash.clamp(0.0, 0.95)),
                                Colors.white.withValues(
                                    alpha: (flash * 0.65).clamp(0.0, 0.75)),
                                Colors.white.withValues(
                                    alpha: (flash * 0.25).clamp(0.0, 0.35)),
                                Colors.white.withValues(alpha: 0.0),
                              ],
                              stops: const [0.0, 0.42, 0.72, 1.0],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(
                                    alpha: (flash * 0.45).clamp(0.0, 0.55)),
                                blurRadius: 24,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (showRing)
                    Positioned(
                      top: 13 - (ringSize * 0.325),
                      child: IgnorePointer(
                        child: Container(
                          width: ringSize,
                          height: ringSize * 0.65,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(
                                alpha: (ringOpacity * 0.28).clamp(0.0, 0.35)),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: ringOpacity),
                              width: 2.6,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(
                                    alpha: (ringOpacity * 0.45).clamp(0.0, 0.5)),
                                blurRadius: 14,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.districtName,
                        style: TextStyle(
                          color: active ? Colors.white : Colors.white70,
                          fontSize: widget.districtNameSize,
                          fontWeight: _TeamScreenState._thinWeight,
                          shadows: const [
                            Shadow(
                                color: Colors.black,
                                blurRadius: 5,
                                offset: Offset(0, 1)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        widget.statsText,
                        style: TextStyle(
                          color: active
                              ? _TeamScreenState._neonCyan
                              : _TeamScreenState._neonCyan
                                  .withValues(alpha: 0.75),
                          fontSize: widget.districtInfoSize,
                          fontWeight: _TeamScreenState._thinWeight,
                          shadows: const [
                            Shadow(
                                color: Colors.black,
                                blurRadius: 5,
                                offset: Offset(0, 1)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}