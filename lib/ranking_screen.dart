import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'app_shared_state.dart';
import 'chat_detail_screen.dart';
import 'group_detail_screen.dart';
import 'other_user_profile_screen.dart';

// -----------------------------------------------------------------------------
// 排行榜頁面 (ranking_screen.dart) - 邏輯收口完整版
// Top 10 + 頂部 8 顆按鈕閃白光後黑字白影底 + 前三名圈外光暈 + 接後台預留版
// -----------------------------------------------------------------------------
class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key});

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  final AppSharedState _shared = AppSharedState.instance;

  String _selectedBoard = '帝王榜'; // '帝王榜', '氣質榜', '熱鬧榜', '群主榜'
  String _selectedPeriod = '本年'; // '今日', '本周', '本月', '本年'
  String _selectedRegion = '雙城'; // '雙城', '香港', '深圳'

  final List _boards = ['帝王榜', '氣質榜', '熱鬧榜', '群主榜'];
  final List _periods = ['今日', '本周', '本月', '本年'];
  final List _regions = ['雙城', '香港', '深圳'];

  String get _currentUserId => _shared.currentUserId;

  String _getBoardRuleDesc() {
    if (_selectedBoard == '帝王榜') {
      return '私聊、群組、好友主頁及加好友成功通過之送禮皆計入積分；本年榜首榮膺「一帝」';
    }
    if (_selectedBoard == '氣質榜') {
      return '群組收禮以掃碼簽到作準，好友以接受申請作準；本年榜首榮膺「第一男神/女神」';
    }
    if (_selectedBoard == '熱鬧榜') {
      return '以群組訊息數量計算熱鬧積分；本年榜首榮膺區域熱鬧霸主';
    }
    return '以群主發起活動之參加人數計算排名；本年榜首榮膺「第一群主」';
  }

  int _getPeriodMultiplier() {
    if (_selectedPeriod == '本周') return 5;
    if (_selectedPeriod == '本月') return 18;
    if (_selectedPeriod == '本年') return 95;
    return 1;
  }

  String _getUnitText() {
    if (_selectedBoard == '群主榜') return '人參加';
    return '分';
  }

  String _getAnnualTitleBadge(String region) {
    final String regLabel = region == '深圳' ? '深圳' : '香港';
    if (_selectedBoard == '群主榜') {
      return '$regLabel第一群主';
    }
    if (_selectedBoard == '氣質榜') {
      return '$regLabel第一男神/女神';
    }
    if (_selectedBoard == '帝王榜') {
      return '$regLabel一帝';
    }
    return '$regLabel熱鬧之冠';
  }

  String _formatNumber(int value) {
    final str = value.toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buffer.write(',');
      }
    }
    return buffer.toString().split('').reversed.join();
  }

  List _buildBoardItemsForRegion({
    required String board,
    required String region,
    required int mult,
  }) {
    if (board == '帝王榜') {
      if (region == '香港') {
        return [
          {'userId': 'user_chahua_001', 'name': '茶花 🤍', 'region': '香港', 'slogan': '三分天下', 'subtitle': '尖沙咀·私聊與群組送禮', 'score': 3800 * mult, 'isGroupTarget': false},
          {'userId': 'u_206', 'name': 'Roy', 'region': '香港', 'slogan': '微醺豪氣', 'subtitle': '香港·加好友通過送禮', 'score': 2650 * mult, 'isGroupTarget': false},
          {'userId': 'u_208', 'name': 'C霖', 'region': '香港', 'slogan': '夜場常客', 'subtitle': '香港·私聊心意送禮', 'score': 1480 * mult, 'isGroupTarget': false},
          {'userId': 'u_213', 'name': '阿初', 'region': '香港', 'slogan': '', 'subtitle': '香港·好友申請送禮', 'score': 1260 * mult, 'isGroupTarget': false},
          {'userId': 'u_215', 'name': '小颯', 'region': '香港', 'slogan': '', 'subtitle': '香港·夜場聚會送禮', 'score': 980 * mult, 'isGroupTarget': false},
          {'userId': 'u_217', 'name': 'Mino', 'region': '香港', 'slogan': '', 'subtitle': '香港·粵語歌友會送禮', 'score': 740 * mult, 'isGroupTarget': false},
          {'userId': 'u_hk_7', 'name': '阿朗', 'region': '香港', 'slogan': '', 'subtitle': '旺角·清吧組局送禮', 'score': 690 * mult, 'isGroupTarget': false},
          {'userId': 'u_hk_8', 'name': 'Kenji', 'region': '香港', 'slogan': '', 'subtitle': '銅鑼灣·品酒局送禮', 'score': 610 * mult, 'isGroupTarget': false},
          {'userId': 'u_hk_9', 'name': 'Bobo', 'region': '香港', 'slogan': '', 'subtitle': '尖沙咀·派對互動送禮', 'score': 540 * mult, 'isGroupTarget': false},
          {'userId': 'u_hk_10', 'name': 'Leo', 'region': '香港', 'slogan': '', 'subtitle': '沙田·好友主頁送禮', 'score': 480 * mult, 'isGroupTarget': false},
        ];
      }
      if (region == '深圳') {
        return [
          {'userId': 'u_205', 'name': '发财', 'region': '深圳', 'slogan': '無獨有偶', 'subtitle': '深圳·好友主頁與群內送禮', 'score': 3420 * mult, 'isGroupTarget': false},
          {'userId': 'u_207', 'name': '陈总', 'region': '深圳', 'slogan': '福田豪客', 'subtitle': '深圳·群組派對送禮', 'score': 1920 * mult, 'isGroupTarget': false},
          {'userId': 'u_214', 'name': '阿江', 'region': '深圳', 'slogan': '南山老友', 'subtitle': '深圳·組局現場送禮', 'score': 1120 * mult, 'isGroupTarget': false},
          {'userId': 'u_216', 'name': 'Kayla', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·美食搭子送禮', 'score': 860 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_5', 'name': '阿豪', 'region': '深圳', 'slogan': '', 'subtitle': '福田·歡唱局送禮', 'score': 770 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_6', 'name': 'Vivi', 'region': '深圳', 'slogan': '', 'subtitle': '南山·探店互動送禮', 'score': 680 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_7', 'name': '強哥', 'region': '深圳', 'slogan': '', 'subtitle': '羅湖·好友申請送禮', 'score': 620 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_8', 'name': 'Yuki', 'region': '深圳', 'slogan': '', 'subtitle': '龍華·聚會現場送禮', 'score': 550 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_9', 'name': '阿俊', 'region': '深圳', 'slogan': '', 'subtitle': '寶安·桌遊局送禮', 'score': 490 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_10', 'name': 'Sora', 'region': '深圳', 'slogan': '', 'subtitle': '光明·搭子互動送禮', 'score': 430 * mult, 'isGroupTarget': false},
        ];
      }
      return [
        {'userId': 'user_chahua_001', 'name': '茶花 🤍', 'region': '香港', 'slogan': '三分天下', 'subtitle': '尖沙咀·私聊與群組送禮', 'score': 3800 * mult, 'isGroupTarget': false},
        {'userId': 'u_205', 'name': '发财', 'region': '深圳', 'slogan': '無獨有偶', 'subtitle': '深圳·好友主頁與群內送禮', 'score': 3420 * mult, 'isGroupTarget': false},
        {'userId': 'u_206', 'name': 'Roy', 'region': '香港', 'slogan': '微醺豪氣', 'subtitle': '香港·加好友通過送禮', 'score': 2650 * mult, 'isGroupTarget': false},
        {'userId': 'u_207', 'name': '陈总', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·群組派對送禮', 'score': 1920 * mult, 'isGroupTarget': false},
        {'userId': 'u_208', 'name': 'C霖', 'region': '香港', 'slogan': '', 'subtitle': '香港·私聊心意送禮', 'score': 1480 * mult, 'isGroupTarget': false},
        {'userId': 'u_213', 'name': '阿初', 'region': '香港', 'slogan': '', 'subtitle': '香港·好友申請送禮', 'score': 1260 * mult, 'isGroupTarget': false},
        {'userId': 'u_214', 'name': '阿江', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·組局現場送禮', 'score': 1120 * mult, 'isGroupTarget': false},
        {'userId': 'u_215', 'name': '小颯', 'region': '香港', 'slogan': '', 'subtitle': '香港·夜場聚會送禮', 'score': 980 * mult, 'isGroupTarget': false},
        {'userId': 'u_216', 'name': 'Kayla', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·美食搭子送禮', 'score': 860 * mult, 'isGroupTarget': false},
        {'userId': 'u_217', 'name': 'Mino', 'region': '香港', 'slogan': '', 'subtitle': '香港·粵語歌友會送禮', 'score': 740 * mult, 'isGroupTarget': false},
      ];
    }

    if (board == '氣質榜') {
      if (region == '香港') {
        return [
          {'userId': 'u_201', 'name': 'Miko 🌸', 'region': '香港', 'slogan': '風華絕代', 'subtitle': '香港·簽到解鎖與好友收禮', 'score': 4200 * mult, 'isGroupTarget': false},
          {'userId': 'u_210', 'name': 'Maggie', 'region': '香港', 'slogan': '優雅格調', 'subtitle': '香港·好友申請通過收禮', 'score': 2580 * mult, 'isGroupTarget': false},
          {'userId': 'u_212', 'name': 'Czy', 'region': '香港', 'slogan': '甜美知性', 'subtitle': '香港·私聊與好友收禮', 'score': 1340 * mult, 'isGroupTarget': false},
          {'userId': 'u_219', 'name': '小彩雲', 'region': '香港', 'slogan': '', 'subtitle': '香港·常聚活動收禮', 'score': 1050 * mult, 'isGroupTarget': false},
          {'userId': 'u_221', 'name': 'Mia', 'region': '香港', 'slogan': '', 'subtitle': '香港·主頁好友收禮', 'score': 810 * mult, 'isGroupTarget': false},
          {'userId': 'u_hk_q6', 'name': 'Chloe', 'region': '香港', 'slogan': '', 'subtitle': '尖沙咀·微醺聚會收禮', 'score': 660 * mult, 'isGroupTarget': false},
          {'userId': 'u_hk_q7', 'name': 'Yoyo', 'region': '香港', 'slogan': '', 'subtitle': '銅鑼灣·下午茶收禮', 'score': 590 * mult, 'isGroupTarget': false},
          {'userId': 'u_hk_q8', 'name': 'Iris', 'region': '香港', 'slogan': '', 'subtitle': '旺角·歌友局收禮', 'score': 520 * mult, 'isGroupTarget': false},
          {'userId': 'u_hk_q9', 'name': 'Nana', 'region': '香港', 'slogan': '', 'subtitle': '中環·品酒夜收禮', 'score': 460 * mult, 'isGroupTarget': false},
          {'userId': 'u_hk_q10', 'name': 'Bella', 'region': '香港', 'slogan': '', 'subtitle': '沙田·好友互動收禮', 'score': 410 * mult, 'isGroupTarget': false},
        ];
      }
      if (region == '深圳') {
        return [
          {'userId': 'u_209', 'name': '小小', 'region': '深圳', 'slogan': '氣質出眾', 'subtitle': '深圳·活動簽到收禮已解封', 'score': 3690 * mult, 'isGroupTarget': false},
          {'userId': 'u_211', 'name': 'Hebe', 'region': '深圳', 'slogan': '清新脫俗', 'subtitle': '深圳·群組簽到收禮已解封', 'score': 1890 * mult, 'isGroupTarget': false},
          {'userId': 'u_218', 'name': '靜靜', 'region': '深圳', 'slogan': '溫婉大方', 'subtitle': '深圳·摯友互動收禮', 'score': 1190 * mult, 'isGroupTarget': false},
          {'userId': 'u_220', 'name': '慈仙子', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·派對簽到收禮', 'score': 920 * mult, 'isGroupTarget': false},
          {'userId': 'u_222', 'name': 'Coco', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·午茶組局收禮', 'score': 700 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_q6', 'name': '安安', 'region': '深圳', 'slogan': '', 'subtitle': '福田·歡唱局收禮', 'score': 640 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_q7', 'name': '晴晴', 'region': '深圳', 'slogan': '', 'subtitle': '南山·探店局收禮', 'score': 580 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_q8', 'name': '糖糖', 'region': '深圳', 'slogan': '', 'subtitle': '羅湖·好友申請收禮', 'score': 510 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_q9', 'name': '琪琪', 'region': '深圳', 'slogan': '', 'subtitle': '龍華·活動簽到收禮', 'score': 450 * mult, 'isGroupTarget': false},
          {'userId': 'u_sz_q10', 'name': '艾米', 'region': '深圳', 'slogan': '', 'subtitle': '寶安·搭子互動收禮', 'score': 390 * mult, 'isGroupTarget': false},
        ];
      }
      return [
        {'userId': 'u_201', 'name': 'Miko 🌸', 'region': '香港', 'slogan': '風華絕代', 'subtitle': '香港·簽到解鎖與好友收禮', 'score': 4200 * mult, 'isGroupTarget': false},
        {'userId': 'u_209', 'name': '小小', 'region': '深圳', 'slogan': '氣質出眾', 'subtitle': '深圳·活動簽到收禮已解封', 'score': 3690 * mult, 'isGroupTarget': false},
        {'userId': 'u_210', 'name': 'Maggie', 'region': '香港', 'slogan': '優雅格調', 'subtitle': '香港·好友申請通過收禮', 'score': 2580 * mult, 'isGroupTarget': false},
        {'userId': 'u_211', 'name': 'Hebe', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·群組簽到收禮已解封', 'score': 1890 * mult, 'isGroupTarget': false},
        {'userId': 'u_212', 'name': 'Czy', 'region': '香港', 'slogan': '', 'subtitle': '香港·私聊與好友收禮', 'score': 1340 * mult, 'isGroupTarget': false},
        {'userId': 'u_218', 'name': '靜靜', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·摯友互動收禮', 'score': 1190 * mult, 'isGroupTarget': false},
        {'userId': 'u_219', 'name': '小彩雲', 'region': '香港', 'slogan': '', 'subtitle': '香港·常聚活動收禮', 'score': 1050 * mult, 'isGroupTarget': false},
        {'userId': 'u_220', 'name': '慈仙子', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·派對簽到收禮', 'score': 920 * mult, 'isGroupTarget': false},
        {'userId': 'u_221', 'name': 'Mia', 'region': '香港', 'slogan': '', 'subtitle': '香港·主頁好友收禮', 'score': 810 * mult, 'isGroupTarget': false},
        {'userId': 'u_222', 'name': 'Coco', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·午茶組局收禮', 'score': 700 * mult, 'isGroupTarget': false},
      ];
    }

    if (board == '熱鬧榜') {
      if (region == '香港') {
        return [
          {'userId': 'g_502', 'name': '茶花微醺局', 'region': '香港', 'slogan': '夜色狂歡', 'subtitle': '香港·尖沙咀 赫德道', 'score': 4620 * mult, 'isGroupTarget': true},
          {'userId': 'g_506', 'name': '銅鑼灣清吧微醺夜', 'region': '香港', 'slogan': '微醺氛圍', 'subtitle': '香港·銅鑼灣 謝斐道', 'score': 1720 * mult, 'isGroupTarget': true},
          {'userId': 'g_508', 'name': '旺角深夜食堂團', 'region': '香港', 'slogan': '宵夜熱聊', 'subtitle': '香港·旺角 通菜街', 'score': 1380 * mult, 'isGroupTarget': true},
          {'userId': 'g_510', 'name': '中環品酒交流會', 'region': '香港', 'slogan': '', 'subtitle': '香港·中環 蘭桂坊', 'score': 1060 * mult, 'isGroupTarget': true},
          {'userId': 'g_hk_5', 'name': '尖沙咀粵語K歌團', 'region': '香港', 'slogan': '', 'subtitle': '香港·尖沙咀 金巴利道', 'score': 920 * mult, 'isGroupTarget': true},
          {'userId': 'g_hk_6', 'name': '沙田週末行山搭子', 'region': '香港', 'slogan': '', 'subtitle': '香港·新界 沙田', 'score': 810 * mult, 'isGroupTarget': true},
          {'userId': 'g_hk_7', 'name': '旺角德州撲克歡樂局', 'region': '香港', 'slogan': '', 'subtitle': '香港·旺角 彌敦道', 'score': 730 * mult, 'isGroupTarget': true},
          {'userId': 'g_hk_8', 'name': '灣仔精釀啤酒夜', 'region': '香港', 'slogan': '', 'subtitle': '香港·灣仔 駱克道', 'score': 650 * mult, 'isGroupTarget': true},
          {'userId': 'g_hk_9', 'name': '大埔單車咖啡局', 'region': '香港', 'slogan': '', 'subtitle': '香港·新界 大埔', 'score': 580 * mult, 'isGroupTarget': true},
          {'userId': 'g_hk_10', 'name': '元朗燒烤夜聊局', 'region': '香港', 'slogan': '', 'subtitle': '香港·新界 元朗', 'score': 510 * mult, 'isGroupTarget': true},
        ];
      }
      if (region == '深圳') {
        return [
          {'userId': 'g_501', 'name': '中秋福田唱歌 🎤', 'region': '深圳', 'slogan': '聲震福田', 'subtitle': '深圳·福田 安密公館', 'score': 5261 * mult, 'isGroupTarget': true},
          {'userId': 'g_503', 'name': '粵語經典唱歌 🎵', 'region': '深圳', 'slogan': '金曲不眠', 'subtitle': '深圳·羅湖 東門', 'score': 3890 * mult, 'isGroupTarget': true},
          {'userId': 'g_504', 'name': '南山美食搭子', 'region': '深圳', 'slogan': '吃貨聚集', 'subtitle': '深圳·南山 海岸城', 'score': 2450 * mult, 'isGroupTarget': true},
          {'userId': 'g_505', 'name': '深圳 50人即時聊天室', 'region': '深圳', 'slogan': '', 'subtitle': '全城即時交流群', 'score': 1980 * mult, 'isGroupTarget': true},
          {'userId': 'g_507', 'name': '寶安週末桌遊局', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·寶安 壹方城', 'score': 1540 * mult, 'isGroupTarget': true},
          {'userId': 'g_509', 'name': '龍華羽毛球挑戰局', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·龍華 民治', 'score': 1210 * mult, 'isGroupTarget': true},
          {'userId': 'g_sz_7', 'name': '福田酒吧微醺夜聊', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·福田 購物公園', 'score': 940 * mult, 'isGroupTarget': true},
          {'userId': 'g_sz_8', 'name': '南山科技園下班局', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·南山 科技園', 'score': 820 * mult, 'isGroupTarget': true},
          {'userId': 'g_sz_9', 'name': '羅湖宵夜串燒團', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·羅湖 蔡屋圍', 'score': 710 * mult, 'isGroupTarget': true},
          {'userId': 'g_sz_10', 'name': '大鵬海邊露營搭子', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·大鵬 較場尾', 'score': 630 * mult, 'isGroupTarget': true},
        ];
      }
      return [
        {'userId': 'g_501', 'name': '中秋福田唱歌 🎤', 'region': '深圳', 'slogan': '聲震福田', 'subtitle': '深圳·福田 安密公館', 'score': 5261 * mult, 'isGroupTarget': true},
        {'userId': 'g_502', 'name': '茶花微醺局', 'region': '香港', 'slogan': '夜色狂歡', 'subtitle': '香港·尖沙咀 赫德道', 'score': 4620 * mult, 'isGroupTarget': true},
        {'userId': 'g_503', 'name': '粵語經典唱歌 🎵', 'region': '深圳', 'slogan': '金曲不眠', 'subtitle': '深圳·羅湖 東門', 'score': 3890 * mult, 'isGroupTarget': true},
        {'userId': 'g_504', 'name': '南山美食搭子', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·南山 海岸城', 'score': 2450 * mult, 'isGroupTarget': true},
        {'userId': 'g_505', 'name': '深圳 50人即時聊天室', 'region': '深圳', 'slogan': '', 'subtitle': '全城即時交流群', 'score': 1980 * mult, 'isGroupTarget': true},
        {'userId': 'g_506', 'name': '銅鑼灣清吧微醺夜', 'region': '香港', 'slogan': '', 'subtitle': '香港·銅鑼灣 謝斐道', 'score': 1720 * mult, 'isGroupTarget': true},
        {'userId': 'g_507', 'name': '寶安週末桌遊局', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·寶安 壹方城', 'score': 1540 * mult, 'isGroupTarget': true},
        {'userId': 'g_508', 'name': '旺角深夜食堂團', 'region': '香港', 'slogan': '', 'subtitle': '香港·旺角 通菜街', 'score': 1380 * mult, 'isGroupTarget': true},
        {'userId': 'g_509', 'name': '龍華羽毛球挑戰局', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·龍華 民治', 'score': 1210 * mult, 'isGroupTarget': true},
        {'userId': 'g_510', 'name': '中環品酒交流會', 'region': '香港', 'slogan': '', 'subtitle': '香港·中環 蘭桂坊', 'score': 1060 * mult, 'isGroupTarget': true},
      ];
    }

    // 群主榜
    if (region == '香港') {
      return [
        {'userId': 'user_chahua_001', 'name': '茶花 🤍', 'region': '香港', 'slogan': '帶隊先鋒', 'subtitle': '香港·主理多場高人氣組局', 'score': 68 * mult, 'isGroupTarget': false},
        {'userId': 'u_206', 'name': 'Roy', 'region': '香港', 'slogan': '微醺主理', 'subtitle': '香港·主理週末微醺局', 'score': 27 * mult, 'isGroupTarget': false},
        {'userId': 'u_210', 'name': 'Maggie', 'region': '香港', 'slogan': '派對領隊', 'subtitle': '香港·主理夜唱派對局', 'score': 21 * mult, 'isGroupTarget': false},
        {'userId': 'u_201', 'name': 'Miko 🌸', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理尖沙咀派對局', 'score': 16 * mult, 'isGroupTarget': false},
        {'userId': 'u_208', 'name': 'C霖', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理海景微醺局', 'score': 14 * mult, 'isGroupTarget': false},
        {'userId': 'u_hk_h6', 'name': '阿初', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理清吧歌友局', 'score': 11 * mult, 'isGroupTarget': false},
        {'userId': 'u_hk_h7', 'name': '小颯', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理旺角宵夜局', 'score': 9 * mult, 'isGroupTarget': false},
        {'userId': 'u_hk_h8', 'name': 'Mino', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理粵語金曲局', 'score': 8 * mult, 'isGroupTarget': false},
        {'userId': 'u_hk_h9', 'name': '阿朗', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理銅鑼灣品酒局', 'score': 7 * mult, 'isGroupTarget': false},
        {'userId': 'u_hk_h10', 'name': 'Leo', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理沙田聚會局', 'score': 6 * mult, 'isGroupTarget': false},
      ];
    }
    if (region == '深圳') {
      return [
        {'userId': 'u_205', 'name': '发财', 'region': '深圳', 'slogan': '福田盟主', 'subtitle': '深圳·主理中秋福田唱歌局', 'score': 53 * mult, 'isGroupTarget': false},
        {'userId': 'u_209', 'name': '小小', 'region': '深圳', 'slogan': '組局達人', 'subtitle': '深圳·主理南山美食探店局', 'score': 39 * mult, 'isGroupTarget': false},
        {'userId': 'u_207', 'name': '陈总', 'region': '深圳', 'slogan': '羅湖領隊', 'subtitle': '深圳·主理羅湖歡聚局', 'score': 18 * mult, 'isGroupTarget': false},
        {'userId': 'u_211', 'name': 'Hebe', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·主理瑜伽晨練局', 'score': 12 * mult, 'isGroupTarget': false},
        {'userId': 'u_214', 'name': '阿江', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·主理寶安桌遊局', 'score': 10 * mult, 'isGroupTarget': false},
        {'userId': 'u_sz_h6', 'name': 'Kayla', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·主理海岸城美食局', 'score': 8 * mult, 'isGroupTarget': false},
        {'userId': 'u_sz_h7', 'name': '靜靜', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·主理福田微醺局', 'score': 7 * mult, 'isGroupTarget': false},
        {'userId': 'u_sz_h8', 'name': '慈仙子', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·主理龍華歡唱局', 'score': 6 * mult, 'isGroupTarget': false},
        {'userId': 'u_sz_h9', 'name': 'Coco', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·主理南山下午茶局', 'score': 5 * mult, 'isGroupTarget': false},
        {'userId': 'u_sz_h10', 'name': '阿豪', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·主理東門夜聚局', 'score': 4 * mult, 'isGroupTarget': false},
      ];
    }
    return [
      {'userId': 'user_chahua_001', 'name': '茶花 🤍', 'region': '香港', 'slogan': '帶隊先鋒', 'subtitle': '香港·主理多場高人氣組局', 'score': 68 * mult, 'isGroupTarget': false},
      {'userId': 'u_205', 'name': '发财', 'region': '深圳', 'slogan': '福田盟主', 'subtitle': '深圳·主理中秋福田唱歌局', 'score': 53 * mult, 'isGroupTarget': false},
      {'userId': 'u_209', 'name': '小小', 'region': '深圳', 'slogan': '組局達人', 'subtitle': '深圳·主理南山美食探店局', 'score': 39 * mult, 'isGroupTarget': false},
      {'userId': 'u_206', 'name': 'Roy', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理週末微醺局', 'score': 27 * mult, 'isGroupTarget': false},
      {'userId': 'u_210', 'name': 'Maggie', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理夜唱派對局', 'score': 21 * mult, 'isGroupTarget': false},
      {'userId': 'u_207', 'name': '陈总', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·主理羅湖歡聚局', 'score': 18 * mult, 'isGroupTarget': false},
      {'userId': 'u_201', 'name': 'Miko 🌸', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理尖沙咀派對局', 'score': 16 * mult, 'isGroupTarget': false},
      {'userId': 'u_208', 'name': 'C霖', 'region': '香港', 'slogan': '', 'subtitle': '香港·主理海景微醺局', 'score': 14 * mult, 'isGroupTarget': false},
      {'userId': 'u_211', 'name': 'Hebe', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·主理瑜伽晨練局', 'score': 12 * mult, 'isGroupTarget': false},
      {'userId': 'u_214', 'name': '阿江', 'region': '深圳', 'slogan': '', 'subtitle': '深圳·主理寶安桌遊局', 'score': 10 * mult, 'isGroupTarget': false},
    ];
  }

  List _getCurrentRankList() {
    final int mult = _getPeriodMultiplier();
    final items = _buildBoardItemsForRegion(
      board: _selectedBoard,
      region: _selectedRegion,
      mult: mult,
    );
    return items.take(10).toList();
  }

  void _onTapRankItem(Map item, {bool isTopThree = false}) {
    final String name = item['name'].toString();
    final bool isGroupTarget = item['isGroupTarget'] == true;

    // 群組項目直接進入群組詳情，不彈出個人主頁操作
    if (isGroupTarget) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => GroupDetailScreen(
            groupName: name,
            city: item['region'].toString(),
          ),
        ),
      );
      return;
    }

    if (!isTopThree) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => OtherUserProfileDetailScreen(userName: name),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E26),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.person_rounded, color: Color(0xFFFFD200)),
                title: const Text('查看個人主頁', style: TextStyle(color: Colors.white, fontSize: 13.5)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => OtherUserProfileDetailScreen(userName: name),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.card_giftcard_rounded, color: Color(0xFFFF4B2B)),
                title: const Text('前往聊天室送禮衝榜', style: TextStyle(color: Colors.white, fontSize: 13.5)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ChatDetailScreen(
                        chatTitle: name,
                        isGroup: false,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRegionPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E26),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '切換排行榜區域範圍',
                style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              ..._regions.map((r) {
                final String reg = r.toString();
                final bool active = _selectedRegion == reg;
                return ListTile(
                  title: Text(
                    reg == '雙城' ? '雙城總榜（香港＋深圳）' : '$reg榜單',
                    style: TextStyle(
                      color: active ? const Color(0xFFFFD200) : Colors.white,
                      fontWeight: active ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  trailing: active ? const Icon(Icons.check, color: Color(0xFFFFD200)) : null,
                  onTap: () {
                    setState(() => _selectedRegion = reg);
                    Navigator.pop(sheetContext);
                  },
                );
              }).toList(),
            ],
          ),
        ),
      ),
    );
  }

  // 直接用已算好的 rankList 比對，避免重複呼叫 _getCurrentRankList()
  String _resolveBadgeForItem(List rankList, Map item, int indexInList) {
    if (_selectedPeriod != '本年') return '';
    final String itemRegion = item['region'].toString();
    if (_selectedRegion == '雙城') {
      for (int i = 0; i < rankList.length; i++) {
        if ((rankList[i] as Map)['region'].toString() == itemRegion) {
          if (i == indexInList) {
            return _getAnnualTitleBadge(itemRegion);
          }
          break;
        }
      }
      return '';
    }
    if (indexInList == 0) {
      return _getAnnualTitleBadge(itemRegion);
    }
    return '';
  }

  Map _getMyRankInfo(List rankList) {
    for (int i = 0; i < rankList.length; i++) {
      final m = rankList[i] as Map;
      if (m['userId'].toString() == _currentUserId) {
        return {
          'rank': i + 1,
          'score': (m['score'] as int?) ?? 0,
        };
      }
    }
    return {
      'rank': rankList.length + 1,
      'score': 1200 * _getPeriodMultiplier(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final rankList = _getCurrentRankList();
    final String unitText = _getUnitText();
    final Map? top1 = rankList.isNotEmpty ? rankList[0] as Map : null;
    final Map? top2 = rankList.length > 1 ? rankList[1] as Map : null;
    final Map? top3 = rankList.length > 2 ? rankList[2] as Map : null;
    final List restList = [];
    for (int i = 3; i < rankList.length; i++) {
      restList.add({'rank': i + 1, 'data': rankList[i]});
    }

    final myInfo = _getMyRankInfo(rankList);
    final int myRank = (myInfo['rank'] as int?) ?? 1;
    final int myScore = (myInfo['score'] as int?) ?? 0;

    String gapHintText = '已站穩榜單前排';
    if (myRank > 3 && rankList.length >= 3) {
      final int thirdScore = ((rankList[2] as Map)['score'] as int?) ?? 0;
      final int diff = (thirdScore - myScore).clamp(0, 999999999);
      gapHintText = '距第 3 名還差 ${_formatNumber(diff)} $unitText';
    } else if (myRank > 1 && rankList.isNotEmpty) {
      final int topScore = ((rankList[0] as Map)['score'] as int?) ?? 0;
      final int diff = (topScore - myScore).clamp(0, 999999999);
      gapHintText = diff == 0 ? '目前領跑本榜' : '距第 1 名還差 ${_formatNumber(diff)} $unitText';
    }

    return Scaffold(
      backgroundColor: const Color(0xFF121214),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121214),
        elevation: 0,
        centerTitle: true,
        title: const Text(
          '排行榜',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          GestureDetector(
            onTap: _showRegionPickerSheet,
            child: Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E26),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFFD200).withOpacity(0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_on_rounded, color: Color(0xFFFFD200), size: 13),
                  const SizedBox(width: 3),
                  Text(
                    _selectedRegion,
                    style: const TextStyle(color: Color(0xFFFFD200), fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ==================== 榜單切換列 ====================
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Row(
              children: _boards.map((board) {
                final String b = board.toString();
                final bool active = _selectedBoard == b;
                return Expanded(
                  child: _RankFlashTabButton(
                    label: b,
                    isSelected: active,
                    fontSize: 12,
                    isPeriod: false,
                    onTap: () => setState(() => _selectedBoard = b),
                  ),
                );
              }).toList(),
            ),
          ),
          // ==================== 時間維度切換列 ====================
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: _periods.map((period) {
                final String p = period.toString();
                final bool active = _selectedPeriod == p;
                return Expanded(
                  child: _RankFlashTabButton(
                    label: p,
                    isSelected: active,
                    fontSize: 11.5,
                    isPeriod: true,
                    onTap: () => setState(() => _selectedPeriod = p),
                  ),
                );
              }).toList(),
            ),
          ),
          // ==================== 主捲動內容（Top 1 ~ Top 10） ====================
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF24212C), Color(0xFF181820)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '$_selectedPeriod · $_selectedBoard（$_selectedRegion · TOP 10）',
                          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          '本周 TOP 3 可激活動態頭像（維持 7 天）',
                          style: TextStyle(color: Color(0xFFFFD200), fontSize: 10),
                        ),
                        const SizedBox(height: 12),
                        if (top1 != null)
                          _buildPodiumTop1(
                            top1,
                            unitText,
                            _resolveBadgeForItem(rankList, top1, 0),
                          ),
                        const SizedBox(height: 14),
                        if (top2 != null || top3 != null)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (top2 != null)
                                Expanded(
                                  child: _buildPodiumSubStar(
                                    top2,
                                    rankNo: 2,
                                    unitText: unitText,
                                    badgeText: _resolveBadgeForItem(rankList, top2, 1),
                                  ),
                                ),
                              if (top3 != null)
                                Expanded(
                                  child: _buildPodiumSubStar(
                                    top3,
                                    rankNo: 3,
                                    unitText: unitText,
                                    badgeText: _resolveBadgeForItem(rankList, top3, 2),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E26),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _getBoardRuleDesc(),
                      style: const TextStyle(color: Colors.white54, fontSize: 10.5, height: 1.3),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...restList.map((entry) {
                    final mapEntry = entry as Map;
                    final int rankNo = (mapEntry['rank'] as int?) ?? 4;
                    final item = mapEntry['data'] as Map;
                    final String badgeText =
                        _resolveBadgeForItem(rankList, item, rankNo - 1);
                    return GestureDetector(
                      onTap: () => _onTapRankItem(item, isTopThree: false),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E26),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 26,
                              child: Text(
                                '$rankNo.',
                                style: const TextStyle(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            ),
                            CircleAvatar(
                              radius: 19,
                              backgroundColor: Colors.white12,
                              child: Icon(
                                item['isGroupTarget'] == true ? Icons.groups_rounded : Icons.person,
                                color: Colors.white70,
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          item['name'].toString(),
                                          style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (badgeText.isNotEmpty) ...[
                                        const SizedBox(width: 6),
                                        _buildSpecialBadgeChip(badgeText),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item['subtitle'].toString(),
                                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  _formatNumber((item['score'] as int?) ?? 0),
                                  style: const TextStyle(color: Color(0xFFFFD200), fontSize: 13.5, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  unitText,
                                  style: const TextStyle(color: Colors.white38, fontSize: 9.5),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          // ==================== 置底「我」的排名列 ====================
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF23201A),
              border: Border(top: BorderSide(color: const Color(0xFFFFD200).withOpacity(0.35))),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '$myRank.',
                      style: const TextStyle(color: Color(0xFFFFD200), fontSize: 13.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(0xFFFFD200),
                    child: Icon(Icons.person, color: Colors.black, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '我 · ${_shared.currentUserName}',
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          gapHintText,
                          style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${_formatNumber(myScore)} $unitText',
                    style: const TextStyle(color: Color(0xFFFFD200), fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecialBadgeChip(String badgeText) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFD200), Color(0xFFFF4B2B)],
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        badgeText,
        style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _buildPodiumTop1(Map item, String unitText, String badgeText) {
    final String name = item['name'].toString();
    final int score = (item['score'] as int?) ?? 0;
    const Color glowColor = Color(0xFFFFD200);
    return GestureDetector(
      onTap: () => _onTapRankItem(item, isTopThree: true),
      child: Column(
        children: [
          const FaIcon(FontAwesomeIcons.crown, color: glowColor, size: 22),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: glowColor, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: glowColor.withOpacity(0.55),
                  blurRadius: 18,
                  spreadRadius: 4,
                ),
                BoxShadow(
                  color: const Color(0xFFFF4B2B).withOpacity(0.28),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 36,
              backgroundColor: const Color(0xFF2E2A38),
              child: Icon(
                item['isGroupTarget'] == true ? Icons.groups_rounded : Icons.person,
                color: Colors.white,
                size: 34,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            name,
            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
          ),
          if (badgeText.isNotEmpty) ...[
            const SizedBox(height: 4),
            _buildSpecialBadgeChip(badgeText),
          ],
          const SizedBox(height: 4),
          Text(
            '👑 ${_formatNumber(score)} $unitText',
            style: const TextStyle(color: glowColor, fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildPodiumSubStar(
    Map item, {
    required int rankNo,
    required String unitText,
    required String badgeText,
  }) {
    final String name = item['name'].toString();
    final String slogan = (item['slogan'] ?? '').toString();
    final int score = (item['score'] as int?) ?? 0;
    final Color ringColor =
        rankNo == 2 ? const Color(0xFFC0C8D8) : const Color(0xFFD98A4E);
    return GestureDetector(
      onTap: () => _onTapRankItem(item, isTopThree: true),
      child: Column(
        children: [
          if (slogan.isNotEmpty)
            Text(
              slogan,
              style: const TextStyle(color: Color(0xFFFFD200), fontSize: 10.5, fontWeight: FontWeight.w600),
            ),
          const SizedBox(height: 2),
          const FaIcon(FontAwesomeIcons.crown, color: Colors.white70, size: 14),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ringColor, width: 2),
              boxShadow: [
                BoxShadow(
                  color: ringColor.withOpacity(0.45),
                  blurRadius: 15,
                  spreadRadius: 3,
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 26,
              backgroundColor: const Color(0xFF2A2834),
              child: Icon(
                item['isGroupTarget'] == true ? Icons.groups_rounded : Icons.person,
                color: Colors.white70,
                size: 24,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            name,
            style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold),
            overflow: TextOverflow.ellipsis,
          ),
          if (badgeText.isNotEmpty) ...[
            const SizedBox(height: 3),
            _buildSpecialBadgeChip(badgeText),
          ],
          const SizedBox(height: 2),
          Text(
            '🪙 ${_formatNumber(score)} $unitText',
            style: const TextStyle(color: Color(0xFFFFD200), fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _RankFlashTabButton extends StatefulWidget {
  final String label;
  final bool isSelected;
  final double fontSize;
  final bool isPeriod;
  final VoidCallback onTap;

  const _RankFlashTabButton({
    required this.label,
    required this.isSelected,
    required this.fontSize,
    required this.isPeriod,
    required this.onTap,
  });

  @override
  State<_RankFlashTabButton> createState() => _RankFlashTabButtonState();
}

class _RankFlashTabButtonState extends State<_RankFlashTabButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _flashController;
  late Animation _flashValue;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _flashValue = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.9), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.9, end: 0.15), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0.15, end: 1.0), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 30),
    ]).animate(CurvedAnimation(parent: _flashController, curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(covariant _RankFlashTabButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isSelected && widget.isSelected) {
      _flashController.forward(from: 0.0);
    } else if (!widget.isSelected) {
      _flashController.stop();
      _flashController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _flashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        widget.onTap();
        _flashController.forward(from: 0.0);
      },
      child: AnimatedBuilder(
        animation: _flashValue,
        builder: (context, child) {
          final double flash = (_flashValue.value as double).clamp(0.0, 1.0);
          final bool showWhitePlate = widget.isSelected || flash > 0.12;
          final double plateOpacity = widget.isSelected
              ? (0.92 + flash * 0.08).clamp(0.0, 1.0)
              : (flash * 0.85).clamp(0.0, 1.0);
          return Container(
            margin: EdgeInsets.symmetric(horizontal: widget.isPeriod ? 4 : 3),
            padding: EdgeInsets.symmetric(vertical: widget.isPeriod ? 6 : 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: showWhitePlate
                  ? Colors.white.withOpacity(plateOpacity)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(widget.isPeriod ? 8 : 10),
              boxShadow: showWhitePlate
                  ? [
                      BoxShadow(
                        color: Colors.white
                            .withOpacity(widget.isSelected ? 0.55 : flash * 0.65),
                        blurRadius: widget.isSelected ? 12 : 16,
                        spreadRadius: widget.isSelected ? 1 : 2,
                      ),
                    ]
                  : [],
            ),
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: showWhitePlate ? Colors.black : Colors.white54,
                fontSize: widget.fontSize,
                fontWeight: widget.isSelected || showWhitePlate
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          );
        },
      ),
    );
  }
}