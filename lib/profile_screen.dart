import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'app_shared_state.dart';
import 'auth_screen.dart';
import 'blacklist_screen.dart';
import 'edit_avatar_screen.dart';
import 'extra_quiz_screen.dart';
import 'features/chahua_avatar/chahua_avatar.dart';
import 'mbti_quiz_screen.dart';
import 'privacy_settings_screen.dart';
import 'profile_activity_interests_tabs_section.dart';
import 'wallet_screen.dart';

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});
  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class ProfileScreen extends MyProfileScreen {
  const ProfileScreen({super.key});
}

class _MyProfileScreenState extends State<MyProfileScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const Color _neonBlue = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const int _maxBannerLineChars = 13;
  static const String _boyStyleVideoAsset = 'assets/images/style_boy.mp4';
  static const String _girlStyleVideoAsset = 'assets/images/style_girl.mp4';

  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  String get _currentUserId => _shared.resolveActiveUserIdentity().trim();
  bool get _isLoggedIn => _shared.isAuthenticated && _currentUserId.isNotEmpty;
  String _lastLoadedUserId = '';
  bool _isDisposed = false;

  late TabController _tabController;
  late final AnimationController _bannerEnterController;
  late final AnimationController _bannerShimmerController;
  late final AnimationController _bannerExitController;
  Timer? _bannerHoldTimer;
  String _bannerMessage = '';
  Color _bannerAccentColor = _neonBlue;
  bool _bannerVisible = false;
  bool _bannerExiting = false;

  bool _isRefreshingGroups = false;
  bool _isRefreshingRelations = false;
  bool _isRefreshingTabsData = false;
  bool _isActivatingMonthlyCard = false;
  bool _isDeletingAccount = false;
  bool _isSavingFashionCover = false;
  DateTime? _lastMonthlyCardSyncTime;

  String _nickname = '遊客';
  String _gender = '男';
  String _city = '香港';
  String _avatarUrl = '';
  String _dynamicAvatarUrl = '';
  String _activeAvatarType = 'static';
  double _dynamicAvatarScale = 1.0;
  double _dynamicAvatarDx = 0.0;
  double _dynamicAvatarDy = 0.0;
  String _fashionCoverAsset = 'assets/images/dress_shop.jpg';
  String _enneagramBadge = '';
  String _iqBadge = '';
  List _profilePhotos = ['', '', '', ''];
  String _userBio = '登入後編輯個性簽名與個人資料';
  String _birthDateText = '--/--';
  String _zodiacText = '--';
  String _chineseZodiacText = '--';
  int _followingCount = 0;
  int _friendsCount = 0;
  int _followersCount = 0;
  int _myHostedGroupTotal = 0;
  int _myJoinedGroupTotal = 0;

  List _recentEventsList = [];
  List _ownPostsList = [];
  List _activityVideosList = [];
  List _bookmarkedVideosList = [];
  List _likedPostsList = [];
  String _recentEventTitle = '';
  String _recentEventTime = '';
  String _recentEventVenue = '';
  String _recentEventHostImage = '';
  final String _recentEventPromoTitle = '現場短片與活動介紹';
  final String _recentEventSubIcon = 'assets/images/party/chill_bar.png';

  late AnimationController _mbtiFlowController;
  VideoPlayerController? _styleVideoController;
  String _activeStyleAsset = '';

  static const int _maxInterestTags = 8;
  static const Map _tagIconMap = {
    '燒烤派對': 'assets/images/food/bbq_grill.png',
    '漢堡披薩': 'assets/images/food/burger_and_pizza.png',
    '精緻點心': 'assets/images/food/chinese_dim_sum.png',
    '浪漫西餐': 'assets/images/food/fine_western_food.png',
    '日式料理': 'assets/images/food/japanese_cuisine.png',
    '海鮮品味': 'assets/images/food/seafood_tasting.png',
    '川味川菜': 'assets/images/food/sichuan_cuisine.png',
    '特色火鍋': 'assets/images/food/special_hotpot.png',
    '特色串燒': 'assets/images/food/special_skewers.png',
    '茶飲咖啡': 'assets/images/food/tea_and_coffee.png',
    '海島漫遊': 'assets/images/travel/beach_daydream.png',
    '遠足登山': 'assets/images/travel/hiking_climbing.png',
    '其他活動': 'assets/images/travel/other_activities.png',
    '戶外拍攝': 'assets/images/travel/outdoor_shooting.png',
    '公路自駕': 'assets/images/travel/road_trip.png',
    '鄉村美食': 'assets/images/travel/rural_food_tour.png',
    '觀星露營': 'assets/images/travel/stargazing_camping.png',
    '追逐日出': 'assets/images/travel/sunrise_chasing.png',
    '寺廟祈福': 'assets/images/travel/temple_blessing.png',
    '週末快閃': 'assets/images/travel/weekend_flash.png',
    '羽毛球賽': 'assets/images/sport/badminton_game.png',
    '籃球對決': 'assets/images/sport/basketball_match.png',
    '單車騎行': 'assets/images/sport/cycling_sport.png',
    '草地足球': 'assets/images/sport/football_game.png',
    '綜合運動': 'assets/images/sport/other_sports.png',
    '極限攀岩': 'assets/images/sport/rock_climbing.png',
    '晨跑打卡': 'assets/images/sport/running_checkin.png',
    '廣場舞': 'assets/images/sport/square_dancing.png',
    '游泳派對': 'assets/images/sport/swimming_party.png',
    '網球拉力': 'assets/images/sport/tennis_rally.png',
    '體態雕塑': 'assets/images/training/body_sculpting.png',
    '拳擊訓練': 'assets/images/training/boxing_training.png',
    '呼吸冥想': 'assets/images/training/breathwork_session.png',
    '核心訓練': 'assets/images/training/core_training.png',
    '室內健身': 'assets/images/training/indoor_fitness.png',
    '靜心冥想': 'assets/images/training/mindfulness_meditation.png',
    '晨間瑜伽': 'assets/images/training/morning_yoga.png',
    '綜合訓練': 'assets/images/training/other_training.png',
    '拉伸放鬆': 'assets/images/training/stretching_relax.png',
    '太極修練': 'assets/images/training/tai_chi_practice.png',
    '烘焙體驗': 'assets/images/leisure/baking_experience.png',
    '桌遊派對': 'assets/images/leisure/board_games.png',
    '密室逃脫': 'assets/images/leisure/escape_room.png',
    '休閒釣魚': 'assets/images/leisure/fishing_leisure.png',
    '驚悚密室': 'assets/images/leisure/haunted_house.png',
    '麻將棋牌': 'assets/images/leisure/mahjong_game.png',
    '陶藝手作': 'assets/images/leisure/pottery_craft.png',
    '劇本殺局': 'assets/images/leisure/script_murder.png',
    '電競遊戲': 'assets/images/leisure/video_games.png',
    '狼人殺局': 'assets/images/leisure/werewolf_game.png',
    '遊樂園': 'assets/images/entertainment/amusement_park.png',
    '保齡球局': 'assets/images/entertainment/bowling_game.png',
    '飛鏢對決': 'assets/images/entertainment/darts_game.png',
    '參觀展覽': 'assets/images/entertainment/exhibition_visit.png',
    '親子同樂': 'assets/images/entertainment/family_kids.png',
    '動漫閱讀': 'assets/images/entertainment/manga_reading.png',
    '電影欣賞': 'assets/images/entertainment/movie_screening.png',
    '其他娛樂': 'assets/images/entertainment/other_entertainment.png',
    '萌寵互動': 'assets/images/entertainment/pet_interaction.png',
    'VR體驗': 'assets/images/entertainment/vr_experience.png',
    '樂隊現場': 'assets/images/party/band_show.png',
    '生日慶典': 'assets/images/party/birthday_party.png',
    '微醺酒吧': 'assets/images/party/chill_bar.png',
    '雞尾酒夜': 'assets/images/party/cocktail_night.png',
    '化妝舞會': 'assets/images/party/costume_party.png',
    'DJ電音秀': 'assets/images/party/dj_party.png',
    'KTV歡唱': 'assets/images/party/ktv_singing.png',
    '現場音樂': 'assets/images/party/live_music.png',
    '假面派對': 'assets/images/party/party_madness.png',
    '泳池派對': 'assets/images/party/pool_party.png',
    '戶外燒烤': 'assets/images/festival/barbecue_party.png',
    '營火晚會': 'assets/images/festival/campfire_party.png',
    '聖誕狂歡': 'assets/images/festival/christmas_party.png',
    '萬聖派對': 'assets/images/festival/halloween_party.png',
    '跨年倒數': 'assets/images/festival/new_year_count_down.png',
    '特色派對': 'assets/images/festival/other_parties.png',
    '天台派對': 'assets/images/festival/rooftop_party.png',
    '單身派對': 'assets/images/festival/singles_party.png',
    '品酒雅集': 'assets/images/festival/wine_tasting.png',
  };

  final List _groupedInterestCategories = [
    {
      'category': '美食旅行',
      'subGroups': [
        {
          'label': '美食',
          'tags': [
            '燒烤派對',
            '漢堡披薩',
            '精緻點心',
            '浪漫西餐',
            '日式料理',
            '海鮮品味',
            '川味川菜',
            '特色火鍋',
            '特色串燒',
            '茶飲咖啡',
          ],
        },
        {
          'label': '旅行',
          'tags': [
            '海島漫遊',
            '遠足登山',
            '其他活動',
            '戶外拍攝',
            '公路自駕',
            '鄉村美食',
            '觀星露營',
            '追逐日出',
            '寺廟祈福',
            '週末快閃',
          ],
        },
      ],
    },
    {
      'category': '運動修練',
      'subGroups': [
        {
          'label': '運動',
          'tags': [
            '羽毛球賽',
            '籃球對決',
            '單車騎行',
            '草地足球',
            '綜合運動',
            '極限攀岩',
            '晨跑打卡',
            '廣場舞',
            '游泳派對',
            '網球拉力',
          ],
        },
        {
          'label': '修練',
          'tags': [
            '體態雕塑',
            '拳擊訓練',
            '呼吸冥想',
            '核心訓練',
            '室內健身',
            '靜心冥想',
            '晨間瑜伽',
            '綜合訓練',
            '拉伸放鬆',
            '太極修練',
          ],
        },
      ],
    },
    {
      'category': '休閒娛樂',
      'subGroups': [
        {
          'label': '休閒',
          'tags': [
            '烘焙體驗',
            '桌遊派對',
            '密室逃脫',
            '休閒釣魚',
            '驚悚密室',
            '麻將棋牌',
            '陶藝手作',
            '劇本殺局',
            '電競遊戲',
            '狼人殺局',
          ],
        },
        {
          'label': '娛樂',
          'tags': [
            '遊樂園',
            '保齡球局',
            '飛鏢對決',
            '參觀展覽',
            '親子同樂',
            '動漫閱讀',
            '電影欣賞',
            '其他娛樂',
            '萌寵互動',
            'VR體驗',
          ],
        },
      ],
    },
    {
      'category': '派對節慶',
      'subGroups': [
        {
          'label': '派對',
          'tags': [
            '樂隊現場',
            '生日慶典',
            '微醺酒吧',
            '雞尾酒夜',
            '化妝舞會',
            'DJ電音秀',
            'KTV歡唱',
            '現場音樂',
            '假面派對',
            '泳池派對',
          ],
        },
        {
          'label': '節慶',
          'tags': [
            '戶外燒烤',
            '桌遊派對',
            '營火晚會',
            '聖誕狂歡',
            '萬聖派對',
            '跨年倒數',
            '特色派對',
            '天台派對',
            '單身派對',
            '品酒雅集',
          ],
        },
      ],
    },
  ];

  String _desiredStyleVideoAsset() {
    return _gender.trim() == '女' ? _girlStyleVideoAsset : _boyStyleVideoAsset;
  }

  Future<void> _syncStyleVideoForGender() async {
    if (_isDisposed || !mounted) return;
    final String targetAsset = _desiredStyleVideoAsset();
    if (_activeStyleAsset == targetAsset &&
        _styleVideoController != null &&
        _styleVideoController!.value.isInitialized) {
      try {
        if (!_styleVideoController!.value.isPlaying) {
          await _styleVideoController!.play();
        }
      } catch (_) {}
      return;
    }
    _activeStyleAsset = targetAsset;
    final oldCtrl = _styleVideoController;
    _styleVideoController = null;
    if (oldCtrl != null) {
      try {
        await oldCtrl.setVolume(0);
        await oldCtrl.pause();
        await oldCtrl.dispose();
      } catch (_) {}
    }
    final nextCtrl = VideoPlayerController.asset(targetAsset);
    _styleVideoController = nextCtrl;
    try {
      await nextCtrl.initialize();
      await nextCtrl.setLooping(true);
      await nextCtrl.setVolume(0);
      if (_isDisposed || !mounted || _styleVideoController != nextCtrl) {
        try {
          await nextCtrl.dispose();
        } catch (_) {}
        return;
      }
      await nextCtrl.play();
    } catch (_) {}
  }

  AvatarConfig _resolveEffectiveAvatarConfig() {
    if (_shared.hasLoadedAvatarProfile) {
      return _shared.currentAvatarConfig;
    }
    return AvatarConfig(
      gender: _gender == '男' ? AvatarGender.male : AvatarGender.female,
      stageTheme: AvatarCatalog.stageThemeFromLegacyAsset(_fashionCoverAsset),
    );
  }

  Future<void> _openChahuaAvatarStudio() async {
    if (!await _ensureLoggedIn('請先登入或註冊以編輯 2.5D 時尚造型')) return;
    if (_isDisposed || !mounted) return;
    final AvatarConfig initialConfig = _resolveEffectiveAvatarConfig();
    final int initialPoints = _shared.fashionPoints;
    final Set<String> initialOwned = Set<String>.from(_shared.ownedAvatarSkus);

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChahuaAvatarStudioPage(
          initialConfig: initialConfig,
          initialFashionPoints: initialPoints,
          initialOwnedSkus: initialOwned,
          onSave: (result) {
            unawaited(_persistAvatarStudioResult(result));
          },
        ),
      ),
    );
    if (!_isDisposed && mounted && _shared.hasLoadedAvatarProfile) {
      setState(() {
        _fashionCoverAsset = AvatarCatalog.legacyAssetFromStageTheme(
          _shared.currentAvatarConfig.stageTheme,
        );
      });
    }
  }

  Future<void> _persistAvatarStudioResult(ChahuaAvatarSaveResult result) async {
    if (_isSavingFashionCover) return;
    if (!_isDisposed && mounted) {
      setState(() {
        _isSavingFashionCover = true;
        _fashionCoverAsset =
            AvatarCatalog.legacyAssetFromStageTheme(result.config.stageTheme);
      });
    } else {
      _isSavingFashionCover = true;
    }
    try {
      final bool syncedCloud = await _shared.saveCurrentAvatarToSupabase(
        config: result.config,
        remainingPoints: result.remainingPoints,
        ownedSkus: result.ownedSkus,
      );
      if (!_isDisposed && mounted) {
        _showProfileFlyBanner(
          syncedCloud ? '2.5D 時尚造型已同步雲端 ✨' : '造型已更新並保存 ✨',
          accentColor: _neonBlue,
        );
      }
    } catch (e) {
      debugPrint('❌ 儲存 2.5D 時尚造型失敗: $e');
      if (!_isDisposed && mounted) {
        _showProfileFlyBanner('造型同步失敗', accentColor: const Color(0xFFFF4B2B));
      }
    } finally {
      if (!_isDisposed && mounted) {
        setState(() => _isSavingFashionCover = false);
      } else {
        _isSavingFashionCover = false;
      }
    }
  }

  String _hashPassword(String raw) {
    return sha256.convert(utf8.encode(raw.trim())).toString();
  }

  void _clearGuestProfileState() {
    _nickname = '遊客';
    _gender = '男';
    _city = '香港';
    _avatarUrl = '';
    _dynamicAvatarUrl = '';
    _activeAvatarType = 'static';
    _dynamicAvatarScale = 1.0;
    _dynamicAvatarDx = 0.0;
    _dynamicAvatarDy = 0.0;
    _fashionCoverAsset = 'assets/images/dress_shop.jpg';
    _enneagramBadge = '';
    _iqBadge = '';
    _profilePhotos = ['', '', '', ''];
    _userBio = '登入後編輯個性簽名與個人資料';
    _birthDateText = '--/--';
    _zodiacText = '--';
    _chineseZodiacText = '--';
    _followingCount = 0;
    _friendsCount = 0;
    _followersCount = 0;
    _myHostedGroupTotal = 0;
    _myJoinedGroupTotal = 0;
    _recentEventsList = [];
    _ownPostsList = [];
    _activityVideosList = [];
    _bookmarkedVideosList = [];
    _likedPostsList = [];
    _recentEventTitle = '';
    _recentEventTime = '';
    _recentEventVenue = '';
    _recentEventHostImage = '';
    unawaited(_syncStyleVideoForGender());
  }

  Future<bool> _ensureLoggedIn(String message) async {
    if (_isLoggedIn) return true;
    return _shared.requireLoginForAction(
      context,
      authPage: const AuthScreen(),
      message: message,
      onAuthorized: () {
        if (!_isDisposed && mounted) {
          _resetForActiveUserIfNeeded();
          _reloadAllProfileData(force: true);
        }
      },
    );
  }

  Future<void> _syncMembershipAndPointsToSupabase() async {
    final String uid = _currentUserId;
    if (uid.isEmpty) return;
    final int safePoints = _shared.pointsBalance < 0 ? 0 : _shared.pointsBalance;
    _shared.pointsBalance = safePoints;
    try {
      await _supabase.from('profiles').update({
        'points': safePoints,
        'monthly_card_days': _shared.monthlyCardDays,
        'is_monthly_active':
            _shared.isMonthlyCardActive || _shared.monthlyCardDays > 0,
      }).eq('id', uid);
    } catch (e) {
      debugPrint('❌ [Profile] 同步 profiles 失敗: $e');
    }
  }

  Future<void> _recordProfilePurchase({
    required String itemType,
    required String itemId,
    required String itemName,
    required int pointsCost,
  }) async {
    final String uid = _currentUserId;
    if (uid.isEmpty) return;
    try {
      await _supabase.from('purchase_records').insert({
        'id': 'pr_${DateTime.now().microsecondsSinceEpoch}',
        'user_id': uid,
        'item_type': itemType,
        'item_id': itemId,
        'item_name': itemName,
        'points_cost': pointsCost,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      debugPrint('❌ [Profile] 寫入 purchase_records 失敗: $e');
    }
  }

  bool _isGroupBlockedRow(Map row) {
    final String gid = (row['id'] ?? '').toString().trim();
    final String gName =
        (row['group_name'] ?? row['name'] ?? '').toString().trim();
    if (gid.isNotEmpty && _shared.isGroupBlocked(gid)) return true;
    if (gName.isNotEmpty && _shared.isGroupBlocked(gName)) return true;
    return false;
  }

  void _pruneBlockedGroupEntriesLocally() {
    _recentEventsList.removeWhere((item) {
      if (item is! Map) return false;
      final Map raw = (item['rawGroup'] is Map) ? (item['rawGroup'] as Map) : item;
      return _isGroupBlockedRow(raw);
    });
    _activityVideosList.removeWhere((item) {
      if (item is! Map) return false;
      final Map raw = (item['rawGroup'] is Map) ? (item['rawGroup'] as Map) : item;
      return _isGroupBlockedRow(raw);
    });
    _bookmarkedVideosList.removeWhere((item) {
      if (item is! Map) return false;
      final Map raw = (item['rawGroup'] is Map) ? (item['rawGroup'] as Map) : item;
      return _isGroupBlockedRow(raw);
    });
    if (_recentEventsList.isNotEmpty) {
      final Map first = _recentEventsList.first as Map;
      _recentEventTitle = (first['title'] ?? '').toString();
      _recentEventTime = (first['time'] ?? '').toString();
      _recentEventVenue = (first['venue'] ?? '').toString();
      _recentEventHostImage = (first['hostImage'] ?? '').toString();
    } else {
      _recentEventTitle = '';
      _recentEventTime = '';
      _recentEventVenue = '';
      _recentEventHostImage = '';
    }
  }

  String _clampBannerText13(String raw) {
    final String clean = raw.trim().replaceAll('\n', ' ');
    if (clean.length <= _maxBannerLineChars) return clean;
    return clean.substring(0, _maxBannerLineChars);
  }

  Future<void> _safeBannerForward(AnimationController controller) async {
    if (_isDisposed || !mounted) return;
    try {
      await controller.forward(from: 0.0);
    } catch (_) {}
  }

  Future<void> _showProfileFlyBanner(
    String message, {
    Color accentColor = _neonYellow,
    Duration holdDuration = const Duration(seconds: 2),
  }) async {
    final String clean = _clampBannerText13(message);
    if (clean.isEmpty || _isDisposed || !mounted) return;
    _bannerHoldTimer?.cancel();
    _bannerEnterController.stop();
    _bannerShimmerController.stop();
    _bannerExitController.stop();
    setState(() {
      _bannerMessage = clean;
      _bannerAccentColor = accentColor;
      _bannerVisible = true;
      _bannerExiting = false;
    });
    _bannerExitController.value = 0.0;
    _bannerShimmerController.value = 0.0;
    await _safeBannerForward(_bannerEnterController);
    if (_isDisposed || !mounted || !_bannerVisible) return;
    _safeBannerForward(_bannerShimmerController);
    _bannerHoldTimer = Timer(holdDuration, () async {
      if (_isDisposed || !mounted || !_bannerVisible) return;
      setState(() => _bannerExiting = true);
      await _safeBannerForward(_bannerExitController);
      if (!_isDisposed && mounted) {
        setState(() {
          _bannerVisible = false;
          _bannerExiting = false;
        });
      }
    });
  }

  Widget _buildProfileTechFlyBannerLayer() {
    if (!_bannerVisible) return const SizedBox.shrink();
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _bannerEnterController,
            _bannerShimmerController,
            _bannerExitController,
          ]),
          builder: (context, _) {
            final double screenW = MediaQuery.of(context).size.width;
            final double enterP = _bannerEnterController.value;
            final double exitP = _bannerExitController.value;
            final double shimmerP = _bannerShimmerController.value;
            double plateX = 0.0;
            double textX = 0.0;
            double plateOpacity = 1.0;
            double textOpacity = 1.0;
            if (!_bannerExiting) {
              final double plateT = const Interval(
                0.0,
                0.85,
                curve: Curves.easeOutCubic,
              ).transform(enterP);
              final double textT = const Interval(
                0.20,
                1.0,
                curve: Curves.easeOutCubic,
              ).transform(enterP);
              plateX = screenW * (1.0 - plateT);
              textX = screenW * (1.0 - textT);
              plateOpacity = (enterP * 2.5).clamp(0.0, 1.0);
              textOpacity = (textT * 2.0).clamp(0.0, 1.0);
            } else {
              final double textOutT = const Interval(
                0.0,
                0.75,
                curve: Curves.easeInCubic,
              ).transform(exitP);
              final double plateOutT = const Interval(
                0.25,
                1.0,
                curve: Curves.easeInCubic,
              ).transform(exitP);
              textX = -screenW * textOutT * 1.15;
              plateX = -screenW * plateOutT * 1.15;
              textOpacity = (1.0 - textOutT * 1.25).clamp(0.0, 1.0);
              plateOpacity = (1.0 - plateOutT * 1.15).clamp(0.0, 1.0);
            }
            return Center(
              child: SizedBox(
                width: double.infinity,
                height: 96,
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _ProfileTechStreamLinesPainter(
                          progress:
                              !_bannerExiting ? enterP : (0.5 + exitP * 0.5),
                          isLeaving: _bannerExiting,
                          accentColor: _bannerAccentColor,
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(plateX, 0),
                      child: Opacity(
                        opacity: plateOpacity,
                        child: Container(
                          width: double.infinity,
                          height: 64,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Colors.transparent,
                                const Color(0xFF172C46).withValues(alpha: 0.58),
                                const Color(0xFF223E60).withValues(alpha: 0.68),
                                const Color(0xFF172C46).withValues(alpha: 0.58),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.15, 0.5, 0.85, 1.0],
                            ),
                            border: Border(
                              top: BorderSide(
                                color: _bannerAccentColor
                                    .withValues(alpha: 0.88),
                                width: 1.2,
                              ),
                              bottom: BorderSide(
                                color: _bannerAccentColor
                                    .withValues(alpha: 0.88),
                                width: 1.2,
                              ),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _bannerAccentColor
                                    .withValues(alpha: 0.25),
                                blurRadius: 18,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(textX, 0),
                      child: Opacity(
                        opacity: textOpacity,
                        child: ShaderMask(
                          shaderCallback: (bounds) {
                            final double sweep = shimmerP * 2.6 - 0.8;
                            return LinearGradient(
                              begin: Alignment(sweep - 0.5, 0),
                              end: Alignment(sweep + 0.5, 0),
                              colors: const [
                                Colors.white,
                                Colors.white,
                                Color(0xFFFFF07A),
                                Colors.white,
                                Colors.white,
                              ],
                              stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                            ).createShader(bounds);
                          },
                          blendMode: BlendMode.srcIn,
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 20),
                            child: Text(
                              _bannerMessage,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              style: TextStyle(
                                fontSize: 21.5,
                                fontWeight: FontWeight.w400,
                                letterSpacing: 1.0,
                                shadows: [
                                  Shadow(
                                    color: _bannerAccentColor
                                        .withValues(alpha: 0.85),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (_isDisposed || !mounted) return;
      setState(() {});
      if (!_tabController.indexIsChanging && _isLoggedIn) {
        _loadFourTabsDataFromSupabase(force: true);
        _loadMyGroupsFromSupabase();
      }
    });
    _bannerEnterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _bannerShimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _bannerExitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _shared.addListener(_onSharedChanged);
    _mbtiFlowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 10000),
    )..repeat();
    _resetForActiveUserIfNeeded();
    unawaited(_syncStyleVideoForGender());
    _reloadAllProfileData();
  }

  void _onSharedChanged() {
    if (_isDisposed || !mounted) return;
    final String activeUid = _currentUserId;
    if (_lastLoadedUserId != activeUid) {
      _resetForActiveUserIfNeeded();
      _reloadAllProfileData(force: true);
    } else if (!_isLoggedIn) {
      _clearGuestProfileState();
      setState(() {});
    } else {
      _pruneBlockedGroupEntriesLocally();
      _friendsCount = _shared.localFriendsList.length;
      _loadMyGroupsFromSupabase();
      setState(() {});
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isDisposed || !mounted) return;
    _resetForActiveUserIfNeeded();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed || !mounted) return;
    if (state == AppLifecycleState.resumed) {
      _resetForActiveUserIfNeeded();
      unawaited(_syncStyleVideoForGender());
      _reloadAllProfileData(force: true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      try {
        _styleVideoController?.pause();
      } catch (_) {}
    }
  }

  void _reloadAllProfileData({bool force = false}) {
    if (!_isLoggedIn) {
      _clearGuestProfileState();
      if (!_isDisposed && mounted) setState(() {});
      return;
    }
    _loadProfileFromSupabase();
    _loadRelationsFromSupabase();
    _loadMyGroupsFromSupabase();
    _loadFourTabsDataFromSupabase(force: force);
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _shared.removeListener(_onSharedChanged);
    _bannerHoldTimer?.cancel();
    _bannerEnterController.dispose();
    _bannerShimmerController.dispose();
    _bannerExitController.dispose();
    _tabController.dispose();
    _mbtiFlowController.dispose();
    final styleCtrl = _styleVideoController;
    _styleVideoController = null;
    if (styleCtrl != null) {
      try {
        styleCtrl.setVolume(0);
        styleCtrl.pause();
        styleCtrl.dispose();
      } catch (_) {}
    }
    super.dispose();
  }

  Color _currentTabNeonColor() {
    final int idx = _tabController.index;
    return (idx == 1 || idx == 2) ? _neonYellow : _neonBlue;
  }

  void _resetForActiveUserIfNeeded() {
    final String activeUid = _currentUserId;
    if (_lastLoadedUserId != activeUid) {
      _lastLoadedUserId = activeUid;
      _shared.updateUserMbti('');
      if (activeUid.isEmpty) {
        _clearGuestProfileState();
      } else {
        _dynamicAvatarScale = 1.0;
        _dynamicAvatarDx = 0.0;
        _dynamicAvatarDy = 0.0;
        _enneagramBadge = '';
        _iqBadge = '';
        _nickname = _shared.currentUserName.isNotEmpty
            ? _shared.currentUserName
            : '用戶';
        unawaited(_loadExtraQuizBadges());
      }
    }
  }

  bool _isSameUserIdentity(String rawId) {
    if (!_isLoggedIn) return false;
    final String target = rawId.trim();
    if (target.isEmpty || _currentUserId.isEmpty) return false;
    return target == _currentUserId || target == _shared.currentUserId;
  }

  String _extractPostStillImage(Map postRow) {
    final List keys = [
      'still_image_url',
      'thumbnail_url',
      'cover_url',
      'image_url',
      'media_url',
      'video_url',
    ];
    for (var k in keys) {
      final String val = (postRow[k] ?? '').toString().trim();
      if (val.isNotEmpty) return val;
    }
    return '';
  }

  String _extractPostTitle(Map postRow) {
    final List keys = ['title', 'content', 'caption', 'text', 'description'];
    for (var k in keys) {
      final String val = (postRow[k] ?? '').toString().trim();
      if (val.isNotEmpty) return val;
    }
    return '個人動態';
  }

  Future<void> _loadFourTabsDataFromSupabase({bool force = false}) async {
    if (!_isLoggedIn) return;
    final String activeUid = _currentUserId;
    if (activeUid.isEmpty || _isDisposed) return;
    if (_isRefreshingTabsData && !force) return;
    _isRefreshingTabsData = true;
    try {
      final List nextOwnPosts = [];
      final List nextLikedPosts = [];
      final List nextBookmarkedVideos = [];
      List allPosts = [];
      try {
        final pRes = await _supabase
            .from('posts')
            .select()
            .order('created_at', ascending: false);
        allPosts = pRes as List;
      } catch (e) {
        debugPrint('ℹ️ [ProfileScreen] 讀取 posts 略過: $e');
      }
      final Map postById = {};
      for (var p in allPosts) {
        if (p is! Map) continue;
        final String pid = (p['id'] ?? '').toString().trim();
        if (pid.isNotEmpty) postById[pid] = p;
        final String ownerId =
            (p['user_id'] ?? p['creator_id'] ?? p['author_id'] ?? '')
                .toString()
                .trim();
        if (_isSameUserIdentity(ownerId)) {
          final String imgUrl = _extractPostStillImage(p);
          nextOwnPosts.add({
            'id': pid,
            'title': _extractPostTitle(p),
            'stillImageUrl': imgUrl,
            'coverUrl': imgUrl,
            'videoUrl': (p['video_url'] ?? '').toString(),
            'rawPost': p,
          });
        }
      }
      try {
        final likeRes = await _supabase.from('post_likes').select();
        final Set likedPostIds = {};
        for (var l in (likeRes as List)) {
          if (l is! Map) continue;
          final String uid =
              (l['user_id'] ?? l['liker_id'] ?? l['userId'] ?? '')
                  .toString()
                  .trim();
          if (_isSameUserIdentity(uid)) {
            final String pid =
                (l['post_id'] ?? l['postId'] ?? '').toString().trim();
            if (pid.isNotEmpty) likedPostIds.add(pid);
          }
        }
        for (var pid in likedPostIds) {
          final Map? pRow = postById[pid] as Map?;
          if (pRow != null) {
            final String imgUrl = _extractPostStillImage(pRow);
            nextLikedPosts.add({
              'id': pid,
              'title': _extractPostTitle(pRow),
              'stillImageUrl': imgUrl,
              'coverUrl': imgUrl,
              'videoUrl': (pRow['video_url'] ?? '').toString(),
              'rawPost': pRow,
            });
          }
        }
      } catch (e) {
        debugPrint('ℹ️ [ProfileScreen] 讀取 post_likes 略過: $e');
      }
      try {
        final bmRes = await _supabase.from('group_bookmarks').select();
        final Set bookmarkedGroupIds = {};
        for (var b in (bmRes as List)) {
          if (b is! Map) continue;
          final String uid =
              (b['user_id'] ?? b['bookmarker_id'] ?? b['userId'] ?? '')
                  .toString()
                  .trim();
          if (_isSameUserIdentity(uid)) {
            final String gid =
                (b['group_id'] ?? b['video_id'] ?? b['groupId'] ?? '')
                    .toString()
                    .trim();
            if (gid.isNotEmpty) bookmarkedGroupIds.add(gid);
          }
        }
        if (bookmarkedGroupIds.isNotEmpty) {
          final gRes = await _supabase.from('groups').select();
          final Map groupById = {};
          for (var g in (gRes as List)) {
            if (g is Map) {
              final String gid = (g['id'] ?? '').toString().trim();
              if (gid.isNotEmpty) groupById[gid] = g;
            }
          }
          for (var gid in bookmarkedGroupIds) {
            final Map? gRow = groupById[gid] as Map?;
            if (gRow != null && !_isGroupBlockedRow(gRow)) {
              final String coverUrl =
                  (gRow['cover_url'] ?? '').toString().trim();
              nextBookmarkedVideos.add({
                'id': gid,
                'title': (gRow['group_name'] ?? '收藏活動短片').toString(),
                'stillImageUrl': coverUrl,
                'coverUrl': coverUrl,
                'videoUrl': (gRow['video_url'] ?? '').toString(),
                'rawGroup': gRow,
              });
            }
          }
        }
      } catch (e) {
        debugPrint('ℹ️ [ProfileScreen] 讀取 group_bookmarks 略過: $e');
      }
      if (!_isDisposed && mounted) {
        setState(() {
          _ownPostsList = nextOwnPosts;
          _likedPostsList = nextLikedPosts;
          _bookmarkedVideosList = nextBookmarkedVideos;
        });
      }
    } catch (e) {
      debugPrint('❌ [ProfileScreen] 讀取四大 Tab 資料失敗: $e');
    } finally {
      _isRefreshingTabsData = false;
    }
  }

  bool _isFriendRowExpiredForProfile(Map row, String peerUid) {
    final DateTime? cachedExp = _shared.friendExpiresAtByUid[peerUid];
    if (cachedExp != null) {
      return DateTime.now().isAfter(cachedExp);
    }
    final rawBase = row['updated_at'] ?? row['created_at'];
    if (rawBase != null && rawBase.toString().trim().isNotEmpty) {
      final parsed = DateTime.tryParse(rawBase.toString().trim())?.toLocal();
      if (parsed != null) {
        return DateTime.now().isAfter(parsed.add(const Duration(days: 30)));
      }
    }
    return false;
  }

  Future<void> _loadRelationsFromSupabase() async {
    if (!_isLoggedIn) return;
    final String activeUid = _currentUserId;
    if (activeUid.isEmpty || _isDisposed || _isRefreshingRelations) return;
    _isRefreshingRelations = true;
    try {
      final res = await _supabase
          .from('friend_relations')
          .select()
          .or('from_user_id.eq.$activeUid,to_user_id.eq.$activeUid');
      if (_isDisposed || !mounted) return;
      final List rows = res as List;
      final Set followingIds = {};
      final Set followerIds = {};
      final Set friendIds = {};
      for (var item in rows) {
        if (item is! Map) continue;
        final String fromUid = (item['from_user_id'] ?? '').toString().trim();
        final String toUid = (item['to_user_id'] ?? '').toString().trim();
        final String rType = (item['relation_type'] ?? '').toString().trim();
        final String st = (item['status'] ?? '').toString().trim();
        if (fromUid == activeUid && toUid.isNotEmpty && toUid != activeUid) {
          if (rType == 'follow') {
            followingIds.add(toUid);
          }
          if ((st == 'accepted' || rType == 'friend') &&
              !_isFriendRowExpiredForProfile(item, toUid)) {
            friendIds.add(toUid);
          }
        } else if (toUid == activeUid &&
            fromUid.isNotEmpty &&
            fromUid != activeUid) {
          if (rType == 'follow') {
            followerIds.add(fromUid);
          }
          if ((st == 'accepted' || rType == 'friend') &&
              !_isFriendRowExpiredForProfile(item, fromUid)) {
            friendIds.add(fromUid);
          }
        }
      }
      for (var f in _shared.localFriendsList) {
        if (f is Map) {
          final String id = (f['id'] ?? '').toString().trim();
          if (id.isNotEmpty) friendIds.add(id);
        }
      }
      if (!_isDisposed && mounted) {
        setState(() {
          _followingCount = followingIds.length;
          _followersCount = followerIds.length;
          _friendsCount = friendIds.length;
        });
      }
    } catch (e) {
      debugPrint('ℹ️ [ProfileScreen] 讀取社交關係數字失敗: $e');
    } finally {
      _isRefreshingRelations = false;
    }
  }

  String _formatShortBirthday(String rawBirth) {
    final String clean = rawBirth.trim();
    if (clean.isEmpty) return '--/--';
    final parts = clean.replaceAll('/', '-').split('-');
    if (parts.length >= 3) {
      final String mm = parts[1].padLeft(2, '0');
      final String dd = parts[2].padLeft(2, '0');
      return '$mm/$dd';
    }
    if (parts.length == 2) {
      final String mm = parts[0].padLeft(2, '0');
      final String dd = parts[1].padLeft(2, '0');
      return '$mm/$dd';
    }
    return clean;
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

  bool _isGroupStillActive(Map row) {
    final String statusVal = (row['status'] ?? '').toString().trim();
    if (row['is_dismissed'] == true || statusVal == 'dismissed') {
      return false;
    }
    final String dateStr = (row['event_date'] ?? '').toString().trim();
    final String timeStr = (row['start_time'] ?? '').toString().trim();
    final dt = _parseEventDateTime(dateStr, timeStr);
    if (dt != null) {
      final expireTime = dt.add(const Duration(hours: 6));
      return DateTime.now().isBefore(expireTime);
    }
    final String rawCreated = (row['created_at'] ?? '').toString().trim();
    if (rawCreated.isNotEmpty) {
      final createdDt = DateTime.tryParse(rawCreated)?.toLocal();
      if (createdDt != null) {
        final expireTime = createdDt.add(const Duration(hours: 24));
        return DateTime.now().isBefore(expireTime);
      }
    }
    return false;
  }

  bool _isMyGroupCreator(String creator) {
    return _isSameUserIdentity(creator);
  }

  bool _isUserInGroupMembers(Map row) {
    if (!_isLoggedIn) return false;
    final rawMembers = row['group_members'];
    if (rawMembers is List) {
      for (var m in rawMembers) {
        if (m is Map) {
          final String uid =
              (m['userId'] ?? m['user_id'] ?? '').toString().trim();
          final String name = (m['name'] ?? '').toString().trim();
          if ((uid.isNotEmpty && _isSameUserIdentity(uid)) ||
              (name.isNotEmpty &&
                  (name == _shared.currentUserName.trim() ||
                      name == _nickname.trim()))) {
            return true;
          }
        }
      }
    }
    final String gid = (row['id'] ?? '').toString().trim();
    if (gid.isNotEmpty) {
      final cache = _shared.getOrCreateGroupJoinState(gid);
      final List cachedMembers = (cache['members'] as List?) ?? const [];
      for (var m in cachedMembers) {
        if (m is Map) {
          final String uid =
              (m['userId'] ?? m['user_id'] ?? '').toString().trim();
          final String name = (m['name'] ?? '').toString().trim();
          if ((uid.isNotEmpty && _isSameUserIdentity(uid)) ||
              (name.isNotEmpty &&
                  (name == _shared.currentUserName.trim() ||
                      name == _nickname.trim()))) {
            return true;
          }
        }
      }
    }
    return false;
  }

  Future<void> _loadProfileFromSupabase() async {
    _resetForActiveUserIfNeeded();
    if (!_isLoggedIn || _currentUserId.isEmpty || _isDisposed) return;
    if (_isActivatingMonthlyCard) return;
    final bool recentlySyncedCard = _lastMonthlyCardSyncTime != null &&
        DateTime.now().difference(_lastMonthlyCardSyncTime!).inSeconds < 10;
    try {
      final data = await _supabase
          .from('profiles')
          .select()
          .eq('id', _currentUserId)
          .maybeSingle();
      if (data != null && !_isDisposed && mounted) {
        final String rawBirth = (data['birth_date'] ?? '').toString();
        final String rawZodiac = (data['zodiac'] ?? '').toString().trim();
        final String rawAnimal =
            (data['chinese_zodiac'] ?? '').toString().trim();
        final List loadedPhotos = ['', '', '', ''];
        final rawPhotos = data['profile_photos'];
        if (rawPhotos is List) {
          for (int i = 0; i < 4; i++) {
            loadedPhotos[i] =
                i < rawPhotos.length ? (rawPhotos[i] ?? '').toString() : '';
          }
        }
        final String dbMbti =
            (data['mbti'] ?? '').toString().trim().toUpperCase();
        _shared.updateUserMbti(dbMbti);
        if (data['interest_tags'] is List) {
          _shared.updateUserInterestTags(data['interest_tags'] as List);
        }
        final String nextGender = (data['gender'] as String?) ?? _gender;
        final String dbCover = (data['fashion_cover'] ?? '').toString().trim();
        if (data['avatar_config'] != null || !_shared.hasLoadedAvatarProfile) {
          _shared.hydrateCurrentAvatarFromProfileRow(data);
        }
        unawaited(_loadExtraQuizBadges());
        setState(() {
          _nickname = (data['nickname'] as String?)?.trim().isNotEmpty == true
              ? data['nickname'] as String
              : (_shared.currentUserName.isNotEmpty
                  ? _shared.currentUserName
                  : '用戶');
          _gender = nextGender;
          _city = (data['city'] as String?) ?? _city;
          _avatarUrl = (data['avatar_url'] as String?) ?? '';
          _dynamicAvatarUrl = (data['dynamic_avatar_url'] as String?) ?? '';
          _activeAvatarType =
              (data['active_avatar_type'] as String?) ?? 'static';
          _dynamicAvatarScale =
              _parseDynamicDouble(data['dynamic_avatar_scale'], 1.0);
          _dynamicAvatarDx =
              _parseDynamicDouble(data['dynamic_avatar_dx'], 0.0);
          _dynamicAvatarDy =
              _parseDynamicDouble(data['dynamic_avatar_dy'], 0.0);
          if (dbCover.isNotEmpty) {
            _fashionCoverAsset = dbCover;
          }
          _profilePhotos = loadedPhotos;
          _birthDateText = _formatShortBirthday(rawBirth);
          if (rawZodiac.isNotEmpty) {
            _zodiacText = rawZodiac;
          }
          if (rawAnimal.isNotEmpty) {
            _chineseZodiacText = rawAnimal;
          }
          final dbBio = (data['bio'] as String?) ?? '';
          if (dbBio.trim().isNotEmpty) {
            _userBio = dbBio;
          }
          if (!recentlySyncedCard && data['monthly_card_days'] != null) {
            final int cloudDays = (data['monthly_card_days'] as int?) ?? 0;
            if (cloudDays >= _shared.monthlyCardDays) {
              _shared.monthlyCardDays = cloudDays;
              _shared.isMonthlyCardActive = cloudDays > 0;
            }
          }
        });
        unawaited(_syncStyleVideoForGender());
      }
    } catch (e) {
      debugPrint('❌ 讀取個人資料失敗: $e');
    }
  }

  double _parseDynamicDouble(dynamic raw, double fallback) {
    if (raw == null) return fallback;
    final double? parsed =
        raw is num ? raw.toDouble() : double.tryParse(raw.toString().trim());
    if (parsed == null || !parsed.isFinite) return fallback;
    return parsed;
  }

  String _resolveProfileDisplayImageUrl() {
    if (!_isLoggedIn) return '';
    if (_shared.isMonthlyCardActive &&
        _activeAvatarType == 'dynamic' &&
        _dynamicAvatarUrl.isNotEmpty) {
      final lower = _dynamicAvatarUrl.toLowerCase();
      if (lower.contains('.jpg') ||
          lower.contains('.jpeg') ||
          lower.contains('.png') ||
          lower.contains('.apng') ||
          lower.contains('.webp') ||
          lower.contains('.gif')) {
        return _dynamicAvatarUrl;
      }
    }
    return _avatarUrl;
  }

  Widget _buildProfileCircleAvatar({
    required String displayAvatarUrl,
    required bool isDynamic,
    double diameter = 60,
  }) {
    const Widget fallbackIcon = Center(
      child: Icon(
        Icons.person,
        size: 40,
        color: Colors.white38,
      ),
    );
    final String cleanUrl = displayAvatarUrl.trim();
    if (cleanUrl.isEmpty) {
      return SizedBox(
        width: diameter,
        height: diameter,
        child: const ClipOval(
          child: ColoredBox(
            color: Color(0xFF2C2C38),
            child: fallbackIcon,
          ),
        ),
      );
    }

    Widget imageWidget = kIsWeb
        ? Image.network(
            cleanUrl,
            fit: BoxFit.cover,
            width: diameter,
            height: diameter,
            errorBuilder: (context, error, stackTrace) => fallbackIcon,
          )
        : CachedNetworkImage(
            imageUrl: cleanUrl,
            fit: BoxFit.cover,
            width: diameter,
            height: diameter,
            memCacheWidth: isDynamic ? null : 240,
            fadeInDuration: Duration.zero,
            fadeOutDuration: Duration.zero,
            placeholder: (context, url) => fallbackIcon,
            errorWidget: (context, url, error) => fallbackIcon,
          );

    if (isDynamic) {
      final double s = _dynamicAvatarScale.clamp(0.8, 3.0);
      final bool isLegacyPx =
          _dynamicAvatarDx.abs() > 1.5 || _dynamicAvatarDy.abs() > 1.5;
      final double tx = isLegacyPx
          ? (_dynamicAvatarDx / 220.0) * diameter
          : _dynamicAvatarDx.clamp(-0.6, 0.6) * diameter;
      final double ty = isLegacyPx
          ? (_dynamicAvatarDy / 220.0) * diameter
          : _dynamicAvatarDy.clamp(-0.6, 0.6) * diameter;
      imageWidget = Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..translateByDouble(tx, ty, 0.0, 1.0)
          ..scaleByDouble(s, s, 1.0, 1.0),
        child: imageWidget,
      );
    }

    return SizedBox(
      width: diameter,
      height: diameter,
      child: ClipOval(
        child: ColoredBox(
          color: const Color(0xFF2C2C38),
          child: imageWidget,
        ),
      ),
    );
  }

  Future<void> _loadMyGroupsFromSupabase() async {
    if (!_isLoggedIn) return;
    if (_isRefreshingGroups || _isDisposed) return;
    _isRefreshingGroups = true;
    try {
      final res = await _supabase
          .from('groups')
          .select()
          .order('created_at', ascending: false);
      if (_isDisposed || !mounted) return;
      final List allRows = res as List;
      final List formattedActiveEvents = [];
      final List videoItems = [];
      int activeHostedCount = 0;
      int activeJoinedCount = 0;
      for (var item in allRows) {
        final Map row = item as Map;
        if (_isGroupBlockedRow(row)) continue;
        final String creator = (row['creator_id'] ?? '').toString();
        final bool isCreator = _isMyGroupCreator(creator);
        final bool isMember = _isUserInGroupMembers(row);
        final bool isActive = _isGroupStillActive(row);
        final String gName = (row['group_name'] ?? '未命名活動').toString();
        final String date = (row['event_date'] ?? '').toString();
        final String time = (row['start_time'] ?? '').toString();
        final String venue = (row['venue_name'] ?? '').toString();
        final String district = (row['district'] ?? '').toString();
        final String coverUrl = (row['cover_url'] ?? '').toString().trim();
        final String videoUrl = (row['video_url'] ?? '').toString().trim();
        final String combinedTime = '$date $time'.trim();
        final String combinedVenue =
            (venue.isNotEmpty && district.isNotEmpty)
                ? '$venue · $district'
                : (venue.isNotEmpty ? venue : district);
        if (isCreator || isMember) {
          videoItems.add({
            'title': gName,
            'stillImageUrl': coverUrl,
            'coverUrl': coverUrl,
            'videoUrl': videoUrl,
            'cover_url': coverUrl,
            'video_url': videoUrl,
            'rawGroup': row,
          });
        }
        if (isCreator && isActive) {
          activeHostedCount++;
          formattedActiveEvents.add({
            'title': gName,
            'roleLabel': '群主',
            'time': combinedTime,
            'venue': combinedVenue,
            'hostImage': coverUrl,
            'coverUrl': coverUrl,
            'videoUrl': videoUrl,
            'promoTitle':
                videoUrl.isNotEmpty ? '已上傳介紹短片' : _recentEventPromoTitle,
            'subIcon': _recentEventSubIcon,
            'rawGroup': row,
          });
        } else if (isMember && isActive) {
          activeJoinedCount++;
          formattedActiveEvents.add({
            'title': gName,
            'roleLabel': '群友',
            'time': combinedTime,
            'venue': combinedVenue,
            'hostImage': coverUrl,
            'coverUrl': coverUrl,
            'videoUrl': videoUrl,
            'promoTitle':
                videoUrl.isNotEmpty ? '已上傳介紹短片' : _recentEventPromoTitle,
            'subIcon': _recentEventSubIcon,
            'rawGroup': row,
          });
        }
      }
      if (!_isDisposed && mounted) {
        setState(() {
          _myHostedGroupTotal = activeHostedCount;
          _myJoinedGroupTotal = activeJoinedCount;
          _recentEventsList = formattedActiveEvents;
          _activityVideosList = videoItems;
          if (formattedActiveEvents.isNotEmpty) {
            final Map first = formattedActiveEvents.first as Map;
            _recentEventTitle = (first['title'] ?? '').toString();
            _recentEventTime = (first['time'] ?? '').toString();
            _recentEventVenue = (first['venue'] ?? '').toString();
            _recentEventHostImage = (first['hostImage'] ?? '').toString();
          } else {
            _recentEventTitle = '';
            _recentEventTime = '';
            _recentEventVenue = '';
            _recentEventHostImage = '';
          }
        });
      }
    } catch (e) {
      debugPrint('❌ 讀取進行中組局與參與紀錄失敗: $e');
    } finally {
      _isRefreshingGroups = false;
    }
  }

  Future<void> _updateBioInSupabase(String newBio) async {
    if (!_isLoggedIn) return;
    try {
      await _supabase
          .from('profiles')
          .update({'bio': newBio}).eq('id', _currentUserId);
      if (!_isDisposed && mounted) {
        _showProfileFlyBanner('個性簽名已同步', accentColor: _neonBlue);
      }
    } catch (e) {
      debugPrint('❌ 更新個性簽名失敗: $e');
    }
  }

  Future<void> _activateMonthlyCardFromProfile({int costPoints = 38}) async {
    if (!await _ensureLoggedIn('請先登入或註冊以使用 PULSE月卡')) return;
    if (_isActivatingMonthlyCard || _isDisposed) return;
    if (_shared.pointsBalance < costPoints) {
      _showProfileFlyBanner(
        '點數不足請先充值',
        accentColor: const Color(0xFFFF4B2B),
      );
      return;
    }
    _isActivatingMonthlyCard = true;
    try {
      _shared.pointsBalance -= costPoints;
      _shared.monthlyCardDays += 30;
      _shared.isMonthlyCardActive = _shared.monthlyCardDays > 0;
      await _syncMembershipAndPointsToSupabase();
      await _recordProfilePurchase(
        itemType: 'monthly_card',
        itemId: 'monthly_card_30d',
        itemName: 'PULSE 月卡 (+30天)',
        pointsCost: costPoints,
      );
      _lastMonthlyCardSyncTime = DateTime.now();
      if (!_isDisposed && mounted) {
        setState(() {});
        _showProfileFlyBanner(
          '已啟用PULSE月卡+30天',
          accentColor: _neonYellow,
        );
      }
    } finally {
      _isActivatingMonthlyCard = false;
    }
  }

  void _openWalletAndRefresh() async {
    if (!await _ensureLoggedIn('請先登入或註冊以進入錢包')) return;
    if (_isDisposed || !mounted) return;
    _shared.pushAndRefresh(
      context,
      const WalletScreen(),
      onReturned: () {
        if (!_isDisposed && mounted) {
          _lastMonthlyCardSyncTime = DateTime.now();
          setState(() {});
          _loadRelationsFromSupabase();
          _loadMyGroupsFromSupabase();
        }
      },
    );
  }

  void _onTapPhotoSlot(int slotIndex) async {
    if (!await _ensureLoggedIn('請先登入或註冊以管理主頁相片')) return;
    if (_isDisposed || !mounted) return;
    final bool isUnlocked = slotIndex < 2 || _shared.isMonthlyCardActive;
    if (!isUnlocked) {
      _showProfileFlyBanner(
        'PULSE月卡解鎖3、4格',
        accentColor: const Color(0xFFFF4B2B),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const EditAvatarScreen()),
    ).then((_) {
      if (!_isDisposed && mounted) {
        _loadProfileFromSupabase();
      }
    });
  }

  void _openMbtiQuizPage() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const MbtiQuizScreen()),
    ).then((result) {
      if (!_isDisposed &&
          mounted &&
          result != null &&
          result is String &&
          result.isNotEmpty) {
        _shared.updateUserMbti(result);
        setState(() {});
      }
    });
  }

  void _onTapMbtiCard() async {
    if (!await _ensureLoggedIn('請先登入或註冊以進行 MBTI 測驗')) return;
    if (_isDisposed || !mounted) return;
    final String currentMbti = _shared.userMbti.trim();
    final bool alreadyTested = currentMbti.isNotEmpty;
    const int quizPointsCost = 20;
    showDialog(
      context: context,
      builder: (dialogContext) {
        final int currentPoints = _shared.pointsBalance;
        return Dialog(
          backgroundColor: const Color(0xFF0A1422),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _neonBlue, width: 1.5),
          ),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0D1B2E), Color(0xFF080E18)],
              ),
              boxShadow: [
                BoxShadow(
                  color: _neonBlue.withValues(alpha: 0.22),
                  blurRadius: 16,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.psychology_alt_rounded,
                        color: _neonBlue, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        alreadyTested
                            ? '已獲得 MBTI 圖標 ($currentMbti) · 是否重新測試？'
                            : '消耗 $quizPointsCost 點數進行 MBTI 測試嗎？',
                        style: const TextStyle(
                          color: _neonBlue,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  alreadyTested
                      ? '您已完成本次 MBTI 測驗並獲得性格圖標。若要重新測試，請確認消耗 $quizPointsCost 點數（目前餘額：$currentPoints 點）：'
                      : '完成測試將獲得 MBTI 性格圖標。\n請確認消耗 $quizPointsCost 點數開始測試（目前餘額：$currentPoints 點）：',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12.5,
                    height: 1.5,
                    fontWeight: _thinWeight,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('取消',
                          style: TextStyle(
                              color: Colors.white54, fontWeight: _thinWeight)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0A2E42),
                        foregroundColor: _neonBlue,
                        side: const BorderSide(color: _neonBlue),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                      ),
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        if (_shared.pointsBalance < quizPointsCost) {
                          _showProfileFlyBanner(
                            '點數不足20點',
                            accentColor: const Color(0xFFFF4B2B),
                          );
                          return;
                        }
                        setState(() {
                          _shared.pointsBalance -= quizPointsCost;
                        });
                        await _syncMembershipAndPointsToSupabase();
                        await _recordProfilePurchase(
                          itemType: 'mbti_quiz',
                          itemId: 'mbti_test',
                          itemName: alreadyTested
                              ? 'MBTI 心理測驗（重測）'
                              : 'MBTI 心理測驗',
                          pointsCost: quizPointsCost,
                        );
                        if (!_isDisposed && mounted) {
                          setState(() {});
                          _openMbtiQuizPage();
                        }
                      },
                      child: Text(
                        alreadyTested
                            ? '扣 $quizPointsCost 點重測'
                            : '扣 $quizPointsCost 點測試',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _loadExtraQuizBadges() async {
    final String uid = _currentUserId;
    if (uid.isEmpty) {
      if (!_isDisposed && mounted) {
        setState(() {
          _enneagramBadge = '';
          _iqBadge = '';
        });
      }
      return;
    }
    final results = await Future.wait([
      ExtraQuizStorage.loadBadge(ExtraQuizMode.enneagram, uid),
      ExtraQuizStorage.loadBadge(ExtraQuizMode.iq, uid),
    ]);
    if (_isDisposed || !mounted || _currentUserId != uid) return;
    setState(() {
      _enneagramBadge = results[0];
      _iqBadge = results[1];
    });
  }

  Future<void> _openExtraQuiz(ExtraQuizMode mode) async {
    final String label =
        mode == ExtraQuizMode.enneagram ? '九型人格測試' : 'IQ 智商測試';
    if (!await _ensureLoggedIn('請先登入或註冊以開始$label')) return;
    if (_isDisposed || !mounted) return;
    final String quizUid = _currentUserId;
    final String? badge = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ExtraQuizScreen(
          mode: mode,
          userId: quizUid,
        ),
      ),
    );
    if (_isDisposed || !mounted || _currentUserId != quizUid) return;
    if (badge != null && badge.trim().isNotEmpty) {
      setState(() {
        if (mode == ExtraQuizMode.enneagram) {
          _enneagramBadge = badge.trim();
        } else {
          _iqBadge = badge.trim();
        }
      });
    } else {
      unawaited(_loadExtraQuizBadges());
    }
  }

  Widget _buildSingleMbtiImage(String mbtiCode) {
    final String clean = mbtiCode.trim().toUpperCase();
    return Container(
      color: const Color(0xFF0A0F1D),
      alignment: Alignment.center,
      child: Image.asset(
        'assets/images/MBTI/$clean.jpg',
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => Image.asset(
          'assets/images/MBTI/$clean.png',
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => Container(
            color: const Color(0xFF141A29),
            alignment: Alignment.center,
            child: Text(
              clean,
              style: const TextStyle(
                color: Color(0xFFFFD700),
                fontSize: 32,
                fontWeight: _thinWeight,
                letterSpacing: 2,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _build10sMbtiFlowOverlay() {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _mbtiFlowController,
        builder: (context, child) {
          final double t = _mbtiFlowController.value;
          if (t > 0.14) return const SizedBox.shrink();
          final double sweep = (t / 0.14).clamp(0.0, 1.0);
          final double bandX = -1.6 + sweep * 3.2;
          final double edgeFade = sweep < 0.2
              ? (sweep / 0.2)
              : (sweep > 0.8 ? ((1.0 - sweep) / 0.2) : 1.0);
          final double peakAlpha = (0.24 * edgeFade).clamp(0.0, 0.28);
          return IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(bandX - 0.55, -0.8),
                  end: Alignment(bandX + 0.55, 0.8),
                  colors: [
                    Colors.transparent,
                    _neonBlue.withValues(alpha: peakAlpha * 0.45),
                    const Color(0xFF88F8FF).withValues(alpha: peakAlpha),
                    _neonBlue.withValues(alpha: peakAlpha * 0.45),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List _buildUserCategorizedInterests() {
    if (!_isLoggedIn) return const [];
    final List userTags = _shared.userInterestTags;
    final List result = [];
    final Map categoryHeaders = {
      '美食旅行': '🍱 美食旅行',
      '運動修練': '🥊 運動修練',
      '休閒娛樂': '🎮 休閒娛樂',
      '派對節慶': '🎈 節慶派對',
    };
    for (var catMap in _groupedInterestCategories) {
      final Map c = catMap as Map;
      final String rawCatTitle = (c['category'] ?? '').toString();
      final String displayCatTitle =
          (categoryHeaders[rawCatTitle] ?? rawCatTitle).toString();
      final List subGroups = (c['subGroups'] as List?) ?? [];
      final List matchedItems = [];
      for (var sg in subGroups) {
        final Map subMap = sg as Map;
        final List tags = (subMap['tags'] as List?) ?? [];
        for (var t in tags) {
          final String tagStr = t.toString().trim();
          if (userTags.contains(tagStr)) {
            final String iconPath = (_tagIconMap[tagStr] ??
                    'assets/images/food/fine_western_food.png')
                .toString();
            matchedItems.add({
              'title': tagStr,
              'icon': iconPath,
            });
          }
        }
      }
      if (matchedItems.isNotEmpty) {
        result.add({
          'category': displayCatTitle,
          'items': matchedItems,
        });
      }
    }
    if (result.isEmpty) {
      return [
        {
          'category': '🍱 我的愛好標籤',
          'items': [
            {
              'title': '尚未設定愛好標籤',
              'icon': 'assets/images/food/tea_and_coffee.png',
            }
          ],
        }
      ];
    }
    return result;
  }

  void _showEditInterestTagsDialog() async {
    if (!await _ensureLoggedIn('請先登入或註冊以編輯愛好標籤')) return;
    if (_isDisposed || !mounted) return;
    final List workingTags = List.from(_shared.userInterestTags);
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          void toggleTag(String raw) {
            final String clean = raw.trim();
            if (clean.isEmpty) return;
            if (workingTags.contains(clean)) {
              setDialogState(() => workingTags.remove(clean));
              return;
            }
            if (workingTags.length >= _maxInterestTags) {
              _showProfileFlyBanner(
                '最多$_maxInterestTags個標籤',
                accentColor: const Color(0xFFFF4B2B),
              );
              return;
            }
            setDialogState(() => workingTags.add(clean));
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF1E1E26),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                const Text(
                  '編輯愛好標籤',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: _thinWeight,
                  ),
                ),
                const Spacer(),
                Text(
                  '${workingTags.length} / $_maxInterestTags',
                  style: const TextStyle(
                    color: Color(0xFFFFD200),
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
                    for (var catMap in _groupedInterestCategories) ...[
                      const SizedBox(height: 10),
                      Text(
                        ((catMap as Map)['category'] ?? '').toString(),
                        style: const TextStyle(
                          color: Color(0xFFFF4B2B),
                          fontSize: 17.5,
                          fontWeight: _thinWeight,
                        ),
                      ),
                      for (var sg in (((catMap)['subGroups'] as List?) ??
                          [])) ...[
                        const SizedBox(height: 8),
                        Text(
                          ((sg as Map)['label'] ?? '').toString(),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 16,
                            fontWeight: _thinWeight,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var rawTag in (((sg)['tags'] as List?) ?? []))
                              _buildInterestChoiceChip(
                                rawTag.toString(),
                                workingTags.contains(rawTag.toString()),
                                () => toggleTag(rawTag.toString()),
                              ),
                          ],
                        ),
                      ],
                    ],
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
                  backgroundColor: const Color(0xFFFF4B2B),
                ),
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  final List finalTags =
                      workingTags.take(_maxInterestTags).toList();
                  await _shared.saveInterestTagsToSupabase(finalTags);
                  if (!_isDisposed && mounted) {
                    setState(() {});
                    _showProfileFlyBanner('愛好標籤已更新', accentColor: _neonBlue);
                  }
                },
                child: const Text(
                  '儲存',
                  style:
                      TextStyle(color: Colors.white, fontWeight: _thinWeight),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildInterestChoiceChip(
    String tag,
    bool selected,
    VoidCallback onTap,
  ) {
    final String iconPath =
        (_tagIconMap[tag] ?? 'assets/images/food/fine_western_food.png')
            .toString();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFFF4B2B).withValues(alpha: 0.25)
              : Colors.black26,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFFFF4B2B) : Colors.white12,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              iconPath,
              width: 18,
              height: 18,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.star,
                size: 16,
                color: Color(0xFFFF4B2B),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              tag,
              style: TextStyle(
                color: selected ? Colors.white : Colors.white70,
                fontSize: 15,
                fontWeight: _thinWeight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMonthlyCardInfoDialog() async {
    if (!await _ensureLoggedIn('請先登入或註冊以查看 PULSE月卡權益')) return;
    if (_isDisposed || !mounted) return;
    showDialog(
      context: context,
      builder: (dialogContext) {
        final bool hasEnoughPoints = _shared.pointsBalance >= 38;
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E26),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.card_membership, color: Color(0xFFFFD700), size: 22),
              SizedBox(width: 8),
              Text(
                '尊貴 PULSE月卡會員權益',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '您的 PULSE月卡目前剩餘：${_shared.monthlyCardDays} 天',
                style: const TextStyle(
                  color: Color(0xFFFFD700),
                  fontSize: 13,
                  fontWeight: _thinWeight,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '目前點數餘額：${_shared.pointsBalance} 點（續期 30 天需 38 點）',
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    fontWeight: _thinWeight),
              ),
              const SizedBox(height: 12),
              const Text(
                '✨ PULSE月卡專屬權益：',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: _thinWeight,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '• 可添加好友上限：5 - 6 人\n• 可關注上限：30 - 100 人\n• 可同時發布活動：1 - 3 個\n• 可同時加入活動：2 - 6 個\n• 主頁相片上傳：2 - 4 張\n• 解鎖動態頭像（2~3秒循環）',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11.5,
                  height: 1.5,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('關閉',
                  style: TextStyle(
                      color: Colors.white54, fontWeight: _thinWeight)),
            ),
            if (hasEnoughPoints)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD200)),
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  await _activateMonthlyCardFromProfile(costPoints: 38);
                },
                child: const Text(
                  '38 點啟用 (+30天)',
                  style:
                      TextStyle(color: Colors.black, fontWeight: _thinWeight),
                ),
              )
            else
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF4B2B)),
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _openWalletAndRefresh();
                },
                child: const Text(
                  '前往錢包充值',
                  style:
                      TextStyle(color: Colors.white, fontWeight: _thinWeight),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _deleteAccountPermanent(String uid) async {
    if (_isDeletingAccount || uid.trim().isEmpty) return;
    setState(() => _isDeletingAccount = true);
    final String cleanUid = uid.trim();
    try {
      await _supabase.from('profiles').delete().eq('id', cleanUid);
      _shared.switchUserCleanRelationCache('', newName: '遊客');
      await _shared.clearPersistedLoginSession();
      _lastLoadedUserId = '';
      _clearGuestProfileState();
      try {
        await _supabase.auth.signOut();
      } catch (_) {}
      if (_isDisposed || !mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const AuthScreen()),
        (route) => false,
      );
    } catch (e) {
      debugPrint('❌ 刪除帳號失敗: $e');
      if (!_isDisposed && mounted) {
        _showProfileFlyBanner('刪除帳號失敗', accentColor: const Color(0xFFFF4B2B));
      }
    } finally {
      if (!_isDisposed && mounted) {
        setState(() => _isDeletingAccount = false);
      } else {
        _isDeletingAccount = false;
      }
    }
  }

  void _confirmDeleteAccountDialog() {
    final String uid = _currentUserId;
    if (uid.isEmpty) return;
    final TextEditingController pwdConfirmController = TextEditingController();
    bool obscurePwd = true;
    String errorMessage = '';
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E1E26),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.65)),
            ),
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    color: Colors.redAccent, size: 24),
                SizedBox(width: 8),
                Text(
                  '刪除帳戶安全核驗',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '確定要刪除帳號「$uid」嗎？此操作無法復原。',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12.5,
                      height: 1.5,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '請輸入您的登入密碼以確認身份：',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: pwdConfirmController,
                    obscureText: obscurePwd,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: '請輸入此帳號的登入密碼',
                      hintStyle: const TextStyle(
                          color: Colors.white30, fontSize: 12),
                      prefixIcon: const Icon(Icons.lock_outline_rounded,
                          color: Colors.redAccent, size: 18),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscurePwd
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                          color: Colors.white54,
                          size: 18,
                        ),
                        onPressed: () => setDialogState(
                            () => obscurePwd = !obscurePwd),
                      ),
                      filled: true,
                      fillColor: const Color(0xFF141824),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                            color: Colors.redAccent.withValues(alpha: 0.35)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Colors.redAccent),
                      ),
                    ),
                  ),
                  if (errorMessage.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorMessage,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: _isDeletingAccount
                    ? null
                    : () {
                        pwdConfirmController.dispose();
                        Navigator.pop(dialogContext);
                      },
                child: const Text(
                  '取消保留',
                  style: TextStyle(
                      color: Colors.white54, fontWeight: _thinWeight),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: _isDeletingAccount
                    ? null
                    : () async {
                        final String enteredPwd =
                            pwdConfirmController.text.trim();
                        if (enteredPwd.isEmpty) {
                          setDialogState(() => errorMessage = '請輸入密碼以驗證身份');
                          return;
                        }
                        setDialogState(() => errorMessage = '');
                        String storedHash = '';
                        try {
                          final row = await _supabase
                              .from('profiles')
                              .select('password_hash')
                              .eq('id', uid)
                              .maybeSingle();
                          if (row != null && row['password_hash'] != null) {
                            storedHash =
                                row['password_hash'].toString().trim();
                          }
                        } catch (_) {}
                        if (!dialogContext.mounted) return;
                        final String enteredHash = _hashPassword(enteredPwd);
                        if (storedHash.isNotEmpty) {
                          if (enteredHash != storedHash) {
                            setDialogState(
                                () => errorMessage = '密碼核驗錯誤，無法刪除帳戶');
                            return;
                          }
                        } else {
                          if (enteredPwd != 'DELETE' && enteredPwd.length < 6) {
                            setDialogState(() => errorMessage =
                                '舊帳號無密碼紀錄，請輸入「DELETE」確認刪除');
                            return;
                          }
                        }
                        pwdConfirmController.dispose();
                        Navigator.pop(dialogContext);
                        await _deleteAccountPermanent(uid);
                      },
                child: Text(
                  _isDeletingAccount ? '驗證刪除中...' : '核驗並刪除',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showSettingsBottomSheet() async {
    if (!await _ensureLoggedIn('請先登入或註冊以管理帳號設定')) return;
    if (_isDisposed || !mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E26),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '系統與帳號設定',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: _thinWeight,
              ),
            ),
            const SizedBox(height: 16),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading:
                    const Icon(Icons.person_outline, color: Colors.white70),
                title: const Text('帳號與隱私權限',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: _thinWeight)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _shared.pushAndRefresh(
                    context,
                    const PrivacySettingsScreen(),
                    onReturned: () {
                      if (!_isDisposed && mounted) setState(() {});
                    },
                  );
                },
              ),
            ),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: const Icon(Icons.block, color: Colors.white70),
                title: const Text('黑名單管理',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: _thinWeight)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const BlacklistScreen()),
                  );
                },
              ),
            ),
            const Divider(color: Colors.white12),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: const Icon(Icons.logout, color: Color(0xFFFF4B2B)),
                title: const Text(
                  '登出帳號',
                  style: TextStyle(
                    color: Color(0xFFFF4B2B),
                    fontSize: 13,
                    fontWeight: _thinWeight,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  _shared.switchUserCleanRelationCache('', newName: '遊客');
                  await _shared.clearPersistedLoginSession();
                  _lastLoadedUserId = '';
                  _clearGuestProfileState();
                  try {
                    await _supabase.auth.signOut();
                  } catch (_) {}
                  if (_isDisposed || !mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (context) => const AuthScreen()),
                    (route) => false,
                  );
                },
              ),
            ),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: const Icon(Icons.delete_forever_rounded,
                    color: Colors.redAccent),
                title: const Text(
                  '刪除帳戶 (需驗證密碼)',
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontSize: 13,
                    fontWeight: _thinWeight,
                  ),
                ),
                onTap: _isDeletingAccount
                    ? null
                    : () {
                        Navigator.pop(sheetContext);
                        _confirmDeleteAccountDialog();
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditBioDialog() async {
    if (!await _ensureLoggedIn('請先登入或註冊以編輯個性簽名')) return;
    if (_isDisposed || !mounted) return;
    final TextEditingController bioController =
        TextEditingController(text: _userBio);
    bool disposed = false;
    void safeDispose() {
      if (!disposed) {
        disposed = true;
        bioController.dispose();
      }
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E26),
        title: const Text('編輯個性簽名',
            style: TextStyle(
                color: Colors.white, fontSize: 15, fontWeight: _thinWeight)),
        content: TextField(
          controller: bioController,
          style: const TextStyle(
              color: Colors.white, fontSize: 12, fontWeight: _thinWeight),
          maxLength: 30,
          decoration: const InputDecoration(
            hintText: '輸入新的個性簽名...',
            hintStyle:
                TextStyle(color: Colors.white24, fontWeight: _thinWeight),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消',
                style:
                    TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
          ),
          TextButton(
            onPressed: () {
              final String updatedBio = bioController.text.trim();
              setState(() => _userBio = updatedBio);
              Navigator.pop(dialogContext);
              _updateBioInSupabase(updatedBio);
            },
            child: const Text(
              '保存',
              style: TextStyle(
                color: Color(0xFFFF4B2B),
                fontWeight: _thinWeight,
              ),
            ),
          ),
        ],
      ),
    ).whenComplete(safeDispose);
  }

  Widget _buildRightFashionCoverSlot() {
    final AvatarConfig effectiveAvatar = _resolveEffectiveAvatarConfig();
    return AvatarProfileCoverPane(
      config: effectiveAvatar,
      height: 412,
      borderRadius: 14,
      borderColor: _neonBlue.withValues(alpha: 0.34),
      topOverlay: Padding(
        padding: const EdgeInsets.only(top: 12, left: 8, right: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '時尚封面',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w400,
                letterSpacing: 1.0,
                shadows: [
                  Shadow(
                    color: _neonBlue.withValues(alpha: 0.85),
                    blurRadius: 10,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _isSavingFashionCover ? null : _openChahuaAvatarStudio,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A2E42).withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _neonBlue.withValues(alpha: 0.88),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _neonBlue.withValues(alpha: 0.32),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Text(
                  _isSavingFashionCover ? '儲存中...' : '換風格',
                  style: const TextStyle(
                    color: _neonBlue,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomOverlay: Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 8, right: 8),
        child: GestureDetector(
          onTap: _openWalletAndRefresh,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _neonYellow.withValues(alpha: 0.84),
                width: 0.9,
              ),
            ),
            child: const Text(
              '進入錢包',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _neonYellow,
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _resetForActiveUserIfNeeded();
    const Color darkBg = Colors.black;
    const Color cardBg = Color(0xFF1E1E26);
    final bool isMale = _gender == '男';
    final bool photoUnlocked = _isLoggedIn && _shared.isMonthlyCardActive;
    final String displayAvatarUrl = _resolveProfileDisplayImageUrl();
    final String currentMbti = _isLoggedIn ? _shared.userMbti.trim() : '';
    final List dynamicInterestCategories = _buildUserCategorizedInterests();
    final Color activeTabColor = _currentTabNeonColor();
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Scaffold(
        backgroundColor: darkBg,
        body: Stack(
          children: [
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        RepaintBoundary(
                          child: GestureDetector(
                            onTap: () async {
                              if (!await _ensureLoggedIn('請先登入或註冊以更換頭像')) {
                                return;
                              }
                              if (_isDisposed || !context.mounted) return;
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        const EditAvatarScreen()),
                              ).then((_) {
                                if (!_isDisposed && mounted) {
                                  _loadProfileFromSupabase();
                                }
                              });
                            },
                            child: Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                _buildProfileCircleAvatar(
                                  displayAvatarUrl: displayAvatarUrl,
                                  isDynamic: _shared.isMonthlyCardActive &&
                                      _activeAvatarType == 'dynamic' &&
                                      _dynamicAvatarUrl.trim().isNotEmpty &&
                                      displayAvatarUrl.trim() ==
                                          _dynamicAvatarUrl.trim(),
                                  diameter: 60,
                                ),
                                Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF4B2B),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.edit,
                                      color: Colors.white, size: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isMale ? Icons.male : Icons.female,
                                    color: isMale
                                        ? const Color(0xFF6BA8FF)
                                        : const Color(0xFFFF6B8B),
                                    size: 16,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _isLoggedIn ? _nickname : '遊客',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: _thinWeight,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _isLoggedIn
                                    ? '會員ID: $_currentUserId · $_city'
                                    : '尚未登入 · 點擊前往登入或註冊',
                                style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                    fontWeight: _thinWeight),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: _showSettingsBottomSheet,
                          icon: const Icon(
                            Icons.settings_outlined,
                            color: Colors.white70,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('關注\n$_followingCount',
                                      style: const TextStyle(
                                          color: _neonBlue,
                                          fontSize: 11,
                                          height: 1.3,
                                          fontWeight: _thinWeight),
                                      textAlign: TextAlign.center),
                                  Text('好友\n$_friendsCount',
                                      style: const TextStyle(
                                          color: _neonBlue,
                                          fontSize: 11,
                                          height: 1.3,
                                          fontWeight: _thinWeight),
                                      textAlign: TextAlign.center),
                                  Text('粉絲\n$_followersCount',
                                      style: const TextStyle(
                                          color: _neonBlue,
                                          fontSize: 11,
                                          height: 1.3,
                                          fontWeight: _thinWeight),
                                      textAlign: TextAlign.center),
                                  Tooltip(
                                    message: '自己發起且進行中的組局數量',
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1E1E26),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    textStyle: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: _thinWeight),
                                    child: MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: Text(
                                        '組局\n$_myHostedGroupTotal',
                                        style: const TextStyle(
                                            color: _neonBlue,
                                            fontSize: 11,
                                            height: 1.3,
                                            fontWeight: _thinWeight),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  Tooltip(
                                    message: '已加入且進行中的組局數量',
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1E1E26),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    textStyle: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: _thinWeight),
                                    child: MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: Text(
                                        '參與\n$_myJoinedGroupTotal',
                                        style: const TextStyle(
                                            color: _neonBlue,
                                            fontSize: 11,
                                            height: 1.3,
                                            fontWeight: _thinWeight),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 42,
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: _buildPhotoSlot(
                                                  cardBg, 0, true),
                                            ),
                                            const SizedBox(width: 5),
                                            Expanded(
                                              child: _buildPhotoSlot(
                                                  cardBg, 1, true),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 5),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: _buildPhotoSlot(
                                                  cardBg, 2, photoUnlocked),
                                            ),
                                            const SizedBox(width: 5),
                                            Expanded(
                                              child: _buildPhotoSlot(
                                                  cardBg, 3, photoUnlocked),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 58,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        GestureDetector(
                                          onTap: _showEditBioDialog,
                                          child: Text(
                                            _userBio,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 12,
                                              height: 1.3,
                                              fontWeight: _thinWeight,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        GestureDetector(
                                          onTap: _showMonthlyCardInfoDialog,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              children: [
                                                const Text(
                                                  'PULSE月卡還剩 ',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11.5,
                                                    fontWeight: _thinWeight,
                                                  ),
                                                ),
                                                Text(
                                                  '${_isLoggedIn ? _shared.monthlyCardDays : 0}',
                                                  style: const TextStyle(
                                                    color: Color(0xFFFFD700),
                                                    fontSize: 12.5,
                                                    fontWeight: _thinWeight,
                                                  ),
                                                ),
                                                const Text(
                                                  ' 天',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11.5,
                                                    fontWeight: _thinWeight,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '出生日期 : $_birthDateText',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 10.5,
                                              fontWeight: _thinWeight),
                                        ),
                                        const SizedBox(height: 3),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Row(
                                            children: [
                                              Text(
                                                '星座 : $_zodiacText',
                                                style: const TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 10.5,
                                                    fontWeight: _thinWeight),
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                '生肖 : $_chineseZodiacText',
                                                style: const TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 10.5,
                                                    fontWeight: _thinWeight),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Column(
                                children: [
                                  RepaintBoundary(
                                    child: GestureDetector(
                                      onTap: _onTapMbtiCard,
                                      child: Container(
                                        height: 156,
                                        width: double.infinity,
                                        clipBehavior: Clip.antiAlias,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF0A0F1D),
                                          borderRadius: BorderRadius.vertical(
                                            top: Radius.circular(12),
                                          ),
                                        ),
                                        child: currentMbti.isEmpty
                                            ? Stack(
                                                fit: StackFit.expand,
                                                children: [
                                                  Image.asset(
                                                    'assets/images/MBTI/MBTI_cover.jpg',
                                                    fit: BoxFit.cover,
                                                    gaplessPlayback: true,
                                                    errorBuilder: (_, __, ___) =>
                                                        Image.asset(
                                                      'assets/images/MBTI/MBTI_cover_2.jpg',
                                                      fit: BoxFit.cover,
                                                      gaplessPlayback: true,
                                                      errorBuilder: (_, __, ___) =>
                                                          Container(
                                                        alignment:
                                                            Alignment.center,
                                                        color: const Color(
                                                            0xFF141A29),
                                                        child: const Text(
                                                          '✨ 探索你的 16 型人格地圖\n(點擊進入測驗)',
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: TextStyle(
                                                            color: _neonBlue,
                                                            fontWeight:
                                                                _thinWeight,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  _build10sMbtiFlowOverlay(),
                                                ],
                                              )
                                            : Stack(
                                                fit: StackFit.expand,
                                                children: [
                                                  _buildSingleMbtiImage(
                                                      currentMbti),
                                                  _build10sMbtiFlowOverlay(),
                                                ],
                                              ),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    height: 92,
                                    width: double.infinity,
                                    clipBehavior: Clip.antiAlias,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0A0F1D),
                                      borderRadius: const BorderRadius.vertical(
                                        bottom: Radius.circular(12),
                                      ),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.12),
                                        width: 1.0,
                                      ),
                                    ),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Image.asset(
                                          'assets/images/MBTI/MBTI_cover_below.jpg',
                                          fit: BoxFit.cover,
                                          gaplessPlayback: true,
                                          errorBuilder: (_, __, ___) =>
                                              Container(
                                            color: const Color(0xFF131A2B),
                                            child: const Center(
                                              child: Text(
                                                '九型人格測試  |  IQ 智商測試',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 12,
                                                  fontWeight: _thinWeight,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: MouseRegion(
                                                cursor:
                                                    SystemMouseCursors.click,
                                                child: GestureDetector(
                                                  behavior:
                                                      HitTestBehavior.opaque,
                                                  onTap: () => _openExtraQuiz(
                                                      ExtraQuizMode.enneagram),
                                                  child: Align(
                                                    alignment:
                                                        Alignment.bottomCenter,
                                                    child: _enneagramBadge
                                                            .isNotEmpty
                                                        ? Container(
                                                            margin:
                                                                const EdgeInsets
                                                                    .only(
                                                                    bottom: 5),
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        6,
                                                                    vertical:
                                                                        2),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: Colors
                                                                  .black
                                                                  .withValues(
                                                                      alpha:
                                                                          0.72),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          99),
                                                              border: Border.all(
                                                                  color: _neonBlue
                                                                      .withValues(
                                                                          alpha:
                                                                              0.75),
                                                                  width: 0.8),
                                                            ),
                                                            child: Text(
                                                              _enneagramBadge,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style:
                                                                  const TextStyle(
                                                                color:
                                                                    _neonBlue,
                                                                fontSize: 9.5,
                                                              ),
                                                            ),
                                                          )
                                                        : const SizedBox
                                                            .shrink(),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: MouseRegion(
                                                cursor:
                                                    SystemMouseCursors.click,
                                                child: GestureDetector(
                                                  behavior:
                                                      HitTestBehavior.opaque,
                                                  onTap: () => _openExtraQuiz(
                                                      ExtraQuizMode.iq),
                                                  child: Align(
                                                    alignment:
                                                        Alignment.bottomCenter,
                                                    child: _iqBadge.isNotEmpty
                                                        ? Container(
                                                            margin:
                                                                const EdgeInsets
                                                                    .only(
                                                                    bottom: 5),
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        6,
                                                                    vertical:
                                                                        2),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: Colors
                                                                  .black
                                                                  .withValues(
                                                                      alpha:
                                                                          0.72),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          99),
                                                              border: Border.all(
                                                                  color: _neonYellow
                                                                      .withValues(
                                                                          alpha:
                                                                              0.8),
                                                                  width: 0.8),
                                                            ),
                                                            child: Text(
                                                              _iqBadge,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style:
                                                                  const TextStyle(
                                                                color:
                                                                    _neonYellow,
                                                                fontSize: 9.5,
                                                              ),
                                                            ),
                                                          )
                                                        : const SizedBox
                                                            .shrink(),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 4,
                          child: _buildRightFashionCoverSlot(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (_isLoggedIn)
                      ProfileActivityInterestsTabsSection(
                        tabController: _tabController,
                        primaryColor: activeTabColor,
                        cardBg: cardBg,
                        recentEventTitle: _recentEventTitle,
                        recentEventTime: _recentEventTime,
                        recentEventVenue: _recentEventVenue,
                        recentEventHostImage: _recentEventHostImage,
                        recentEventPromoTitle: _recentEventPromoTitle,
                        recentEventSubIcon: _recentEventSubIcon,
                        recentEventsList: _recentEventsList,
                        ownPostsList: _ownPostsList,
                        activityVideosList: _activityVideosList,
                        bookmarkedVideosList: _bookmarkedVideosList,
                        likedPostsList: _likedPostsList,
                        interestCategories: dynamicInterestCategories,
                        showActivityRecord: _shared.showActivityRecord,
                        showInterestTags: _shared.showInterestTags,
                        showBottomTabs: _shared.showBottomTabs,
                        isSelf: true,
                        isFriend: true,
                        onEditInterestTags: _showEditInterestTagsDialog,
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: _neonBlue.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              '登入後管理個人動態、參與組局與收藏',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: _thinWeight,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF102433),
                                side: const BorderSide(color: _neonBlue),
                              ),
                              onPressed: () =>
                                  _ensureLoggedIn('請先登入或註冊以管理個人主頁'),
                              child: const Text(
                                '立即登入 / 註冊',
                                style: TextStyle(
                                  color: _neonBlue,
                                  fontSize: 12.5,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
            _buildProfileTechFlyBannerLayer(),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoSlot(Color cardBg, int slotIndex, bool isUnlocked) {
    final String photoUrl = (_isLoggedIn && slotIndex < _profilePhotos.length)
        ? (_profilePhotos[slotIndex] ?? '').toString().trim()
        : '';
    final bool hasPhoto = _isLoggedIn && isUnlocked && photoUrl.isNotEmpty;
    return RepaintBoundary(
      child: GestureDetector(
        onTap: () => _onTapPhotoSlot(slotIndex),
        child: AspectRatio(
          aspectRatio: 1.0,
          child: Container(
            decoration: BoxDecoration(
              color: isUnlocked ? cardBg : Colors.black38,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isUnlocked ? Colors.white10 : Colors.white12,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasPhoto
                ? CachedNetworkImage(
                    imageUrl: photoUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 240,
                    fadeInDuration: Duration.zero,
                    fadeOutDuration: Duration.zero,
                    placeholder: (_, __) => const Center(
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          color: _neonBlue,
                        ),
                      ),
                    ),
                    errorWidget: (_, __, ___) => const Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white38,
                      size: 16,
                    ),
                  )
                : Icon(
                    isUnlocked ? Icons.image_outlined : Icons.lock_rounded,
                    color: Colors.white38,
                    size: 16,
                  ),
          ),
        ),
      ),
    );
  }
}

class _ProfileTechStreamLinesPainter extends CustomPainter {
  final double progress;
  final bool isLeaving;
  final Color accentColor;

  _ProfileTechStreamLinesPainter({
    required this.progress,
    required this.isLeaving,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    const List<double> yRatios = [0.16, 0.34, 0.52, 0.70, 0.86];
    const List<double> lenRatios = [0.45, 0.65, 0.38, 0.68, 0.42];
    const List<double> speeds = [1.15, 0.95, 1.25, 1.05, 1.20];
    const List<double> alphas = [0.35, 0.50, 0.30, 0.45, 0.32];
    const List<double> strokes = [1.2, 1.4, 1.0, 1.3, 1.1];
    for (int i = 0; i < yRatios.length; i++) {
      final double y = h * yRatios[i];
      final double len = w * lenRatios[i];
      final double speed = speeds[i];
      final double baseAlpha = alphas[i];
      final double strokeW = strokes[i];
      final double t = (progress * speed).clamp(0.0, 1.0);
      final double headX = !isLeaving
          ? w * 1.20 - t * (w * 0.90) + (i % 2 == 0 ? 20 : -16)
          : w * 0.50 - t * (w * 1.40) + 40;
      final double tailX = headX + len;
      final Paint paint = Paint()
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            accentColor.withValues(alpha: baseAlpha),
            accentColor.withValues(alpha: baseAlpha * 0.35),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTRB(
          math.min(headX, tailX),
          y - 2,
          math.max(headX, tailX),
          y + 2,
        ));
      canvas.drawLine(Offset(headX, y), Offset(tailX, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ProfileTechStreamLinesPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isLeaving != isLeaving ||
        oldDelegate.accentColor != accentColor;
  }
}