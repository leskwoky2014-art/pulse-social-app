import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lottie/lottie.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'app_shared_state.dart';
import 'chat_input_panel.dart';
import 'group_detail_screen.dart';
import 'other_user_profile_screen.dart';
import 'profile_screen.dart';
import 'services/location_service.dart';

class ChatDetailScreen extends StatefulWidget {
  final String? groupId;
  final String chatTitle;
  final String targetUid;
  final bool isGroup;
  final bool isDismissed;
  final String backgroundTheme;
  final String myNickname;

  const ChatDetailScreen({
    super.key,
    this.groupId,
    this.chatTitle = '聊天',
    this.targetUid = '',
    this.isGroup = false,
    this.isDismissed = false,
    this.backgroundTheme = '預設暗黑',
    this.myNickname = '茶花 🤍',
  });

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen>
    with SingleTickerProviderStateMixin {
  static final Set<String> _globalPlayedStickerKeys = <String>{};
  static final Set<String> _sessionUnlockedEmojiPacks = <String>{'neon_main'};
  static String? _lastUnlockedUid;

  static const Color _pureBlack = Colors.black;
  static const Color _panelDark = Color(0xFF101622);
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _brightCyan = Color(0xFF80F6FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const Color _neonRed = Color(0xFFFF4B72);
  static const Color _otherLightBlueBg = Color(0xFF68B5DF);
  static const Color _myLightYellowBg = Color(0xFFD6C067);
  static const Color _bubbleWhiteText = Colors.white;
  static const Color _bubbleSubWhiteText = Colors.white70;
  static const FontWeight _thinWeight = FontWeight.w300;

  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _textController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();
  late final AnimationController _hudScanController;

  String get _currentUserId => _shared.resolveActiveUserIdentity().trim();

  bool _isDisposed = false;
  bool _isGroupDismissed = false;
  bool _isPanelOpen = false;
  bool _isStickerPanelOpen = false;
  bool _isEmojiPanelOpen = false;
  bool _isDoNotDisturb = false;
  bool _isPinned = false;
  bool _isRemind = true;
  late String _activeTheme;
  String _chatSearchFilter = '';

  String? _activeFullScreenLottiePath;
  bool _isPlayingFullScreenSticker = false;
  Timer? _stickerFallbackTimer;

  // 接近全畫面 70% 不透明度大表情包短片播放狀態
  VideoPlayerController? _stickerVideoController;
  String? _activeStickerVideoPath;
  String _activeStickerLabel = '';
  bool _isPlayingStickerVideo = false;
  bool _stickerVideoReady = false;
  Timer? _stickerVideoFallbackTimer;

  final Set<String> _typingPeerNames = <String>{};
  Timer? _typingStopTimer;
  bool _amTyping = false;

  Map _targetUserProfile = {};
  Map _myUserProfile = {};
  final Map _groupMemberProfiles = {};
  List _realGroupRecipients = [];
  RealtimeChannel? _chatChannel;

  static const _emojiList = [
    '😀', '😃', '😄', '😁', '😆', '😅', '🤣', '😂',
    '😊', '😇', '🙂', '🙃', '😉', '😌', '😍', '🥰',
    '😘', '😗', '😙', '😚', '😋', '😛', '😝', '😜',
    '🤪', '🤨', '🧐', '🤓', '😎', '🤩', '🥳', '😏',
    '😒', '😞', '😔', '😟', '😕', '🙁', '☹️', '😣',
    '🍸', '🍷', '🥂', '🥃', '🍾', '🍻', '🔥', '💖',
    '✨', '🌸', '🌹', '🌙', '⭐', '🎵', '🎶',
  ];

  static const _dollEmojiSpecs = [
    {'num': '01', 'file': 'doll_01_hello', 'label': '你好呀'},
    {'num': '02', 'file': 'doll_02_morning', 'label': '早晨'},
    {'num': '03', 'file': 'doll_03_got_it', 'label': '收到'},
    {'num': '04', 'file': 'doll_04_ok', 'label': 'OK呀'},
    {'num': '05', 'file': 'doll_05_wait', 'label': '等陣先'},
    {'num': '06', 'file': 'doll_06_coming', 'label': '就到喇'},
    {'num': '07', 'file': 'doll_07_thanks', 'label': '多謝晒'},
    {'num': '08', 'file': 'doll_08_sorry', 'label': '對唔住'},
    {'num': '09', 'file': 'doll_09_lol', 'label': '笑死我'},
    {'num': '10', 'file': 'doll_10_sigh', 'label': '唉...'},
    {'num': '11', 'file': 'doll_11_tired', 'label': '攰到爆'},
    {'num': '12', 'file': 'doll_12_goodnight', 'label': '早唞'},
    {'num': '13', 'file': 'doll_13_awesome', 'label': '好犀利'},
    {'num': '14', 'file': 'doll_14_grats', 'label': '恭喜晒'},
    {'num': '15', 'file': 'doll_15_fighting', 'label': '加油呀'},
    {'num': '16', 'file': 'doll_16_clap', 'label': '俾個掌聲'},
    {'num': '17', 'file': 'doll_17_really', 'label': '真㗎？'},
    {'num': '18', 'file': 'doll_18_what', 'label': '咩意思？'},
    {'num': '19', 'file': 'doll_19_watching', 'label': '我睇緊'},
    {'num': '20', 'file': 'doll_20_crazy', 'label': '黐線㗎咩'},
    {'num': '21', 'file': 'doll_21_rofl', 'label': '笑到碌地'},
    {'num': '22', 'file': 'doll_22_whatever', 'label': '冇所謂'},
    {'num': '23', 'file': 'doll_23_photo', 'label': '影張相'},
    {'num': '24', 'file': 'doll_24_eat', 'label': '開餐喇'},
    {'num': '25', 'file': 'doll_25_here', 'label': '係唔係到？'},
    {'num': '26', 'file': 'doll_26_nice_meet', 'label': '好高興識你'},
    {'num': '27', 'file': 'doll_27_want_know', 'label': '想識你呀'},
    {'num': '28', 'file': 'doll_28_hangout', 'label': '約唔約？'},
    {'num': '29', 'file': 'doll_29_cute', 'label': '你好得意'},
    {'num': '30', 'file': 'doll_30_crush', 'label': '有d心動♥'},
    {'num': '31', 'file': 'doll_31_shy', 'label': '怕醜呀'},
    {'num': '32', 'file': 'doll_32_miss_you', 'label': '掛住你'},
    {'num': '33', 'file': 'doll_33_angry', 'label': '嬲陣吖'},
    {'num': '34', 'file': 'doll_34_hug', 'label': '抱一抱'},
    {'num': '35', 'file': 'doll_35_kiss', 'label': '錫啖先'},
    {'num': '36', 'file': 'doll_36_see_tomorrow', 'label': '聽日見'},
  ];

  static final _neonMainEmojiPack = List.generate(
    32,
    (index) {
      final String numStr = (index + 1).toString().padLeft(2, '0');
      return {
        'id': 'neon_$numStr',
        'packId': 'neon_main',
        'name': '霓虹表情-$numStr',
        'image': 'assets/images/emjio/GG/ne-$numStr.png',
      };
    },
  );

  static final _pureDollEmojiPack = _dollEmojiSpecs.map((spec) {
    final String fileBase = spec['file']!;
    final String label = spec['label']!;
    return {
      'id': 'pure_$fileBase',
      'packId': 'doll_pure',
      'name': label,
      'image': 'assets/images/emjio/01-doll/$fileBase.png',
    };
  }).toList();

  static final _textDollEmojiPack = _dollEmojiSpecs.map((spec) {
    final String numStr = spec['num']!;
    final String fileBase = spec['file']!;
    final String label = spec['label']!;
    return {
      'id': 'text_$fileBase',
      'packId': 'doll_text',
      'name': label,
      'image': 'assets/images/emjio/02-doll_text/$numStr-gg.png',
    };
  }).toList();

  static final _allMiniEmojiItems = [
    ..._neonMainEmojiPack,
    ..._pureDollEmojiPack,
    ..._textDollEmojiPack,
  ];

  static const _customStickers = [
    {
      'id': 'almost',
      'emoji': '📞',
      'name': '差點就到',
      'image': 'assets/images/first_emoti/almost.jpg',
      'video': 'assets/images/first_emoti/almost.mp4',
      'lottie': '',
    },
    {
      'id': 'bad_laugh',
      'emoji': '😈',
      'name': '壞笑吃瓜',
      'image': 'assets/images/first_emoti/bad_laugh.jpg',
      'video': 'assets/images/first_emoti/bad_laugh.mp4',
      'lottie': '',
    },
    {
      'id': 'egg',
      'emoji': '🥚',
      'name': '爆碎金蛋',
      'image': 'assets/images/first_emoti/Egg.jpg',
      'video': 'assets/images/first_emoti/Egg.mp4',
      'lottie': '',
    },
    {
      'id': 'good_man',
      'emoji': '🧱',
      'name': '以德服人',
      'image': 'assets/images/first_emoti/good_man.jpg',
      'video': 'assets/images/first_emoti/good_man.mp4',
      'lottie': '',
    },
    {
      'id': 'handsome',
      'emoji': '🗿',
      'name': '盛世美顏',
      'image': 'assets/images/first_emoti/handsome.jpg',
      'video': 'assets/images/first_emoti/handsome.mp4',
      'lottie': '',
    },
    {
      'id': 'iamrich',
      'emoji': '👑',
      'name': '暴富大佬',
      'image': 'assets/images/first_emoti/iamrich.jpg',
      'video': 'assets/images/first_emoti/iamrich.mp4',
      'lottie': '',
    },
    {
      'id': 'no_money',
      'emoji': '💸',
      'name': '吃土破產',
      'image': 'assets/images/first_emoti/no_money.jpg',
      'video': 'assets/images/first_emoti/no_money.mp4',
      'lottie': '',
    },
    {
      'id': 'noflirts',
      'emoji': '🤡',
      'name': '別來撩我',
      'image': 'assets/images/first_emoti/noflirts.jpg',
      'video': 'assets/images/first_emoti/noflirts.mp4',
      'lottie': '',
    },
    {
      'id': 'really',
      'emoji': '👀',
      'name': '真的假的',
      'image': 'assets/images/first_emoti/really.jpg',
      'video': 'assets/images/first_emoti/really.mp4',
      'lottie': '',
    },
    {
      'id': 'smile',
      'emoji': '😊',
      'name': '甜笑點讚',
      'image': 'assets/images/first_emoti/smile.jpg',
      'video': 'assets/images/first_emoti/smile.mp4',
      'lottie': '',
    },
    {
      'id': 'why',
      'emoji': '❓',
      'name': '為什麼呢',
      'image': 'assets/images/first_emoti/why.jpg',
      'video': 'assets/images/first_emoti/why.mp4',
      'lottie': '',
    },
    {
      'id': 'yousmart',
      'emoji': '💅',
      'name': '你最聰明',
      'image': 'assets/images/first_emoti/yousmart.jpg',
      'video': 'assets/images/first_emoti/yousmart.mp4',
      'lottie': '',
    },
  ];

  bool isMiniEmojiPackUnlocked(String packId) {
    if (packId == 'neon_main') return true;
    final String uid = _viewerCleanUid;
    if (_lastUnlockedUid != uid) {
      _lastUnlockedUid = uid;
      _sessionUnlockedEmojiPacks
        ..clear()
        ..add('neon_main');
    }
    return _sessionUnlockedEmojiPacks.contains(packId);
  }

  Map _findMiniEmojiMetaByTextOrId(String rawText) {
    final String clean = rawText.trim();
    if (clean.isEmpty) return const {};
    for (final item in _allMiniEmojiItems) {
      if (item['id'] == clean ||
          item['name'] == clean ||
          item['image'] == clean) {
        return item;
      }
    }
    return const {};
  }

  List<InlineSpan> _buildMixedTextAndEmojiSpans(
    String rawText, {
    required TextStyle textStyle,
  }) {
    final RegExp tokenRegex = RegExp(r'\[emj:([^\]]+)\]');
    final List<InlineSpan> spans = [];
    int lastIndex = 0;

    for (final match in tokenRegex.allMatches(rawText)) {
      if (match.start > lastIndex) {
        spans.add(TextSpan(
          text: rawText.substring(lastIndex, match.start),
          style: textStyle,
        ));
      }

      final String tokenId = (match.group(1) ?? '').trim();
      final Map meta = _findMiniEmojiMetaByTextOrId(tokenId);
      final String imgPath = (meta['image'] ?? '').toString().trim();
      final bool isTextDoll = tokenId.startsWith('text_');

      if (imgPath.isNotEmpty) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Image.asset(
                imgPath,
                width: isTextDoll ? 58 : 34,
                height: isTextDoll ? 34 : 34,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Text(
                  (meta['name'] ?? '').toString(),
                  style: textStyle,
                ),
              ),
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: match.group(0) ?? '', style: textStyle));
      }

      lastIndex = match.end;
    }

    if (lastIndex < rawText.length) {
      spans.add(TextSpan(
        text: rawText.substring(lastIndex),
        style: textStyle,
      ));
    }

