import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'create_group_detail_screen.dart';

// -----------------------------------------------------------------------------
// 發起新組局 - 第一步：選擇主題、細項、日期與地區 (create_group_screen.dart)
// 城市與各小區加入開燈白光閃爍效果 + 選中黑底白字無框 + 預約限制 5~60 天
// -----------------------------------------------------------------------------
class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});
  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const FontWeight _thinWeight = FontWeight.w300;
  int selectedCategoryIndex = 0;
  int selectedSubCategoryIndex = 0;
  String selectedCity = '深圳';
  String selectedDistrict = '福田';
  late String selectedDateText;

  String _formatDateSlash(DateTime d) {
    final String mm = d.month.toString().padLeft(2, '0');
    final String dd = d.day.toString().padLeft(2, '0');
    return '${d.year}/$mm/$dd';
  }

  @override
  void initState() {
    super.initState();
    final defaultDate = DateTime.now().add(const Duration(days: 5));
    selectedDateText = _formatDateSlash(defaultDate);
  }

  final mainCategories = const [
    {
      'id': 'cat_food_travel',
      'title': '美食旅行',
      'subtitle': 'TASTE & TRAVEL',
      'image': 'assets/images/food_travel.jpg',
    },
    {
      'id': 'cat_sport_training',
      'title': '運動修練',
      'subtitle': 'SPORT & TRAINING',
      'image': 'assets/images/sport_training.jpg',
    },
    {
      'id': 'cat_relax_fun',
      'title': '休閒娛樂',
      'subtitle': 'GOOD EVENTS',
      'image': 'assets/images/relax_fun.jpg',
    },
    {
      'id': 'cat_parties_festival',
      'title': '派對節慶',
      'subtitle': 'XMAS FESTIVAL',
      'image': 'assets/images/parties_festival.jpg',
    },
  ];

  final subCategoryLists = const [
    [
      {'id': 'food_bbq_grill', 'title': '燒烤派對', 'icon': 'assets/images/food/bbq_grill.png'},
      {'id': 'food_burger_pizza', 'title': '漢堡披薩', 'icon': 'assets/images/food/burger_and_pizza.png'},
      {'id': 'food_dim_sum', 'title': '精緻點心', 'icon': 'assets/images/food/chinese_dim_sum.png'},
      {'id': 'food_western', 'title': '浪漫西餐', 'icon': 'assets/images/food/fine_western_food.png'},
      {'id': 'food_japanese', 'title': '日式料理', 'icon': 'assets/images/food/japanese_cuisine.png'},
      {'id': 'food_seafood', 'title': '海鮮品味', 'icon': 'assets/images/food/seafood_tasting.png'},
      {'id': 'food_sichuan', 'title': '川味川菜', 'icon': 'assets/images/food/sichuan_cuisine.png'},
      {'id': 'food_hotpot', 'title': '特色火鍋', 'icon': 'assets/images/food/special_hotpot.png'},
      {'id': 'food_skewers', 'title': '特色串燒', 'icon': 'assets/images/food/special_skewers.png'},
      {'id': 'food_tea_coffee', 'title': '茶飲咖啡', 'icon': 'assets/images/food/tea_and_coffee.png'},
      {'id': 'travel_beach', 'title': '海島漫遊', 'icon': 'assets/images/travel/beach_daydream.png'},
      {'id': 'travel_hiking', 'title': '遠足登山', 'icon': 'assets/images/travel/hiking_climbing.png'},
      {'id': 'travel_other', 'title': '其他活動', 'icon': 'assets/images/travel/other_activities.png'},
      {'id': 'travel_shooting', 'title': '戶外拍攝', 'icon': 'assets/images/travel/outdoor_shooting.png'},
      {'id': 'travel_road_trip', 'title': '公路自駕', 'icon': 'assets/images/travel/road_trip.png'},
      {'id': 'travel_rural_food', 'title': '鄉村美食', 'icon': 'assets/images/travel/rural_food_tour.png'},
      {'id': 'travel_camping', 'title': '觀星露營', 'icon': 'assets/images/travel/stargazing_camping.png'},
      {'id': 'travel_sunrise', 'title': '追逐日出', 'icon': 'assets/images/travel/sunrise_chasing.png'},
      {'id': 'travel_temple', 'title': '寺廟祈福', 'icon': 'assets/images/travel/temple_blessing.png'},
      {'id': 'travel_weekend', 'title': '週末快閃', 'icon': 'assets/images/travel/weekend_flash.png'},
    ],
    [
      {'id': 'sport_badminton', 'title': '羽毛球賽', 'icon': 'assets/images/sport/badminton_game.png'},
      {'id': 'sport_basketball', 'title': '籃球對決', 'icon': 'assets/images/sport/basketball_match.png'},
      {'id': 'sport_cycling', 'title': '單車騎行', 'icon': 'assets/images/sport/cycling_sport.png'},
      {'id': 'sport_football', 'title': '草地足球', 'icon': 'assets/images/sport/football_game.png'},
      {'id': 'sport_other', 'title': '綜合運動', 'icon': 'assets/images/sport/other_sports.png'},
      {'id': 'sport_climbing', 'title': '極限攀岩', 'icon': 'assets/images/sport/rock_climbing.png'},
      {'id': 'sport_running', 'title': '晨跑打卡', 'icon': 'assets/images/sport/running_checkin.png'},
      {'id': 'sport_dancing', 'title': '廣場舞', 'icon': 'assets/images/sport/square_dancing.png'},
      {'id': 'sport_swimming', 'title': '游泳派對', 'icon': 'assets/images/sport/swimming_party.png'},
      {'id': 'sport_tennis', 'title': '網球拉力', 'icon': 'assets/images/sport/tennis_rally.png'},
      {'id': 'training_sculpting', 'title': '體態雕塑', 'icon': 'assets/images/training/body_sculpting.png'},
      {'id': 'training_boxing', 'title': '拳擊訓練', 'icon': 'assets/images/training/boxing_training.png'},
      {'id': 'training_breathwork', 'title': '呼吸冥想', 'icon': 'assets/images/training/breathwork_session.png'},
      {'id': 'training_core', 'title': '核心訓練', 'icon': 'assets/images/training/core_training.png'},
      {'id': 'training_fitness', 'title': '室內健身', 'icon': 'assets/images/training/indoor_fitness.png'},
      {'id': 'training_meditation', 'title': '靜心冥想', 'icon': 'assets/images/training/mindfulness_meditation.png'},
      {'id': 'training_yoga', 'title': '晨間瑜伽', 'icon': 'assets/images/training/morning_yoga.png'},
      {'id': 'training_other', 'title': '綜合訓練', 'icon': 'assets/images/training/other_training.png'},
      {'id': 'training_stretching', 'title': '拉伸放鬆', 'icon': 'assets/images/training/stretching_relax.png'},
      {'id': 'training_taichi', 'title': '太極修練', 'icon': 'assets/images/training/tai_chi_practice.png'},
    ],
    [
      {'id': 'leisure_baking', 'title': '烘焙體驗', 'icon': 'assets/images/leisure/baking_experience.png'},
      {'id': 'leisure_board_games', 'title': '桌遊派對', 'icon': 'assets/images/leisure/board_games.png'},
      {'id': 'leisure_escape_room', 'title': '密室逃脫', 'icon': 'assets/images/leisure/escape_room.png'},
      {'id': 'leisure_fishing', 'title': '休閒釣魚', 'icon': 'assets/images/leisure/fishing_leisure.png'},
      {'id': 'leisure_haunted_house', 'title': '驚悚密室', 'icon': 'assets/images/leisure/haunted_house.png'},
      {'id': 'leisure_mahjong', 'title': '麻將棋牌', 'icon': 'assets/images/leisure/mahjong_game.png'},
      {'id': 'leisure_pottery', 'title': '陶藝手作', 'icon': 'assets/images/leisure/pottery_craft.png'},
      {'id': 'leisure_script_murder', 'title': '劇本殺局', 'icon': 'assets/images/leisure/script_murder.png'},
      {'id': 'leisure_video_games', 'title': '電競遊戲', 'icon': 'assets/images/leisure/video_games.png'},
      {'id': 'leisure_werewolf', 'title': '狼人殺局', 'icon': 'assets/images/leisure/werewolf_game.png'},
      {'id': 'ent_amusement_park', 'title': '遊樂園', 'icon': 'assets/images/entertainment/amusement_park.png'},
      {'id': 'ent_bowling', 'title': '保齡球局', 'icon': 'assets/images/entertainment/bowling_game.png'},
      {'id': 'ent_darts', 'title': '飛鏢對決', 'icon': 'assets/images/entertainment/darts_game.png'},
      {'id': 'ent_exhibition', 'title': '參觀展覽', 'icon': 'assets/images/entertainment/exhibition_visit.png'},
      {'id': 'ent_family_kids', 'title': '親子同樂', 'icon': 'assets/images/entertainment/family_kids.png'},
      {'id': 'ent_manga', 'title': '動漫閱讀', 'icon': 'assets/images/entertainment/manga_reading.png'},
      {'id': 'ent_movie', 'title': '電影欣賞', 'icon': 'assets/images/entertainment/movie_screening.png'},
      {'id': 'ent_other', 'title': '其他娛樂', 'icon': 'assets/images/entertainment/other_entertainment.png'},
      {'id': 'ent_pet', 'title': '萌寵互動', 'icon': 'assets/images/entertainment/pet_interaction.png'},
      {'id': 'ent_vr', 'title': 'VR體驗', 'icon': 'assets/images/entertainment/vr_experience.png'},
    ],
    [
      {'id': 'party_band_show', 'title': '樂隊現場', 'icon': 'assets/images/party/band_show.png'},
      {'id': 'party_birthday', 'title': '生日慶典', 'icon': 'assets/images/party/birthday_party.png'},
      {'id': 'party_chill_bar', 'title': '微醺酒吧', 'icon': 'assets/images/party/chill_bar.png'},
      {'id': 'party_cocktail', 'title': '雞尾酒夜', 'icon': 'assets/images/party/cocktail_night.png'},
      {'id': 'party_costume', 'title': '化妝舞會', 'icon': 'assets/images/party/costume_party.png'},
      {'id': 'party_dj', 'title': 'DJ電音秀', 'icon': 'assets/images/party/dj_party.png'},
      {'id': 'party_ktv', 'title': 'KTV歡唱', 'icon': 'assets/images/party/ktv_singing.png'},
      {'id': 'party_live_music', 'title': '現場音樂', 'icon': 'assets/images/party/live_music.png'},
      {'id': 'party_madness', 'title': '假面派對', 'icon': 'assets/images/party/party_madness.png'},
      {'id': 'party_pool', 'title': '泳池派對', 'icon': 'assets/images/party/pool_party.png'},
      {'id': 'fest_barbecue', 'title': '戶外燒烤', 'icon': 'assets/images/festival/barbecue_party.png'},
      {'id': 'fest_board_game', 'title': '桌遊派對', 'icon': 'assets/images/festival/board_game_party.png'},
      {'id': 'fest_campfire', 'title': '營火晚會', 'icon': 'assets/images/festival/campfire_party.png'},
      {'id': 'fest_christmas', 'title': '聖誕狂歡', 'icon': 'assets/images/festival/christmas_party.png'},
      {'id': 'fest_halloween', 'title': '萬聖派對', 'icon': 'assets/images/festival/halloween_party.png'},
      {'id': 'fest_new_year', 'title': '跨年倒數', 'icon': 'assets/images/festival/new_year_count_down.png'},
      {'id': 'fest_other', 'title': '特色派對', 'icon': 'assets/images/festival/other_parties.png'},
      {'id': 'fest_rooftop', 'title': '天台派對', 'icon': 'assets/images/festival/rooftop_party.png'},
      {'id': 'fest_singles', 'title': '單身派對', 'icon': 'assets/images/festival/singles_party.png'},
      {'id': 'fest_wine', 'title': '品酒雅集', 'icon': 'assets/images/festival/wine_tasting.png'},
    ],
  ];

  final shenzhenDistricts = const [
    '福田', '南山', '羅湖', '寶安', '龍華',
    '龍崗', '光明', '鹽田', '坪山', '大鵬',
  ];
  final hongkongDistricts = const ['香港島', '九龍', '新界'];

  void _navigateToNextStep(Map currentCat, Map selectedSubItem) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreateGroupDetailScreen(
          selectedDate: selectedDateText,
          selectedCity: selectedCity,
          selectedDistrict: selectedDistrict,
          categoryTitle: currentCat['title'].toString(),
          subCategoryTitle: selectedSubItem['title'].toString(),
          subCategoryIcon: selectedSubItem['icon'].toString(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentSubCategories = subCategoryLists[selectedCategoryIndex];
    final selectedSubItem = currentSubCategories[selectedSubCategoryIndex];
    final currentCat = mainCategories[selectedCategoryIndex];
    final currentDistricts =
        selectedCity == '深圳' ? shenzhenDistricts : hongkongDistricts;

    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Scaffold(
        backgroundColor: const Color(0xFF121214),
        appBar: AppBar(
          backgroundColor: const Color(0xFF121214),
          elevation: 0,
          leading: IconButton(
            icon: const FaIcon(
              FontAwesomeIcons.arrowLeft,
              color: Colors.white,
              size: 16,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            '發起新組局 (1/3)',
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: _thinWeight,
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '1. 選擇活動主題',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  GestureDetector(
                    onTap: () async {
                      final DateTime now = DateTime.now();
                      final DateTime minDate = now.add(const Duration(days: 5));
                      final DateTime maxDate = now.add(const Duration(days: 60));
                      DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: minDate,
                        firstDate: minDate,
                        lastDate: maxDate,
                        builder: (context, child) {
                          return Theme(
                            data: ThemeData.dark().copyWith(
                              colorScheme: const ColorScheme.dark(
                                primary: Color(0xFFFF4B2B),
                                onPrimary: Colors.white,
                                surface: Color(0xFF1E1E26),
                                onSurface: Colors.white,
                              ),
                            ),
                            child: child!,
                          );
                        },
                      );
                      if (picked != null && mounted) {
                        setState(() {
                          selectedDateText = _formatDateSlash(picked);
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E26),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: const Color(0xFFFF4B2B).withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const FaIcon(
                            FontAwesomeIcons.calendarDays,
                            color: Color(0xFFFFD200),
                            size: 12,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            selectedDateText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: _thinWeight,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            '(最少5日後，最多60日內)',
                            style: TextStyle(
                              color: Colors.grey,
                              fontSize: 9.5,
                              fontWeight: _thinWeight,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 115,
                child: Row(
                  children: List.generate(mainCategories.length, (index) {
                    final cat = mainCategories[index];
                    final bool isSelected = selectedCategoryIndex == index;
                    return Expanded(
                      child: _CategoryGlowCard(
                        title: cat['title'].toString(),
                        subtitle: cat['subtitle'].toString(),
                        imagePath: cat['image'].toString(),
                        isSelected: isSelected,
                        hasRightMargin: index != mainCategories.length - 1,
                        onTap: () {
                          setState(() {
                            selectedCategoryIndex = index;
                            selectedSubCategoryIndex = 0;
                          });
                        },
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '2. 選擇活動細項',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  Text(
                    '已選: ${selectedSubItem['title']}',
                    style: const TextStyle(
                      color: Color(0xFFFFD200),
                      fontSize: 12,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: currentSubCategories.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.88,
                ),
                itemBuilder: (context, index) {
                  final subItem = currentSubCategories[index];
                  final bool isSubSelected = selectedSubCategoryIndex == index;
                  return _SubCategoryGridFlickerIcon(
                    key: ValueKey(subItem['id'].toString()),
                    title: subItem['title'].toString(),
                    iconPath: subItem['icon'].toString(),
                    isSelected: isSubSelected,
                    onTap: () =>
                        setState(() => selectedSubCategoryIndex = index),
                  );
                },
              ),
              const SizedBox(height: 24),
              const Text(
                '3. 選擇活動地區',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: _thinWeight,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: ['深圳', '香港'].map((city) {
                  final bool isCitySelected = selectedCity == city;
                  return Expanded(
                    child: _LampFlashSelectorButton(
                      label:
                          city == '深圳' ? '深圳 (Shenzhen)' : '香港 (Hong Kong)',
                      isSelected: isCitySelected,
                      height: 40,
                      fontSize: 13.5,
                      hasRightMargin: city == '深圳',
                      onTap: () {
                        setState(() {
                          selectedCity = city;
                          selectedDistrict = city == '深圳' ? '福田' : '香港島';
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: currentDistricts.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 2.4,
                ),
                itemBuilder: (context, index) {
                  final district = currentDistricts[index];
                  final bool isDistrictSelected = selectedDistrict == district;
                  return _LampFlashSelectorButton(
                    label: district,
                    isSelected: isDistrictSelected,
                    fontSize: 13,
                    onTap: () => setState(() => selectedDistrict = district),
                  );
                },
              ),
              const SizedBox(height: 36),
              _NextStepTechButton(
                height: 52,
                flowSeconds: 5,
                onConfirmed: () =>
                    _navigateToNextStep(currentCat, selectedSubItem),
                child: const Text(
                  '下一步',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: _thinWeight,
                    color: Colors.white,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}

class _NextStepTechButton extends StatefulWidget {
  final double height;
  final int flowSeconds;
  final VoidCallback onConfirmed;
  final Widget child;
  const _NextStepTechButton({
    required this.height,
    required this.flowSeconds,
    required this.onConfirmed,
    required this.child,
  });
  @override
  State<_NextStepTechButton> createState() => _NextStepTechButtonState();
}

class _NextStepTechButtonState extends State<_NextStepTechButton>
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
      await _lampController.forward(from: 0.0);
    } finally {
      _isTriggering = false;
    }
    if (!mounted) return;
    widget.onConfirmed();
  }

  @override
  Widget build(BuildContext context) {
    const Color borderBase = Color(0xFF00E5FF);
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
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF102A38), Color(0xFF0B1924)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: lamp > 0.05
                            ? Color.lerp(
                                borderBase.withValues(alpha: 0.72),
                                const Color(0xFF80F6FF),
                                lamp,
                              )!
                            : borderBase.withValues(alpha: 0.72),
                        width: lamp > 0.05 ? 1.6 : 1.0,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 9,
                    bottom: 9,
                    child: Container(
                      width: 2,
                      decoration: BoxDecoration(
                        color: _CreateGroupScreenState._neonCyan
                            .withValues(alpha: 0.65),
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
                            colors: const [
                              Colors.transparent,
                              Color(0x2480F6FF),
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
                  Center(child: widget.child),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LampFlashSelectorButton extends StatefulWidget {
  final String label;
  final bool isSelected;
  final double fontSize;
  final double? height;
  final bool hasRightMargin;
  final VoidCallback onTap;
  const _LampFlashSelectorButton({
    required this.label,
    required this.isSelected,
    required this.fontSize,
    this.height,
    this.hasRightMargin = false,
    required this.onTap,
  });
  @override
  State<_LampFlashSelectorButton> createState() =>
      _LampFlashSelectorButtonState();
}

class _LampFlashSelectorButtonState extends State<_LampFlashSelectorButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _lampController;
  late Animation<double> _lampFlash;

  @override
  void initState() {
    super.initState();
    _lampController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _lampFlash = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.85), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 0.1), weight: 14),
      TweenSequenceItem(tween: Tween(begin: 0.1, end: 0.95), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0.95, end: 0.0), weight: 48),
    ]).animate(CurvedAnimation(parent: _lampController, curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(covariant _LampFlashSelectorButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isSelected && widget.isSelected) {
      _lampController.forward(from: 0.0);
    } else if (!widget.isSelected) {
      _lampController.stop();
      _lampController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _lampController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        widget.onTap();
        _lampController.forward(from: 0.0);
      },
      child: AnimatedBuilder(
        animation: _lampFlash,
        builder: (context, child) {
          final double flash = widget.isSelected ? _lampFlash.value : 0.0;
          return Container(
            height: widget.height,
            margin: EdgeInsets.only(right: widget.hasRightMargin ? 10 : 0),
            padding: widget.height == null
                ? const EdgeInsets.symmetric(vertical: 8)
                : null,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.isSelected ? Colors.black : const Color(0xFF1E1E26),
              borderRadius: BorderRadius.circular(10),
              boxShadow: flash > 0.02
                  ? [
                      BoxShadow(
                        color: Colors.white
                            .withValues(alpha: (flash * 0.65).clamp(0.0, 0.8)),
                        blurRadius: 14,
                        spreadRadius: 1,
                      ),
                    ]
                  : [],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                alignment: Alignment.center,
                fit: StackFit.expand,
                children: [
                  if (flash > 0.01)
                    IgnorePointer(
                      child: Container(
                        color: Colors.white
                            .withValues(alpha: (flash * 0.72).clamp(0.0, 0.8)),
                      ),
                    ),
                  Center(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color:
                            widget.isSelected ? Colors.white : Colors.white54,
                        fontSize: widget.fontSize,
                        fontWeight: _CreateGroupScreenState._thinWeight,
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

class _CategoryGlowCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final String imagePath;
  final bool isSelected;
  final bool hasRightMargin;
  final VoidCallback onTap;
  const _CategoryGlowCard({
    required this.title,
    required this.subtitle,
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
  late Animation<double> _flickerOpacity;

  @override
  void initState() {
    super.initState();
    _flickerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _flickerOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.72), weight: 15),
      TweenSequenceItem(tween: Tween(begin: 0.72, end: 0.05), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 0.05, end: 0.85), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 0.08), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 0.08, end: 0.65), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 0.65, end: 0.0), weight: 25),
    ]).animate(
      CurvedAnimation(parent: _flickerController, curve: Curves.linear),
    );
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
              widget.isSelected ? _flickerOpacity.value : 0.0;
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
                            alpha: (flashAlpha * 0.75).clamp(0.0, 0.85),
                          ),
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
                              fontWeight: _CreateGroupScreenState._thinWeight,
                              letterSpacing: 1.5,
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
                              fontSize: 17,
                              fontWeight: _CreateGroupScreenState._thinWeight,
                              letterSpacing: 1.2,
                            ),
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

class _SubCategoryGridFlickerIcon extends StatefulWidget {
  final String title;
  final String iconPath;
  final bool isSelected;
  final VoidCallback onTap;
  const _SubCategoryGridFlickerIcon({
    super.key,
    required this.title,
    required this.iconPath,
    required this.isSelected,
    required this.onTap,
  });
  @override
  State<_SubCategoryGridFlickerIcon> createState() =>
      _SubCategoryGridFlickerIconState();
}

class _SubCategoryGridFlickerIconState extends State<_SubCategoryGridFlickerIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _borderFlickerController;
  late Animation<double> _borderFlash;

  @override
  void initState() {
    super.initState();
    _borderFlickerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _borderFlash = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 15),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.1), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 0.1, end: 1.0), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.1), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 0.1, end: 0.85), weight: 18),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 0.0), weight: 25),
    ]).animate(
      CurvedAnimation(parent: _borderFlickerController, curve: Curves.linear),
    );
  }

  @override
  void didUpdateWidget(covariant _SubCategoryGridFlickerIcon oldWidget) {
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
          final double flash = widget.isSelected ? _borderFlash.value : 0.0;
          final bool showWhiteFrame = flash > 0.04;
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: showWhiteFrame
                        ? Border.all(
                            color: Colors.white
                                .withValues(alpha: flash.clamp(0.0, 1.0)),
                            width: 1.8,
                          )
                        : null,
                    boxShadow: showWhiteFrame
                        ? [
                            BoxShadow(
                              color: Colors.white.withValues(
                                alpha: (flash * 0.55).clamp(0.0, 0.7),
                              ),
                              blurRadius: 10,
                              spreadRadius: 1,
                            ),
                          ]
                        : [],
                  ),
                  child: Image.asset(
                    widget.iconPath,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (c, e, s) => const Icon(
                      Icons.star,
                      color: Color(0xFFFF4B2B),
                      size: 28,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                widget.title,
                style: TextStyle(
                  color: widget.isSelected ? Colors.white : Colors.white70,
                  fontSize: 14.5,
                  fontWeight: _CreateGroupScreenState._thinWeight,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                height: 2,
                width: widget.isSelected ? 22 : 0,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}