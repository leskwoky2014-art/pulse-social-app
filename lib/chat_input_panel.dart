import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';

class ChatInputPanel extends StatefulWidget {
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _brightCyan = Color(0xFF80F6FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const List<Color> _sixNeonColors = [
    Color(0xFFFF2A85),
    Color(0xFFFF8A00),
    Color(0xFFFFF01F),
    Color(0xFF00FF85),
    Color(0xFF00E5FF),
    Color(0xFFB84DFF),
  ];

  final TextEditingController textController;
  final bool isPanelOpen;
  final bool isStickerPanelOpen;
  final bool isEmojiPanelOpen;
  final List customStickers;
  final List emojiList;
  final ValueChanged<String> onSendText;
  final ValueChanged<String>? onTextChanged;
  final VoidCallback onInputTap;
  final VoidCallback onToggleStickerPanel;
  final VoidCallback onToggleEmojiPanel;
  final VoidCallback onToggleFeaturePanel;
  final ValueChanged<String> onFeatureItemTap;
  final ValueChanged onStickerTap;
  final ValueChanged<String> onEmojiTap;

  const ChatInputPanel({
    super.key,
    required this.textController,
    required this.isPanelOpen,
    required this.isStickerPanelOpen,
    required this.isEmojiPanelOpen,
    required this.customStickers,
    required this.emojiList,
    required this.onSendText,
    this.onTextChanged,
    required this.onInputTap,
    required this.onToggleStickerPanel,
    required this.onToggleEmojiPanel,
    required this.onToggleFeaturePanel,
    required this.onFeatureItemTap,
    required this.onStickerTap,
    required this.onEmojiTap,
  });

  @override
  State<ChatInputPanel> createState() => _ChatInputPanelState();
}

class _ChatInputPanelState extends State<ChatInputPanel> {
  static const int _packCost = 38;
  static const int _stickerPackCost = 38;
  static final Set<String> _globalUnlockedPackIds = <String>{'neon_main'};
  static String? _loadedForUserId;

  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  int _selectedMiniPackIndex = 0;
  bool _isUnlockingPack = false;
  bool _isUnlockingStickerPack = false;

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

