import 'dart:async';
import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'app_shared_state.dart';
import 'chat_detail_screen.dart';
import 'extra_quiz_screen.dart';
import 'features/chahua_avatar/chahua_avatar.dart';
import 'profile_activity_interests_tabs_section.dart';

class OtherUserProfileDetailScreen extends StatefulWidget {
  final String userName;
  final String initialRelation;

  const OtherUserProfileDetailScreen({
    super.key,
    required this.userName,
    this.initialRelation = 'following',
  });

  @override
  State<OtherUserProfileDetailScreen> createState() =>
      _OtherUserProfileDetailScreenState();
}

class _OtherUserProfileDetailScreenState
    extends State<OtherUserProfileDetailScreen>
    with TickerProviderStateMixin {
  static const Color _neonBlue = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const Color _neonRed = Color(0xFFFF4B2B);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const String _defaultEmptyBio = '請輸入你的個性簽名';
  static const int _maxBannerLineChars = 13;
  static const int _initialTabItemLimit = 3;
  static const String _boyStyleVideoAsset = 'assets/images/style_boy.mp4';
  static const String _girlStyleVideoAsset = 'assets/images/style_girl.mp4';

  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  String get _viewerId => _shared.resolveActiveUserIdentity();

  late final TabController _sectionTabController;
  late final AnimationController _flowController;
  late final AnimationController _bannerEnterController;
  late final AnimationController _bannerShimmerController;
  late final AnimationController _bannerExitController;
  Timer? _bannerHoldTimer;
  bool _isDisposed = false;
  String _bannerMessage = '';
  Color _bannerAccentColor = _neonRed;
  bool _bannerVisible = false;
  bool _bannerExiting = false;

  late bool _isFollowing;
  late String _relationStatus;
  late bool _wasFormerFriend;
  bool _isBlockedUser = false;
  bool _isBlacklistedUser = false;
  String _targetUserId = '';
  String _targetMbti = '';
  String _targetFashionCover = 'assets/images/dress_shop.jpg';
  AvatarConfig? _targetAvatarConfig;
  bool _hasMutatedRelation = false;

  late Map _profileData;
  List _targetRecentEvents = [];
  List _targetOwnPosts = [];
  List _targetActivityVideos = [];
  List _targetBookmarkedVideos = [];
  List _targetLikedPosts = [];
  List _targetProfilePhotos = ['', '', '', ''];
  String _targetAvatarUrl = '';
  String _targetDynamicAvatarUrl = '';
  String _targetActiveAvatarType = 'static';
  double _dynamicAvatarScale = 1.0;
  double _dynamicAvatarDx = 0.0;
  double _dynamicAvatarDy = 0.0;
  bool _showBirthdayToViewer = true;
  bool _targetShowActivityRecord = true;
  bool _targetShowInterestTags = true;
  bool _targetShowBottomTabs = true;
  bool _targetPrivateDynamicForNonFriends = false;

  VideoPlayerController? _styleVideoController;
  String _activeStyleAsset = '';

  bool get _isFriend => _relationStatus == 'friend';

  static const Map<String, String> _tagCategoryMap = {
    '燒烤派對': '🍱 美食旅行',
    '漢堡披薩': '🍱 美食旅行',
    '精緻點心': '🍱 美食旅行',
    '浪漫西餐': '🍱 美食旅行',
    '日式料理': '🍱 美食旅行',
    '海鮮品味': '🍱 美食旅行',
    '川味川菜': '🍱 美食旅行',
    '特色火鍋': '🍱 美食旅行',
    '特色串燒': '🍱 美食旅行',
    '茶飲咖啡': '🍱 美食旅行',
    '探店': '🍱 美食旅行',
    '海島漫遊': '🍱 美食旅行',
    '遠足登山': '🍱 美食旅行',
    '其他活動': '🍱 美食旅行',
    '戶外拍攝': '🍱 美食旅行',
    '公路自駕': '🍱 美食旅行',
    '鄉村美食': '🍱 美食旅行',
    '觀星露營': '🍱 美食旅行',
    '追逐日出': '🍱 美食旅行',
    '寺廟祈福': '🍱 美食旅行',
    '週末快閃': '🍱 美食旅行',
    '羽毛球賽': '🥊 運動修練',
    '籃球對決': '🥊 運動修練',
    '單車騎行': '🥊 運動修練',
    '草地足球': '🥊 運動修練',
    '綜合運動': '🥊 運動修練',
    '極限攀岩': '🥊 運動修練',
    '晨跑打卡': '🥊 運動修練',
    '晨跑': '🥊 運動修練',
    '廣場舞': '🥊 運動修練',
    '游泳派對': '🥊 運動修練',
    '網球拉力': '🥊 運動修練',
    '體態雕塑': '🥊 運動修練',
    '拳擊訓練': '🥊 運動修練',
    '呼吸冥想': '🥊 運動修練',
    '核心訓練': '🥊 運動修練',
    '室內健身': '🥊 運動修練',
    '靜心冥想': '🥊 運動修練',
    '晨間瑜伽': '🥊 運動修練',
    '瑜伽': '🥊 運動修練',
    '綜合訓練': '🥊 運動修練',
    '拉伸放鬆': '🥊 運動修練',
    '太極修練': '🥊 運動修練',
    '烘焙體驗': '🎮 休閒娛樂',
    '桌遊派對': '🎮 休閒娛樂',
    '密室逃脫': '🎮 休閒娛樂',
    '休閒釣魚': '🎮 休閒娛樂',
    '驚悚密室': '🎮 休閒娛樂',
    '麻將棋牌': '🎮 休閒娛樂',
    '棋牌': '🎮 休閒娛樂',
    '陶藝手作': '🎮 休閒娛樂',
    '劇本殺局': '🎮 休閒娛樂',
    '電競遊戲': '🎮 休閒娛樂',
    '狼人殺局': '🎮 休閒娛樂',
    '遊樂園': '🎮 休閒娛樂',
    '保齡球局': '🎮 休閒娛樂',
    '飛鏢對決': '🎮 休閒娛樂',
    '參觀展覽': '🎮 休閒娛樂',
    '親子同樂': '🎮 休閒娛樂',
    '動漫閱讀': '🎮 休閒娛樂',
    '電影欣賞': '🎮 休閒娛樂',
    '電影': '🎮 休閒娛樂',
    '其他娛樂': '🎮 休閒娛樂',
    '萌寵互動': '🎮 休閒娛樂',
    'VR體驗': '🎮 休閒娛樂',
    '樂隊現場': '🎈 節慶派對',
    '生日慶典': '🎈 節慶派對',
    '微醺酒吧': '🎈 節慶派對',
    '雞尾酒夜': '🎈 節慶派對',
    '化妝舞會': '🎈 節慶派對',
    'DJ電音秀': '🎈 節慶派對',
    'KTV歡唱': '🎈 節慶派對',
    '現場音樂': '🎈 節慶派對',
    '假面派對': '🎈 節慶派對',
    '泳池派對': '🎈 節慶派對',
    '戶外燒烤': '🎈 節慶派對',
    '營火晚會': '🎈 節慶派對',
    '聖誕狂歡': '🎈 節慶派對',
    '萬聖派對': '🎈 節慶派對',
    '跨年倒數': '🎈 節慶派對',
    '特色派對': '🎈 節慶派對',
    '天台派對': '🎈 節慶派對',
    '單身派對': '🎈 節慶派對',
    '品酒雅集': '🎈 節慶派對',
  };

  static const Map<String, String> _tagIconMap = {
    '燒烤派對': 'assets/images/food/bbq_grill.png',
    '漢堡披薩': 'assets/images/food/burger_and_pizza.png',
    '精緻點心': 'assets/images/food/chinese_dim_sum.png',
    '浪漫西餐': 'assets/images/food/fine_western_food.png',
    '探店': 'assets/images/food/fine_western_food.png',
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
    '晨跑': 'assets/images/sport/running_checkin.png',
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
    '瑜伽': 'assets/images/training/morning_yoga.png',
    '綜合訓練': 'assets/images/training/other_training.png',
    '拉伸放鬆': 'assets/images/training/stretching_relax.png',
    '太極修練': 'assets/images/training/tai_chi_practice.png',
    '烘焙體驗': 'assets/images/leisure/baking_experience.png',
    '桌遊派對': 'assets/images/leisure/board_games.png',
    '密室逃脫': 'assets/images/leisure/escape_room.png',
    '休閒釣魚': 'assets/images/leisure/fishing_leisure.png',
    '驚悚密室': 'assets/images/leisure/haunted_house.png',
    '麻將棋牌': 'assets/images/leisure/mahjong_game.png',
    '棋牌': 'assets/images/leisure/mahjong_game.png',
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
    '電影': 'assets/images/entertainment/movie_screening.png',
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

  String _desiredStyleVideoAsset() {
    final String g = (_profileData['gender'] ?? '男').toString().trim();
    return g == '女' ? _girlStyleVideoAsset : _boyStyleVideoAsset;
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

  String _cleanAssetPath(String rawPath) {
    String p = rawPath.trim();
    while (p.startsWith('assets/assets/')) {
      p = p.replaceFirst('assets/assets/', 'assets/');
    }
    if (p.startsWith('/')) p = p.substring(1);
    return p;
  }

  String _clampBannerText13(String raw) {
    final String clean = raw.trim().replaceAll('\n', ' ');
    return clean.length <= _maxBannerLineChars
        ? clean
        : clean.substring(0, _maxBannerLineChars);
  }

  Future<void> _safeBannerForward(AnimationController controller) async {
    if (_isDisposed || !mounted) return;
    try {
      await controller.forward(from: 0.0);
    } catch (_) {}
  }

  Future<void> _showFlyBanner(
    String message, {
    Color accentColor = _neonRed,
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

  String _resolveVerifiedTargetUid() {
    if (_targetUserId.trim().isNotEmpty) return _targetUserId.trim();
    return widget.userName.trim();
  }

  String _resolveTargetDisplayName() {
    final String fromData =
        (_profileData['displayName'] ?? '').toString().trim();
    if (fromData.isNotEmpty) return fromData;
    if (_targetUserId.trim().isNotEmpty) return _targetUserId.trim();
    return widget.userName.trim();
  }

  void _syncModerationFromSharedCache() {
    final String uid = _resolveVerifiedTargetUid();
    final String name = _resolveTargetDisplayName();
    final String rawInput = widget.userName.trim();
    if (_shared.isUserBlocked(uid) ||
        _shared.isUserBlocked(name) ||
        _shared.isUserBlocked(rawInput)) {
      _isBlockedUser = true;
      _isFollowing = false;
    }
    if (_shared.isUserBlacklisted(uid) ||
        _shared.isUserBlacklisted(name) ||
        _shared.isUserBlacklisted(rawInput)) {
      _isBlacklistedUser = true;
      _isFollowing = false;
    }
  }

  void _pruneBlockedTargetGroupsLocally() {
    bool filterGroupItem(dynamic item) {
      if (item is! Map) return true;
      final Map raw = (item['rawGroup'] is Map) ? (item['rawGroup'] as Map) : item;
      final String gid = (raw['id'] ?? '').toString().trim();
      final String gName =
          (raw['group_name'] ?? item['title'] ?? '').toString().trim();
      return !_shared.isGroupBlocked(gid) && !_shared.isGroupBlocked(gName);
    }

    _targetRecentEvents = _targetRecentEvents.where(filterGroupItem).toList();
    _targetActivityVideos =
        _targetActivityVideos.where(filterGroupItem).toList();
    _targetBookmarkedVideos =
        _targetBookmarkedVideos.where(filterGroupItem).toList();
  }

  void _onSharedStateChanged() {
    if (_isDisposed || !mounted) return;
    _syncModerationFromSharedCache();
    _pruneBlockedTargetGroupsLocally();
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _shared.addListener(_onSharedStateChanged);
    _sectionTabController = TabController(length: 4, vsync: this)
      ..addListener(() {
        if (!_isDisposed && mounted) setState(() {});
      });
    _flowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat();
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
    final String initRel = widget.initialRelation;
    _isFollowing = initRel == 'following';
    _wasFormerFriend = initRel == 'deleted';
    if (initRel == 'friend') {
      _relationStatus = 'friend';
      _showBirthdayToViewer = true;
    } else if (initRel == 'applied' ||
        initRel == 'received' ||
        initRel == 'deleted') {
      _relationStatus = initRel;
      _showBirthdayToViewer = true;
    } else {
      _relationStatus = 'none';
      _showBirthdayToViewer = true;
    }
    _profileData = _buildInitialProfileData(widget.userName);
    _syncModerationFromSharedCache();
    unawaited(_syncStyleVideoForGender());
    _loadTargetUserFromSupabase();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _shared.removeListener(_onSharedStateChanged);
    _sectionTabController.dispose();
    _bannerHoldTimer?.cancel();
    _flowController.dispose();
    _bannerEnterController.dispose();
    _bannerShimmerController.dispose();
    _bannerExitController.dispose();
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

  void _popWithResult() => Navigator.pop(context, _hasMutatedRelation);

  Future<void> _toggleBlockTargetUser() async {
    final String targetUid = _resolveVerifiedTargetUid();
    final String targetName = _resolveTargetDisplayName();
    if (targetUid.isEmpty) {
      _showFlyBanner('找不到帳號資料', accentColor: _neonRed);
      return;
    }
    final bool nextBlocked = !_isBlockedUser;
    setState(() {
      _isBlockedUser = nextBlocked;
      if (nextBlocked) _isFollowing = false;
    });
    _hasMutatedRelation = true;
    final bool ok = await _shared.syncBlockRelationToSupabase(
      targetUid: targetUid,
      targetName: targetName,
      isBlocked: nextBlocked,
    );
    if (!_isDisposed && mounted) {
      _showFlyBanner(
        ok
            ? (nextBlocked ? '已成功封鎖$targetName' : '已成功解鎖$targetName')
            : '封鎖同步失敗',
        accentColor: nextBlocked ? _neonRed : _neonBlue,
      );
    }
  }

  void _confirmAndExecuteBlacklist() {
    final String targetName = _resolveTargetDisplayName();
    if (!_isFriend) {
      _executeBlacklistToggle();
      return;
    }
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E26),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _neonRed.withValues(alpha: 0.5)),
        ),
        title: Text(
          '拉黑好友確認 · $targetName',
          style: const TextStyle(
            color: _neonRed,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: const Text(
          '由於對方還是好友，好友的空格會被佔領直到時間刪除，才會移出好友清單，期間雙方不能互發消息。\n\n確定要拉黑對方嗎？',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 13,
            height: 1.5,
            fontWeight: _thinWeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消',
                style: TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _neonRed),
            onPressed: () {
              Navigator.pop(dialogContext);
              _executeBlacklistToggle();
            },
            child: const Text(
              '確定拉黑',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _executeBlacklistToggle() async {
    final String targetUid = _resolveVerifiedTargetUid();
    final String targetName = _resolveTargetDisplayName();
    if (targetUid.isEmpty) {
      _showFlyBanner('找不到帳號資料', accentColor: _neonRed);
      return;
    }
    final bool nextBlacklisted = !_isBlacklistedUser;
    setState(() {
      _isBlacklistedUser = nextBlacklisted;
      if (nextBlacklisted) _isFollowing = false;
    });
    _hasMutatedRelation = true;
    final bool ok = await _shared.syncBlacklistRelationToSupabase(
      targetUid: targetUid,
      targetName: targetName,
      isBlacklisted: nextBlacklisted,
    );
    if (!_isDisposed && mounted) {
      _showFlyBanner(
        ok
            ? (nextBlacklisted ? '已成功拉黑$targetName' : '已成功移出黑名單')
            : '拉黑同步失敗',
        accentColor: nextBlacklisted ? _neonRed : _neonBlue,
      );
    }
  }

  void _openReportTargetUserDialog() {
    final String targetUid = _resolveVerifiedTargetUid();
    final String targetName = _resolveTargetDisplayName();
    const List<String> reasons = [
      '騷擾或惡意言論',
      '垃圾廣告或詐騙',
      '不當或色情內容',
      '假冒帳號或違規行為',
    ];
    String selectedReason = reasons.first;
    final TextEditingController detailController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E1E26),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: _neonBlue.withValues(alpha: 0.35)),
            ),
            title: Text(
              '檢舉 $targetName',
              style: const TextStyle(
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
                  for (final r in reasons)
                    RadioListTile<String>(
                      title: Text(
                        r,
                        style: TextStyle(
                          color:
                              selectedReason == r ? _neonYellow : Colors.white70,
                          fontSize: 13,
                          fontWeight: _thinWeight,
                        ),
                      ),
                      value: r,
                      groupValue: selectedReason,
                      activeColor: _neonYellow,
                      dense: true,
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedReason = val);
                        }
                      },
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: detailController,
                    maxLines: 3,
                    maxLength: 200,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: _thinWeight,
                    ),
                    decoration: InputDecoration(
                      hintText: '請補充說明檢舉內容...',
                      hintStyle: const TextStyle(
                        color: Colors.white38,
                        fontSize: 12,
                        fontWeight: _thinWeight,
                      ),
                      filled: true,
                      fillColor: Colors.black26,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:
                            BorderSide(color: _neonBlue.withValues(alpha: 0.3)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('取消',
                    style:
                        TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _neonRed),
                onPressed: () async {
                  final String detailText = detailController.text.trim();
                  Navigator.pop(dialogContext);
                  final bool ok = await _shared.submitPostReportToSupabase(
                    postId: targetUid.isNotEmpty ? 'user_$targetUid' : targetName,
                    reason: selectedReason,
                    targetType: 'user',
                    targetId: targetUid,
                    targetName: targetName,
                    customDetail: detailText,
                  );
                  if (!_isDisposed && mounted) {
                    _showFlyBanner(
                      ok ? '已成功檢舉$targetName' : '檢舉送出失敗',
                      accentColor: _neonRed,
                    );
                  }
                },
                child: const Text(
                  '送出檢舉',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight),
                ),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() => detailController.dispose());
  }

  List _buildInterestCategoriesFromDbTags(dynamic rawTags) {
    if (rawTags is! List || rawTags.isEmpty) {
      return List.from(
          _buildInitialProfileData(widget.userName)['interestCategories'] as List);
    }
    const List orderedCats = [
      '🍱 美食旅行',
      '🥊 運動修練',
      '🎮 休閒娛樂',
      '🎈 節慶派對',
    ];
    final Map<String, List> grouped = {
      for (var c in orderedCats) c.toString(): [],
    };
    for (var item in rawTags) {
      final String tag = item.toString().trim();
      if (tag.isEmpty) continue;
      final String cat = (_tagCategoryMap[tag] ?? '🍱 美食旅行').toString();
      final List list = grouped.putIfAbsent(cat, () => []);
      final bool exists = list.any((existing) =>
          existing is Map && (existing['title'] ?? '').toString() == tag);
      if (!exists && list.length < 8) {
        list.add({
          'title': tag,
          'icon': _cleanAssetPath(
            _tagIconMap[tag] ?? 'assets/images/food/fine_western_food.png',
          ),
        });
      }
    }
    final List result = [
      for (var cat in orderedCats)
        if ((grouped[cat] as List).isNotEmpty)
          {'category': cat, 'items': grouped[cat]},
    ];
    return result.isNotEmpty
        ? result
        : List.from(
            _buildInitialProfileData(widget.userName)['interestCategories'] as List);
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

  bool _isTargetUserInMembers(Map row, String targetUid, String targetNick) {
    final Set<String> targetKeys = {
      targetUid.trim().toLowerCase(),
      targetNick.trim().toLowerCase(),
      widget.userName.trim().toLowerCase(),
      if (targetUid.trim().toLowerCase() == 'user_001' ||
          targetUid.trim().toLowerCase() == 'user_chahua_001') ...{
        'user_001',
        'user_chahua_001',
        '001',
      },
    }..removeWhere((e) => e.isEmpty);
    if (targetKeys.isEmpty) return false;
    bool matchesEntry(dynamic m) {
      if (m is String) {
        return targetKeys.contains(m.trim().toLowerCase());
      }
      if (m is Map) {
        final String uid =
            (m['userId'] ?? m['user_id'] ?? m['uid'] ?? m['id'] ?? '')
                .toString()
                .trim()
                .toLowerCase();
        final String name =
            (m['name'] ?? m['nickname'] ?? m['username'] ?? '')
                .toString()
                .trim()
                .toLowerCase();
        return (uid.isNotEmpty && targetKeys.contains(uid)) ||
            (name.isNotEmpty && targetKeys.contains(name));
      }
      return false;
    }

    final rawMembers = row['group_members'];
    if (rawMembers is List) {
      for (var m in rawMembers) {
        if (matchesEntry(m)) return true;
      }
    }
    final String gid = (row['id'] ?? '').toString().trim();
    if (gid.isNotEmpty) {
      final cache = _shared.getOrCreateGroupJoinState(gid);
      final List cachedMembers = (cache['members'] as List?) ?? const [];
      for (var m in cachedMembers) {
        if (matchesEntry(m)) return true;
      }
    }
    return false;
  }

  bool _isTargetGroupStillActive(Map row) {
    final String statusVal = (row['status'] ?? '').toString().trim();
    if (row['is_dismissed'] == true || statusVal == 'dismissed') {
      return false;
    }
    final dt = _parseEventDateTime(
      (row['event_date'] ?? '').toString(),
      (row['start_time'] ?? '').toString(),
    );
    if (dt != null) {
      return DateTime.now().isBefore(dt.add(const Duration(hours: 6)));
    }
    return true;
  }

  double _parseDynamicDouble(dynamic raw, double fallback) {
    if (raw == null) return fallback;
    final double? parsed =
        raw is num ? raw.toDouble() : double.tryParse(raw.toString().trim());
    if (parsed == null || !parsed.isFinite) return fallback;
    return parsed;
  }

  String _resolveTargetAvatarUrl(bool isVip) {
    return _shared.resolveUserAvatarUrl({
      'monthly_card_days': isVip ? 30 : 0,
      'is_monthly_active': isVip,
      'active_avatar_type': _targetActiveAvatarType,
      'dynamic_avatar_url': _targetDynamicAvatarUrl,
      'avatar_url': _targetAvatarUrl,
    });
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

  void _applyDefaultSocialMetricsForId(String uid) {
    final bool isDefaultChahua =
        uid == 'user_chahua_001' || uid == 'user_001';
    int unlockedPaid = 0;
    for (var u in _shared.paidFriendSlotsUnlocked) {
      if (u == true) unlockedPaid++;
    }
    final int capacity = _shared.friendSlotsUnlocked.length + unlockedPaid;
    _profileData['followingCount'] = isDefaultChahua ? 4 : 0;
    _profileData['followerCount'] = isDefaultChahua ? 3 : 0;
    _profileData['friendCount'] = capacity > 0 && isDefaultChahua ? 2 : 0;
  }

  Future<void> _syncFollowToSupabase(bool nowFollowing) async {
    final String targetUid = _resolveVerifiedTargetUid();
    if (_viewerId.isEmpty || targetUid.isEmpty) return;
    try {
      if (nowFollowing) {
        await _supabase.from('friend_relations').upsert({
          'id': 'fol_${_viewerId}_$targetUid',
          'from_user_id': _viewerId,
          'to_user_id': targetUid,
          'relation_type': 'follow',
          'status': 'accepted',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
        final String myUid = _viewerId.trim();
        final String myName = _shared.currentUserName.trim().isNotEmpty
            ? _shared.currentUserName.trim()
            : '用戶';
        unawaited(_shared.sendUserNotification(
          recipientId: targetUid,
          category: 'follow',
          title: '$myName 關注了你',
          body: '點擊查看 $myName 的個人主頁',
          targetType: 'profile',
          targetId: myUid,
          targetTitle: myName,
        ));
      } else {
        await _supabase
            .from('friend_relations')
            .delete()
            .eq('from_user_id', _viewerId)
            .eq('to_user_id', targetUid)
            .eq('relation_type', 'follow');
      }
      _hasMutatedRelation = true;
    } catch (e) {
      debugPrint('❌ 同步關注狀態失敗: $e');
    }
  }

  Future<void> _syncFriendRelationToSupabase({
    required String status,
    required bool wasFormerFriend,
    bool isRespondingToIncoming = false,
  }) async {
    final String targetUid = _resolveVerifiedTargetUid();
    if (_viewerId.isEmpty || targetUid.isEmpty) return;
    try {
      final String senderId = isRespondingToIncoming ? targetUid : _viewerId;
      final String receiverId = isRespondingToIncoming ? _viewerId : targetUid;
      final String relType = status == 'friend'
          ? 'friend'
          : (status == 'deleted' ? 'deleted' : 'friend_request');
      await _supabase.from('friend_relations').upsert({
        'id': 'fr_${senderId}_$receiverId',
        'from_user_id': senderId,
        'to_user_id': receiverId,
        'relation_type': relType,
        'status': status,
        'was_former_friend': wasFormerFriend,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      if (!isRespondingToIncoming && status == 'pending') {
        final String myUid = _viewerId.trim();
        final String myName = _shared.currentUserName.trim().isNotEmpty
            ? _shared.currentUserName.trim()
            : '用戶';
        unawaited(_shared.sendUserNotification(
          recipientId: targetUid,
          category: 'friend_request',
          title: '$myName 申請加你為好友',
          body: '前往好友頁查看並確認好友申請',
          targetType: 'friends',
          targetId: myUid,
          targetTitle: myName,
        ));
      }
      _hasMutatedRelation = true;
    } catch (e) {
      debugPrint('❌ 同步好友關係失敗: $e');
    }
  }

  bool _isFriendRowExpired(Map row, String peerUid) {
    final DateTime? cachedExp = _shared.friendExpiresAtByUid[peerUid];
    if (cachedExp != null) {
      return DateTime.now().isAfter(cachedExp);
    }
    final rawUpdated = row['updated_at'] ?? row['created_at'];
    if (rawUpdated != null && rawUpdated.toString().trim().isNotEmpty) {
      final parsed = DateTime.tryParse(rawUpdated.toString().trim())?.toLocal();
      if (parsed != null) {
        return DateTime.now().isAfter(parsed.add(const Duration(days: 30)));
      }
    }
    return false;
  }

  Future<void> _loadRelationFromSupabase(String targetUid) async {
    final String cleanTargetUid = targetUid.trim();
    if (cleanTargetUid.isEmpty || _isDisposed) return;
    try {
      final res = await _supabase
          .from('friend_relations')
          .select(
              'from_user_id, to_user_id, relation_type, status, was_former_friend, created_at, updated_at')
          .or('from_user_id.eq.$cleanTargetUid,to_user_id.eq.$cleanTargetUid')
          .order('created_at', ascending: false);
      if (_isDisposed || !mounted) return;
      final List rows = res as List;
      final Set targetFollowingSet = {};
      final Set targetFollowerSet = {};
      final Set targetFriendSet = {};
      bool foundViewerFollowTarget = false;
      bool foundBlocked = _shared.isUserBlocked(cleanTargetUid) ||
          _shared.isUserBlocked(widget.userName.trim());
      bool foundBlacklisted = _shared.isUserBlacklisted(cleanTargetUid) ||
          _shared.isUserBlacklisted(widget.userName.trim());
      String nextStatus = _relationStatus;
      bool nextFormer = _wasFormerFriend;
      for (var item in rows) {
        if (item is! Map) continue;
        final String fromUid = (item['from_user_id'] ?? '').toString().trim();
        final String toUid = (item['to_user_id'] ?? '').toString().trim();
        final String rType = (item['relation_type'] ?? '').toString().trim();
        final String st = (item['status'] ?? '').toString().trim();
        final bool former = item['was_former_friend'] == true;
        if (fromUid == cleanTargetUid &&
            toUid.isNotEmpty &&
            toUid != cleanTargetUid &&
            rType == 'follow') {
          targetFollowingSet.add(toUid);
        }
        if (toUid == cleanTargetUid &&
            fromUid.isNotEmpty &&
            fromUid != cleanTargetUid &&
            rType == 'follow') {
          targetFollowerSet.add(fromUid);
        }
        if ((fromUid == cleanTargetUid || toUid == cleanTargetUid) &&
            (st == 'accepted' || rType == 'friend')) {
          final String peer = fromUid == cleanTargetUid ? toUid : fromUid;
          if (peer.isNotEmpty && !_isFriendRowExpired(item, cleanTargetUid)) {
            targetFriendSet.add(peer);
          }
        }
        if (_viewerId.isNotEmpty) {
          final bool involvesPair =
              (fromUid == _viewerId && toUid == cleanTargetUid) ||
                  (fromUid == cleanTargetUid && toUid == _viewerId);
          if (involvesPair) {
            if (rType == 'block') {
              foundBlocked = true;
              _shared.blockedUserIds.add(cleanTargetUid);
            }
            if (rType == 'blacklist') {
              foundBlacklisted = true;
              _shared.blacklistedUserIds.add(cleanTargetUid);
            }
          }
          if (fromUid == _viewerId &&
              toUid == cleanTargetUid &&
              rType == 'follow') {
            foundViewerFollowTarget = true;
          }
          if (fromUid == _viewerId &&
              toUid == cleanTargetUid &&
              rType != 'follow' &&
              rType != 'block' &&
              rType != 'blacklist') {
            if (st == 'accepted' || rType == 'friend') {
              if (_isFriendRowExpired(item, cleanTargetUid)) {
                nextStatus = 'deleted';
                nextFormer = true;
              } else {
                nextStatus = 'friend';
              }
            } else if (st == 'pending') {
              nextStatus = 'applied';
              if (former) nextFormer = true;
            } else if (st == 'deleted' || rType == 'deleted') {
              nextStatus = 'deleted';
              nextFormer = true;
            } else if (st == 'cancelled' || st == 'rejected') {
              nextStatus = former ? 'deleted' : 'none';
              if (former) nextFormer = true;
            }
          } else if (fromUid == cleanTargetUid &&
              toUid == _viewerId &&
              rType != 'follow' &&
              rType != 'block' &&
              rType != 'blacklist') {
            if (st == 'accepted' || rType == 'friend') {
              if (_isFriendRowExpired(item, cleanTargetUid)) {
                if (nextStatus != 'friend') {
                  nextStatus = 'deleted';
                  nextFormer = true;
                }
              } else {
                nextStatus = 'friend';
              }
            } else if (st == 'pending' && nextStatus != 'friend') {
              nextStatus = 'received';
              if (former) nextFormer = true;
            } else if ((st == 'deleted' || rType == 'deleted') &&
                nextStatus == 'none') {
              nextStatus = 'deleted';
              nextFormer = true;
            }
          }
        }
      }
      if (!_isDisposed && mounted) {
        setState(() {
          if (targetFollowingSet.isNotEmpty) {
            _profileData['followingCount'] = targetFollowingSet.length;
          }
          if (targetFollowerSet.isNotEmpty) {
            _profileData['followerCount'] = targetFollowerSet.length;
          }
          if (targetFriendSet.isNotEmpty) {
            _profileData['friendCount'] = targetFriendSet.length;
          }
          _isBlockedUser = foundBlocked;
          _isBlacklistedUser = foundBlacklisted;
          _relationStatus = nextStatus;
          _wasFormerFriend = nextFormer;
          _isFollowing =
              (foundBlocked || foundBlacklisted) ? false : foundViewerFollowTarget;
          _showBirthdayToViewer =
              (_profileData['showBirthdayConstellation'] as bool?) ?? true;
        });
      }
    } catch (e) {
      debugPrint('❌ 讀取好友關係失敗: $e');
    }
  }

  String _extractMediaUrl(Map row, List<String> keys) {
    for (final k in keys) {
      final String val = (row[k] ?? '').toString().trim();
      if (val.isNotEmpty) return val;
    }
    return '';
  }

  Future<void> _loadTargetUserFourTabsData(
      String targetUid, String targetNick) async {
    final String filterUid =
        targetUid.isNotEmpty ? targetUid : widget.userName.trim();
    if (filterUid.isEmpty || _isDisposed) return;
    final Set<String> targetKeys = {
      filterUid.toLowerCase(),
      if (targetNick.trim().isNotEmpty) targetNick.trim().toLowerCase(),
      if (widget.userName.trim().isNotEmpty)
        widget.userName.trim().toLowerCase(),
    };
    bool matchesTarget(String rawId) {
      final String clean = rawId.trim().toLowerCase();
      if (clean.isEmpty) return false;
      if (targetKeys.contains(clean)) return true;
      return (targetKeys.contains('user_chahua_001') ||
              targetKeys.contains('user_001')) &&
          (clean == 'user_001' || clean == 'user_chahua_001' || clean == '001');
    }

    try {
      List allPosts = [];
      try {
        final pRes = await _supabase
            .from('posts')
            .select()
            .order('created_at', ascending: false)
            .limit(40);
        allPosts = pRes as List;
      } catch (_) {}
      final List nextOwnPosts = [];
      final Map postById = {};
      for (var p in allPosts) {
        if (p is! Map) continue;
        final String pid = (p['id'] ?? '').toString().trim();
        if (pid.isNotEmpty) postById[pid] = p;
        final String ownerId =
            (p['user_id'] ?? p['creator_id'] ?? p['author_id'] ?? '')
                .toString()
                .trim();
        final String ownerName = (p['username'] ?? '').toString().trim();
        if (matchesTarget(ownerId) || matchesTarget(ownerName)) {
          final String imgUrl = _extractMediaUrl(p, [
            'still_image_url',
            'thumbnail_url',
            'cover_url',
            'image_url',
            'media_url',
            'video_url',
          ]);
          nextOwnPosts.add({
            'id': pid,
            'title': (p['title'] ?? p['content'] ?? p['caption'] ?? '動態')
                .toString()
                .trim(),
            'stillImageUrl': imgUrl,
            'coverUrl': imgUrl,
            'videoUrl': (p['video_url'] ?? '').toString(),
            'rawPost': p,
          });
        }
      }
      final List nextLikedPosts = [];
      try {
        final likeRes = await _supabase
            .from('post_likes')
            .select()
            .order('created_at', ascending: false)
            .limit(40);
        final Set<String> likedIds = {};
        for (var l in (likeRes as List)) {
          if (l is! Map) continue;
          final String uid =
              (l['user_id'] ?? l['liker_id'] ?? l['userId'] ?? '')
                  .toString()
                  .trim();
          final String uname = (l['user_name'] ?? '').toString().trim();
          if (matchesTarget(uid) || matchesTarget(uname)) {
            final String pid =
                (l['post_id'] ?? l['postId'] ?? '').toString().trim();
            if (pid.isNotEmpty) likedIds.add(pid);
          }
        }
        for (var pid in likedIds) {
          final Map? pRow = postById[pid] as Map?;
          if (pRow != null) {
            final String imgUrl = _extractMediaUrl(pRow, [
              'still_image_url',
              'thumbnail_url',
              'cover_url',
              'image_url',
              'media_url',
              'video_url',
            ]);
            nextLikedPosts.add({
              'id': pid,
              'title':
                  (pRow['title'] ?? pRow['content'] ?? '喜歡動態').toString().trim(),
              'stillImageUrl': imgUrl,
              'coverUrl': imgUrl,
              'videoUrl': (pRow['video_url'] ?? '').toString(),
              'rawPost': pRow,
            });
          }
        }
      } catch (_) {}
      final List nextBookmarkedVideos = [];
      try {
        final bmRes = await _supabase
            .from('group_bookmarks')
            .select()
            .order('created_at', ascending: false)
            .limit(40);
        final Set<String> bmIds = {};
        for (var b in (bmRes as List)) {
          if (b is! Map) continue;
          final String uid =
              (b['user_id'] ?? b['bookmarker_id'] ?? b['userId'] ?? '')
                  .toString()
                  .trim();
          if (matchesTarget(uid)) {
            final String gid =
                (b['group_id'] ?? b['video_id'] ?? b['groupId'] ?? '')
                    .toString()
                    .trim();
            if (gid.isNotEmpty) bmIds.add(gid);
          }
        }
        if (bmIds.isNotEmpty) {
          final gRes = await _supabase
              .from('groups')
              .select('id, group_name, cover_url, video_url')
              .limit(40);
          final Map groupById = {
            for (var g in (gRes as List))
              if (g is Map && (g['id'] ?? '').toString().trim().isNotEmpty)
                (g['id'] ?? '').toString().trim(): g,
          };
          for (var gid in bmIds) {
            final Map? gRow = groupById[gid] as Map?;
            if (gRow != null &&
                !_shared.isGroupBlocked(gid) &&
                !_shared.isGroupBlocked((gRow['group_name'] ?? '').toString())) {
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
      } catch (_) {}
      if (!_isDisposed && mounted) {
        setState(() {
          _targetOwnPosts = nextOwnPosts;
          _targetLikedPosts = nextLikedPosts;
          _targetBookmarkedVideos = nextBookmarkedVideos;
        });
      }
    } catch (e) {
      debugPrint('❌ 讀取目標用戶 4 Tab 內容失敗: $e');
    }
  }

  Future<void> _loadTargetUserFromSupabase() async {
    final String keyInput = widget.userName.trim();
    if (keyInput.isEmpty || _isDisposed) return;
    await _shared.hydrateModerationFromSupabase();
    _syncModerationFromSharedCache();
    String foundId = '';
    String foundNick = '';
    try {
      Map? foundProfile = await _supabase
          .from('profiles')
          .select()
          .eq('id', keyInput)
          .maybeSingle();
      foundProfile ??= await _supabase
          .from('profiles')
          .select()
          .eq('nickname', keyInput)
          .maybeSingle();
      if (foundProfile != null && !_isDisposed && mounted) {
        final Map profile = foundProfile;
        foundId = (profile['id'] ?? '').toString().trim();
        foundNick = (profile['nickname'] ?? '').toString().trim();
        final List loadedPhotos = ['', '', '', ''];
        final rawPhotos = profile['profile_photos'];
        if (rawPhotos is List) {
          for (int i = 0; i < 4 && i < rawPhotos.length; i++) {
            loadedPhotos[i] = (rawPhotos[i] ?? '').toString();
          }
        }
        final String dbBio = (profile['bio'] ?? '').toString().trim();
        final bool allowBirthday =
            (profile['show_birthday_constellation'] as bool?) ?? true;
        final bool allowActivity =
            (profile['show_activity_record'] as bool?) ?? true;
        final bool allowInterests =
            (profile['show_interest_tags'] as bool?) ?? true;
        final bool allowTabs = (profile['show_bottom_tabs'] as bool?) ?? true;
        final bool privateNonFriends =
            (profile['private_dynamic_for_non_friends'] as bool?) ?? false;
        final String dbCover =
            (profile['fashion_cover'] ?? '').toString().trim();
        setState(() {
          _targetUserId = foundId;
          _targetMbti =
              (profile['mbti'] ?? '').toString().trim().toUpperCase();
          if (dbCover.isNotEmpty) {
            _targetFashionCover = dbCover;
          }
          _targetAvatarConfig =
              AvatarCatalog.parseAvatarConfigFromProfile(profile);
          if (foundId.isNotEmpty) {
            _profileData['userId'] = foundId;
            _profileData['memberCode'] = foundId;
          }
          if (foundNick.isNotEmpty) _profileData['displayName'] = foundNick;
          _targetAvatarUrl = (profile['avatar_url'] ?? '').toString();
          _targetDynamicAvatarUrl =
              (profile['dynamic_avatar_url'] ?? '').toString();
          _targetActiveAvatarType =
              (profile['active_avatar_type'] ?? 'static').toString();
          _dynamicAvatarScale =
              _parseDynamicDouble(profile['dynamic_avatar_scale'], 1.0);
          _dynamicAvatarDx =
              _parseDynamicDouble(profile['dynamic_avatar_dx'], 0.0);
          _dynamicAvatarDy =
              _parseDynamicDouble(profile['dynamic_avatar_dy'], 0.0);
          _targetProfilePhotos = loadedPhotos;
          _profileData['interestCategories'] =
              _buildInterestCategoriesFromDbTags(profile['interest_tags']);
          final String dbCity = (profile['city'] ?? '').toString().trim();
          if (dbCity.isNotEmpty) _profileData['regionText'] = dbCity;
          _profileData['bio'] = dbBio.isNotEmpty ? dbBio : _defaultEmptyBio;
          final String dbGender = (profile['gender'] ?? '').toString();
          if (dbGender.isNotEmpty) _profileData['gender'] = dbGender;
          if (profile['monthly_card_days'] != null) {
            final int cardDays = (profile['monthly_card_days'] as int?) ?? 0;
            _profileData['isMonthlyCardActive'] = cardDays > 0;
            _profileData['monthlyCardDays'] = cardDays;
          } else if (profile['is_monthly_active'] != null) {
            _profileData['isMonthlyCardActive'] =
                profile['is_monthly_active'] == true;
            _profileData['monthlyCardDays'] =
                profile['is_monthly_active'] == true ? 30 : 0;
          }
          _applyDefaultSocialMetricsForId(
              foundId.isNotEmpty ? foundId : keyInput);
          if (profile['following_count'] is int) {
            _profileData['followingCount'] = profile['following_count'];
          }
          if (profile['friend_count'] is int) {
            _profileData['friendCount'] = profile['friend_count'];
          }
          if (profile['follower_count'] is int) {
            _profileData['followerCount'] = profile['follower_count'];
          }
          final String dbBirth =
              (profile['birth_date'] ?? profile['birthday'] ?? '')
                  .toString()
                  .trim();
          if (dbBirth.isNotEmpty) _profileData['birthday'] = dbBirth;
          final String dbZodiac =
              (profile['zodiac'] ?? profile['zodiac_sign'] ?? '')
                  .toString()
                  .trim();
          if (dbZodiac.isNotEmpty) _profileData['zodiacSign'] = dbZodiac;
          final String dbChineseZodiac =
              (profile['chinese_zodiac'] ?? '').toString().trim();
          if (dbChineseZodiac.isNotEmpty) {
            _profileData['chineseZodiac'] = dbChineseZodiac;
          }
          _profileData['showBirthdayConstellation'] = allowBirthday;
          _showBirthdayToViewer = allowBirthday;
          _targetShowActivityRecord = allowActivity;
          _targetShowInterestTags = allowInterests;
          _targetShowBottomTabs = allowTabs;
          _targetPrivateDynamicForNonFriends = privateNonFriends;
        });
        unawaited(_syncStyleVideoForGender());
      }
    } catch (e) {
      debugPrint('❌ 讀取其他用戶資料失敗: $e');
    }
    _syncModerationFromSharedCache();
    final String effectiveUid = foundId.isNotEmpty ? foundId : keyInput;
    final String effectiveNick = foundNick.isNotEmpty ? foundNick : keyInput;
    if (effectiveUid.isNotEmpty) {
      await _loadRelationFromSupabase(effectiveUid);
    }
    await _loadTargetUserGroups(effectiveUid, effectiveNick);
    await _loadTargetUserFourTabsData(effectiveUid, effectiveNick);
  }

  Future<void> _loadTargetUserGroups(String targetUid, String targetNick) async {
    final String filterCreator =
        targetUid.isNotEmpty ? targetUid : widget.userName.trim();
    if (filterCreator.isEmpty || _isDisposed) return;
    final Set<String> candidateKeys = {
      filterCreator.trim().toLowerCase(),
      if (targetNick.trim().isNotEmpty) targetNick.trim().toLowerCase(),
      if (widget.userName.trim().isNotEmpty)
        widget.userName.trim().toLowerCase(),
      if (filterCreator.trim().toLowerCase() == 'user_001' ||
          filterCreator.trim().toLowerCase() == 'user_chahua_001') ...{
        'user_001',
        'user_chahua_001',
        '001',
      },
    };
    bool matchesCreator(String rawCreator) {
      final String c = rawCreator.trim().toLowerCase();
      return c.isNotEmpty && candidateKeys.contains(c);
    }

    try {
      final res = await _supabase
          .from('groups')
          .select()
          .order('created_at', ascending: false);
      if (_isDisposed || !mounted) return;
      final List rows = res as List;
      final List events = [];
      final List videos = [];
      int activeHostedCount = 0;
      int activeJoinedCount = 0;
      for (var item in rows) {
        if (item is! Map) continue;
        final String gid = (item['id'] ?? '').toString().trim();
        final String gName =
            (item['group_name'] ?? '未命名活動').toString().trim();
        if (_shared.isGroupBlocked(gid) || _shared.isGroupBlocked(gName)) {
          continue;
        }
        final String creator = (item['creator_id'] ?? '').toString().trim();
        final bool isCreator = matchesCreator(creator);
        final bool isMember =
            !isCreator && _isTargetUserInMembers(item, targetUid, targetNick);
        if (!isCreator && !isMember) continue;
        final bool isActive = _isTargetGroupStillActive(item);
        if (isActive) {
          if (isCreator) activeHostedCount++;
          if (isMember) activeJoinedCount++;
        }
        final String date = (item['event_date'] ?? '').toString();
        final String time = (item['start_time'] ?? '').toString();
        final String venue = (item['venue_name'] ?? '').toString();
        final String district = (item['district'] ?? '').toString();
        final String coverUrl = (item['cover_url'] ?? '').toString();
        final String videoUrl = (item['video_url'] ?? '').toString();
        final String combinedTime = '$date $time'.trim();
        final String combinedVenue =
            (venue.isNotEmpty && district.isNotEmpty)
                ? '$venue · $district'
                : (venue.isNotEmpty ? venue : district);
        if (isActive && events.length < _initialTabItemLimit) {
          events.add({
            'title': gName,
            'roleLabel': isCreator ? '群主' : '群友',
            'time': combinedTime.isNotEmpty
                ? combinedTime
                : (_profileData['recentEventTime'] ?? '').toString(),
            'venue': combinedVenue,
            'hostImage': coverUrl,
            'coverUrl': coverUrl,
            'videoUrl': videoUrl,
            'promoTitle': (_profileData['recentEventPromoTitle'] ?? '活動短片介紹')
                .toString(),
            'subIcon': (_profileData['recentEventSubIcon'] ?? '').toString(),
            'isCheckedIn': false,
            'qrVerified': false,
            'rawGroup': item,
          });
        }
        videos.add({
          'title': gName,
          'stillImageUrl': coverUrl,
          'coverUrl': coverUrl,
          'videoUrl': videoUrl,
          'rawGroup': item,
        });
      }
      if (!_isDisposed && mounted) {
        setState(() {
          _profileData['hostedCount'] = activeHostedCount;
          _profileData['joinedCount'] = activeJoinedCount;
          _targetRecentEvents = events;
          _targetActivityVideos = videos;
          if (events.isNotEmpty) {
            final Map first = events.first as Map;
            _profileData['recentEventTitle'] =
                (first['title'] ?? _profileData['recentEventTitle']).toString();
            _profileData['recentEventTime'] =
                (first['time'] ?? _profileData['recentEventTime']).toString();
            _profileData['recentEventVenue'] =
                (first['venue'] ?? _profileData['recentEventVenue']).toString();
          }
        });
      }
    } catch (e) {
      debugPrint('❌ 讀取其他用戶組局失敗: $e');
    }
  }

  Map _buildInitialProfileData(String targetName) {
    final bool isDefaultChahua =
        targetName == 'user_chahua_001' || targetName == 'user_001';
    return {
      'userId': targetName,
      'memberCode': targetName,
      'gender': '男',
      'regionText': '香港',
      'bio': _defaultEmptyBio,
      'isMonthlyCardActive': false,
      'monthlyCardDays': 0,
      'followingCount': isDefaultChahua ? 4 : 0,
      'friendCount': isDefaultChahua ? 2 : 0,
      'followerCount': isDefaultChahua ? 3 : 0,
      'hostedCount': 0,
      'joinedCount': 0,
      'birthday': '09/29',
      'zodiacSign': '天秤',
      'chineseZodiac': '屬虎',
      'showBirthdayConstellation': true,
      'recentEventTitle': '',
      'recentEventTime': '',
      'recentEventVenue': '',
      'recentEventHostImage': '',
      'recentEventPromoTitle': '活動短片介紹',
      'recentEventSubIcon': 'assets/images/party/chill_bar.png',
      'interestCategories': [
        {
          'category': '🍱 美食旅行',
          'items': [
            {
              'title': '探店',
              'icon': 'assets/images/food/fine_western_food.png',
            },
            {
              'title': '特色火鍋',
              'icon': 'assets/images/food/special_hotpot.png',
            },
            {
              'title': '茶飲咖啡',
              'icon': 'assets/images/food/tea_and_coffee.png',
            },
          ],
        },
        {
          'category': '🥊 運動修練',
          'items': [
            {
              'title': '瑜伽',
              'icon': 'assets/images/training/morning_yoga.png',
            },
            {
              'title': '晨跑',
              'icon': 'assets/images/sport/running_checkin.png',
            },
          ],
        },
        {
          'category': '🎮 休閒娛樂',
          'items': [
            {
              'title': '棋牌',
              'icon': 'assets/images/leisure/mahjong_game.png',
            },
            {
              'title': '電影',
              'icon': 'assets/images/entertainment/movie_screening.png',
            },
          ],
        },
        {
          'category': '🎈 節慶派對',
          'items': [
            {
              'title': '微醺酒吧',
              'icon': 'assets/images/party/chill_bar.png',
            },
            {
              'title': 'KTV歡唱',
              'icon': 'assets/images/party/ktv_singing.png',
            },
          ],
        },
      ],
      'displayName': targetName,
    };
  }

  void _openPhotoGalleryViewer(int initialIndex, bool isVip) {
    final List viewablePhotos = [];
    final List viewableLabels = [];
    for (int i = 0; i < _targetProfilePhotos.length; i++) {
      final bool unlocked = i < 2 || isVip;
      final String url = (_targetProfilePhotos[i] ?? '').toString().trim();
      if (unlocked && url.isNotEmpty) {
        viewablePhotos.add(url);
        viewableLabels.add('相片 #${i + 1}');
      }
    }
    if (viewablePhotos.isEmpty) {
      _showFlyBanner('相片尚未解鎖', accentColor: _neonYellow);
      return;
    }
    int startPage = 0;
    final String tappedUrl = (initialIndex < _targetProfilePhotos.length)
        ? (_targetProfilePhotos[initialIndex] ?? '').toString().trim()
        : '';
    final int matchedIdx = viewablePhotos.indexOf(tappedUrl);
    if (matchedIdx >= 0) startPage = matchedIdx;
    final PageController pageController = PageController(initialPage: startPage);
    int currentIdx = startPage;
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) {
          return Dialog(
            backgroundColor: Colors.black,
            insetPadding: const EdgeInsets.all(14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Colors.white12),
            ),
            child: SizedBox(
              height: 440,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${viewableLabels[currentIdx]} (${currentIdx + 1}/${viewablePhotos.length})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.pop(dialogContext),
                          child: const Icon(Icons.close,
                              color: Colors.white70, size: 20),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: pageController,
                      itemCount: viewablePhotos.length,
                      onPageChanged: (idx) =>
                          setModalState(() => currentIdx = idx),
                      itemBuilder: (context, idx) {
                        return InteractiveViewer(
                          child: Center(
                            child: CachedNetworkImage(
                              imageUrl: viewablePhotos[idx].toString(),
                              fit: BoxFit.contain,
                              memCacheWidth: 720,
                              fadeInDuration: Duration.zero,
                              fadeOutDuration: Duration.zero,
                              placeholder: (_, __) => const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: _neonBlue),
                              ),
                              errorWidget: (_, __, ___) => const Icon(
                                Icons.broken_image_outlined,
                                color: Colors.white38,
                                size: 42,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      '左右滑動瀏覽相片',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(() => pageController.dispose());
  }

  void _onTapTargetMbtiCard() {
    final String cleanMbti = _targetMbti.trim().toUpperCase();
    final String targetName = _resolveTargetDisplayName();
    if (cleanMbti.isEmpty) {
      _showFlyBanner('$targetName未測MBTI', accentColor: _neonBlue);
      return;
    }
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF151C2B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _neonBlue.withValues(alpha: 0.45)),
        ),
        title: Text(
          '$targetName · $cleanMbti',
          style: const TextStyle(
            color: _neonBlue,
            fontSize: 16,
            fontWeight: _thinWeight,
          ),
        ),
        content: Text(
          '對方人格代號為 $cleanMbti，適合透過共同興趣標籤或組局活動認識互動。',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12.5,
            height: 1.5,
            fontWeight: _thinWeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('知道了',
                style: TextStyle(color: _neonYellow, fontWeight: _thinWeight)),
          ),
        ],
      ),
    );
  }

  Widget _buildTargetFlowOverlay({
    required double startT,
    required double endT,
    required double peakAlpha,
    double borderRadius = 12,
  }) {
    return AnimatedBuilder(
      animation: _flowController,
      builder: (context, _) {
        final double t = _flowController.value;
        if (t < startT || t > endT) return const SizedBox.shrink();
        final double sweep = ((t - startT) / (endT - startT)).clamp(0.0, 1.0);
        final double bandX = -1.6 + sweep * 3.2;
        final double edgeFade = sweep < 0.2
            ? (sweep / 0.2)
            : (sweep > 0.8 ? ((1.0 - sweep) / 0.2) : 1.0);
        final double alpha = (peakAlpha * edgeFade).clamp(0.0, 0.30);
        return IgnorePointer(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(borderRadius),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(bandX - 0.55, -0.8),
                  end: Alignment(bandX + 0.55, 0.8),
                  colors: [
                    Colors.transparent,
                    _neonBlue.withValues(alpha: alpha * 0.45),
                    const Color(0xFF88F8FF).withValues(alpha: alpha),
                    _neonBlue.withValues(alpha: alpha * 0.45),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTargetMbtiAndUpcomingSection() {
    final String cleanMbti = _targetMbti.trim().toUpperCase();
    final String mbtiCoverPath =
        _cleanAssetPath('assets/images/MBTI/MBTI_cover.jpg');
    final String mbtiBelowPath =
        _cleanAssetPath('assets/images/MBTI/MBTI_cover_below.jpg');
    final String mbtiJpgPath =
        _cleanAssetPath('assets/images/MBTI/$cleanMbti.jpg');
    return Column(
      children: [
        GestureDetector(
          onTap: _onTapTargetMbtiCard,
          child: Container(
            height: 156,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              color: Color(0xFF0A0F1D),
              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                cleanMbti.isEmpty
                    ? Image.asset(
                        mbtiCoverPath,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          alignment: Alignment.center,
                          color: const Color(0xFF141A29),
                          child: const Text(
                            '✨ 尚未進行 MBTI 測驗',
                            style: TextStyle(
                              color: _neonBlue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      )
                    : Image.asset(
                        mbtiJpgPath,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Container(
                          color: const Color(0xFF141A29),
                          alignment: Alignment.center,
                          child: Text(
                            cleanMbti,
                            style: const TextStyle(
                              color: Color(0xFFFFD700),
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                      ),
                _buildTargetFlowOverlay(
                  startT: 0.0,
                  endT: 0.14,
                  peakAlpha: 0.24,
                  borderRadius: 12,
                ),
              ],
            ),
          ),
        ),
        Container(
          height: 92,
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFF0A0F1D),
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(12)),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 1.0,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                mbtiBelowPath,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFF131A2B),
                  child: const Center(
                    child: Text(
                      '九型人格測試  |  IQ 智商測試',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ExtraQuizScreen(
                                mode: ExtraQuizMode.enneagram,
                                userId: _shared.resolveActiveUserIdentity(),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Expanded(
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ExtraQuizScreen(
                                mode: ExtraQuizMode.iq,
                                userId: _shared.resolveActiveUserIdentity(),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _toggleFollowIndependent(BuildContext context) {
    if (_isBlockedUser || _isBlacklistedUser) {
      _showFlyBanner('受限中無法關注', accentColor: _neonRed);
      return;
    }
    final String targetUid = _resolveVerifiedTargetUid();
    final String targetName = _resolveTargetDisplayName();
    if (targetUid.isEmpty) {
      _showFlyBanner('找不到帳號資料', accentColor: _neonRed);
      return;
    }
    final bool nextFollow = !_isFollowing;
    final bool isVip = _profileData['isMonthlyCardActive'] == true;
    setState(() {
      _isFollowing = nextFollow;
      final int curFollowers = (_profileData['followerCount'] as int?) ?? 0;
      _profileData['followerCount'] =
          nextFollow ? curFollowers + 1 : (curFollowers - 1).clamp(0, 999999);
    });
    _shared.recordFollowToggle(
      targetUid: targetUid,
      targetName: targetName,
      isNowFollowing: nextFollow,
      avatarUrl: _resolveTargetAvatarUrl(isVip),
    );
    _hasMutatedRelation = true;
    _syncFollowToSupabase(nextFollow);
    if (!_isDisposed && mounted) {
      _showFlyBanner(
        nextFollow ? '已關注$targetName' : '已取關$targetName',
        accentColor: _neonBlue,
      );
    }
  }

  void _cancelAppliedRequest(BuildContext context) {
    final String nextStatus = _wasFormerFriend ? 'deleted' : 'none';
    final String targetUid = _resolveVerifiedTargetUid();
    final String targetName = _resolveTargetDisplayName();
    setState(() {
      _relationStatus = nextStatus;
      _showBirthdayToViewer =
          (_profileData['showBirthdayConstellation'] as bool?) ?? true;
    });
    if (targetUid.isNotEmpty) {
      _shared.recordCancelFriendRequest(
        targetUid,
        targetName: targetName,
        wasFormerFriend: _wasFormerFriend,
      );
      _hasMutatedRelation = true;
      _syncFriendRelationToSupabase(
        status: _wasFormerFriend ? 'deleted' : 'cancelled',
        wasFormerFriend: _wasFormerFriend,
        isRespondingToIncoming: false,
      );
    }
    if (!_isDisposed && mounted) {
      _showFlyBanner('已取消申請', accentColor: _neonBlue);
    }
  }

  void _acceptReceivedRequest(BuildContext context) {
    final bool allowBirthday =
        (_profileData['showBirthdayConstellation'] as bool?) ?? true;
    final String targetUid = _resolveVerifiedTargetUid();
    final String targetName = _resolveTargetDisplayName();
    final bool isVip = _profileData['isMonthlyCardActive'] == true;
    setState(() {
      _relationStatus = 'friend';
      _showBirthdayToViewer = allowBirthday;
      _profileData['friendCount'] =
          ((_profileData['friendCount'] as int?) ?? 0) + 1;
    });
    if (targetUid.isNotEmpty) {
      _shared.recordAcceptFriendRequest(
        applicantUid: targetUid,
        applicantName: targetName,
        avatarUrl: _resolveTargetAvatarUrl(isVip),
      );
      _hasMutatedRelation = true;
      _syncFriendRelationToSupabase(
        status: 'accepted',
        wasFormerFriend: _wasFormerFriend,
        isRespondingToIncoming: true,
      );
    }
    if (!_isDisposed && mounted) {
      _showFlyBanner('已同意$targetName申請', accentColor: _neonBlue);
    }
  }

  void _rejectReceivedRequest(BuildContext context) {
    final String nextStatus = _wasFormerFriend ? 'deleted' : 'none';
    final String targetUid = _resolveVerifiedTargetUid();
    final String targetName = _resolveTargetDisplayName();
    setState(() {
      _relationStatus = nextStatus;
      _showBirthdayToViewer =
          (_profileData['showBirthdayConstellation'] as bool?) ?? true;
    });
    if (targetUid.isNotEmpty) {
      _shared.recordRejectFriendRequest(
        applicantUid: targetUid,
        applicantName: targetName,
        wasFormerFriend: _wasFormerFriend,
      );
      _hasMutatedRelation = true;
      _syncFriendRelationToSupabase(
        status: _wasFormerFriend ? 'deleted' : 'rejected',
        wasFormerFriend: _wasFormerFriend,
        isRespondingToIncoming: true,
      );
    }
    if (!_isDisposed && mounted) {
      _showFlyBanner('已婉拒$targetName申請', accentColor: _neonYellow);
    }
  }

  void _applyForFriendship(BuildContext context) {
    if (_isBlockedUser || _isBlacklistedUser) {
      _showFlyBanner('受限中無法申請', accentColor: _neonRed);
      return;
    }
    final String targetUid = _resolveVerifiedTargetUid();
    if (targetUid.isEmpty) {
      _showFlyBanner('找不到帳號資料', accentColor: _neonRed);
      return;
    }
    final String targetDisplayName = _resolveTargetDisplayName();
    final bool isReapplyFromDeleted =
        _relationStatus == 'deleted' || _wasFormerFriend;
    final bool isVip = _profileData['isMonthlyCardActive'] == true;
    final String avatarUrl = _resolveTargetAvatarUrl(isVip);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isReapplyFromDeleted ? '重新申請好友（曾是好友）' : '申請好友',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '確定要向「$targetDisplayName」提出 30 天好友申請嗎？',
              style: const TextStyle(
                color: Color(0xFFFFD700),
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                height: 1.45,
              ),
            ),
            if (isReapplyFromDeleted) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '💡 您與 $targetDisplayName 曾是好友（30天好友期已結束），再次申請可續接緣分。',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _neonBlue),
            onPressed: () {
              final bool nextFormer =
                  _relationStatus == 'deleted' || _wasFormerFriend;
              Navigator.pop(dialogContext);
              setState(() {
                _wasFormerFriend = nextFormer;
                _relationStatus = 'applied';
              });
              _shared.recordSentFriendRequest(
                targetUid: targetUid,
                targetName: targetDisplayName,
                wasFormerFriend: nextFormer,
                avatarUrl: avatarUrl,
              );
              _hasMutatedRelation = true;
              _syncFriendRelationToSupabase(
                status: 'pending',
                wasFormerFriend: nextFormer,
                isRespondingToIncoming: false,
              );
              if (!_isDisposed && mounted) {
                _showFlyBanner('已送出好友申請', accentColor: _neonBlue);
              }
            },
            child: const Text(
              '確定申請',
              style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTargetPhotoSlot(Color cardBg, int slotIndex, bool isVip) {
    final bool isUnlocked = slotIndex < 2 || isVip;
    final String url = (slotIndex < _targetProfilePhotos.length)
        ? (_targetProfilePhotos[slotIndex] ?? '').toString().trim()
        : '';
    final bool hasPhoto = isUnlocked && url.isNotEmpty;
    return GestureDetector(
      onTap: () => _openPhotoGalleryViewer(slotIndex, isVip),
      child: Container(
        width: 42,
        height: 42,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: isUnlocked ? cardBg : Colors.black38,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.white10),
        ),
        child: hasPhoto
            ? CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                memCacheWidth: 240,
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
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
    );
  }

  String _buildFriendStatusBadgeText() {
    if (_isBlacklistedUser) return '已拉黑';
    if (_isBlockedUser) return '已封鎖';
    if (_relationStatus == 'friend') return '好友（30天有效）';
    if (_relationStatus == 'applied') {
      return _wasFormerFriend ? '已申請 · 曾是好友' : '已申請 · 審核中';
    }
    if (_relationStatus == 'received') {
      return _wasFormerFriend ? '被申請 · 曾是好友' : '被申請 · 待確認';
    }
    if (_relationStatus == 'deleted' || _wasFormerFriend) {
      return '已刪除 · 曾是好友';
    }
    return '陌生人';
  }

  Widget _buildSingleInterestsBlock(Color cardBg, List interestCategories) {
    if (interestCategories.isEmpty || !_targetShowInterestTags) {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _neonBlue.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '愛好標籤',
            style: TextStyle(
                color: _neonBlue, fontSize: 16, fontWeight: _thinWeight),
          ),
          const SizedBox(height: 12),
          for (var catMap in interestCategories)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 106,
                    child: Text(
                      ((catMap as Map)['category'] ?? '').toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: _thinWeight,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        for (var it in (((catMap)['items'] as List?) ?? []))
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                _cleanAssetPath(
                                  ((it as Map)['icon'] ??
                                          'assets/images/food/fine_western_food.png')
                                      .toString(),
                                ),
                                width: 18,
                                height: 18,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const Icon(
                                    Icons.star,
                                    size: 16,
                                    color: _neonBlue),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                (it['title'] ?? '').toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecentOnlySection(Color cardBg) {
    final Map? firstEvent =
        _targetRecentEvents.isNotEmpty && _targetRecentEvents.first is Map
            ? _targetRecentEvents.first as Map
            : null;
    final String recentTitle =
        (firstEvent?['title'] ?? _profileData['recentEventTitle'] ?? '')
            .toString();
    final String recentTime =
        (firstEvent?['time'] ?? _profileData['recentEventTime'] ?? '')
            .toString();
    final String recentVenue =
        (firstEvent?['venue'] ?? _profileData['recentEventVenue'] ?? '')
            .toString();
    final String recentHostImg = (firstEvent?['hostImage'] ??
            firstEvent?['coverUrl'] ??
            _profileData['recentEventHostImage'] ??
            '')
        .toString();
    return ProfileActivityInterestsTabsSection(
      tabController: _sectionTabController,
      primaryColor: _neonBlue,
      cardBg: cardBg,
      recentEventTitle: recentTitle,
      recentEventTime: recentTime,
      recentEventVenue: recentVenue,
      recentEventHostImage: recentHostImg,
      recentEventPromoTitle:
          (_profileData['recentEventPromoTitle'] ?? '活動短片介紹').toString(),
      recentEventSubIcon:
          (_profileData['recentEventSubIcon'] ?? '').toString(),
      recentEventsList: _targetRecentEvents,
      ownPostsList: const [],
      activityVideosList: const [],
      bookmarkedVideosList: const [],
      likedPostsList: const [],
      interestCategories: const [],
      showActivityRecord: _targetShowActivityRecord,
      showInterestTags: false,
      showBottomTabs: false,
      isSelf: false,
      isFriend: _isFriend || !_targetPrivateDynamicForNonFriends,
      isPrivateDynamicForNonFriends: _targetPrivateDynamicForNonFriends,
      onApplyFriendship: () => _applyForFriendship(context),
    );
  }

  Widget _buildBottomTabsOnlySection(Color cardBg, List interestCategories) {
    final int tabIdx = _sectionTabController.index;
    final Color tabColor =
        (tabIdx == 1 || tabIdx == 2) ? _neonYellow : _neonBlue;
    return ProfileActivityInterestsTabsSection(
      tabController: _sectionTabController,
      primaryColor: tabColor,
      cardBg: cardBg,
      recentEventTitle: '',
      recentEventTime: '',
      recentEventVenue: '',
      recentEventHostImage: '',
      recentEventPromoTitle: '',
      recentEventSubIcon: '',
      recentEventsList: const [],
      ownPostsList: _targetOwnPosts,
      activityVideosList: _targetActivityVideos.isNotEmpty
          ? _targetActivityVideos
          : _targetRecentEvents,
      bookmarkedVideosList: _targetBookmarkedVideos,
      likedPostsList: _targetLikedPosts,
      interestCategories: interestCategories,
      showActivityRecord: false,
      showInterestTags: false,
      showBottomTabs: _targetShowBottomTabs,
      isSelf: false,
      isFriend: _isFriend || !_targetPrivateDynamicForNonFriends,
      isPrivateDynamicForNonFriends: _targetPrivateDynamicForNonFriends,
      onApplyFriendship: () => _applyForFriendship(context),
    );
  }

  Widget _buildLocalTechFlyBannerLayer() {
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
              final double plateT =
                  Interval(0.0, 0.85, curve: Curves.easeOutCubic)
                      .transform(enterP);
              final double textT =
                  Interval(0.20, 1.0, curve: Curves.easeOutCubic)
                      .transform(enterP);
              plateX = screenW * (1.0 - plateT);
              textX = screenW * (1.0 - textT);
              plateOpacity = (enterP * 2.5).clamp(0.0, 1.0);
              textOpacity = (textT * 2.0).clamp(0.0, 1.0);
            } else {
              final double textOutT =
                  Interval(0.0, 0.75, curve: Curves.easeInCubic)
                      .transform(exitP);
              final double plateOutT =
                  Interval(0.25, 1.0, curve: Curves.easeInCubic)
                      .transform(exitP);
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
                          progress: !_bannerExiting
                              ? enterP
                              : (0.5 + exitP * 0.5),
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
                                color:
                                    _bannerAccentColor.withValues(alpha: 0.88),
                                width: 1.2,
                              ),
                              bottom: BorderSide(
                                color:
                                    _bannerAccentColor.withValues(alpha: 0.88),
                                width: 1.2,
                              ),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    _bannerAccentColor.withValues(alpha: 0.25),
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
                            padding: const EdgeInsets.symmetric(horizontal: 20),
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

  Widget _buildStatColumn(String label, dynamic count, {String? tooltip}) {
    final Widget textWidget = Text(
      '$label\n$count',
      style: const TextStyle(
        color: _neonBlue,
        fontSize: 11,
        height: 1.3,
        fontWeight: _thinWeight,
      ),
      textAlign: TextAlign.center,
    );
    if (tooltip == null) return textWidget;
    return Tooltip(
      message: tooltip,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E26),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white24),
      ),
      textStyle: const TextStyle(
          color: Colors.white, fontSize: 11, fontWeight: _thinWeight),
      child: MouseRegion(cursor: SystemMouseCursors.click, child: textWidget),
    );
  }

  Widget _buildRightGenderStyleVideoSlot() {
    final String coverAsset = _targetFashionCover.trim().isNotEmpty
        ? _targetFashionCover.trim()
        : 'assets/images/dress_shop.jpg';
    final bool isMale = (_profileData['gender'] ?? '男').toString().trim() == '男';
    final String ownerTitle = isMale ? '他的造型' : '她的造型';
    final AvatarConfig displayConfig = _targetAvatarConfig ??
        AvatarConfig(
          gender: isMale ? AvatarGender.male : AvatarGender.female,
          stageTheme: AvatarCatalog.stageThemeFromLegacyAsset(coverAsset),
        );
    return AvatarProfileCoverPane(
      config: displayConfig,
      height: 412,
      borderRadius: 14,
      borderColor: _neonBlue.withValues(alpha: 0.30),
      topOverlay: Padding(
        padding: const EdgeInsets.only(top: 12, left: 10, right: 10),
        child: Text(
          ownerTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w400,
            letterSpacing: 1.2,
            shadows: [
              Shadow(
                color: _neonBlue.withValues(alpha: 0.85),
                blurRadius: 10,
              ),
            ],
          ),
        ),
      ),
      bottomOverlay: IgnorePointer(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12, left: 8, right: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: _neonBlue.withValues(alpha: 0.45),
                width: 0.9,
              ),
            ),
            child: const Text(
              '點擊互動 ✨',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 10.5,
                fontWeight: _thinWeight,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color darkBg = Colors.black;
    const Color cardBg = Color(0xFF1E1E26);
    final String displayTitleName = _resolveTargetDisplayName();
    final String memberCode =
        (_profileData['memberCode'] ?? widget.userName).toString();
    final String regionText = (_profileData['regionText'] ?? '香港').toString();
    final String bioText = (_profileData['bio'] ?? '').toString();
    final bool isMonthlyCardActive =
        _profileData['isMonthlyCardActive'] == true;
    final int monthlyCardDays = (_profileData['monthlyCardDays'] as int?) ??
        (isMonthlyCardActive ? 30 : 0);
    final bool isMale = (_profileData['gender'] ?? '男').toString() == '男';
    final String displayAvatarUrl = _resolveTargetAvatarUrl(isMonthlyCardActive);
    final List interestCategories =
        (_profileData['interestCategories'] as List?) ?? [];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _popWithResult();
      },
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: Stack(
          children: [
            Scaffold(
              backgroundColor: darkBg,
              appBar: AppBar(
                backgroundColor: darkBg,
                elevation: 0,
                leading: IconButton(
                  icon: const FaIcon(
                    FontAwesomeIcons.arrowLeft,
                    color: Colors.white,
                    size: 16,
                  ),
                  onPressed: _popWithResult,
                ),
                title: Text(
                  displayTitleName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: _thinWeight,
                  ),
                ),
                actions: [
                  PopupMenuButton<String>(
                    color: const Color(0xFF1E1E26),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: _neonBlue.withValues(alpha: 0.35)),
                    ),
                    icon: const Icon(Icons.settings_outlined,
                        color: Colors.white70, size: 20),
                    tooltip: '設定',
                    onSelected: (value) {
                      if (value == 'block') {
                        _toggleBlockTargetUser();
                      } else if (value == 'blacklist') {
                        _confirmAndExecuteBlacklist();
                      } else if (value == 'report') {
                        _openReportTargetUserDialog();
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        value: 'block',
                        child: Text(
                          _isBlockedUser ? '解除封鎖' : '封鎖',
                          style: TextStyle(
                            color: _isBlockedUser ? _neonYellow : Colors.white,
                            fontSize: 13,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'blacklist',
                        child: Text(
                          _isBlacklistedUser ? '取消拉黑' : '拉黑',
                          style: TextStyle(
                            color:
                                _isBlacklistedUser ? _neonYellow : Colors.white,
                            fontSize: 13,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ),
                      const PopupMenuItem<String>(
                        value: 'report',
                        child: Text(
                          '檢舉',
                          style: TextStyle(
                            color: _neonRed,
                            fontSize: 13,
                            fontWeight: _thinWeight,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 6),
                ],
              ),
              body: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _buildProfileCircleAvatar(
                            displayAvatarUrl: displayAvatarUrl,
                            isDynamic: isMonthlyCardActive &&
                                _targetActiveAvatarType == 'dynamic' &&
                                _targetDynamicAvatarUrl.trim().isNotEmpty &&
                                displayAvatarUrl.trim() ==
                                    _targetDynamicAvatarUrl.trim(),
                            diameter: 60,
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
                                    Flexible(
                                      child: Text(
                                        displayTitleName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: _thinWeight,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white12,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        _buildFriendStatusBadgeText(),
                                        style: const TextStyle(
                                          color: Color(0xFFFFD700),
                                          fontSize: 10,
                                          fontWeight: _thinWeight,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '會員ID: $memberCode · $regionText',
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                    fontWeight: _thinWeight,
                                  ),
                                ),
                              ],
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
                                Wrap(
                                  spacing: 20,
                                  children: [
                                    _buildStatColumn(
                                        '關注', _profileData['followingCount']),
                                    _buildStatColumn(
                                        '好友', _profileData['friendCount']),
                                    _buildStatColumn(
                                        '粉絲', _profileData['followerCount']),
                                    _buildStatColumn(
                                      '組局',
                                      _profileData['hostedCount'],
                                      tooltip: '發起組局累積計入',
                                    ),
                                    _buildStatColumn(
                                      '參與',
                                      _profileData['joinedCount'],
                                      tooltip: '加入組局累積計入',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 90,
                                      child: Column(
                                        children: [
                                          Row(
                                            children: [
                                              _buildTargetPhotoSlot(
                                                  cardBg, 0, isMonthlyCardActive),
                                              const SizedBox(width: 6),
                                              _buildTargetPhotoSlot(
                                                  cardBg, 1, isMonthlyCardActive),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              _buildTargetPhotoSlot(
                                                  cardBg, 2, isMonthlyCardActive),
                                              const SizedBox(width: 6),
                                              _buildTargetPhotoSlot(
                                                  cardBg, 3, isMonthlyCardActive),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            bioText.isNotEmpty
                                                ? bioText
                                                : _defaultEmptyBio,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 12,
                                              height: 1.3,
                                              fontWeight: _thinWeight,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              const Text(
                                                '月卡還剩 ',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: _thinWeight,
                                                ),
                                              ),
                                              Text(
                                                '$monthlyCardDays',
                                                style: const TextStyle(
                                                  color: Color(0xFFFFD700),
                                                  fontSize: 13,
                                                  fontWeight: _thinWeight,
                                                ),
                                              ),
                                              const Text(
                                                ' 天',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: _thinWeight,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          if (_showBirthdayToViewer) ...[
                                            Text(
                                              '出生日期 : ${_profileData['birthday']}',
                                              style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 11,
                                                  fontWeight: _thinWeight),
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              children: [
                                                Text(
                                                  '星座 : ${_profileData['zodiacSign']}',
                                                  style: const TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 11,
                                                      fontWeight: _thinWeight),
                                                ),
                                                const SizedBox(width: 14),
                                                Text(
                                                  '生肖 : ${_profileData['chineseZodiac']}',
                                                  style: const TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 11,
                                                      fontWeight: _thinWeight),
                                                ),
                                              ],
                                            ),
                                          ] else ...[
                                            const Text(
                                              '🔒 出生日期與生肖已依隱私設定隱藏',
                                              style: TextStyle(
                                                color: Colors.white38,
                                                fontSize: 10.5,
                                                fontWeight: _thinWeight,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                _buildTargetMbtiAndUpcomingSection(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 4,
                            child: _buildRightGenderStyleVideoSlot(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildRecentOnlySection(cardBg),
                      const SizedBox(height: 16),
                      _buildSingleInterestsBlock(cardBg, interestCategories),
                      const SizedBox(height: 16),
                      _buildBottomTabsOnlySection(cardBg, interestCategories),
                      const SizedBox(height: 96),
                    ],
                  ),
                ),
              ),
              bottomSheet: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  border: const Border(top: BorderSide(color: Colors.white10)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: (_isBlockedUser || _isBlacklistedUser)
                                ? Colors.white24
                                : (_isFollowing ? Colors.white54 : _neonBlue),
                          ),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: (_isBlockedUser || _isBlacklistedUser)
                            ? () =>
                                _showFlyBanner('受限中無法關注', accentColor: _neonRed)
                            : () => _toggleFollowIndependent(context),
                        child: Text(
                          (_isBlockedUser || _isBlacklistedUser)
                              ? '不可關注'
                              : (_isFollowing ? '取消關注' : '去關注'),
                          style: TextStyle(
                            color: (_isBlockedUser || _isBlacklistedUser)
                                ? Colors.white38
                                : (_isFollowing ? Colors.white70 : _neonBlue),
                            fontWeight: _thinWeight,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: _relationStatus == 'received' &&
                              !_isBlockedUser &&
                              !_isBlacklistedUser
                          ? 2
                          : 1,
                      child: _buildRelationActionButton(context),
                    ),
                  ],
                ),
              ),
            ),
            _buildLocalTechFlyBannerLayer(),
          ],
        ),
      ),
    );
  }

  Widget _buildRelationActionButton(BuildContext context) {
    if (_isBlacklistedUser || _isBlockedUser) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.white24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onPressed: () => _showFlyBanner(
          _isBlacklistedUser ? '已拉黑不可聊' : '已封鎖不可聊',
          accentColor: _neonRed,
        ),
        child: Text(
          _isBlacklistedUser ? '已拉黑 (受限)' : '已封鎖 (受限)',
          style: const TextStyle(
            color: Colors.white38,
            fontWeight: _thinWeight,
            fontSize: 12,
          ),
        ),
      );
    }
    final String targetDisplayName = _resolveTargetDisplayName();
    final String targetUid = _resolveVerifiedTargetUid();
    if (_relationStatus == 'applied') {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFFFFD700)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onPressed: () => _cancelAppliedRequest(context),
        child: const Text(
          '已申請 · 取消',
          style: TextStyle(
            color: Color(0xFFFFD700),
            fontWeight: _thinWeight,
            fontSize: 12,
          ),
        ),
      );
    }
    if (_relationStatus == 'received') {
      return Row(
        children: [
          Expanded(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFD700),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => _acceptReceivedRequest(context),
              child: const Text(
                '同意申請',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: _thinWeight,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.white38),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => _rejectReceivedRequest(context),
              child: const Text(
                '拒絕',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: _thinWeight,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      );
    }
    if (_relationStatus == 'friend') {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.white38),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onPressed: () {
          _shared.notifyStateChanged();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatDetailScreen(
                chatTitle: targetDisplayName,
                targetUid: targetUid,
              ),
            ),
          ).then((_) {
            if (!_isDisposed && mounted) _shared.notifyStateChanged();
          });
        },
        child: const Text(
          '進入聊天',
          style: TextStyle(
            color: Colors.white,
            fontWeight: _thinWeight,
            fontSize: 12.5,
          ),
        ),
      );
    }
    final bool isFromDeleted = _relationStatus == 'deleted';
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        side: BorderSide(
          color: isFromDeleted ? const Color(0xFFFFD700) : Colors.white38,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      onPressed: () => _applyForFriendship(context),
      child: Text(
        isFromDeleted ? '重新申請' : '申請好友',
        style: TextStyle(
          color: isFromDeleted ? const Color(0xFFFFD700) : Colors.white,
          fontWeight: _thinWeight,
          fontSize: 12.5,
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