import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'group_detail_screen.dart';
import 'square_screen.dart';
import 'video_feed_screen.dart';

// -----------------------------------------------------------------------------
// 近期活動、愛好標籤與四大 Tab 模組 (profile_activity_interests_tabs_section.dart)
// - 「近期活動與參與」自動過濾群主解散與開始後 6 小時自然解散的群組
// - 「動態」：只保存與展示個人自己的動態，沒有則顯示「沒有動態」
// - 「活動」：發起與參與的活動（含歷史／已結束），顯示片裡圖片與群資料入口，沒有則顯示「沒有活動」
// - 「收藏」：VideoFeedScreen 點收藏保存的活動影片，顯示片裡圖片，沒有則顯示「沒有收藏」
// - 「喜歡」：SquareScreen 點讚喜歡的動態，顯示對應圖片，沒有則顯示「沒有喜歡」
// -----------------------------------------------------------------------------
class ProfileActivityInterestsTabsSection extends StatelessWidget {
  static const Color _neonBlue = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const FontWeight _thinWeight = FontWeight.w300;

  final TabController tabController;
  final Color primaryColor;
  final Color cardBg;

  // 近期活動資料
  final String recentEventTitle;
  final String recentEventTime;
  final String recentEventVenue;
  final String recentEventHostImage;
  final String recentEventPromoTitle;
  final String recentEventSubIcon;

  // 多筆近期活動清單
  final List recentEventsList;

  // 四大 Tab 專屬資料清單
  final List ownPostsList;
  final List activityVideosList;
  final List bookmarkedVideosList;
  final List likedPostsList;

  // 愛好標籤清單
  final List interestCategories;

  // 隱私控制與好友解鎖狀態
  final bool showActivityRecord;
  final bool showInterestTags;
  final bool showBottomTabs;
  final bool isSelf;
  final bool isFriend;
  final bool isPrivateDynamicForNonFriends;
  final VoidCallback? onApplyFriendship;
  final VoidCallback? onEditInterestTags;

  const ProfileActivityInterestsTabsSection({
    super.key,
    required this.tabController,
    this.primaryColor = const Color(0xFF00E5FF),
    this.cardBg = const Color(0xFF1E1E26),
    required this.recentEventTitle,
    required this.recentEventTime,
    required this.recentEventVenue,
    required this.recentEventHostImage,
    required this.recentEventPromoTitle,
    required this.recentEventSubIcon,
    this.recentEventsList = const [],
    this.ownPostsList = const [],
    this.activityVideosList = const [],
    this.bookmarkedVideosList = const [],
    this.likedPostsList = const [],
    required this.interestCategories,
    this.showActivityRecord = true,
    this.showInterestTags = true,
    this.showBottomTabs = true,
    this.isSelf = true,
    this.isFriend = false,
    this.isPrivateDynamicForNonFriends = true,
    this.onApplyFriendship,
    this.onEditInterestTags,
  });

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

  // 判斷是否仍在進行中（未群主解散 且 開始後未滿 6 小時）
  bool _isStillActiveEvent(Map ev) {
    if (ev['isDismissed'] == true || ev['status'] == 'dismissed') {
      return false;
    }
    final Map raw = (ev['rawGroup'] is Map) ? (ev['rawGroup'] as Map) : ev;
    if (raw['is_dismissed'] == true ||
        (raw['status'] ?? '').toString() == 'dismissed') {
      return false;
    }
    final String dateStr = (raw['event_date'] ?? '').toString();
    final String timeStr = (raw['start_time'] ?? '').toString();
    final dt = _parseEventDateTime(dateStr, timeStr);
    if (dt == null) return true;
    final expireTime = dt.add(const Duration(hours: 6));
    return DateTime.now().isBefore(expireTime);
  }