  static final _neonMainItems = List.generate(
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

  static final _pureDollItems = _dollEmojiSpecs.map((spec) {
    final String fileBase = spec['file']!;
    final String label = spec['label']!;
    return {
      'id': 'pure_$fileBase',
      'packId': 'doll_pure',
      'name': label,
      'image': 'assets/images/emjio/01-doll/$fileBase.png',
    };
  }).toList();

  static final _textDollItems = _dollEmojiSpecs.map((spec) {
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

  @override
  void initState() {
    super.initState();
    _loadUnlockedPacksFromSupabase();
  }

  Future<void> _loadUnlockedPacksFromSupabase() async {
    final String uid = _shared.resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return;
    if (_loadedForUserId != uid) {
      _loadedForUserId = uid;
      _globalUnlockedPackIds
        ..clear()
        ..add('neon_main');
    }
    try {
      final row = await _supabase
          .from('profiles')
          .select('unlocked_emoji_packs, has_unlocked_stickers')
          .eq('id', uid)
          .maybeSingle();
      if (!mounted || row == null) return;
      final dynamic rawList = row['unlocked_emoji_packs'];
      final bool stickerUnlocked = row['has_unlocked_stickers'] == true;
      setState(() {
        if (rawList is List) {
          for (final item in rawList) {
            final String p = item.toString().trim();
            if (p.isNotEmpty) _globalUnlockedPackIds.add(p);
          }
        }
        if (stickerUnlocked) {
          _shared.hasUnlockedStickerPack = true;
        }
      });
    } catch (_) {}
  }

  bool _isPackUnlocked(String packId) {
    if (packId == 'neon_main') return true;
    return _globalUnlockedPackIds.contains(packId);
  }

  Future<void> _recordPurchaseToSupabase({
    required String itemType,
    required String itemId,
    required String itemName,
    required int pointsCost,
  }) async {
    final String uid = _shared.resolveActiveUserIdentity().trim();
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
      debugPrint('❌ [ChatInputPanel] 寫入 purchase_records 失敗: $e');
    }
  }

  Future<bool> _confirmAndUnlockStickerPack() async {
    if (_shared.hasUnlockedStickerPack) return true;
    if (_isUnlockingStickerPack) return false;
    final String uid = _shared.resolveActiveUserIdentity().trim();
    if (uid.isEmpty) {
      _shared.showTechBanner('請先登入後解鎖短片包',
          accentColor: ChatInputPanel._neonYellow);
      return false;
    }
    if (_shared.pointsBalance < _stickerPackCost) {
      _shared.showTechBanner(
        '點數不足 $_stickerPackCost 點，請先前往錢包充值',
        accentColor: const Color(0xFFFF4B72),
      );
      return false;
    }
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF101622),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
              color: ChatInputPanel._neonYellow.withValues(alpha: 0.55)),
        ),
        title: const Text(
          '解鎖「互動短片表情包」',
          style: TextStyle(
            color: ChatInputPanel._neonYellow,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '確定要消耗 $_stickerPackCost 點數解鎖整組互動短片包嗎？\n目前點數餘額：${_shared.pointsBalance} 點',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            height: 1.5,
            fontWeight: ChatInputPanel._thinWeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消',
                style: TextStyle(
                    color: Colors.white54,
                    fontWeight: ChatInputPanel._thinWeight)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: ChatInputPanel._neonYellow),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              '消耗 38 點解鎖',
              style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return false;
    if (_shared.pointsBalance < _stickerPackCost) {
      _shared.showTechBanner('點數不足 $_stickerPackCost 點',
          accentColor: const Color(0xFFFF4B72));
      return false;
    }
    _isUnlockingStickerPack = true;
    final int nextPoints = _shared.pointsBalance - _stickerPackCost;
    setState(() {
      _shared.pointsBalance = nextPoints;
      _shared.hasUnlockedStickerPack = true;
    });
    _shared.notifyStateChanged();
    try {
      await _supabase.from('profiles').update({
        'points': nextPoints,
        'has_unlocked_stickers': true,
      }).eq('id', uid);
      await _recordPurchaseToSupabase(
        itemType: 'sticker_pack',
        itemId: 'video_sticker_pack',
        itemName: '互動短片表情包',
        pointsCost: _stickerPackCost,
      );
    } catch (e) {
      debugPrint('❌ [ChatInputPanel] 解鎖短片包同步失敗: $e');
    } finally {
      _isUnlockingStickerPack = false;
    }
    if (mounted) {
      _shared.showTechBanner('已解鎖「互動短片表情包」',
          accentColor: ChatInputPanel._neonYellow);
    }
    return true;
  }

  String? _resolveMiniEmojiAssetByToken(String tokenId) {
    final String id = tokenId.trim();
    if (id.startsWith('neon_')) {
      final String numPart = id.replaceFirst('neon_', '');
      return 'assets/images/emjio/GG/ne-$numPart.png';
    }
    if (id.startsWith('pure_')) {
      final String fileBase = id.replaceFirst('pure_', '');
      return 'assets/images/emjio/01-doll/$fileBase.png';
    }
    if (id.startsWith('text_')) {
      final String fileBase = id.replaceFirst('text_', '');
      for (final spec in _dollEmojiSpecs) {
        if (spec['file'] == fileBase) {
          return 'assets/images/emjio/02-doll_text/${spec['num']}-gg.png';
        }
      }
    }
    return null;
  }

  void _removeTokenFromInput(String fullToken) {
    final String current = widget.textController.text;
    final int idx = current.indexOf(fullToken);
    if (idx < 0) return;
    final String nextText = current.replaceFirst(fullToken, '');
    widget.textController.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(
        offset: idx.clamp(0, nextText.length),
      ),
    );
    widget.onTextChanged?.call(nextText);
  }