    return spans;
  }

  void _insertTextAtCursor(String token) {
    final TextEditingValue current = _textController.value;
    final String text = current.text;
    final int start = current.selection.start >= 0
        ? current.selection.start.clamp(0, text.length)
        : text.length;
    final int end = current.selection.end >= 0
        ? current.selection.end.clamp(0, text.length)
        : text.length;
    final String nextText = text.replaceRange(start, end, token);
    final int nextCursor = start + token.length;
    setState(() {
      _textController.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: nextCursor),
      );
    });
    _onUserTypingInput(nextText);
  }

  String _cleanUidOnly(String input) {
    String s = input.trim();
    if (s.isEmpty) return '';
    if (s.contains('(')) s = s.split('(')[0].trim();
    if (s.contains('（')) s = s.split('（')[0].trim();
    return s;
  }

  String get _viewerCleanUid {
    final String raw = _currentUserId.isNotEmpty ? _currentUserId : 'user_001';
    final String cleaned = _cleanUidOnly(raw);
    return cleaned.isNotEmpty ? cleaned : raw;
  }

  String get _currentMyNickname {
    final String profileNick =
        (_myUserProfile['nickname'] ?? '').toString().trim();
    if (profileNick.isNotEmpty) return profileNick;
    final String sharedNick = _shared.currentUserName.trim();
    if (sharedNick.isNotEmpty && sharedNick != '遊客') return sharedNick;
    if (widget.myNickname.trim().isNotEmpty) return widget.myNickname.trim();
    return sharedNick.isNotEmpty ? sharedNick : '用戶';
  }

  bool _isMessageFromMe(String senderId) {
    final String cleanSender = _cleanUidOnly(senderId);
    final String cleanMe = _viewerCleanUid;
    return cleanSender.isNotEmpty &&
        cleanMe.isNotEmpty &&
        cleanSender == cleanMe;
  }

  DateTime? _parseEventDateTime(String dateStr, String timeStr) {
    try {
      final dateParts = dateStr.replaceAll('/', '-').trim().split('-');
      if (dateParts.length < 3) return null;
      int hour = 20;
      int minute = 0;
      final timeMatch = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(timeStr);
      if (timeMatch != null) {
        hour = int.parse(timeMatch.group(1)!);
        minute = int.parse(timeMatch.group(2)!);
      }
      return DateTime(int.parse(dateParts[0]), int.parse(dateParts[1]),
          int.parse(dateParts[2]), hour, minute);
    } catch (_) {
      return null;
    }
  }

  void _onSharedStateUpdated() {
    if (!mounted || _isDisposed) return;
    if (widget.isGroup) {
      final String gid = (widget.groupId ?? '').trim();
      if (_shared.isGroupBlocked(gid.isNotEmpty ? gid : widget.chatTitle)) {
        _isGroupDismissed = true;
      }
      _rebuildGroupRecipientsFromCacheOrCloud();
    }
    setState(() {});
  }

  void _rebuildGroupRecipientsFromCacheOrCloud() {
    if (!widget.isGroup) return;
    final String rawGid = (widget.groupId ?? '').trim();
    final String normGid =
        _shared.normalizeGroupId(rawGid, fallbackName: widget.chatTitle);
    final Set<String> keysToCheck = {
      if (rawGid.isNotEmpty) rawGid,
      if (normGid.isNotEmpty) normGid,
      if (normGid.isNotEmpty) 'grp_$normGid',
    };
    final List rawMembers = [];
    for (final k in keysToCheck) {
      final latestRow = _shared.getLatestGroupRow(k);
      if (latestRow != null && latestRow['group_members'] is List) {
        rawMembers.addAll(latestRow['group_members'] as List);
        break;
      }
      final joinState = _shared.getOrCreateGroupJoinState(k);
      if (joinState['members'] is List &&
          (joinState['members'] as List).isNotEmpty) {
        rawMembers.addAll(joinState['members'] as List);
        break;
      }
    }
    final List parsed = [];
    final Set<String> seenKeys = <String>{};
    final String myUid = _viewerCleanUid;
    final String myNick = _currentMyNickname.trim();
    for (final m in rawMembers) {
      if (m is! Map) continue;
      final String rawUid =
          (m['userId'] ?? m['user_id'] ?? m['id'] ?? '').toString().trim();
      final String cleanUid = _cleanUidOnly(rawUid);
      final String rawName =
          (m['name'] ?? m['nickname'] ?? '').toString().trim();
      final String displayName = rawName.isNotEmpty
          ? rawName
          : _resolveDisplayNameFromSupabaseByKey(cleanUid, cleanUid);
      if (displayName.isEmpty) continue;
      if ((cleanUid.isNotEmpty && myUid.isNotEmpty && cleanUid == myUid) ||
          (myNick.isNotEmpty && displayName == myNick)) {
        continue;
      }
      final String dedupKey = cleanUid.isNotEmpty ? cleanUid : displayName;
      if (seenKeys.add(dedupKey)) {
        parsed.add({
          'uid': cleanUid.isNotEmpty ? cleanUid : displayName,
          'name': displayName,
        });
      }
    }
    if (parsed.isNotEmpty && mounted && !_isDisposed) {
      setState(() {
        _realGroupRecipients = parsed;
      });
    }
  }

  Future<void> _loadRealGroupMembersFromSupabase() async {
    if (!widget.isGroup || _isDisposed || !mounted) return;
    _rebuildGroupRecipientsFromCacheOrCloud();
    final String rawGid = (widget.groupId ?? '').trim();
    final String normGid =
        _shared.normalizeGroupId(rawGid, fallbackName: widget.chatTitle);
    try {
      Map? row;
      if (rawGid.isNotEmpty) {
        row = await _supabase
            .from('groups')
            .select('id, group_name, creator_id, group_members')
            .eq('id', rawGid)
            .maybeSingle();
      }
      if (row == null && normGid.isNotEmpty) {
        row = await _supabase
            .from('groups')
            .select('id, group_name, creator_id, group_members')
            .eq('id', normGid)
            .maybeSingle();
      }
      if (row == null && widget.chatTitle.trim().isNotEmpty) {
        final List rows = await _supabase
            .from('groups')
            .select('id, group_name, creator_id, group_members')
            .eq('group_name', widget.chatTitle.trim())
            .limit(1);
        if (rows.isNotEmpty) row = rows.first as Map;
      }
      if (row == null || _isDisposed || !mounted) return;
      final List parsed = [];
      final Set<String> seenKeys = <String>{};
      final String myUid = _viewerCleanUid;
      final String myNick = _currentMyNickname.trim();
      final List membersList = row['group_members'] is List
          ? (row['group_members'] as List)
          : const [];
      for (final m in membersList) {
        if (m is! Map) continue;
        final String rawUid =
            (m['userId'] ?? m['user_id'] ?? m['id'] ?? '').toString().trim();
        final String cleanUid = _cleanUidOnly(rawUid);
        final String rawName =
            (m['name'] ?? m['nickname'] ?? '').toString().trim();
        final String displayName = rawName.isNotEmpty
            ? rawName
            : _resolveDisplayNameFromSupabaseByKey(cleanUid, cleanUid);
        if (displayName.isEmpty) continue;
        if ((cleanUid.isNotEmpty && myUid.isNotEmpty && cleanUid == myUid) ||
            (myNick.isNotEmpty && displayName == myNick)) {
          continue;
        }
        final String dedupKey = cleanUid.isNotEmpty ? cleanUid : displayName;
        if (seenKeys.add(dedupKey)) {
          parsed.add({
            'uid': cleanUid.isNotEmpty ? cleanUid : displayName,
            'name': displayName,
          });
        }
      }
      final String creatorRaw = (row['creator_id'] ?? '').toString().trim();
      final String cleanCreator = _cleanUidOnly(creatorRaw);
      if (cleanCreator.isNotEmpty &&
          cleanCreator != myUid &&
          seenKeys.add(cleanCreator)) {
        final String creatorName =
            _resolveDisplayNameFromSupabaseByKey(cleanCreator, cleanCreator);
        if (creatorName.isNotEmpty && creatorName != myNick) {
          parsed.insert(0, {
            'uid': cleanCreator,
            'name': creatorName,
          });
        }
      }
      if (parsed.isNotEmpty) {
        final memberUids = [
          for (final item in parsed)
            if (item is Map && ((item['uid'] ?? '').toString()).isNotEmpty)
              (item['uid'] ?? '').toString(),
        ];
        if (memberUids.isNotEmpty) {
          final profilesRes = await _supabase
              .from('profiles')
              .select(
                  'id, nickname, avatar_url, dynamic_avatar_url, active_avatar_type, monthly_card_days, is_monthly_active')
              .inFilter('id', memberUids);
          if (_isDisposed || !mounted) return;
          for (final p in profilesRes) {
            final String pid = _cleanUidOnly((p['id'] ?? '').toString());
            if (pid.isNotEmpty) {
              _groupMemberProfiles[pid] = p;
            }
          }
          for (final item in parsed) {
            if (item is! Map) continue;
            final String uid = (item['uid'] ?? '').toString();
            final Map? prof = _groupMemberProfiles[uid] as Map?;
            final String nick = (prof?['nickname'] ?? '').toString().trim();
            if (nick.isNotEmpty) {
              item['name'] = nick;
            }
          }
        }
      }
      if (mounted && !_isDisposed) {
        setState(() {
          _realGroupRecipients = parsed;
        });
      }
    } catch (e) {
      debugPrint('❌ [_loadRealGroupMembersFromSupabase] 錯誤: $e');
    }
  }

  String _resolvedPeerUidForModeration() {
    final String rawTarget = widget.targetUid.trim().isNotEmpty
        ? widget.targetUid.trim()
        : widget.chatTitle.trim();
    final String cleanTarget = _cleanUidOnly(rawTarget);
    return cleanTarget.isNotEmpty ? cleanTarget : rawTarget;
  }

  bool _isPeerBlockedForDm() {
    if (widget.isGroup) return false;
    final String rawTarget = widget.targetUid.trim();
    final String peerUid = _resolvedPeerUidForModeration();
    return (rawTarget.isNotEmpty && _shared.isUserBlocked(rawTarget)) ||
        (peerUid.isNotEmpty && _shared.isUserBlocked(peerUid)) ||
        _shared.isUserBlocked(widget.chatTitle.trim());
  }

  bool _isPeerBlacklistedForDm() {
    if (widget.isGroup) return false;
    final String rawTarget = widget.targetUid.trim();
    final String peerUid = _resolvedPeerUidForModeration();
    return (rawTarget.isNotEmpty && _shared.isUserBlacklisted(rawTarget)) ||
        (peerUid.isNotEmpty && _shared.isUserBlacklisted(peerUid)) ||
        _shared.isUserBlacklisted(widget.chatTitle.trim());
  }

  bool _isPeerRestrictedForDm() {
    if (widget.isGroup) return false;
    return _isPeerBlockedForDm() || _isPeerBlacklistedForDm();
  }

  Future<void> _toggleDmBlock() async {
    if (widget.isGroup) return;
    final String peerUid = _resolvedPeerUidForModeration();
    if (peerUid.isEmpty) return;
    final bool nextBlocked = !_isPeerBlockedForDm();
    final bool ok = await _shared.syncBlockRelationToSupabase(
      targetUid: peerUid,
      targetName: widget.chatTitle,
      isBlocked: nextBlocked,
    );
    if (!mounted || _isDisposed) return;
    setState(() {});
    _shared.showTechBanner(
      ok
          ? (nextBlocked ? '已封鎖${widget.chatTitle}' : '已解除封鎖')
          : '封鎖同步失敗',
      accentColor: nextBlocked ? _neonRed : _neonCyan,
    );
  }

  Future<void> _toggleDmBlacklist() async {
    if (widget.isGroup) return;
    final String peerUid = _resolvedPeerUidForModeration();
    if (peerUid.isEmpty) return;
    final bool nextBlacklisted = !_isPeerBlacklistedForDm();
    final bool ok = await _shared.syncBlacklistRelationToSupabase(
      targetUid: peerUid,
      targetName: widget.chatTitle,
      isBlacklisted: nextBlacklisted,
    );
    if (!mounted || _isDisposed) return;
    setState(() {});
    _shared.showTechBanner(
      ok
          ? (nextBlacklisted ? '已拉黑${widget.chatTitle}' : '已移出黑名單')
          : '拉黑同步失敗',
      accentColor: nextBlacklisted ? _neonRed : _neonCyan,
    );
  }

  void _scrollToLatestMessage({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isDisposed || !_chatScrollController.hasClients) return;
      final double maxExtent = _chatScrollController.position.maxScrollExtent;
      if (animated) {
        _chatScrollController.animateTo(
          maxExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      } else {
        _chatScrollController.jumpTo(maxExtent);
      }
      _markVisibleIncomingMessagesAsRead();
    });
  }

  List<String> _extractReadByUids(Map msg) {
    final dynamic raw = msg['readBy'] ?? msg['read_by'];
    final List<String> result = [];
    if (raw is List) {
      for (final item in raw) {
        final clean = _cleanUidOnly(item.toString());
        if (clean.isNotEmpty && !result.contains(clean)) {
          result.add(clean);
        }
      }
    } else if (raw != null) {
      final str = raw.toString().trim();
      if (str.isNotEmpty) {
        for (final part
            in str.replaceAll('[', '').replaceAll(']', '').split(',')) {
          final clean =
              _cleanUidOnly(part.replaceAll('"', '').replaceAll("'", ''));
          if (clean.isNotEmpty && !result.contains(clean)) {
            result.add(clean);
          }
        }
      }
    }
    return result;
  }

  Future<void> _markVisibleIncomingMessagesAsRead() async {
    if (_isDisposed || !mounted) return;
    final String meUid = _viewerCleanUid;
    if (meUid.isEmpty) return;
    bool changedLocal = false;
    final List<String> updatedMsgIds = [];
    for (final raw in _roomMessages) {
      if (raw is! Map) continue;
      final String sId =
          (raw['senderId'] ?? raw['sender_id'] ?? '').toString().trim();
      if (_isMessageFromMe(sId)) continue;
      final List<String> readers = _extractReadByUids(raw);
      if (!readers.contains(meUid)) {
        readers.add(meUid);
        raw['readBy'] = readers;
        changedLocal = true;
        final String mid = (raw['id'] ?? '').toString().trim();
        if (mid.isNotEmpty) updatedMsgIds.add(mid);
      }
    }
    if (changedLocal && mounted && !_isDisposed) {
      setState(() {});
    }
    for (final mid in updatedMsgIds) {
      try {
        final Map? targetMsg = _roomMessages.cast<dynamic>().firstWhere(
              (m) => m is Map && (m['id'] ?? '').toString().trim() == mid,
              orElse: () => null,
            ) as Map?;
        final List<String> readers =
            targetMsg != null ? _extractReadByUids(targetMsg) : [meUid];
        await _supabase
            .from('chat_messages')
            .update({'read_by': readers}).eq('id', mid);
      } catch (e) {
        debugPrint('❌ [_markVisibleIncomingMessagesAsRead] 錯誤: $e');
      }
    }
  }

  void _broadcastTypingStatus(bool isTyping) {
    final ch = _chatChannel;
    if (ch == null || _isDisposed) return;
    try {
      ch.sendBroadcastMessage(
        event: 'typing',
        payload: {
          'user_id': _viewerCleanUid,
          'user_name': _currentMyNickname,
          'is_typing': isTyping,
        },
      );
    } catch (_) {}
  }

  void _onUserTypingInput(String value) {
    if (_isGroupDismissed || _isPeerRestrictedForDm()) return;
    final bool hasText = value.trim().isNotEmpty;
    _typingStopTimer?.cancel();
    if (hasText) {
      if (!_amTyping) {
        _amTyping = true;
        _broadcastTypingStatus(true);
      }
      _typingStopTimer = Timer(const Duration(milliseconds: 1600), () {
        _amTyping = false;
        _broadcastTypingStatus(false);
      });
    } else if (_amTyping) {
      _amTyping = false;
      _broadcastTypingStatus(false);
    }
  }

  void _showReadByListDialog(BuildContext context, List<String> readerUids) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panelDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _neonCyan.withValues(alpha: 0.45)),
        ),
        title: Text(
          '已讀成員 (${readerUids.length})',
          style: const TextStyle(
            color: _neonCyan,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: readerUids.isEmpty
            ? const Text(
                '目前尚無已讀紀錄',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              )
            : SizedBox(
                width: double.maxFinite,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: readerUids.length,
                  separatorBuilder: (_, __) =>
                      const Divider(color: Colors.white12, height: 1),
                  itemBuilder: (context, idx) {
                    final String uid = readerUids[idx];
                    final String nick =
                        _resolveDisplayNameFromSupabaseByKey(uid, uid);
                    final String av = _resolveAvatarFromSupabaseByKey(uid);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor: const Color(0xFF1A202E),
                        child: ClipOval(
                          child: _buildCachedNetworkAvatar(
                            av,
                            fallbackIcon: Icons.person,
                            iconSize: 16,
                          ),
                        ),
                      ),
                      title: Text(
                        nick,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: _thinWeight,
                        ),
                      ),
                    );
                  },
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('關閉', style: TextStyle(color: _neonCyan)),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageReadByRow(BuildContext context, Map msg) {
    final List<String> readers = _extractReadByUids(msg);
    if (readers.isEmpty) return const SizedBox.shrink();
    const int maxAvatars = 4;
    final int displayCount =
        readers.length > maxAvatars ? maxAvatars : readers.length;
    final bool hasMore = readers.length > maxAvatars;
    return GestureDetector(
      onTap: () => _showReadByListDialog(context, readers),
      child: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '已讀 ',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 9.5,
                fontWeight: _thinWeight,
              ),
            ),
            for (int i = 0; i < displayCount; i++) ...[
              Container(
                width: 15,
                height: 15,
                margin: const EdgeInsets.only(right: 3),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1A202E),
                  border: Border.all(
                    color: _neonCyan.withValues(alpha: 0.65),
                    width: 0.8,
                  ),
                ),
                child: _buildCachedNetworkAvatar(
                  _resolveAvatarFromSupabaseByKey(readers[i]),
                  fallbackIcon: Icons.person,
                  iconSize: 10,
                ),
              ),
            ],
            if (hasMore)
              const Text(
                '...',
                style: TextStyle(
                  color: _brightCyan,
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _resolveSenderLabelForGroup(Map msg) {
    final String rawId =
        (msg['senderId'] ?? msg['sender_id'] ?? '').toString().trim();
    final String cleanId = _cleanUidOnly(rawId);
    final String rawName = (msg['senderName'] ?? '').toString().trim();
    final String groupTitle = widget.chatTitle.trim();
    final String safeFallback =
        (rawName.isNotEmpty && rawName != groupTitle) ? rawName : '群友';
    final String lookupKey = cleanId.isNotEmpty ? cleanId : rawName;
    if (lookupKey.isEmpty) return safeFallback;
    final String resolved =
        _resolveDisplayNameFromSupabaseByKey(lookupKey, safeFallback);
    if (resolved.isNotEmpty && resolved != groupTitle) {
      return resolved;
    }
    return safeFallback;
  }

  String _speakerKeyOf(Map msg) {
    final String sId =
        (msg['senderId'] ?? msg['sender_id'] ?? '').toString().trim();
    final bool isMe =
        sId.isNotEmpty ? _isMessageFromMe(sId) : (msg['sender'] == 'me');
    if (isMe) return 'me::$_viewerCleanUid';
    final String cleanS = _cleanUidOnly(sId);
    if (cleanS.isNotEmpty) return 'other::$cleanS';
    final String sName = (msg['senderName'] ?? '').toString().trim();
    if (sName.isNotEmpty && sName != widget.chatTitle.trim()) {
      return 'other::$sName';
    }
    return 'other::${(msg['id'] ?? '').toString()}';
  }

  bool _isRepeatSpeakerFromPrev(List visibleMessages, int index) {
    if (index <= 0 || index >= visibleMessages.length) return false;
    return _speakerKeyOf(visibleMessages[index] as Map) ==
        _speakerKeyOf(visibleMessages[index - 1] as Map);
  }

  String get _computedRoomId {
    if (widget.isGroup) {
      return _shared.buildGroupRoomId(widget.groupId ?? '',
          fallbackName: widget.chatTitle);
    }
    final String uidA = _viewerCleanUid;
    final String rawTarget = widget.targetUid.trim().isNotEmpty
        ? widget.targetUid.trim()
        : widget.chatTitle.trim();
    final String uidB = _cleanUidOnly(rawTarget);
    final pair = [
      uidA.isNotEmpty ? uidA : 'user_001',
      uidB.isNotEmpty ? uidB : 'peer',
    ]..sort();
    return 'dm_${pair[0]}_${pair[1]}';
  }

  List get _roomMessages => _shared.getOrCreateRoomMessages(
        chatTitle: widget.chatTitle,
        isGroup: widget.isGroup,
      );

  bool _containsMessageId(String msgId) {
    final String cleanId = msgId.trim();
    if (cleanId.isEmpty) return false;
    return _roomMessages.any(
        (m) => m is Map && (m['id'] ?? '').toString().trim() == cleanId);
  }

  void _appendMessageIfUnique(Map msg) {
    final String mid = (msg['id'] ?? '').toString().trim();
    if (mid.isEmpty || !_containsMessageId(mid)) _roomMessages.add(msg);
  }

  Map _findStickerMetaByNameOrText(String rawText) {
    final String clean = rawText.trim();
    for (final s in _customStickers) {
      final String sName = (s['name'] ?? '').toString();
      final String sEmoji = (s['emoji'] ?? '').toString();
      if ((sName.isNotEmpty && clean.contains(sName)) ||
          (sEmoji.isNotEmpty && clean.contains(sEmoji))) {
        return s;
      }
    }
    return const {};
  }

  void _normalizeMessages() {
    for (final m in _roomMessages) {
      if (m is! Map) continue;
      final String sId =
          (m['senderId'] ?? m['sender_id'] ?? '').toString().trim();
      if (sId.isNotEmpty) {
        m['senderId'] = sId;
        m['sender'] = _isMessageFromMe(sId) ? 'me' : 'other';
      }
      final String existingName = (m['senderName'] ?? '').toString().trim();
      if (widget.isGroup &&
          !_isMessageFromMe(sId) &&
          (existingName.isEmpty || existingName == widget.chatTitle.trim())) {
        final String cleanS = _cleanUidOnly(sId);
        m['senderName'] = _resolveDisplayNameFromSupabaseByKey(cleanS, '群友');
      }
      if (m['readBy'] == null && m['read_by'] != null) {
        m['readBy'] = _extractReadByUids(m);
      }
      final String rawText = (m['text'] ?? m['message'] ?? '').toString();
      final currentType = (m['type'] ?? m['msg_type'] ?? '').toString().trim();
      if (currentType.isEmpty) {
        m['type'] = 'text';
      }
      if (m['type'] == 'sticker' &&
          (m['stickerImage'] ?? '').toString().trim().isEmpty) {
        final Map sMeta = _findStickerMetaByNameOrText(rawText);
        if (sMeta.isNotEmpty) {
          m['stickerImage'] = (sMeta['image'] ?? '').toString();
          m['stickerVideo'] = (sMeta['video'] ?? '').toString();
          m['stickerLottie'] = (sMeta['lottie'] ?? '').toString();
        }
      }
      if (m['type'] == 'mini_emoji' &&
          (m['stickerImage'] ?? '').toString().trim().isEmpty) {
        final Map eMeta = _findMiniEmojiMetaByTextOrId(rawText);
        if (eMeta.isNotEmpty) {
          m['stickerImage'] = (eMeta['image'] ?? '').toString();
        }
      }
      m['text'] = rawText;
    }
  }

  DateTime? _parseCloudToLocal(dynamic rawVal) {
    if (rawVal == null) return null;
    final str = rawVal.toString().trim();
    if (str.isEmpty) return null;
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
          dt.millisecond,
          dt.microsecond,
        );
      }
      return dt.toLocal();
    } catch (_) {
      return null;
    }
  }

  Map _findProfileByKey(String key) {
    final String cleanKey = _cleanUidOnly(key);
    final String rawKey = key.trim();
    final String myClean = _viewerCleanUid;
    if (_myUserProfile.isNotEmpty) {
      final String myId =
          _cleanUidOnly((_myUserProfile['id'] ?? '').toString());
      final String myNick =
          (_myUserProfile['nickname'] ?? '').toString().trim();
      if ((cleanKey.isNotEmpty && cleanKey == myClean) ||
          (myId.isNotEmpty && cleanKey == myId) ||
          (rawKey.isNotEmpty && rawKey == myNick)) {
        return _myUserProfile;
      }
    }
    if (cleanKey.isNotEmpty && _groupMemberProfiles[cleanKey] is Map) {
      return _groupMemberProfiles[cleanKey] as Map;
    }
    if (rawKey.isNotEmpty && _groupMemberProfiles[rawKey] is Map) {
      return _groupMemberProfiles[rawKey] as Map;
    }
    for (final entry in _groupMemberProfiles.entries) {
      if (entry.value is Map) {
        final Map pm = entry.value as Map;
        final String nick = (pm['nickname'] ?? '').toString().trim();
        final String pid = _cleanUidOnly((pm['id'] ?? '').toString());
        if ((rawKey.isNotEmpty && nick == rawKey) ||
            (cleanKey.isNotEmpty && pid == cleanKey)) {
          return pm;
        }
      }
    }
    if (_targetUserProfile.isNotEmpty) {
      final String tId =
          _cleanUidOnly((_targetUserProfile['id'] ?? '').toString());
      final String tNick =
          (_targetUserProfile['nickname'] ?? '').toString().trim();
      if ((cleanKey.isNotEmpty && cleanKey == tId) ||
          (rawKey.isNotEmpty && rawKey == tNick) ||
          !widget.isGroup) {
        return _targetUserProfile;
      }
    }
    return {};
  }

  String _resolveAvatarFromSupabaseByKey(String key) {
    final Map profile = _findProfileByKey(key);
    return profile.isNotEmpty ? _shared.resolveUserAvatarUrl(profile) : '';
  }

  String _resolveDisplayNameFromSupabaseByKey(String key, String fallback) {
    final Map profile = _findProfileByKey(key);
    final String nick = (profile['nickname'] ?? '').toString().trim();
    if (nick.isNotEmpty) return nick;
    final String cleanFallback = fallback.trim();
    if (cleanFallback.isNotEmpty && cleanFallback != widget.chatTitle.trim()) {
      return cleanFallback;
    }
    return key.trim();
  }

  Widget _buildCachedNetworkAvatar(
    String avatarUrl, {
    required IconData fallbackIcon,
    required double iconSize,
    Color iconColor = Colors.white54,
  }) {
    final String clean = avatarUrl.trim();
    final bool isValidUrl =
        clean.startsWith('http://') || clean.startsWith('https://');
    if (!isValidUrl) {
      return Icon(fallbackIcon, color: iconColor, size: iconSize);
    }
    return CachedNetworkImage(
      imageUrl: clean,
      fit: BoxFit.cover,
      memCacheWidth: 120,
      memCacheHeight: 120,
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (context, url) =>
          Icon(fallbackIcon, color: iconColor, size: iconSize),
      errorWidget: (context, url, error) =>
          Icon(fallbackIcon, color: iconColor, size: iconSize),
    );
  }

  @override
  void initState() {
    super.initState();
    _shared.addListener(_onSharedStateUpdated);
    _hudScanController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _activeTheme = widget.backgroundTheme;
    _isGroupDismissed = widget.isGroup && widget.isDismissed;
    _shared.getOrCreateRoomMessages(
      chatTitle: widget.chatTitle,
      isGroup: widget.isGroup,
    );
    _scrollToLatestMessage(animated: false);
    _syncMessagesAndProfiles();
    _subscribeRealtimeMessages();
    if (widget.isGroup && !_isGroupDismissed) _checkGroupDismissedStatus();
  }

  Future<void> _syncMessagesAndProfiles() async {
    await _shared.syncRoomMessagesWithSupabase(
      roomId: _computedRoomId,
      chatTitle: widget.chatTitle,
      isGroup: widget.isGroup,
    );
    if (!mounted || _isDisposed) return;
    _normalizeMessages();
    if (widget.isGroup) {
      await _loadRealGroupMembersFromSupabase();
    }
    try {
      final String uidA = _viewerCleanUid;
      final String rawB = widget.targetUid.trim().isNotEmpty
          ? widget.targetUid.trim()
          : widget.chatTitle.trim();
      final String uidB = _cleanUidOnly(rawB);
      final Set<String> candidateUids = {
        if (uidA.isNotEmpty) uidA,
        if (!widget.isGroup && uidB.isNotEmpty) uidB,
        for (final r in _realGroupRecipients)
          if (r is Map && ((r['uid'] ?? '').toString()).isNotEmpty)
            (r['uid'] ?? '').toString(),
        for (final row in _roomMessages)
          if (row is Map) ...[
            if (_cleanUidOnly((row['senderId'] ?? '').toString()).isNotEmpty)
              _cleanUidOnly((row['senderId'] ?? '').toString()),
            if (_cleanUidOnly((row['recipientId'] ?? '').toString()).isNotEmpty)
              _cleanUidOnly((row['recipientId'] ?? '').toString()),
            for (final r in _extractReadByUids(row)) r,
          ],
      };
      final missingUids = [
        for (final id in candidateUids)
          if (!_groupMemberProfiles.containsKey(id) &&
              !(id == uidA && _myUserProfile.isNotEmpty) &&
              !(id == uidB && _targetUserProfile.isNotEmpty))
            id,
      ];
      if (missingUids.isNotEmpty) {
        final profilesRes = await _supabase
            .from('profiles')
            .select(
                'id, nickname, avatar_url, dynamic_avatar_url, active_avatar_type, monthly_card_days, is_monthly_active, unlocked_emoji_packs')
            .inFilter('id', missingUids);
        debugPrint('✅ [Supabase profiles res] count=${profilesRes.length}');
        if (_isDisposed || !mounted) return;
        for (final p in profilesRes) {
          final String pid = _cleanUidOnly((p['id'] ?? '').toString());
          if (pid.isNotEmpty) {
            _groupMemberProfiles[pid] = p;
          }
          if (pid.isNotEmpty && pid == uidA) {
            _myUserProfile = p;
            _lastUnlockedUid = uidA;
            final dynamic rawUnlocked = p['unlocked_emoji_packs'];
            if (rawUnlocked is List) {
              for (final item in rawUnlocked) {
                final String cleanPack = item.toString().trim();
                if (cleanPack.isNotEmpty) {
                  _sessionUnlockedEmojiPacks.add(cleanPack);
                }
              }
            }
          } else if (!widget.isGroup && pid.isNotEmpty && pid == uidB) {
            _targetUserProfile = p;
          }
        }
      }
      _normalizeMessages();
    } catch (e) {
      debugPrint('❌ [Supabase profiles res 錯誤] $e');
    }
    if (mounted && !_isDisposed) {
      setState(() {});
      _scrollToLatestMessage(animated: false);
    }
  }

  void _subscribeRealtimeMessages() {
    final String targetRoom = _computedRoomId;
    if (targetRoom.isEmpty) return;
    try {
      _chatChannel = _supabase
          .channel('public:chat_messages:$targetRoom')
          .onBroadcast(
            event: 'typing',
            callback: (payload) {
              if (_isDisposed || !mounted) return;
              final String uId =
                  _cleanUidOnly((payload['user_id'] ?? '').toString());
              if (uId.isNotEmpty && uId == _viewerCleanUid) return;
              final String uName =
                  (payload['user_name'] ?? '對方').toString().trim();
              final bool isTyping = payload['is_typing'] == true;
              setState(() {
                if (isTyping) {
                  _typingPeerNames.add(uName.isNotEmpty ? uName : uId);
                } else {
                  _typingPeerNames.remove(uName.isNotEmpty ? uName : uId);
                }
              });
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'chat_messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'room_id',
              value: targetRoom,
            ),
            callback: (payload) {
              if (_isDisposed || !mounted) return;
              final newRow = payload.newRecord;
              final String sId = (newRow['sender_id'] ?? '').toString().trim();
              if (_isMessageFromMe(sId)) return;
              final String msgId = (newRow['id'] ?? '').toString();
              if (_containsMessageId(msgId)) return;
              final dt = _parseCloudToLocal(newRow['created_at']);
              final bool isRealtimeFresh = dt == null ||
                  DateTime.now().difference(dt).inSeconds.abs() <= 5;
              final String timeDisplay = dt != null
                  ? '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}'
                  : '';
              final String rawType =
                  (newRow['msg_type'] ?? newRow['type'] ?? 'text')
                      .toString()
                      .trim();
              final String msgText =
                  (newRow['message'] ?? newRow['text'] ?? '').toString();
              final String recipientId =
                  (newRow['recipient_id'] ?? '').toString();
              final String msgType = rawType.isNotEmpty ? rawType : 'text';
              final String cleanS = _cleanUidOnly(sId);
              String senderNick = '';
              if (cleanS.isNotEmpty && _groupMemberProfiles[cleanS] is Map) {
                senderNick =
                    ((_groupMemberProfiles[cleanS] as Map)['nickname'] ?? '')
                        .toString()
                        .trim();
              }
              if (senderNick.isEmpty) {
                senderNick = widget.isGroup
                    ? (cleanS.isNotEmpty ? cleanS : '群友')
                    : ((_targetUserProfile['nickname'] ?? '')
                            .toString()
                            .trim()
                            .isNotEmpty
                        ? (_targetUserProfile['nickname'] ?? '')
                            .toString()
                            .trim()
                        : widget.chatTitle);
              }
              final List<String> initialReadBy = _extractReadByUids(newRow);
              if (_viewerCleanUid.isNotEmpty &&
                  !initialReadBy.contains(_viewerCleanUid)) {
                initialReadBy.add(_viewerCleanUid);
              }
              final Map sMeta = msgType == 'sticker'
                  ? _findStickerMetaByNameOrText(msgText)
                  : const {};
              final Map miniMeta = msgType == 'mini_emoji'
                  ? _findMiniEmojiMetaByTextOrId(msgText)
                  : const {};
              final String stickerImg = msgType == 'mini_emoji'
                  ? (miniMeta['image'] ?? '').toString()
                  : (sMeta['image'] ?? '').toString();
              final String stickerVid = (sMeta['video'] ?? '').toString();
              final String stickerLottie = (sMeta['lottie'] ?? '').toString();
              final incomingMsg = {
                'id': msgId,
                'sender': 'other',
                'senderId': sId,
                'senderName': senderNick,
                'recipientId': recipientId,
                'time': timeDisplay,
                'text': msgText,
                'type': msgType,
                'readBy': initialReadBy,
                'stickerImage': stickerImg,
                'stickerVideo': stickerVid,
                'stickerLottie': stickerLottie,
              };
              if (mounted && !_isDisposed) {
                setState(() {
                  _typingPeerNames.remove(senderNick);
                  _appendMessageIfUnique(incomingMsg);
                });
                _scrollToLatestMessage(animated: true);
                if (!widget.isGroup) {
                  _shared.recordDirectMessageSent(
                    roomId: targetRoom,
                    peerUid: cleanS.isNotEmpty ? cleanS : sId,
                    peerName: senderNick,
                    messageText: msgText,
                    timeText: timeDisplay,
                    isFromMe: false,
                  );
                }
                if (msgType == 'sticker' && isRealtimeFresh) {
                  if (stickerVid.trim().isNotEmpty) {
                    _triggerCenterCircleStickerVideo(
                      msgId: msgId,
                      videoPath: stickerVid,
                      fallbackImage: stickerImg,
                      label: msgText,
                    );
                  } else if (stickerLottie.isNotEmpty) {
                    _triggerFullScreenLottie(msgId, stickerLottie);
                  }
                }
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'chat_messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'room_id',
              value: targetRoom,
            ),
            callback: (payload) {
              if (_isDisposed || !mounted) return;
              final updatedRow = payload.newRecord;
              final String msgId = (updatedRow['id'] ?? '').toString().trim();
              if (msgId.isEmpty) return;
              final List<String> readers = _extractReadByUids(updatedRow);
              for (final raw in _roomMessages) {
                if (raw is Map && (raw['id'] ?? '').toString().trim() == msgId) {
                  raw['readBy'] = readers;
                  break;
                }
              }
              setState(() {});
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('❌ 啟動 Realtime 失敗: $e');
    }
  }

  void _disposeStickerVideoController() {
    _stickerVideoFallbackTimer?.cancel();
    final ctrl = _stickerVideoController;
    _stickerVideoController = null;
    if (ctrl != null) {
      try {
        ctrl.setVolume(0);
        ctrl.pause();
      } catch (_) {}
      try {
        ctrl.dispose();
      } catch (_) {}
    }
  }

  void _closeCenterStickerVideoOverlay() {
    _disposeStickerVideoController();
    if (_isDisposed || !mounted) return;
    setState(() {
      _isPlayingStickerVideo = false;
      _stickerVideoReady = false;
      _activeStickerVideoPath = null;
      _activeStickerLabel = '';
    });
  }

  void _triggerCenterCircleStickerVideo({
    required String msgId,
    required String videoPath,
    required String fallbackImage,
    required String label,
  }) {
    final String cleanVid = videoPath.trim();
    if (cleanVid.isEmpty || _isDisposed || !mounted) return;
    final String key = '$_viewerCleanUid::$msgId::$cleanVid';
    if (!_globalPlayedStickerKeys.add(key)) return;
    _disposeStickerVideoController();
    HapticFeedback.mediumImpact();
    setState(() {
      _isPlayingStickerVideo = true;
      _stickerVideoReady = false;
      _activeStickerVideoPath = cleanVid;
      _activeStickerLabel = label;
    });
    _stickerVideoFallbackTimer = Timer(const Duration(seconds: 6), () {
      _closeCenterStickerVideoOverlay();
    });
    final ctrl =
        VideoPlayerController.asset(_activeStickerVideoPath ?? cleanVid);
    _stickerVideoController = ctrl;
    ctrl.initialize().then((_) {
      if (_isDisposed ||
          !mounted ||
          _stickerVideoController != ctrl ||
          !_isPlayingStickerVideo) {
        try {
          ctrl.dispose();
        } catch (_) {}
        return;
      }
      final Duration dur = ctrl.value.duration;
      if (dur > Duration.zero && dur < const Duration(seconds: 12)) {
        _stickerVideoFallbackTimer?.cancel();
        _stickerVideoFallbackTimer = Timer(
          dur + const Duration(milliseconds: 250),
          _closeCenterStickerVideoOverlay,
        );
      }
      setState(() => _stickerVideoReady = true);
      try {
        ctrl.setVolume(1.0);
        ctrl.setLooping(false);
        ctrl.play().catchError((_) {});
      } catch (_) {}
    }).catchError((e) {
      debugPrint('❌ [短片載入失敗] $e');
      if (!_isDisposed && mounted && _stickerVideoController == ctrl) {
        setState(() => _stickerVideoReady = false);
      }
    });
  }

  void _triggerFullScreenLottie(String msgId, String lottiePath) {
    if (lottiePath.trim().isEmpty || _isDisposed || !mounted) return;
    if (_isPlayingFullScreenSticker) return;
    final String key = '$_viewerCleanUid::$msgId::$lottiePath';
    if (!_globalPlayedStickerKeys.add(key)) return;
    _stickerFallbackTimer?.cancel();
    HapticFeedback.heavyImpact();
    setState(() {
      _isPlayingFullScreenSticker = true;
      _activeFullScreenLottiePath = lottiePath;
    });
    _stickerFallbackTimer = Timer(const Duration(seconds: 4), () {
      _clearFullScreenStickerOverlay();
    });
  }

  void _clearFullScreenStickerOverlay() {
    _stickerFallbackTimer?.cancel();
    if (_isDisposed || !mounted) return;
    setState(() {
      _isPlayingFullScreenSticker = false;
      _activeFullScreenLottiePath = null;
    });
  }

  Future<void> _checkGroupDismissedStatus() async {
    if (_isGroupDismissed || _isDisposed || !mounted) return;
    try {
      Map? row;
      if (widget.groupId != null && widget.groupId!.isNotEmpty) {
        row = await _supabase
            .from('groups')
            .select('id, is_dismissed, status, event_date, start_time')
            .eq('id', widget.groupId!)
            .maybeSingle();
      } else {
        final List rows = await _supabase
            .from('groups')
            .select('id, is_dismissed, status, event_date, start_time')
            .eq('group_name', widget.chatTitle)
            .limit(1);
        if (rows.isNotEmpty) row = rows.first as Map;
      }
      if (row != null && mounted && !_isDisposed) {
        final bool flagDismissed = row['is_dismissed'] == true ||
            (row['status'] ?? '').toString() == 'dismissed';
        final dt = _parseEventDateTime((row['event_date'] ?? '').toString(),
            (row['start_time'] ?? '').toString());
        final bool expired6h = dt != null &&
            !DateTime.now().isBefore(dt.add(const Duration(hours: 6)));
        if (flagDismissed || expired6h) {
          setState(() {
            _isGroupDismissed = true;
            _isPanelOpen = false;
            _isStickerPanelOpen = false;
            _isEmojiPanelOpen = false;
          });
        }
      }
    } catch (e) {
      debugPrint('❌ [_checkGroupDismissedStatus] $e');
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _typingStopTimer?.cancel();
    _stickerFallbackTimer?.cancel();
    _disposeStickerVideoController();
    _shared.removeListener(_onSharedStateUpdated);
    _hudScanController.dispose();
    _chatChannel?.unsubscribe();
    _textController.dispose();
    _chatScrollController.dispose();
    super.dispose();
  }

  String _currentTimeString() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  bool _isPublicOrDemoLiveRoom() {
    final String gid = (widget.groupId ?? '').trim().toLowerCase();
    final String title = widget.chatTitle.trim();
    final String target = widget.targetUid.trim().toLowerCase();
    const Set<String> publicIds = {
      'sz',
      'hk',
      'live_sz',
      'live_hk',
      'city_sz',
      'city_hk',
    };
    if (publicIds.contains(gid) || publicIds.contains(target)) return true;
    if (title == '深圳即時聊天室' ||
        title == '香港即時聊天室' ||
        title.contains('即時聊天室') ||
        title.contains('公共聊天室')) {
      return true;
    }
    return false;
  }

  String _buildNotificationPreviewText(String rawText, String msgType) {
    final String clean = rawText
        .replaceAll(RegExp(r'\[emj:[^\]]+\]'), '[表情]')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    String preview;
    if (msgType == 'sticker') {
      preview = clean.isNotEmpty ? '[表情包] $clean' : '[表情包]';
    } else if (msgType == 'mini_emoji') {
      preview = '[表情]';
    } else if (msgType == 'photo') {
      preview = (clean.isEmpty || clean.startsWith('http')) ? '[圖片]' : clean;
    } else if (msgType == 'location') {
      preview = PickedLocation.formatPreviewText(rawText, msgType: 'location');
    } else if (msgType == 'contact_card') {
      preview = clean.isNotEmpty ? clean : '[個人名片]';
    } else {
      preview = clean.isNotEmpty ? clean : '[新訊息]';
    }
    if (preview.length > 60) {
      return '${preview.substring(0, 60)}...';
    }
    return preview;
  }

  Future<void> _dispatchChatMessageNotifications({
    required String myUid,
    required String myName,
    required String fallbackPeerUid,
    required String previewText,
  }) async {
    try {
      if (_isPublicOrDemoLiveRoom()) return;

      if (!widget.isGroup) {
        String peerUid = _cleanUidOnly(widget.targetUid.trim());
        if (peerUid.isEmpty) {
          peerUid = _cleanUidOnly((_targetUserProfile['id'] ?? '').toString());
        }
        if (peerUid.isEmpty) {
          peerUid = _cleanUidOnly(fallbackPeerUid);
        }
        if (peerUid.isEmpty || peerUid == myUid || peerUid == 'peer') return;
        unawaited(_shared.sendUserNotification(
          recipientId: peerUid,
          category: 'direct_message',
          title: '$myName 傳來新私訊',
          body: previewText,
          targetType: 'chat',
          targetId: myUid,
          targetTitle: myName,
        ));
        return;
      }

      final String rawGid = (widget.groupId ?? '').trim();
      final String normGid = _shared.normalizeGroupId(rawGid);
      final String groupId = rawGid.isNotEmpty ? rawGid : normGid;
      if (groupId.isEmpty) return;

      final Set<String> memberUids = <String>{};
      void collectUid(dynamic raw) {
        final String uid = _cleanUidOnly((raw ?? '').toString());
        if (uid.isNotEmpty && uid != myUid) {
          memberUids.add(uid);
        }
      }

      for (final item in _realGroupRecipients) {
        if (item is Map) {
          collectUid(
              item['uid'] ?? item['userId'] ?? item['user_id'] ?? item['id']);
        }
      }

      final List<String> cacheKeys = <String>[
        if (rawGid.isNotEmpty) rawGid,
        if (normGid.isNotEmpty && normGid != rawGid) normGid,
      ];
      for (final key in cacheKeys) {
        final latestRow = _shared.getLatestGroupRow(key);
        if (latestRow != null) {
          collectUid(latestRow['creator_id'] ?? latestRow['host_id']);
          final dynamic rawList =
              latestRow['group_members'] ?? latestRow['members'];
          if (rawList is List) {
            for (final m in rawList) {
              if (m is Map) {
                collectUid(m['userId'] ?? m['user_id'] ?? m['id']);
              }
            }
          }
        }
        final joinState = _shared.getOrCreateGroupJoinState(key);
        if (joinState['members'] is List) {
          for (final m in (joinState['members'] as List)) {
            if (m is Map) {
              collectUid(m['userId'] ?? m['user_id'] ?? m['id']);
            }
          }
        }
      }

      if (memberUids.isEmpty) {
        Map? row = await _supabase
            .from('groups')
            .select('creator_id, group_members')
            .eq('id', groupId)
            .maybeSingle();
        if (row == null && normGid.isNotEmpty && normGid != groupId) {
          row = await _supabase
              .from('groups')
              .select('creator_id, group_members')
              .eq('id', normGid)
              .maybeSingle();
        }
        if (row == null &&
            normGid.isNotEmpty &&
            'grp_$normGid' != groupId) {
          row = await _supabase
              .from('groups')
              .select('creator_id, group_members')
              .eq('id', 'grp_$normGid')
              .maybeSingle();
        }
        if (row != null) {
          collectUid(row['creator_id']);
          final dynamic rawMembers = row['group_members'];
          if (rawMembers is List) {
            for (final m in rawMembers) {
              if (m is Map) {
                collectUid(m['userId'] ?? m['user_id'] ?? m['id']);
              }
            }
          }
        }
      }

      if (memberUids.isEmpty) return;
      final List<String> cappedRecipients = memberUids.take(40).toList();
      final String titleText = '${widget.chatTitle} 有新訊息';
      final String bodyText = '$myName：$previewText';
      for (final memberUid in cappedRecipients) {
        unawaited(_shared.sendUserNotification(
          recipientId: memberUid,
          category: 'group_message',
          title: titleText,
          body: bodyText,
          targetType: 'chat',
          targetId: groupId,
          targetTitle: widget.chatTitle,
        ));
      }
    } catch (e) {
      debugPrint('ℹ️ [_dispatchChatMessageNotifications] 略過: $e');
    }
  }

  Future<bool> _sendMessage(
    String text, {
    String type = 'text',
    String recipientId = '',
    String recipientName = '',
    String cardNickname = '',
    String cardRole = '',
    String targetGroupId = '',
    String targetGroupTitle = '',
    String stickerImage = '',
    String stickerVideo = '',
    String stickerLottie = '',
  }) async {
    if (_isGroupDismissed) {
      _shared.showTechBanner(
        '活動已結束，僅供查看',
        accentColor: const Color(0xFFFF4B2B),
      );
      return false;
    }
    if (_isPeerRestrictedForDm()) {
      _shared.showTechBanner(
        '已封鎖或拉黑，無法發訊',
        accentColor: const Color(0xFFFF4B2B),
      );
      return false;
    }
    final trimmed = text.trim();
    if (trimmed.isEmpty && type != 'sticker' && type != 'mini_emoji') {
      return false;
    }
    _typingStopTimer?.cancel();
    if (_amTyping) {
      _amTyping = false;
      _broadcastTypingStatus(false);
    }
    final String msgId = 'msg_${DateTime.now().microsecondsSinceEpoch}';
    final String rawB = widget.targetUid.trim().isNotEmpty
        ? widget.targetUid.trim()
        : widget.chatTitle.trim();
    final String targetRecipientId = widget.isGroup
        ? (recipientId.trim().isNotEmpty
            ? _cleanUidOnly(recipientId)
            : recipientName.trim())
        : _cleanUidOnly(rawB);
    final String cleanMe = _viewerCleanUid;
    final String nowTimeStr = _currentTimeString();
    final newMsg = {
      'id': msgId,
      'sender': 'me',
      'senderId': cleanMe,
      'senderName': _currentMyNickname,
      'recipientId': targetRecipientId,
      'recipientName':
          recipientName.isNotEmpty ? recipientName : widget.chatTitle,
      'time': nowTimeStr,
      'text': trimmed,
      'type': type,
      'readBy': <String>[],
      'cardNickname': cardNickname,
      'cardRole': cardRole,
      'targetGroupId': targetGroupId,
      'targetGroupTitle': targetGroupTitle,
      'stickerImage': stickerImage,
      'stickerVideo': stickerVideo,
      'stickerLottie': stickerLottie,
    };
    if (type != 'sticker' &&
        type != 'mini_emoji' &&
        type != 'location' &&
        type != 'photo') {
      _textController.clear();
    }
    if (!widget.isGroup) {
      _shared.recordDirectMessageSent(
        roomId: _computedRoomId,
        peerUid: targetRecipientId,
        peerName: widget.chatTitle,
        messageText: trimmed,
        timeText: nowTimeStr,
        isFromMe: true,
      );
    }
    try {
      await _supabase.from('chat_messages').insert({
        'id': msgId,
        'room_id': _computedRoomId,
        'sender_id': cleanMe,
        'recipient_id': targetRecipientId,
        'message': trimmed,
        'msg_type': type,
        'read_by': const <String>[],
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      debugPrint('❌ 寫入聊天訊息至 Supabase 失敗: $e');
      if (mounted && !_isDisposed) {
        _shared.showTechBanner('訊息傳送失敗，請檢查網路', accentColor: _neonRed);
      }
      return false;
    }
    unawaited(_dispatchChatMessageNotifications(
      myUid: cleanMe,
      myName: _currentMyNickname,
      fallbackPeerUid: targetRecipientId,
      previewText: _buildNotificationPreviewText(trimmed, type),
    ));
    if (mounted && !_isDisposed) {
      setState(() => _appendMessageIfUnique(newMsg));
      _scrollToLatestMessage(animated: true);
      if (type == 'sticker') {
        if (stickerVideo.trim().isNotEmpty) {
          _triggerCenterCircleStickerVideo(
            msgId: msgId,
            videoPath: stickerVideo,
            fallbackImage: stickerImage,
            label: trimmed,
          );
        } else if (stickerLottie.isNotEmpty) {
          _triggerFullScreenLottie(msgId, stickerLottie);
        }
      }
    }
    return true;
  }

  void _onTapMessageAvatar(bool isMe, Map msg) {
    if (isMe) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            backgroundColor: _pureBlack,
            appBar: AppBar(
              backgroundColor: _pureBlack,
              elevation: 0,
              iconTheme: const IconThemeData(color: _neonCyan),
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: _neonCyan, size: 18),
                onPressed: () => Navigator.pop(context),
              ),
              title: const Text(
                '個人主頁',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: _thinWeight),
              ),
            ),
            body: const ProfileScreen(),
          ),
        ),
      ).then((_) {
        if (mounted && !_isDisposed) {
          _syncMessagesAndProfiles();
          _markVisibleIncomingMessagesAsRead();
        }
      });
      return;
    }
    final String senderId = (msg['senderId'] ?? '').toString().trim();
    final String senderName = (msg['senderName'] ?? '').toString().trim();
    final String targetKey = widget.isGroup
        ? (senderId.isNotEmpty ? senderId : senderName)
        : (widget.targetUid.trim().isNotEmpty
            ? widget.targetUid.trim()
            : (senderId.isNotEmpty ? senderId : widget.chatTitle.trim()));
    if (targetKey.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            OtherUserProfileDetailScreen(userName: targetKey),
      ),
    ).then((_) {
      if (mounted && !_isDisposed) {
        _syncMessagesAndProfiles();
        _markVisibleIncomingMessagesAsRead();
      }
    });
  }

  Widget _buildAvatarSlot(bool isMe, Map msg, {required bool isRepeat}) {
    const double slotWidth = 36;
    const double slotHeight = 48;
    final EdgeInsets slotMargin =
        EdgeInsets.only(left: isMe ? 8 : 0, right: isMe ? 0 : 8);
    if (isRepeat) {
      return SizedBox(width: slotWidth + slotMargin.horizontal, height: 1);
    }
    final String sId = _cleanUidOnly((msg['senderId'] ?? '').toString());
    Map profile = isMe
        ? (_myUserProfile.isNotEmpty
            ? _myUserProfile
            : _findProfileByKey(_currentUserId))
        : _findProfileByKey(sId.isNotEmpty ? sId : widget.chatTitle);
    if (profile.isEmpty) profile = isMe ? _myUserProfile : _targetUserProfile;
    final String avatarUrl = _shared.resolveUserAvatarUrl(profile);
    return GestureDetector(
      onTap: () => _onTapMessageAvatar(isMe, msg),
      child: Container(
        width: slotWidth,
        height: slotHeight,
        margin: slotMargin,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF1A202E),
          borderRadius: BorderRadius.circular(6),
        ),
        child: _buildCachedNetworkAvatar(
          avatarUrl,
          fallbackIcon: Icons.person,
          iconSize: 20,
        ),
      ),
    );
  }

  void _showMessageActionMenu(BuildContext context, Map msg) {
    final String rawText = (msg['text'] ?? '').toString();
    final String msgType = (msg['type'] ?? msg['msg_type'] ?? 'text').toString();
    final String text = msgType == 'location'
        ? PickedLocation.formatReadableCopyText(rawText)
        : (msgType == 'photo' && rawText.trim().startsWith('http')
            ? '[圖片]'
            : rawText);
    final String msgId = (msg['id'] ?? '').toString();
    final String senderId =
        (msg['senderId'] ?? msg['sender_id'] ?? '').toString();
    final bool canDelete =
        _isMessageFromMe(senderId) || _currentUserId == 'admin';
    showModalBottomSheet(
      context: context,
      backgroundColor: _panelDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading:
                  const Icon(Icons.copy_rounded, color: _neonCyan, size: 20),
              title: const Text('複製文字',
                  style: TextStyle(color: Colors.white, fontSize: 14)),
              onTap: () {
                Navigator.pop(sheetContext);
                Clipboard.setData(ClipboardData(text: text));
                _shared.showTechBanner('已複製訊息文字', accentColor: _neonCyan);
              },
            ),
            ListTile(
              leading: const Icon(Icons.reply_rounded,
                  color: _brightCyan, size: 20),
              title: const Text('引用回覆',
                  style: TextStyle(color: Colors.white, fontSize: 14)),
              onTap: () {
                Navigator.pop(sheetContext);
                setState(() {
                  _textController.text = '「$text」\n';
                  _textController.selection = TextSelection.fromPosition(
                    TextPosition(offset: _textController.text.length),
                  );
                });
              },
            ),
            if (canDelete)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Colors.redAccent, size: 20),
                title: const Text('刪除此則訊息',
                    style: TextStyle(color: Colors.redAccent, fontSize: 14)),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  setState(() {
                    _roomMessages
                        .removeWhere((m) => (m is Map) && (m['id'] == msgId));
                  });
                  if (msgId.isNotEmpty) {
                    try {
                      await _supabase
                          .from('chat_messages')
                          .delete()
                          .eq('id', msgId);
                    } catch (e) {
                      debugPrint('❌ [刪除訊息錯誤] $e');
                    }
                  }
                  _shared.showTechBanner('已刪除訊息', accentColor: _neonRed);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnifiedStreamChatBubble({
    required BuildContext context,
    required bool isMe,
    required Map msg,
    required String timeStr,
  }) {
    final String msgType = (msg['type'] ?? 'text').toString();
    final Color baseFill = isMe
        ? _myLightYellowBg.withValues(alpha: 0.11)
        : _otherLightBlueBg.withValues(alpha: 0.11);
    final Color streamTint =
        isMe ? const Color(0xFFFFFFE6) : const Color(0xFFE0FAFF);
    final String rawMsgText = (msg['text'] ?? '').toString();
    final String stickerImg = (msg['stickerImage'] ?? '').toString();
    const String gameToken = '"遊戲圖標"';
    const TextStyle messageTextStyle = TextStyle(
      color: _bubbleWhiteText,
      fontSize: 15.5,
      fontWeight: _thinWeight,
    );

    return GestureDetector(
      onLongPress: () => _showMessageActionMenu(context, msg),
      child: Container(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
        decoration: BoxDecoration(
          color: baseFill,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: baseFill.withValues(alpha: 0.25),
              blurRadius: 8,
              spreadRadius: 0.2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AnimatedBuilder(
            animation: _hudScanController,
            builder: (context, child) {
              final double t = _hudScanController.value;
              final bool showSweep = t < 0.24;
              final double sweepX = -1.4 + (t / 0.24) * 2.8;
              return Stack(
                children: [
                  if (showSweep)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment(sweepX - 0.35, -0.25),
                              end: Alignment(sweepX + 0.35, 0.25),
                              colors: [
                                Colors.transparent,
                                streamTint.withValues(alpha: 0.24),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  child!,
                ],
              );
            },
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 13, vertical: 9.5),
              child: (msgType == 'sticker' || msgType == 'mini_emoji') &&
                      stickerImg.isNotEmpty
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Image.asset(
                          stickerImg,
                          width: msgType == 'mini_emoji' ? 48 : 80,
                          height: msgType == 'mini_emoji' ? 48 : 80,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                              Icons.broken_image,
                              color: Colors.white54,
                              size: 36),
                        ),
                        if (timeStr.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(timeStr,
                              style: const TextStyle(
                                  color: _bubbleSubWhiteText,
                                  fontSize: 9.5,
                                  fontWeight: _thinWeight)),
                        ],
                      ],
                    )
                  : msgType == 'photo' && rawMsgText.trim().startsWith('http')
                      ? _buildPhotoMessageBubble(
                          context,
                          rawMsgText.trim(),
                          timeStr,
                        )
                  : msgType == 'location'
                      ? _buildLocationMessageBubble(
                          context,
                          rawMsgText,
                          timeStr,
                        )
                      : msgType == 'contact_card'
                      ? GestureDetector(
                          onTap: () {
                            final String targetUser =
                                (msg['cardNickname'] ?? '').toString().trim();
                            if (targetUser.isEmpty) return;
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    OtherUserProfileDetailScreen(
                                        userName: targetUser),
                              ),
                            );
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircleAvatar(
                                radius: 14,
                                backgroundColor: Color(0xFF152232),
                                child: Icon(Icons.badge_rounded,
                                    color: _brightCyan, size: 16),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '名片：${msg['cardNickname'] ?? '社群用戶'}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    const Text(
                                      '點擊瀏覽個人主頁 ›',
                                      style: TextStyle(
                                        color: _neonCyan,
                                        fontSize: 10,
                                        fontWeight: _thinWeight,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (timeStr.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Text(timeStr,
                                    style: const TextStyle(
                                        color: _bubbleSubWhiteText,
                                        fontSize: 9.5,
                                        fontWeight: _thinWeight)),
                              ],
                            ],
                          ),
                        )
                      : rawMsgText.contains(gameToken)
                          ? RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: rawMsgText.split(gameToken).first,
                                    style: const TextStyle(
                                      color: _neonYellow,
                                      fontSize: 15.5,
                                      fontStyle: FontStyle.italic,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const WidgetSpan(
                                    alignment: PlaceholderAlignment.middle,
                                    child: Padding(
                                      padding:
                                          EdgeInsets.symmetric(horizontal: 4),
                                      child: Icon(Icons.grid_view_rounded,
                                          color: _neonCyan, size: 18),
                                    ),
                                  ),
                                  TextSpan(
                                    text: rawMsgText.length >
                                            rawMsgText.indexOf(gameToken) +
                                                gameToken.length
                                        ? rawMsgText.substring(
                                            rawMsgText.indexOf(gameToken) +
                                                gameToken.length)
                                        : '',
                                    style: const TextStyle(
                                      color: _brightCyan,
                                      fontSize: 15.5,
                                      fontStyle: FontStyle.italic,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  if (timeStr.isNotEmpty)
                                    TextSpan(
                                      text: '  $timeStr',
                                      style: const TextStyle(
                                          color: _bubbleSubWhiteText,
                                          fontSize: 9.5,
                                          fontWeight: _thinWeight),
                                    ),
                                ],
                              ),
                            )
                          : RichText(
                              text: TextSpan(
                                children: [
                                  ..._buildMixedTextAndEmojiSpans(
                                    rawMsgText,
                                    textStyle: messageTextStyle,
                                  ),
                                  if (timeStr.isNotEmpty)
                                    TextSpan(
                                      text: '  $timeStr',
                                      style: const TextStyle(
                                          color: _bubbleSubWhiteText,
                                          fontSize: 9.5,
                                          fontWeight: _thinWeight),
                                    ),
                                ],
                              ),
                            ),
            ),
          ),
        ),
      ),
    );
  }

  final ImagePicker _chatImagePicker = ImagePicker();
  bool _isUploadingChatPhoto = false;

  Widget _buildPhotoMessageBubble(
    BuildContext context,
    String imageUrl,
    String timeStr,
  ) {
    final Widget photoWidget = kIsWeb
        ? Image.network(
            imageUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Center(
              child: Icon(Icons.broken_image_outlined,
                  color: Colors.white54, size: 32),
            ),
          )
        : CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.cover,
            memCacheWidth: 480,
            placeholder: (_, __) => const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _neonCyan,
                ),
              ),
            ),
            errorWidget: (_, __, ___) => const Center(
              child: Icon(Icons.broken_image_outlined,
                  color: Colors.white54, size: 32),
            ),
          );

    return GestureDetector(
      onTap: () => _openFullScreenPhotoViewer(context, imageUrl),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 196,
          height: 196,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(color: const Color(0xFF0D1420), child: photoWidget),
              if (timeStr.isNotEmpty)
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      timeStr,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: _thinWeight,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openFullScreenPhotoViewer(BuildContext context, String imageUrl) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.94),
      builder: (dialogContext) => Stack(
        children: [
          Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: kIsWeb
                  ? Image.network(imageUrl, fit: BoxFit.contain)
                  : CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.contain),
            ),
          ),
          Positioned(
            top: 44,
            right: 16,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(dialogContext),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndSendChatPhoto(ImageSource source) async {
    if (_isGroupDismissed || _isUploadingChatPhoto) return;
    if (_isPeerRestrictedForDm()) {
      _shared.showTechBanner(
        '已封鎖或拉黑，無法發訊',
        accentColor: _neonRed,
      );
      return;
    }
    _isUploadingChatPhoto = true;
    try {
      final ImageSource effectiveSource =
          kIsWeb ? ImageSource.gallery : source;
      final XFile? picked = await _chatImagePicker.pickImage(
        source: effectiveSource,
        imageQuality: 82,
        maxWidth: 1440,
      );
      if (picked == null || !mounted || _isDisposed) return;
      _shared.showTechBanner('正在上傳照片...', accentColor: _neonCyan);
      final String uploadedUrl = await _shared.uploadChatPhotoToSupabase(
        picked,
        roomId: _computedRoomId,
      );
      if (!mounted || _isDisposed) return;
      if (uploadedUrl.isEmpty) {
        _shared.showTechBanner('照片上傳失敗，請稍後重試', accentColor: _neonRed);
        return;
      }
      await _sendMessage(uploadedUrl, type: 'photo');
    } catch (e) {
      debugPrint('❌ 聊天選取或上傳照片失敗: $e');
      if (mounted && !_isDisposed) {
        _shared.showTechBanner('無法讀取照片，請檢查相簿或相機權限', accentColor: _neonRed);
      }
    } finally {
      _isUploadingChatPhoto = false;
    }
  }

  void _showPhotoActionSheet(BuildContext context) {
    if (_isGroupDismissed) return;
    if (_isPeerRestrictedForDm()) {
      _shared.showTechBanner('已封鎖或拉黑，無法發訊', accentColor: _neonRed);
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: _panelDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_rounded,
                      color: _neonCyan),
                  title: const Text('從相簿選擇照片',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: _thinWeight)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    unawaited(_pickAndSendChatPhoto(ImageSource.gallery));
                  },
                ),
                if (!kIsWeb)
                  ListTile(
                    leading: const Icon(Icons.camera_alt_rounded,
                        color: _brightCyan),
                    title: const Text('即時拍照發送',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: _thinWeight)),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      unawaited(_pickAndSendChatPhoto(ImageSource.camera));
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showContactCardPickerSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _panelDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final List friends = List.from(_shared.localFriendsList);
        final candidates = friends.isNotEmpty
            ? friends
            : [
                {'name': _currentMyNickname, 'role': '發起人'},
                {'name': 'Roy', 'role': '好友'},
                {'name': 'Maggie', 'role': '好友'},
              ];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '分享個人名片',
                  style: TextStyle(
                      color: _neonCyan,
                      fontSize: 15,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ...candidates.map((c) {
                  final String nick =
                      (c is Map ? (c['name'] ?? '用戶') : c).toString();
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      radius: 16,
                      backgroundColor: Color(0xFF152232),
                      child: Icon(Icons.person, color: _neonCyan, size: 18),
                    ),
                    title: Text(nick,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 13.5)),
                    trailing: const Icon(Icons.send_rounded,
                        color: _neonCyan, size: 18),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _sendMessage(
                        '分享了個人名片：$nick',
                        type: 'contact_card',
                        cardNickname: nick,
                        cardRole: '用戶',
                      );
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLocationMessageBubble(
    BuildContext context,
    String rawPayload,
    String timeStr,
  ) {
    final PickedLocation loc = PickedLocation.tryParsePayload(rawPayload) ??
        PickedLocation(
          title: '分享位置',
          address: rawPayload.trim().isNotEmpty ? rawPayload.trim() : '點擊查看地圖導航',
        );
    return GestureDetector(
      onTap: () => LocationService.showNavigationDialog(
        context: context,
        title: loc.title,
        address: loc.address,
        subtitle: widget.isGroup ? '群聊分享位置' : '私聊分享位置',
        latitude: loc.latitude,
        longitude: loc.longitude,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 196, maxWidth: 236),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 70,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0C2233),
                    Color(0xFF14354B),
                    Color(0xFF0B1726),
                  ],
                ),
                border: Border.all(
                  color: _neonCyan.withValues(alpha: 0.35),
                  width: 0.9,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: 10,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: loc.hasCoordinates
                              ? _neonCyan.withValues(alpha: 0.55)
                              : Colors.white24,
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        loc.hasCoordinates ? 'GPS 精準定位' : '地點分享',
                        style: TextStyle(
                          color: loc.hasCoordinates ? _brightCyan : Colors.white70,
                          fontSize: 9.5,
                          fontWeight: _thinWeight,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _neonCyan.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(color: _neonCyan, width: 1.2),
                        boxShadow: [
                          BoxShadow(
                            color: _neonCyan.withValues(alpha: 0.42),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: _neonYellow,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (loc.address.isNotEmpty && loc.address != loc.title) ...[
              const SizedBox(height: 2),
              Text(
                loc.address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  height: 1.3,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(
                  child: Text(
                    '點擊開啟地圖導航 ›',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _neonCyan,
                      fontSize: 10.5,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ),
                if (timeStr.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(
                    timeStr,
                    style: const TextStyle(
                      color: _bubbleSubWhiteText,
                      fontSize: 9.5,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showLocationPickerAndSend() async {
    if (_isGroupDismissed) return;
    if (_isPeerRestrictedForDm()) {
      _shared.showTechBanner(
        '已封鎖或拉黑，無法發訊',
        accentColor: _neonRed,
      );
      return;
    }
    final PickedLocation? picked = await LocationService.showLocationPickerSheet(
      context: context,
      sheetTitle: widget.isGroup ? '發送定位到群聊' : '發送我的位置',
      confirmLabel: '發送此位置',
      cityBias: _shared.currentUserCity,
    );
    if (picked == null || !mounted || _isDisposed) return;
    await _sendMessage(
      picked.encodePayload(),
      type: 'location',
    );
  }

  void _handleFeaturePanelTap(BuildContext context, String label) {
    if (_isGroupDismissed) return;
    if (label == '照片') {
      _showPhotoActionSheet(context);
    } else if (label == '定位') {
      unawaited(_showLocationPickerAndSend());
    } else if (label == '名片') {
      _showContactCardPickerSheet(context);
    }
  }

  void _showSearchInChatDialog(BuildContext context) {
    final searchCtrl = TextEditingController(text: _chatSearchFilter);
    showDialog(
      context: context,
      builder: (context) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _panelDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Row(
            children: [
              Icon(Icons.search_rounded, color: _neonCyan, size: 20),
              SizedBox(width: 8),
              Text('查找聊天內容',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: _thinWeight)),
            ],
          ),
          content: TextField(
            controller: searchCtrl,
            autofocus: true,
            style: const TextStyle(
                color: Colors.white, fontSize: 13.5, fontWeight: _thinWeight),
            decoration: InputDecoration(
              hintText: '輸入關鍵字過濾目前訊息...',
              hintStyle: const TextStyle(
                  color: Colors.white30,
                  fontSize: 12.5,
                  fontWeight: _thinWeight),
              filled: true,
              fillColor: const Color(0xFF0D131F),
              prefixIcon: const Icon(Icons.search, color: _neonCyan, size: 18),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
          actions: [
            if (_chatSearchFilter.isNotEmpty)
              TextButton(
                onPressed: () {
                  setState(() => _chatSearchFilter = '');
                  searchCtrl.dispose();
                  Navigator.pop(context);
                },
                child: const Text('顯示全部',
                    style:
                        TextStyle(color: Colors.grey, fontWeight: _thinWeight)),
              ),
            ElevatedButton(
              onPressed: () {
                setState(() => _chatSearchFilter = searchCtrl.text.trim());
                searchCtrl.dispose();
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF13384C),
                side: const BorderSide(color: _neonCyan),
              ),
              child: const Text('篩選',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangeBgDialog(BuildContext context) {
    const themes = ['預設暗黑', '霓虹夜影', '深海極光'];
    showDialog(
      context: context,
      builder: (context) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _panelDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
          ),
          title: const Text('設定目前聊天背景',
              style: TextStyle(
                  color: Colors.white, fontSize: 16, fontWeight: _thinWeight)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: themes.map((t) {
              final bool selected = _activeTheme == t;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t,
                    style: TextStyle(
                        color: selected ? _neonCyan : Colors.white70,
                        fontSize: 13.5,
                        fontWeight: _thinWeight)),
                trailing: selected
                    ? const Icon(Icons.check, color: _neonCyan, size: 18)
                    : null,
                onTap: () {
                  setState(() => _activeTheme = t);
                  Navigator.pop(context);
                  _shared.showTechBanner('已切換背景：$t');
                },
              );
            }).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('關閉',
                  style: TextStyle(color: _neonCyan, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _panelDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.45)),
          ),
          title: const Row(
            children: [
              Icon(Icons.delete_forever_rounded,
                  color: Colors.redAccent, size: 22),
              SizedBox(width: 8),
              Text('刪除聊天記錄',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: _thinWeight)),
            ],
          ),
          content: Text(
            '確定要清空「${widget.chatTitle}」的聊天記錄嗎？\n僅清除此聊天室記錄，不會影響其他群組或個人聊天，此操作無法復原。',
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.4,
                fontWeight: _thinWeight),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消',
                  style:
                      TextStyle(color: Colors.white54, fontWeight: _thinWeight)),
            ),
            ElevatedButton(
              onPressed: () async {
                _shared.clearRoomMessages(
                    chatTitle: widget.chatTitle, isGroup: widget.isGroup);
                try {
                  await _supabase
                      .from('chat_messages')
                      .delete()
                      .eq('room_id', _computedRoomId);
                } catch (e) {
                  debugPrint('❌ [清空聊天記錄錯誤] $e');
                }
                if (mounted && !_isDisposed) {
                  setState(() {});
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  _shared.showTechBanner('已清空聊天記錄');
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('確認刪除',
                  style: TextStyle(color: Colors.white, fontWeight: _thinWeight)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _removeMeFromGroupInSupabase(String rawGid) async {
    final String cleanGid = _shared.normalizeGroupId(rawGid);
    final String myUid = _currentUserId;
    if (cleanGid.isEmpty || myUid.isEmpty) return;
    try {
      final row = await _supabase
          .from('groups')
          .select('id, group_members, enrolled_count')
          .eq('id', cleanGid)
          .maybeSingle();
      if (row == null) return;
      final List rawMembers = (row['group_members'] is List)
          ? List.from(row['group_members'] as List)
          : const [];
      final int beforeLen = rawMembers.length;
      rawMembers.removeWhere((m) {
        if (m is! Map) return false;
        final String uId =
            (m['userId'] ?? m['user_id'] ?? '').toString().trim();
        final String uName = (m['name'] ?? '').toString().trim();
        return (uId.isNotEmpty && _cleanUidOnly(uId) == _cleanUidOnly(myUid)) ||
            (uName.isNotEmpty && uName == _shared.currentUserName.trim());
      });
      final int currentEnrolled =
          (row['enrolled_count'] as int?) ?? rawMembers.length;
      final int nextEnrolled = rawMembers.length < beforeLen
          ? (currentEnrolled - 1).clamp(0, 9999)
          : currentEnrolled;
      await _supabase.from('groups').update({
        'group_members': rawMembers,
        'enrolled_count': nextEnrolled,
      }).eq('id', cleanGid);
    } catch (e) {
      debugPrint('❌ [_removeMeFromGroupInSupabase] $e');
    }
  }

  void _confirmAndBlockGroup(BuildContext context) {
    final String rawGid = (widget.groupId ?? '').trim();
    final String effectiveGid =
        rawGid.isNotEmpty ? rawGid : widget.chatTitle.trim();
    if (effectiveGid.isEmpty) return;
    showDialog(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _panelDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonRed.withValues(alpha: 0.6)),
          ),
          title: Text('封鎖群組 · ${widget.chatTitle}',
              style: const TextStyle(
                  color: _neonRed, fontSize: 16, fontWeight: FontWeight.bold)),
          content: const Text(
            '確定要封鎖此群組嗎？\n確定後將退出本群，且在組局頁面再也看不到此群的消息。',
            style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.5,
                fontWeight: _thinWeight),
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
                Navigator.pop(dialogContext);
                final bool ok = await _shared.blockAndExitGroup(
                  groupId: effectiveGid,
                  groupName: widget.chatTitle,
                );
                if (rawGid.isNotEmpty) {
                  await _removeMeFromGroupInSupabase(rawGid);
                }
                if (_isDisposed || !mounted || !context.mounted) return;
                _shared.showTechBanner(
                  ok ? '已封鎖並退出群組' : '封鎖同步失敗',
                  accentColor: _neonRed,
                );
                Navigator.pop(context, true);
              },
              child: const Text('確定封鎖',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _openPrivateChatReportDialog(BuildContext context) {
    final String rawTarget = widget.targetUid.trim().isNotEmpty
        ? widget.targetUid.trim()
        : widget.chatTitle.trim();
    final String cleanTargetUid = _cleanUidOnly(rawTarget);
    const reasons = [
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
            backgroundColor: _panelDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: _neonCyan.withValues(alpha: 0.4)),
            ),
            title: Text('舉報 ${widget.chatTitle}',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: _thinWeight)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final r in reasons)
                    RadioListTile<String>(
                      title: Text(r,
                          style: TextStyle(
                              color: selectedReason == r
                                  ? _brightCyan
                                  : Colors.white70,
                              fontSize: 13,
                              fontWeight: _thinWeight)),
                      value: r,
                      groupValue: selectedReason,
                      activeColor: _neonCyan,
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
                        fontWeight: _thinWeight),
                    decoration: InputDecoration(
                      hintText: '補充說明（選填）...',
                      hintStyle: const TextStyle(
                          color: Colors.white38,
                          fontSize: 12,
                          fontWeight: _thinWeight),
                      filled: true,
                      fillColor: Colors.black26,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                            color: _neonCyan.withValues(alpha: 0.3)),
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
                    style: TextStyle(
                        color: Colors.white54, fontWeight: _thinWeight)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _neonRed),
                onPressed: () async {
                  final String detail = detailController.text.trim();
                  Navigator.pop(dialogContext);
                  final bool ok = await _shared.submitPostReportToSupabase(
                    postId: cleanTargetUid.isNotEmpty
                        ? 'user_$cleanTargetUid'
                        : widget.chatTitle,
                    reason: selectedReason,
                    targetType: 'user',
                    targetId: cleanTargetUid.isNotEmpty
                        ? cleanTargetUid
                        : widget.chatTitle,
                    targetName: widget.chatTitle,
                    customDetail: detail,
                  );
                  if (!mounted) return;
                  _shared.showTechBanner(
                    ok ? '已提交對${widget.chatTitle}的舉報' : '舉報提交失敗',
                    accentColor: ok ? _neonRed : _neonCyan,
                  );
                },
                child: const Text('確認舉報',
                    style:
                        TextStyle(color: Colors.white, fontWeight: _thinWeight)),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() => detailController.dispose());
  }

  Decoration _buildChatAreaDecoration() {
    if (_activeTheme == '霓虹夜影') {
      return const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1A142C), _pureBlack],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      );
    }
    if (_activeTheme == '深海極光') {
      return const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0B2230), _pureBlack],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      );
    }
    return const BoxDecoration(color: _pureBlack);
  }

  void _showSettingsBottomSheet(BuildContext context) {
    final bool peerBlocked = _isPeerBlockedForDm();
    final bool peerBlacklisted = _isPeerBlacklistedForDm();
    showModalBottomSheet(
      context: context,
      backgroundColor: _panelDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return DefaultTextStyle.merge(
              style: const TextStyle(fontWeight: _thinWeight),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _neonCyan.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildSettingItem(
                        title: '查找聊天內容',
                        trailing: const Icon(Icons.arrow_forward_ios,
                            size: 14, color: _neonCyan),
                        onTap: () {
                          Navigator.pop(context);
                          _showSearchInChatDialog(context);
                        },
                      ),
                      _buildSettingSwitchItem(
                        title: '新訊息免打擾',
                        value: _isDoNotDisturb,
                        onChanged: (val) {
                          setModalState(() => _isDoNotDisturb = val);
                          setState(() {});
                        },
                      ),
                      _buildSettingSwitchItem(
                        title: '聊天置頂',
                        value: _isPinned,
                        onChanged: (val) {
                          setModalState(() => _isPinned = val);
                          setState(() {});
                        },
                      ),
                      _buildSettingSwitchItem(
                        title: '提醒',
                        value: _isRemind,
                        onChanged: (val) {
                          setModalState(() => _isRemind = val);
                          setState(() {});
                        },
                      ),
                      _buildSettingItem(
                        title: '設定目前聊天背景',
                        trailing: const Icon(Icons.arrow_forward_ios,
                            size: 14, color: _neonCyan),
                        onTap: () {
                          Navigator.pop(context);
                          _showChangeBgDialog(context);
                        },
                      ),
                      _buildSettingItem(
                        title: '刪除聊天記錄',
                        titleColor: Colors.redAccent,
                        onTap: () {
                          Navigator.pop(context);
                          _showDeleteConfirmDialog(context);
                        },
                      ),
                      if (widget.isGroup)
                        _buildSettingItem(
                          title: '封鎖',
                          titleColor: _neonRed,
                          trailing: const Icon(Icons.arrow_forward_ios,
                              size: 14, color: Colors.white54),
                          onTap: () {
                            Navigator.pop(context);
                            _confirmAndBlockGroup(context);
                          },
                        )
                      else ...[
                        _buildSettingItem(
                          title: peerBlocked ? '解除封鎖' : '封鎖',
                          titleColor: peerBlocked ? _neonYellow : _neonRed,
                          trailing: const Icon(Icons.arrow_forward_ios,
                              size: 14, color: Colors.white54),
                          onTap: () {
                            Navigator.pop(context);
                            _toggleDmBlock();
                          },
                        ),
                        _buildSettingItem(
                          title: peerBlacklisted ? '取消拉黑' : '拉黑',
                          titleColor: peerBlacklisted ? _neonYellow : _neonRed,
                          trailing: const Icon(Icons.arrow_forward_ios,
                              size: 14, color: Colors.white54),
                          onTap: () {
                            Navigator.pop(context);
                            _toggleDmBlacklist();
                          },
                        ),
                        _buildSettingItem(
                          title: '舉報',
                          titleColor: _neonRed,
                          trailing: const Icon(Icons.arrow_forward_ios,
                              size: 14, color: Colors.white54),
                          onTap: () {
                            Navigator.pop(context);
                            _openPrivateChatReportDialog(context);
                          },
                        ),
                      ],
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSettingItem({
    required String title,
    Widget? trailing,
    Color titleColor = Colors.white,
    required VoidCallback onTap,
  }) {
    return ListTile(
      title: Text(title,
          style: TextStyle(
              color: titleColor, fontSize: 15, fontWeight: _thinWeight)),
      trailing: trailing,
      onTap: onTap,
      dense: true,
    );
  }

  Widget _buildSettingSwitchItem({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      title: Text(title,
          style: const TextStyle(
              color: Colors.white, fontSize: 15, fontWeight: _thinWeight)),
      value: value,
      onChanged: onChanged,
      activeThumbColor: _brightCyan,
      activeTrackColor: _neonCyan.withValues(alpha: 0.45),
      dense: true,
    );
  }

  void _handleStickerSelection(Map sticker) {
    final String name = (sticker['name'] ?? '表情包').toString();
    final String image = (sticker['image'] ?? '').toString();
    final String video = (sticker['video'] ?? '').toString();
    final String lottie = (sticker['lottie'] ?? '').toString();
    _sendMessage(
      name,
      type: 'sticker',
      stickerImage: image,
      stickerVideo: video,
      stickerLottie: lottie,
    );
  }

  Widget _buildTechInputPanel(BuildContext context) {
    return ChatInputPanel(
      textController: _textController,
      isPanelOpen: _isPanelOpen,
      isStickerPanelOpen: _isStickerPanelOpen,
      isEmojiPanelOpen: _isEmojiPanelOpen,
      customStickers: _customStickers,
      emojiList: _emojiList,
      onSendText: (val) => _sendMessage(val),
      onTextChanged: _onUserTypingInput,
      onInputTap: () => setState(() {
        _isPanelOpen = false;
        _isStickerPanelOpen = false;
        _isEmojiPanelOpen = false;
      }),
      onToggleStickerPanel: () => setState(() {
        FocusScope.of(context).unfocus();
        _isPanelOpen = false;
        _isEmojiPanelOpen = false;
        _isStickerPanelOpen = !_isStickerPanelOpen;
      }),
      onToggleEmojiPanel: () => setState(() {
        FocusScope.of(context).unfocus();
        _isPanelOpen = false;
        _isStickerPanelOpen = false;
        _isEmojiPanelOpen = !_isEmojiPanelOpen;
      }),
      onToggleFeaturePanel: () => setState(() {
        FocusScope.of(context).unfocus();
        _isStickerPanelOpen = false;
        _isEmojiPanelOpen = false;
        _isPanelOpen = !_isPanelOpen;
      }),
      onFeatureItemTap: (label) => _handleFeaturePanelTap(context, label),
      onStickerTap: (item) {
        if (item is Map) {
          _handleStickerSelection(item);
        }
      },
      onEmojiTap: (emoji) {
        final String clean = emoji.trim();
        final Map miniMeta = _findMiniEmojiMetaByTextOrId(clean);
        if (miniMeta.isNotEmpty) {
          final String id = (miniMeta['id'] ?? clean).toString().trim();
          _insertTextAtCursor('[emj:$id]');
        } else {
          _insertTextAtCursor(emoji);
        }
      },
    );
  }

  Widget _buildCenterCircleStickerOverlay() {
    if (!_isPlayingStickerVideo) return const SizedBox.shrink();
    final ctrl = _stickerVideoController;
    final bool hasReadyVideo =
        _stickerVideoReady && ctrl != null && ctrl.value.isInitialized;
    // 短片尚未載入完成前，不先顯示靜態代表圖，直接等影片準備好才出現
    if (!hasReadyVideo) return const SizedBox.shrink();

    final Size screenSize = MediaQuery.of(context).size;
    final double naturalW = ctrl.value.size.width > 0
        ? ctrl.value.size.width
        : screenSize.width * 0.92;
    final double naturalH = ctrl.value.size.height > 0
        ? ctrl.value.size.height
        : screenSize.height * 0.78;
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _closeCenterStickerVideoOverlay,
        child: Center(
          child: Opacity(
            opacity: 0.70,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: screenSize.width * 0.96,
                    maxHeight: screenSize.height * 0.84,
                  ),
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: naturalW,
                      height: naturalH,
                      child: VideoPlayer(ctrl),
                    ),
                  ),
                ),
                if (_activeStickerLabel.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _activeStickerLabel,
                      style: const TextStyle(
                        color: _neonYellow,
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleMessages = _roomMessages.where((msg) {
      if (_chatSearchFilter.isEmpty) return true;
      return (msg as Map)['text']
          .toString()
          .toLowerCase()
          .contains(_chatSearchFilter.toLowerCase());
    }).toList();
    final bool peerRestricted = _isPeerRestrictedForDm();
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: _thinWeight),
      child: GestureDetector(
        onTap: () {
          FocusScope.of(context).unfocus();
          setState(() {
            _isPanelOpen = false;
            _isStickerPanelOpen = false;
            _isEmojiPanelOpen = false;
          });
        },
        child: Scaffold(
          backgroundColor: _pureBlack,
          appBar: AppBar(
            backgroundColor: _pureBlack,
            elevation: 0,
            iconTheme: const IconThemeData(color: _neonCyan),
            centerTitle: true,
            title: Column(
              children: [
                Text(widget.chatTitle,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: _thinWeight)),
                if (!widget.isGroup && peerRestricted)
                  Text(
                    _isPeerBlacklistedForDm()
                        ? '已拉黑（無法發送訊息）'
                        : '已封鎖（無法發送訊息）',
                    style: const TextStyle(
                        color: _neonRed,
                        fontSize: 10,
                        fontWeight: _thinWeight),
                  ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: () => _showSettingsBottomSheet(context),
                icon: const Icon(Icons.settings_rounded,
                    color: _neonCyan, size: 20),
                tooltip: '聊天設定',
              ),
              IconButton(
                onPressed: () {
                  if (widget.isGroup) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => GroupDetailScreen(
                          groupId: widget.groupId,
                          groupName: widget.chatTitle,
                        ),
                      ),
                    ).then((_) {
                      _checkGroupDismissedStatus();
                      _syncMessagesAndProfiles();
                      _markVisibleIncomingMessagesAsRead();
                    });
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OtherUserProfileDetailScreen(
                          userName: widget.targetUid.isNotEmpty
                              ? widget.targetUid
                              : widget.chatTitle,
                        ),
                      ),
                    ).then((_) {
                      _syncMessagesAndProfiles();
                      _markVisibleIncomingMessagesAsRead();
                    });
                  }
                },
                icon: Icon(
                  widget.isGroup
                      ? Icons.groups_rounded
                      : Icons.account_circle_rounded,
                  color: _brightCyan,
                  size: 22,
                ),
                tooltip: widget.isGroup ? '群組詳情與設定' : '查看個人主頁',
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Stack(
            children: [
              Column(
                children: [
                  if (_isGroupDismissed)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      color: const Color(0xFF1E2230),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline_rounded,
                              color: _neonCyan, size: 15),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text('此活動已結束或解散，僅供查看歷史紀錄',
                                style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.5,
                                    fontWeight: _thinWeight)),
                          ),
                        ],
                      ),
                    ),
                  if (_chatSearchFilter.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 5),
                      color: _panelDark,
                      child: Row(
                        children: [
                          Text(
                            '搜尋過濾：「$_chatSearchFilter」(${visibleMessages.length} 則)',
                            style: const TextStyle(
                                color: _neonCyan,
                                fontSize: 11.5,
                                fontWeight: _thinWeight),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () => setState(() => _chatSearchFilter = ''),
                            child: const Text('清除',
                                style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                    fontWeight: _thinWeight)),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: Container(
                      decoration: _buildChatAreaDecoration(),
                      child: visibleMessages.isEmpty
                          ? const Center(
                              child: Text('暫無聊天訊息',
                                  style: TextStyle(
                                      color: Colors.white38,
                                      fontSize: 13,
                                      fontWeight: _thinWeight)),
                            )
                          : ListView.builder(
                              controller: _chatScrollController,
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              itemCount: visibleMessages.length,
                              itemBuilder: (context, index) {
                                final msg = visibleMessages[index] as Map;
                                final String sId =
                                    (msg['senderId'] ?? '').toString().trim();
                                final bool isMe = sId.isNotEmpty
                                    ? _isMessageFromMe(sId)
                                    : (msg['sender'] == 'me');
                                final String senderName =
                                    _resolveSenderLabelForGroup(msg);
                                final String timeStr =
                                    (msg['time'] ?? '').toString();
                                final bool isRepeatSpeaker =
                                    _isRepeatSpeakerFromPrev(
                                        visibleMessages, index);
                                return Padding(
                                  padding: EdgeInsets.only(
                                      top: isRepeatSpeaker ? 2.0 : 6.0,
                                      bottom: 2.5),
                                  child: Row(
                                    mainAxisAlignment: isMe
                                        ? MainAxisAlignment.end
                                        : MainAxisAlignment.start,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (!isMe)
                                        _buildAvatarSlot(false, msg,
                                            isRepeat: isRepeatSpeaker),
                                      Flexible(
                                        child: Column(
                                          crossAxisAlignment: isMe
                                              ? CrossAxisAlignment.end
                                              : CrossAxisAlignment.start,
                                          children: [
                                            if (widget.isGroup &&
                                                !isMe &&
                                                !isRepeatSpeaker &&
                                                senderName.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    bottom: 2, left: 4),
                                                child: Text(senderName,
                                                    style: const TextStyle(
                                                        color: _brightCyan,
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            _thinWeight)),
                                              ),
                                            _buildUnifiedStreamChatBubble(
                                              context: context,
                                              isMe: isMe,
                                              msg: msg,
                                              timeStr: timeStr,
                                            ),
                                            if (isMe)
                                              _buildMessageReadByRow(
                                                  context, msg),
                                            const SizedBox(height: 2),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (_isDoNotDisturb)
                                                  const Icon(
                                                      Icons
                                                          .notifications_off_rounded,
                                                      color: Colors.white54,
                                                      size: 11),
                                                if (_isPinned) ...[
                                                  if (_isDoNotDisturb)
                                                    const SizedBox(width: 4),
                                                  const Icon(
                                                      Icons.push_pin_rounded,
                                                      color: _neonCyan,
                                                      size: 11),
                                                ],
                                                if (_isGroupDismissed) ...[
                                                  if (_isDoNotDisturb ||
                                                      _isPinned)
                                                    const SizedBox(width: 4),
                                                  const Icon(
                                                      Icons
                                                          .lock_outline_rounded,
                                                      color: Colors.white54,
                                                      size: 11),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isMe)
                                        _buildAvatarSlot(true, msg,
                                            isRepeat: isRepeatSpeaker),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                  if (_typingPeerNames.isNotEmpty && !_isGroupDismissed)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      color: const Color(0xFF0B111B),
                      child: Text(
                        '${_typingPeerNames.join('、')} 輸入中.....',
                        style: const TextStyle(
                          color: _brightCyan,
                          fontSize: 11.5,
                          fontWeight: _thinWeight,
                        ),
                      ),
                    ),
                  if (_isGroupDismissed)
                    SafeArea(
                      top: false,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        color: _panelDark,
                        child: const Text('此活動已結束或解散，僅供查看歷史紀錄',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Colors.white54,
                                fontSize: 12.5,
                                fontWeight: _thinWeight)),
                      ),
                    )
                  else
                    _buildTechInputPanel(context),
                ],
              ),
              _buildCenterCircleStickerOverlay(),
              if (_isPlayingFullScreenSticker &&
                  _activeFullScreenLottiePath != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.65),
                      alignment: Alignment.center,
                      child: Lottie.asset(
                        _activeFullScreenLottiePath!,
                        fit: BoxFit.contain,
                        repeat: false,
                        onLoaded: (composition) {
                          _stickerFallbackTimer?.cancel();
                          Timer(composition.duration,
                              _clearFullScreenStickerOverlay);
                        },
                        errorBuilder: (_, __, ___) {
                          return Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: _panelDark,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: _neonYellow.withValues(alpha: 0.8),
                                  width: 1.2),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset(
                                  'assets/images/first_emoti/good_man.jpg',
                                  width: 110,
                                  height: 110,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  '以德服人（動效載入備援）',
                                  style: TextStyle(
                                    color: _neonYellow,
                                    fontSize: 13,
                                    fontWeight: _thinWeight,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}