  void _openEventDetail(BuildContext context, {Map? eventItem}) {
    final Map raw = (eventItem != null && eventItem['rawGroup'] is Map)
        ? (eventItem['rawGroup'] as Map)
        : {};
    if (raw.isNotEmpty) {
      final String gid = (raw['id'] ?? '').toString();
      final String gName =
          (raw['group_name'] ?? (eventItem?['title'] ?? recentEventTitle))
              .toString();
      final String venue = (raw['venue_name'] ?? 'Commix Bar').toString();
      final String address = (raw['address'] ?? '').toString();
      final String date = (raw['event_date'] ?? '').toString();
      final String startTime = (raw['start_time'] ?? '').toString();
      final String city = (raw['city'] ?? '香港').toString();
      final String district = (raw['district'] ?? '九龍').toString();
      final String catTitle =
          (raw['category_title'] ?? '派對節慶').toString();
      final String subCatTitle =
          (raw['sub_category_title'] ?? 'KTV歡唱').toString();
      final int maxMembers = (raw['max_members'] as int?) ?? 53;
      final bool lockScan = (raw['lock_scan_check_in'] as bool?) ?? true;
      final bool reqApproval = (raw['require_approval'] as bool?) ?? true;
      final String feeDesc = (raw['fee_description'] ?? 'AA').toString();
      final String ageText =
          (raw['age_range_text'] ?? '18 歲 ~ 不限').toString();
      final String remark = (raw['remark_text'] ?? '').toString();
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => GroupDetailScreen(
            groupId: gid.isNotEmpty ? gid : null,
            groupName: gName,
            venueName: venue,
            address: address,
            date: date,
            startTime: startTime,
            city: city,
            district: district,
            categoryTitle: catTitle,
            subCategoryTitle: subCatTitle,
            maxMembers: maxMembers,
            lockScanCheckIn: lockScan,
            requireApproval: reqApproval,
            feeDescription: feeDesc,
            ageRangeText: ageText,
            remarkText: remark,
          ),
        ),
      );
      return;
    }
    final String targetTitle =
        (eventItem?['title'] ?? recentEventTitle).toString();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GroupDetailScreen(
          groupName: targetTitle,
          venueName: 'Commix Bar',
          address: '尖沙咀美孚新邨吉利徑',
          date: '2023/10/14',
          city: '香港',
          district: '九龍',
        ),
      ),
    );
  }

  void _openEventPromoVideo(BuildContext context, {Map? videoItem}) {
    final Map raw = (videoItem != null && videoItem['rawGroup'] is Map)
        ? (videoItem['rawGroup'] as Map)
        : {};
    final String city = (raw['city'] ?? '香港').toString();
    final String district = (raw['district'] ?? '九龍').toString();
    final String catTitle = (raw['category_title'] ?? '派對節慶').toString();
    int catIdx = 0;
    if (catTitle.contains('運動')) {
      catIdx = 1;
    } else if (catTitle.contains('休閒')) {
      catIdx = 2;
    } else if (catTitle.contains('派對')) {
      catIdx = 3;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VideoFeedScreen(
          initialCity: city,
          initialDistrict: district,
          initialCategoryIndex: catIdx,
          initialSubCategoryIndex: 0,
        ),
      ),
    );
  }

  void _openSquareFeed(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SquareScreen()),
    );
  }

  // 解散或自然結束後，從短片小 icon 進入查看群資料與原有成員
  void _showArchivedVideoGroupSheet(BuildContext context, Map vItem) {
    final Map raw =
        (vItem['rawGroup'] is Map) ? (vItem['rawGroup'] as Map) : {};
    final String title =
        (vItem['title'] ?? raw['group_name'] ?? '活動紀錄').toString();
    final String venue = (raw['venue_name'] ?? '精選場地').toString();
    final String district = (raw['district'] ?? '').toString();
    final String date = (raw['event_date'] ?? '').toString();
    final String startTime = (raw['start_time'] ?? '').toString();
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E26),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: _neonYellow, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: _thinWeight),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '時間：$date $startTime · 地點：$district $venue',
              style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: _thinWeight),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF13384C),
                        side: const BorderSide(color: _neonBlue)),
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _openEventDetail(context, eventItem: vItem);
                    },
                    icon: const Icon(Icons.groups_2_outlined,
                        color: _neonBlue, size: 16),
                    label: const Text('查看群資料與成員',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: _thinWeight)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _neonYellow)),
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _openEventPromoVideo(context, videoItem: vItem);
                    },
                    icon: const Icon(Icons.play_arrow_rounded,
                        color: _neonYellow, size: 18),
                    label: const Text('看活動短片',
                        style: TextStyle(
                            color: _neonYellow,
                            fontSize: 12.5,
                            fontWeight: _thinWeight)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _extractStillImageUrl(Map item) {
    final List candidates = [
      item['stillImageUrl'],
      item['still_image_url'],
      item['thumbnailUrl'],
      item['thumbnail_url'],
      item['coverUrl'],
      item['cover_url'],
      item['imageUrl'],
      item['image_url'],
    ];
    for (var c in candidates) {
      final String s = (c ?? '').toString().trim();
      if (s.isNotEmpty) return s;
    }
    if (item['rawGroup'] is Map) {
      final Map raw = item['rawGroup'] as Map;
      final String rawCover = (raw['cover_url'] ?? '').toString().trim();
      if (rawCover.isNotEmpty) return rawCover;
    }
    if (item['rawPost'] is Map) {
      final Map raw = item['rawPost'] as Map;
      final String rawImg =
          (raw['cover_url'] ?? raw['image_url'] ?? '').toString().trim();
      if (rawImg.isNotEmpty) return rawImg;
    }
    return '';
  }

  Widget _buildStillFrameWidget(String imageSource, {required Color accent}) {
    final String clean = imageSource.trim();
    if (clean.isEmpty) {
      return Container(
        color: const Color(0xFF101522),
        alignment: Alignment.center,
        child: Icon(Icons.movie_outlined,
            color: accent.withValues(alpha: 0.45), size: 28),
      );
    }
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: clean,
        fit: BoxFit.cover,
        memCacheWidth: 360,
        memCacheHeight: 480,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
        placeholder: (context, url) => Container(
          color: const Color(0xFF101522),
          alignment: Alignment.center,
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 1.8,
              color: accent.withValues(alpha: 0.7),
            ),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          color: const Color(0xFF101522),
          alignment: Alignment.center,
          child: Icon(Icons.movie_outlined,
              color: accent.withValues(alpha: 0.45), size: 28),
        ),
      );
    }
    return Image.asset(
      clean,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => Container(
        color: const Color(0xFF101522),
        alignment: Alignment.center,
        child: Icon(Icons.movie_outlined,
            color: accent.withValues(alpha: 0.45), size: 28),
      ),
    );
  }

  Widget _buildEmptyTabState(String emptyText, {required Color accent}) {
    return Center(
      child: Text(
        emptyText,
        style: TextStyle(
          color: accent.withValues(alpha: 0.72),
          fontSize: 13,
          fontWeight: _thinWeight,
        ),
      ),
    );
  }

  // 動態 Tab：只展示個人自己的動態，沒有則顯示「沒有動態」
  Widget _buildOwnPostsGrid(BuildContext context) {
    if (ownPostsList.isEmpty) {
      return _buildEmptyTabState('沒有動態', accent: _neonBlue);
    }
    final int total = ownPostsList.length;
    final int rowCount = (total / 3).ceil();
    return ListView.builder(
      itemCount: rowCount,
      itemBuilder: (context, rowIdx) {
        final int startIdx = rowIdx * 3;
        return Padding(
          padding: EdgeInsets.only(bottom: rowIdx < rowCount - 1 ? 8 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int colIdx = 0; colIdx < 3; colIdx++)
                _buildCardSlot(
                  context,
                  items: ownPostsList,
                  itemIdx: startIdx + colIdx,
                  isLastCol: colIdx == 2,
                  accent: _neonBlue,
                  showGroupInfoButton: false,
                  onTapItem: (_) => _openSquareFeed(context),
                ),
            ],
          ),
        );
      },
    );
  }

  // 活動 Tab：發起與參與的活動（含歷史／已結束），顯示片裡其中一張圖，沒有則顯示「沒有活動」
  Widget _buildActivityVideoGrid(BuildContext context) {
    if (activityVideosList.isEmpty) {
      return _buildEmptyTabState('沒有活動', accent: _neonYellow);
    }
    final int total = activityVideosList.length;
    final int rowCount = (total / 3).ceil();
    return ListView.builder(
      itemCount: rowCount,
      itemBuilder: (context, rowIdx) {
        final int startIdx = rowIdx * 3;
        return Padding(
          padding: EdgeInsets.only(bottom: rowIdx < rowCount - 1 ? 8 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int colIdx = 0; colIdx < 3; colIdx++)
                _buildCardSlot(
                  context,
                  items: activityVideosList,
                  itemIdx: startIdx + colIdx,
                  isLastCol: colIdx == 2,
                  accent: _neonYellow,
                  showGroupInfoButton: true,
                  onTapItem: (vItem) =>
                      _openEventPromoVideo(context, videoItem: vItem),
                ),
            ],
          ),
        );
      },
    );
  }

  // 收藏 Tab：VideoFeedScreen 點收藏保存的活動影片，顯示片裡其中一張圖，沒有則顯示「沒有收藏」
  Widget _buildBookmarkedVideosGrid(BuildContext context) {
    if (bookmarkedVideosList.isEmpty) {
      return _buildEmptyTabState('沒有收藏', accent: _neonYellow);
    }
    final int total = bookmarkedVideosList.length;
    final int rowCount = (total / 3).ceil();
    return ListView.builder(
      itemCount: rowCount,
      itemBuilder: (context, rowIdx) {
        final int startIdx = rowIdx * 3;
        return Padding(
          padding: EdgeInsets.only(bottom: rowIdx < rowCount - 1 ? 8 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int colIdx = 0; colIdx < 3; colIdx++)
                _buildCardSlot(
                  context,
                  items: bookmarkedVideosList,
                  itemIdx: startIdx + colIdx,
                  isLastCol: colIdx == 2,
                  accent: _neonYellow,
                  showGroupInfoButton: false,
                  onTapItem: (vItem) =>
                      _openEventPromoVideo(context, videoItem: vItem),
                ),
            ],
          ),
        );
      },
    );
  }

  // 喜歡 Tab：SquareScreen 點讚喜歡的動態，顯示對應圖片，沒有則顯示「沒有喜歡」
  Widget _buildLikedPostsGrid(BuildContext context) {
    if (likedPostsList.isEmpty) {
      return _buildEmptyTabState('沒有喜歡', accent: _neonBlue);
    }
    final int total = likedPostsList.length;
    final int rowCount = (total / 3).ceil();
    return ListView.builder(
      itemCount: rowCount,
      itemBuilder: (context, rowIdx) {
        final int startIdx = rowIdx * 3;
        return Padding(
          padding: EdgeInsets.only(bottom: rowIdx < rowCount - 1 ? 8 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int colIdx = 0; colIdx < 3; colIdx++)
                _buildCardSlot(
                  context,
                  items: likedPostsList,
                  itemIdx: startIdx + colIdx,
                  isLastCol: colIdx == 2,
                  accent: _neonBlue,
                  showGroupInfoButton: false,
                  onTapItem: (_) => _openSquareFeed(context),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCardSlot(
    BuildContext context, {
    required List items,
    required int itemIdx,
    required bool isLastCol,
    required Color accent,
    required bool showGroupInfoButton,
    required void Function(Map item) onTapItem,
  }) {
    if (itemIdx >= items.length) {
      return Expanded(
        child: Padding(
          padding: EdgeInsets.only(right: isLastCol ? 0 : 6),
          child: const SizedBox.shrink(),
        ),
      );
    }
    final Map vItem = items[itemIdx] is Map ? (items[itemIdx] as Map) : {};
    final String vTitle = (vItem['title'] ?? '').toString();
    final String stillUrl = _extractStillImageUrl(vItem);
    return Expanded(
      child: Padding(
        padding: EdgeInsets.only(right: isLastCol ? 0 : 6),
        child: GestureDetector(
          onTap: () => onTapItem(vItem),
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accent.withValues(alpha: 0.28)),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildStillFrameWidget(stillUrl, accent: accent),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(6, 14, 6, 5),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.78),
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.play_arrow_rounded,
                              color: accent, size: 13),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              vTitle,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: _thinWeight,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (showGroupInfoButton)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: GestureDetector(
                        onTap: () =>
                            _showArchivedVideoGroupSheet(context, vItem),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white24),
                          ),
                          child: const Icon(
                            Icons.info_outline,
                            color: _neonYellow,
                            size: 14,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHostImage(String imageSource) {
    final String clean = imageSource.trim();
    if (clean.isEmpty) {
      return const Icon(Icons.image, color: Colors.white38, size: 22);
    }
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: clean,
        fit: BoxFit.cover,
        memCacheWidth: 220,
        memCacheHeight: 220,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
        placeholder: (context, url) => const Center(
          child: SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 1.5,
              color: _neonBlue,
            ),
          ),
        ),
        errorWidget: (context, url, error) =>
            const Icon(Icons.image, color: Colors.white38, size: 22),
      );
    }
    return Image.asset(
      clean,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) =>
          const Icon(Icons.image, color: Colors.white38, size: 22),
    );
  }

  Widget _buildSingleEventRow(
    BuildContext context, {
    required String title,
    required String roleLabel,
    required String timeText,
    required String venueText,
    required String hostImage,
    required String promoTitle,
    required String subIcon,
    Map? rawItem,
  }) {
    final String subtitleCombined =
        venueText.isNotEmpty ? '$timeText · $venueText' : timeText;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: () => _openEventDetail(context, eventItem: rawItem),
          child: SizedBox(
            width: 64,
            height: 56,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.grey.shade900,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _neonBlue.withValues(alpha: 0.25)),
              ),
              child: _buildHostImage(hostImage),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: _thinWeight,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (roleLabel.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Text(
                      '($roleLabel)',
                      style: const TextStyle(
                        color: _neonYellow,
                        fontSize: 11,
                        fontWeight: _thinWeight,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitleCombined,
                style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 10.5,
                    fontWeight: _thinWeight),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Flexible(
                    child: GestureDetector(
                      onTap: () =>
                          _openEventPromoVideo(context, videoItem: rawItem),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.play_circle_fill_rounded,
                            color: _neonBlue,
                            size: 15,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              promoTitle,
                              style: const TextStyle(
                                color: _neonBlue,
                                fontSize: 11,
                                fontWeight: _thinWeight,
                                decoration: TextDecoration.underline,
                                decorationColor: _neonBlue,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _openEventDetail(context, eventItem: rawItem),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF102433),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: _neonBlue.withValues(alpha: 0.55)),
                      ),
                      child: const Text(
                        '查看詳情',
                        style: TextStyle(
                          color: _neonBlue,
                          fontSize: 10,
                          fontWeight: _thinWeight,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        subIcon.isNotEmpty
            ? Image.asset(
                subIcon,
                width: 34,
                height: 34,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.celebration_rounded,
                  color: _neonYellow,
                  size: 24,
                ),
              )
            : const Icon(
                Icons.celebration_rounded,
                color: _neonYellow,
                size: 24,
              ),
      ],
    );
  }

  bool _hasVerifiedQrCheckIn(Map ev) {
    final bool checkedIn = ev['isCheckedIn'] == true;
    final bool qrVerified = ev['qrVerified'] == true;
    final Map raw = (ev['rawGroup'] is Map) ? (ev['rawGroup'] as Map) : {};
    final bool dbCheckedIn = raw['is_checked_in'] == true;
    final bool dbQrVerified = raw['qr_verified'] == true;
    return (checkedIn && qrVerified) || (dbCheckedIn && dbQrVerified);
  }

  List _buildVerifiedInterestCategories() {
    final List merged = [];
    for (var cat in interestCategories) {
      if (cat is Map) {
        final List copyItems = [];
        if (cat['items'] is List) {
          for (var it in (cat['items'] as List)) {
            if (it is Map) copyItems.add(Map.from(it));
          }
        }
        merged.add({
          'category': (cat['category'] ?? '').toString(),
          'items': copyItems,
        });
      }
    }
    for (var ev in recentEventsList) {
      if (ev is! Map) continue;
      if (!_hasVerifiedQrCheckIn(ev)) continue;
      final Map raw = (ev['rawGroup'] is Map) ? (ev['rawGroup'] as Map) : {};
      final String catTitle =
          (raw['category_title'] ?? ev['categoryTitle'] ?? '')
              .toString()
              .trim();
      final String subTitle =
          (raw['sub_category_title'] ?? ev['subCategoryTitle'] ?? '')
              .toString()
              .trim();
      if (catTitle.isEmpty && subTitle.isEmpty) continue;
      int targetIdx = -1;
      for (int i = 0; i < merged.length; i++) {
        final String existingCat = (merged[i]['category'] ?? '').toString();
        if (catTitle.isNotEmpty && existingCat.contains(catTitle)) {
          targetIdx = i;
          break;
        }
      }
      if (targetIdx == -1) {
        targetIdx = merged.length;
        merged.add({
          'category': catTitle.isNotEmpty ? '🎯 $catTitle' : '🎯 活動愛好',
          'items': [],
        });
      }
      if (subTitle.isNotEmpty) {
        final List items = merged[targetIdx]['items'] as List;
        bool alreadyExists = false;
        for (var existingItem in items) {
          if (existingItem is Map &&
              (existingItem['title'] ?? '').toString() == subTitle) {
            alreadyExists = true;
            break;
          }
        }
        if (!alreadyExists) {
          items.add({
            'title': subTitle,
            'icon': recentEventSubIcon,
          });
        }
      }
    }
    return merged;
  }

  Color _activeIndicatorColor() {
    final int idx = tabController.index;
    return (idx == 1 || idx == 2) ? _neonYellow : _neonBlue;
  }

  BoxDecoration _techCardBox() {
    return BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF151C2B), Color(0xFF111520)],
      ),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _neonBlue.withValues(alpha: 0.24), width: 1.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool shouldLockDynamic =
        !isSelf && !isFriend && isPrivateDynamicForNonFriends;
    // 僅保留仍在進行中的「近期活動與參與」，解散或逾 6 小時自動移除
    final List activeRows = [];
    for (var item in recentEventsList) {
      if (item is Map && _isStillActiveEvent(item)) {
        activeRows.add(item);
      }
    }
    final List displayInterests = _buildVerifiedInterestCategories();
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. 近期活動與參與（保留完整詳細卡片）
          if (showActivityRecord) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: _techCardBox(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '近期活動與參與',
                    style: TextStyle(
                      color: _neonBlue,
                      fontSize: 14,
                      fontWeight: _thinWeight,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (activeRows.isEmpty)
                    const Text(
                      '目前沒有進行中的活動或參與（已解散或逾 6 小時活動已自動移出，可於下方「活動」Tab 查看短片與群資料）',
                      style: TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                          fontWeight: _thinWeight),
                    )
                  else
                    for (int idx = 0; idx < activeRows.length; idx++) ...[
                      if (idx > 0) ...[
                        const SizedBox(height: 10),
                        const Divider(color: Colors.white10, height: 1),
                        const SizedBox(height: 10),
                      ],
                      _buildSingleEventRow(
                        context,
                        title: ((activeRows[idx] as Map)['title'] ??
                                recentEventTitle)
                            .toString(),
                        roleLabel:
                            ((activeRows[idx] as Map)['roleLabel'] ?? '')
                                .toString(),
                        timeText: ((activeRows[idx] as Map)['time'] ??
                                recentEventTime)
                            .toString(),
                        venueText: ((activeRows[idx] as Map)['venue'] ??
                                recentEventVenue)
                            .toString(),
                        hostImage: ((activeRows[idx] as Map)['hostImage'] ??
                                recentEventHostImage)
                            .toString(),
                        promoTitle: ((activeRows[idx] as Map)['promoTitle'] ??
                                recentEventPromoTitle)
                            .toString(),
                        subIcon: ((activeRows[idx] as Map)['subIcon'] ??
                                recentEventSubIcon)
                            .toString(),
                        rawItem: activeRows[idx] as Map,
                      ),
                    ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ] else ...[
            const SizedBox.shrink(),
          ],
          // 2. 愛好標籤區塊
          if (showInterestTags) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _techCardBox(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '愛好標籤',
                        style: TextStyle(
                          color: _neonBlue,
                          fontSize: 14,
                          fontWeight: _thinWeight,
                        ),
                      ),
                      if (isSelf && onEditInterestTags != null)
                        GestureDetector(
                          onTap: onEditInterestTags,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: primaryColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _neonBlue),
                            ),
                            child: const Text(
                              '編輯愛好標籤',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: _thinWeight,
                              ),
                            ),
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (var catEntry in displayInterests)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 115,
                            child: Text(
                              (((catEntry as Map)['category']) ?? '')
                                  .toString(),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 16.5,
                                fontWeight: _thinWeight,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Wrap(
                              spacing: 14,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                for (var it
                                    in (((catEntry)['items'] as List?) ?? []))
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      (((it as Map)['icon']) ?? '')
                                              .toString()
                                              .isNotEmpty
                                          ? Image.asset(
                                              (((it)['icon']) ?? '').toString(),
                                              width: 23,
                                              height: 23,
                                              fit: BoxFit.contain,
                                              errorBuilder:
                                                  (context, error, stackTrace) =>
                                                      const Icon(
                                                Icons.star_rounded,
                                                color: _neonYellow,
                                                size: 18,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.star_rounded,
                                              color: _neonYellow,
                                              size: 18,
                                            ),
                                      const SizedBox(width: 5),
                                      Text(
                                        (((it)['title']) ?? '').toString(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16.5,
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
            ),
            const SizedBox(height: 16),
          ] else ...[
            const SizedBox.shrink(),
          ],
          // 3. 底部四大 Tab
          if (showBottomTabs) ...[
            AnimatedBuilder(
              animation: tabController,
              builder: (context, _) {
                final Color indColor = _activeIndicatorColor();
                return Column(
                  children: [
                    TabBar(
                      controller: tabController,
                      indicatorColor: indColor,
                      indicatorWeight: 2.5,
                      dividerColor: Colors.white12,
                      labelStyle: const TextStyle(
                          fontSize: 13, fontWeight: _thinWeight),
                      unselectedLabelStyle: const TextStyle(
                          fontSize: 13, fontWeight: _thinWeight),
                      tabs: const [
                        Tab(
                          child: Text('動態',
                              style: TextStyle(
                                  color: _neonBlue, fontWeight: _thinWeight)),
                        ),
                        Tab(
                          child: Text('活動',
                              style: TextStyle(
                                  color: _neonYellow,
                                  fontWeight: _thinWeight)),
                        ),
                        Tab(
                          child: Text('收藏',
                              style: TextStyle(
                                  color: _neonYellow,
                                  fontWeight: _thinWeight)),
                        ),
                        Tab(
                          child: Text('喜歡',
                              style: TextStyle(
                                  color: _neonBlue, fontWeight: _thinWeight)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 220,
                      child: TabBarView(
                        controller: tabController,
                        children: [
                          shouldLockDynamic
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Text(
                                        '🔒 該用戶已將動態設為私密，僅好友可見',
                                        style: TextStyle(
                                            color: Colors.white54,
                                            fontSize: 12,
                                            fontWeight: _thinWeight),
                                      ),
                                      const SizedBox(height: 8),
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          backgroundColor: _neonBlue
                                              .withValues(alpha: 0.16),
                                        ),
                                        onPressed: onApplyFriendship,
                                        child: const Text(
                                          '[ 申請好友以解鎖動態 ]',
                                          style: TextStyle(
                                              color: _neonBlue,
                                              fontSize: 11.5,
                                              fontWeight: _thinWeight),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : _buildOwnPostsGrid(context),
                          _buildActivityVideoGrid(context),
                          _buildBookmarkedVideosGrid(context),
                          _buildLikedPostsGrid(context),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ] else ...[
            const SizedBox.shrink(),
          ],
        ],
      ),
    );
  }
}