  Widget _buildInputEmojiPreviewBar() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.textController,
      builder: (context, value, _) {
        final RegExp reg = RegExp(r'\[emj:([^\]]+)\]');
        final matches = reg.allMatches(value.text).toList();
        if (matches.isEmpty) return const SizedBox.shrink();

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF121824),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: ChatInputPanel._neonCyan.withValues(alpha: 0.35),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text(
                  '已插入：',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11.5,
                    fontWeight: ChatInputPanel._thinWeight,
                  ),
                ),
                for (final m in matches) ...[
                  Builder(
                    builder: (context) {
                      final String fullToken = m.group(0) ?? '';
                      final String tokenId = (m.group(1) ?? '').trim();
                      final String? assetPath =
                          _resolveMiniEmojiAssetByToken(tokenId);
                      final bool isTextDoll = tokenId.startsWith('text_');
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => _removeTokenFromInput(fullToken),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (assetPath != null)
                                Image.asset(
                                  assetPath,
                                  width: isTextDoll ? 52 : 32,
                                  height: 32,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.emoji_emotions_outlined,
                                    color: Colors.white54,
                                    size: 22,
                                  ),
                                ),
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.close_rounded,
                                color: Colors.white54,
                                size: 14,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<bool> _confirmAndUnlockPack({
    required String packId,
    required String packTitle,
  }) async {
    if (_isPackUnlocked(packId)) return true;
    if (_isUnlockingPack) return false;
    final String uid = _shared.resolveActiveUserIdentity().trim();
    if (uid.isEmpty) {
      _shared.showTechBanner('請先登入後解鎖表情包',
          accentColor: ChatInputPanel._neonYellow);
      return false;
    }
    if (_shared.pointsBalance < _packCost) {
      _shared.showTechBanner(
        '點數不足 $_packCost 點，請先前往錢包充值',
        accentColor: const Color(0xFFFF4B72),
      );
      return false;
    }
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF101622),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
              color: ChatInputPanel._neonYellow.withValues(alpha: 0.55)),
        ),
        title: Text(
          '解鎖「$packTitle」',
          style: const TextStyle(
            color: ChatInputPanel._neonYellow,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '確定要消耗 $_packCost 點數解鎖這套小表情包嗎？\n目前點數餘額：${_shared.pointsBalance} 點',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            height: 1.5,
            fontWeight: ChatInputPanel._thinWeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消',
                style: TextStyle(
                    color: Colors.white54,
                    fontWeight: ChatInputPanel._thinWeight)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: ChatInputPanel._neonYellow),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              '消耗 38 點解鎖',
              style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return false;
    if (_shared.pointsBalance < _packCost) {
      _shared.showTechBanner('點數不足 $_packCost 點',
          accentColor: const Color(0xFFFF4B72));
      return false;
    }
    _isUnlockingPack = true;
    final int nextPoints = _shared.pointsBalance - _packCost;
    final Set<String> nextUnlocked = {..._globalUnlockedPackIds, packId};
    setState(() {
      _shared.pointsBalance = nextPoints;
      _globalUnlockedPackIds.add(packId);
    });
    _shared.notifyStateChanged();
    try {
      await _supabase.from('profiles').update({
        'points': nextPoints,
        'unlocked_emoji_packs': nextUnlocked.toList(),
      }).eq('id', uid);
      await _recordPurchaseToSupabase(
        itemType: 'emoji_pack',
        itemId: packId,
        itemName: packTitle,
        pointsCost: _packCost,
      );
    } catch (_) {
      try {
        await _supabase
            .from('profiles')
            .update({'points': nextPoints}).eq('id', uid);
      } catch (_) {}
    } finally {
      _isUnlockingPack = false;
    }
    if (mounted) {
      _shared.showTechBanner('已解鎖「$packTitle」，所有聊天室可用',
          accentColor: ChatInputPanel._neonYellow);
    }
    return true;
  }

  Future<void> _handleMiniEmojiTap(Map item) async {
    final String packId = (item['packId'] ?? 'neon_main').toString().trim();
    if (!_isPackUnlocked(packId)) {
      final String packTitle =
          packId == 'doll_pure' ? '01-純公仔' : '02-公仔連字';
      final bool unlocked = await _confirmAndUnlockPack(
        packId: packId,
        packTitle: packTitle,
      );
      if (!unlocked) return;
    }
    final String tokenId =
        (item['id'] ?? item['name'] ?? '').toString().trim();
    if (tokenId.isEmpty) return;
    widget.onEmojiTap('[emj:$tokenId]');
  }

  void _openSchulteGridGame(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _TechSchulteGridDialog(
        onSendResult: (formattedMessage) {
          Navigator.pop(dialogContext);
          widget.onSendText(formattedMessage);
        },
      ),
    );
  }

  Widget _buildStickerGridItem(
    BuildContext context,
    int index,
    bool isUnlocked,
  ) {
    final rawSticker = widget.customStickers[index];
    final Map<String, dynamic> sticker = rawSticker is Map
        ? Map<String, dynamic>.from(rawSticker)
        : <String, dynamic>{'name': rawSticker.toString()};
    final String imgPath = (sticker['image'] ?? '').toString().trim();
    final String name = (sticker['name'] ?? '').toString().trim();
    final String emojiFallback = (sticker['emoji'] ?? '✨').toString().trim();
    return GestureDetector(
      onTap: () async {
        if (!isUnlocked) {
          final bool unlockedNow = await _confirmAndUnlockStickerPack();
          if (!unlockedNow || !mounted) return;
        }
        widget.onStickerTap(sticker);
      },
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(10),
          border: isUnlocked
              ? null
              : Border.all(
                  color: ChatInputPanel._neonCyan.withValues(alpha: 0.35),
                  width: 1.0,
                ),
        ),
        child: CustomPaint(
          foregroundPainter: isUnlocked
              ? const _SixColorNeonBorderPainter(
                  colors: ChatInputPanel._sixNeonColors,
                  radius: 10,
                  strokeWidth: 1.5,
                )
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: imgPath.isNotEmpty
                    ? Image.asset(
                        imgPath,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        errorBuilder: (_, __, ___) => Text(
                          emojiFallback,
                          style: const TextStyle(fontSize: 26),
                        ),
                      )
                    : Text(
                        emojiFallback,
                        style: const TextStyle(fontSize: 26),
                      ),
              ),
              const SizedBox(height: 4),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isUnlocked
                      ? ChatInputPanel._brightCyan
                      : Colors.white70,
                  fontSize: 11,
                  fontWeight: ChatInputPanel._thinWeight,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniEmojiPacksPanel() {
    final String activePackId = _selectedMiniPackIndex == 0
        ? 'neon_main'
        : (_selectedMiniPackIndex == 1 ? 'doll_pure' : 'doll_text');
    final bool unlocked = _isPackUnlocked(activePackId);
    final items = _selectedMiniPackIndex == 0
        ? _neonMainItems
        : (_selectedMiniPackIndex == 1 ? _pureDollItems : _textDollItems);
    final int crossAxisCount = _selectedMiniPackIndex == 0
        ? 8
        : (_selectedMiniPackIndex == 1 ? 5 : 3);
    final double aspectRatio = _selectedMiniPackIndex == 2 ? 1.55 : 1.0;

    return Container(
      height: 244,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      color: const Color(0xFF16161D),
      child: Column(
        children: [
          Row(
            children: [
              _buildPackTabChip(
                index: 0,
                label: '霓虹主表情 · 免費',
                isPaidLocked: false,
              ),
              const SizedBox(width: 6),
              _buildPackTabChip(
                index: 1,
                label: _isPackUnlocked('doll_pure')
                    ? '純公仔 · 已解鎖'
                    : '純公仔 · 38點',
                isPaidLocked: !_isPackUnlocked('doll_pure'),
              ),
              const SizedBox(width: 6),
              _buildPackTabChip(
                index: 2,
                label: _isPackUnlocked('doll_text')
                    ? '公仔連字 · 已解鎖'
                    : '公仔連字 · 38點',
                isPaidLocked: !_isPackUnlocked('doll_text'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Stack(
              children: [
                GridView.builder(
                  itemCount: items.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: aspectRatio,
                  ),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => _handleMiniEmojiTap(item),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Image.asset(
                          (item['image'] ?? '').toString(),
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.emoji_emotions_outlined,
                            color: Colors.white38,
                            size: 20,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                if (!unlocked)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.45),
                      alignment: Alignment.center,
                      child: GestureDetector(
                        onTap: () => _confirmAndUnlockPack(
                          packId: activePackId,
                          packTitle: _selectedMiniPackIndex == 1
                              ? '01-純公仔'
                              : '02-公仔連字',
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF101622),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: ChatInputPanel._neonYellow,
                              width: 1.2,
                            ),
                          ),
                          child: const Text(
                            '🔒 消耗 38 點數解鎖此套表情包',
                            style: TextStyle(
                              color: ChatInputPanel._neonYellow,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPackTabChip({
    required int index,
    required String label,
    required bool isPaidLocked,
  }) {
    final bool selected = _selectedMiniPackIndex == index;
    final Color activeColor =
        isPaidLocked ? ChatInputPanel._neonYellow : ChatInputPanel._neonCyan;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedMiniPackIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(
            color: selected
                ? activeColor.withValues(alpha: 0.20)
                : Colors.black26,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? activeColor : Colors.white12,
              width: selected ? 1.2 : 0.8,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? activeColor : Colors.white60,
              fontSize: 10.5,
              fontWeight: ChatInputPanel._thinWeight,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isStickerUnlocked = _shared.hasUnlockedStickerPack;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E26),
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildInputEmojiPreviewBar(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: TextField(
                      controller: widget.textController,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: ChatInputPanel._thinWeight,
                      ),
                      decoration: const InputDecoration(
                        hintText: '請輸入消息',
                        hintStyle: TextStyle(
                          color: Colors.white38,
                          fontWeight: ChatInputPanel._thinWeight,
                        ),
                        border: InputBorder.none,
                      ),
                      onChanged: (val) => widget.onTextChanged?.call(val),
                      onTap: widget.onInputTap,
                      onSubmitted: (val) {
                        if (val.trim().isNotEmpty) {
                          widget.onSendText(val.trim());
                        }
                      },
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.send_rounded,
                    color: ChatInputPanel._neonCyan,
                    size: 24,
                  ),
                  onPressed: () {
                    final txt = widget.textController.text.trim();
                    if (txt.isNotEmpty) {
                      widget.onSendText(txt);
                    }
                  },
                  tooltip: '發送訊息',
                ),
                IconButton(
                  icon: Icon(
                    Icons.sticky_note_2_rounded,
                    color: widget.isStickerPanelOpen
                        ? ChatInputPanel._brightCyan
                        : ChatInputPanel._neonCyan,
                    size: 24,
                  ),
                  onPressed: widget.onToggleStickerPanel,
                  tooltip: '貼圖面板',
                ),
                IconButton(
                  icon: Icon(
                    Icons.sentiment_satisfied_alt_rounded,
                    color: widget.isEmojiPanelOpen
                        ? ChatInputPanel._brightCyan
                        : ChatInputPanel._neonCyan,
                    size: 24,
                  ),
                  onPressed: widget.onToggleEmojiPanel,
                  tooltip: '小表情包',
                ),
                IconButton(
                  icon: Icon(
                    widget.isPanelOpen
                        ? Icons.keyboard_alt_rounded
                        : Icons.add_circle,
                    color: ChatInputPanel._neonCyan,
                    size: 26,
                  ),
                  onPressed: widget.onToggleFeaturePanel,
                  tooltip: '更多功能',
                ),
              ],
            ),
          ),
          if (widget.isPanelOpen)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              color: const Color(0xFF16161D),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildPanelItem(
                          context,
                          Icons.photo,
                          '照片',
                          iconColor: ChatInputPanel._brightCyan,
                          bgColor: const Color(0xFF102433),
                          onTap: () => widget.onFeatureItemTap('照片'),
                        ),
                      ),
                      Expanded(
                        child: Opacity(
                          opacity: 0.4,
                          child: _buildPanelItem(
                            context,
                            Icons.location_on,
                            '定位',
                            iconColor: ChatInputPanel._neonCyan,
                            bgColor: const Color(0xFF102433),
                            onTap: () => widget.onFeatureItemTap('定位'),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _buildPanelItem(
                          context,
                          Icons.person_add_alt_1_rounded,
                          '邀請',
                          iconColor: ChatInputPanel._brightCyan,
                          bgColor: const Color(0xFF102433),
                          onTap: () => widget.onFeatureItemTap('邀請'),
                        ),
                      ),
                      Expanded(
                        child: _buildPanelItem(
                          context,
                          Icons.badge_rounded,
                          '名片',
                          iconColor: ChatInputPanel._neonCyan,
                          bgColor: const Color(0xFF102433),
                          onTap: () => widget.onFeatureItemTap('名片'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _buildPanelItem(
                          context,
                          Icons.grid_view_rounded,
                          '舒爾特方格',
                          iconColor: ChatInputPanel._neonYellow,
                          bgColor: const Color(0xFF1A2212),
                          onTap: () => _openSchulteGridGame(context),
                        ),
                      ),
                      const Expanded(child: SizedBox()),
                      const Expanded(child: SizedBox()),
                      const Expanded(child: SizedBox()),
                    ],
                  ),
                ],
              ),
            ),
          if (widget.isStickerPanelOpen)
            Container(
              height: 220,
              padding: const EdgeInsets.all(12),
              color: const Color(0xFF16161D),
              child: GridView.builder(
                itemCount: widget.customStickers.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.92,
                ),
                itemBuilder: (context, index) =>
                    _buildStickerGridItem(context, index, isStickerUnlocked),
              ),
            ),
          if (widget.isEmojiPanelOpen) _buildMiniEmojiPacksPanel(),
        ],
      ),
    );
  }

  Widget _buildPanelItem(
    BuildContext context,
    IconData icon,
    String label, {
    Color iconColor = ChatInputPanel._neonCyan,
    Color bgColor = const Color(0xFF102433),
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: iconColor.withValues(alpha: 0.45), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(
              icon,
              color: iconColor,
              size: 32,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: ChatInputPanel._thinWeight,
            ),
          ),
        ],
      ),
    );
  }
}

class _SixColorNeonBorderPainter extends CustomPainter {
  final List<Color> colors;
  final double radius;
  final double strokeWidth;

  const _SixColorNeonBorderPainter({
    required this.colors,
    required this.radius,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (colors.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = SweepGradient(
        colors: [
          for (final c in colors) c.withValues(alpha: 0.72),
          colors.first.withValues(alpha: 0.72),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SixColorNeonBorderPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.colors != colors;
  }
}

class _TechSchulteGridDialog extends StatefulWidget {
  final ValueChanged<String> onSendResult;

  const _TechSchulteGridDialog({required this.onSendResult});

  @override
  State<_TechSchulteGridDialog> createState() => _TechSchulteGridDialogState();
}

class _TechSchulteGridDialogState extends State<_TechSchulteGridDialog>
    with SingleTickerProviderStateMixin {
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _brightCyan = Color(0xFF80F6FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const Color _neonRed = Color(0xFFFF4B72);
  static const int _targetMax = 50;

  final Random _rng = Random();
  late List<int> _gridNumbers;
  int _nextTarget = 1;
  bool _isRunning = false;
  bool _isFinished = false;
  int _elapsedMs = 0;
  int? _wrongIndex;
  Timer? _ticker;
  Timer? _wrongFlashTimer;
  Timer? _glowBannerTimer;
  bool _showFinishGlowBanner = false;
  String _finishGlowText = '';
  late final AnimationController _glowAnimController;

  @override
  void initState() {
    super.initState();
    _glowAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _generateBatch(1, 25);
  }

  void _generateBatch(int start, int end) {
    final list = [for (int n = start; n <= end; n++) n];
    list.shuffle(_rng);
    _gridNumbers = list;
  }

  void _resetGame() {
    _ticker?.cancel();
    _wrongFlashTimer?.cancel();
    _glowBannerTimer?.cancel();
    setState(() {
      _nextTarget = 1;
      _isRunning = false;
      _isFinished = false;
      _elapsedMs = 0;
      _wrongIndex = null;
      _showFinishGlowBanner = false;
      _finishGlowText = '';
      _generateBatch(1, 25);
    });
  }

  void _startStopwatch() {
    if (_isRunning) return;
    _isRunning = true;
    final startedAt =
        DateTime.now().subtract(Duration(milliseconds: _elapsedMs));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (!mounted || !_isRunning) return;
      setState(() {
        _elapsedMs = DateTime.now().difference(startedAt).inMilliseconds;
      });
    });
  }

  String _formatSeconds(int ms) {
    return (ms / 1000.0).toStringAsFixed(2);
  }

  void _onTileTap(int index, int value) {
    if (_isFinished) return;
    if (value == _nextTarget) {
      if (value == 1 && !_isRunning) {
        _startStopwatch();
      }
      if (value == _targetMax) {
        _ticker?.cancel();
        final String secText = _formatSeconds(_elapsedMs);
        setState(() {
          _isRunning = false;
          _isFinished = true;
          _nextTarget = _targetMax + 1;
          _finishGlowText = '耗時 $secText 秒完成 1-50！';
          _showFinishGlowBanner = true;
        });
        _glowBannerTimer?.cancel();
        _glowBannerTimer = Timer(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() => _showFinishGlowBanner = false);
          }
        });
        return;
      }
      setState(() {
        _nextTarget = value + 1;
        if (value == 25) {
          _generateBatch(26, 50);
        }
      });
    } else {
      _wrongFlashTimer?.cancel();
      setState(() {
        _wrongIndex = index;
      });
      _wrongFlashTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted) {
          setState(() => _wrongIndex = null);
        }
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _wrongFlashTimer?.cancel();
    _glowBannerTimer?.cancel();
    _glowAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String secStr = _formatSeconds(_elapsedMs);
    final String stageText = _nextTarget <= 25 ? '第一輪 1–25' : '第二輪 26–50';
    final String nextDisplay = _isFinished ? '完成' : '$_nextTarget';
    return Dialog(
      backgroundColor: const Color(0xFF0A101D),
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _neonCyan.withValues(alpha: 0.65), width: 1.4),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(Icons.radar_rounded, color: _neonCyan, size: 18),
                    const SizedBox(width: 6),
                    const Text(
                      '舒爾特方格 · 5×5 (1-50)',
                      style: TextStyle(
                        color: _brightCyan,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.white54, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF101B2E),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: _neonCyan.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stageText,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '下一個：$nextDisplay',
                            style: const TextStyle(
                              color: _neonYellow,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _isRunning
                                ? '計時中（點1起算）'
                                : (_isFinished ? '已完成' : '點「1」開始計時'),
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$secStr 秒',
                            style: const TextStyle(
                              color: _brightCyan,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 25,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                    childAspectRatio: 1.0,
                  ),
                  itemBuilder: (context, index) {
                    final int numVal = _gridNumbers[index];
                    final bool isWrong = _wrongIndex == index;
                    final bool isClearedInBatch = numVal < _nextTarget;
                    Color bg = const Color(0xFF111D32);
                    Color border = _neonCyan.withValues(alpha: 0.45);
                    Color textColor = Colors.white;
                    if (isWrong) {
                      bg = _neonRed.withValues(alpha: 0.28);
                      border = _neonRed;
                      textColor = _neonRed;
                    } else if (isClearedInBatch) {
                      bg = const Color(0xFF0C2229);
                      border = _neonCyan.withValues(alpha: 0.16);
                      textColor = _neonCyan.withValues(alpha: 0.35);
                    }
                    return GestureDetector(
                      onTap: () => _onTileTap(index, numVal),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: border, width: 1.15),
                          boxShadow: isWrong
                              ? [
                                  BoxShadow(
                                    color: _neonRed.withValues(alpha: 0.35),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          '$numVal',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                              color: _neonCyan.withValues(alpha: 0.5)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: _resetGame,
                        child: const Text(
                          '重新洗牌',
                          style: TextStyle(color: _brightCyan, fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isFinished
                              ? const Color(0xFF2B280D)
                              : const Color(0xFF14263B),
                          side: BorderSide(
                            color: _isFinished
                                ? _neonYellow
                                : _neonCyan.withValues(alpha: 0.35),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: _isFinished
                            ? () {
                                final msg = '我以$secStr秒完成"遊戲圖標"誰來挑戰?';
                                widget.onSendResult(msg);
                              }
                            : null,
                        child: Text(
                          _isFinished ? '發送戰績到聊天室' : '完成 1–50 後發送',
                          style: TextStyle(
                            color: _isFinished ? _neonYellow : Colors.white38,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_showFinishGlowBanner)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _glowAnimController,
                  builder: (context, _) {
                    final double pulse =
                        0.65 + 0.35 * _glowAnimController.value;
                    return Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFF0E2C42).withValues(alpha: 0.95),
                              const Color(0xFF28240E).withValues(alpha: 0.95),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _neonYellow.withValues(alpha: pulse),
                            width: 1.6,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _neonCyan.withValues(alpha: 0.45 * pulse),
                              blurRadius: 20,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              '⚡ 挑戰達成 ⚡',
                              style: TextStyle(
                                color: _brightCyan,
                                fontSize: 12,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _finishGlowText,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: _neonYellow,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(color: _neonCyan, blurRadius: 10),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}