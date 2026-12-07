import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'app_shared_state.dart';

// -----------------------------------------------------------------------------
// 聊天輸入面板組件 (chat_input_panel.dart)
// 包含底部文字/表情/貼圖/擴充功能欄，以及 5x5 (1-50) 科技感舒爾特方格小遊戲
// -----------------------------------------------------------------------------
class ChatInputPanel extends StatelessWidget {
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _brightCyan = Color(0xFF80F6FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const List<Color> _sixNeonColors = [
    Color(0xFFFF2A85), // 螢光桃紅
    Color(0xFFFF8A00), // 螢光橙
    Color(0xFFFFF01F), // 螢光黃
    Color(0xFF00FF85), // 螢光綠
    Color(0xFF00E5FF), // 螢光青
    Color(0xFFB84DFF), // 螢光紫
  ];

  final TextEditingController textController;
  final bool isPanelOpen;
  final bool isStickerPanelOpen;
  final bool isEmojiPanelOpen;
  final List customStickers;
  final List emojiList;
  final VoidCallback onQuickGiftTap;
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
    required this.onQuickGiftTap,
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

  void _openSchulteGridGame(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _TechSchulteGridDialog(
        onSendResult: (formattedMessage) {
          Navigator.pop(dialogContext);
          onSendText(formattedMessage);
        },
      ),
    );
  }

  Future<void> _handleStickerTapWithPurchase(
    BuildContext context,
    Map<String, dynamic> sticker,
  ) async {
    final AppSharedState shared = AppSharedState.instance;
    if (shared.hasUnlockedStickerPack) {
      onStickerTap(sticker);
      return;
    }

    final asset =
        shared.findAssetByTitle('廣告卡') ?? shared.findAssetByTitle('ad_card');
    final int selfCount = (asset?['self'] as int?) ?? 0;
    final int giftedCount = (asset?['gifted'] as int?) ?? 0;
    final int totalAdCards = selfCount + giftedCount;
    final String stickerName = (sticker['name'] ?? '大表情包').toString().trim();

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF101622),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _neonYellow.withValues(alpha: 0.75)),
        ),
        title: const Text(
          '解鎖 12 款大表情包',
          style: TextStyle(
            color: _neonYellow,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '發送「$stickerName」需解鎖大表情包功能，是否支付 1 張廣告卡購買？\n（目前可用廣告卡：$totalAdCards 張）',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            height: 1.5,
            fontWeight: _thinWeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              '取消',
              style: TextStyle(color: Colors.white54, fontWeight: _thinWeight),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF13384C),
              side: const BorderSide(color: _neonCyan),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              '付 1 張廣告卡購買',
              style: TextStyle(color: _brightCyan, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final bool unlocked = await shared.unlockStickerPackWithAdCard();
    if (!context.mounted) return;

    if (!unlocked) {
      shared.showTechBanner(
        '廣告卡不足 1 張',
        accentColor: const Color(0xFFFF4B72),
      );
      return;
    }

    shared.showTechBanner(
      '已解鎖大表情包',
      accentColor: _neonCyan,
    );
    onStickerTap(sticker);
  }

  Widget _buildStickerGridItem(
    BuildContext context,
    int index,
    bool isUnlocked,
  ) {
    final rawSticker = customStickers[index];
    final Map<String, dynamic> sticker = rawSticker is Map
        ? Map<String, dynamic>.from(rawSticker)
        : <String, dynamic>{'name': rawSticker.toString()};
    final String imgPath = (sticker['image'] ?? '').toString().trim();
    final String name = (sticker['name'] ?? '').toString().trim();
    final String emojiFallback =
        (sticker['emoji'] ?? '✨').toString().trim();

    return GestureDetector(
      onTap: () => _handleStickerTapWithPurchase(context, sticker),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(10),
          border: isUnlocked
              ? null
              : Border.all(
                  color: _neonYellow.withValues(alpha: 0.65),
                  width: 1.3,
                ),
        ),
        child: CustomPaint(
          foregroundPainter: isUnlocked
              ? _SixColorNeonBorderPainter(
                  colors: _sixNeonColors,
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
                  color: isUnlocked ? _brightCyan : Colors.white70,
                  fontSize: 11,
                  fontWeight: _thinWeight,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isStickerUnlocked = AppSharedState.instance.hasUnlockedStickerPack;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E26),
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.card_giftcard,
                    color: _brightCyan,
                    size: 24,
                  ),
                  onPressed: onQuickGiftTap,
                  tooltip: '快速送禮卡',
                ),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: TextField(
                      controller: textController,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: _thinWeight,
                      ),
                      decoration: const InputDecoration(
                        hintText: '請輸入消息',
                        hintStyle: TextStyle(
                          color: Colors.white38,
                          fontWeight: _thinWeight,
                        ),
                        border: InputBorder.none,
                      ),
                      onChanged: (val) => onTextChanged?.call(val),
                      onTap: onInputTap,
                      onSubmitted: (val) {
                        if (val.trim().isNotEmpty) {
                          onSendText(val.trim());
                        }
                      },
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.send_rounded,
                    color: _neonCyan,
                    size: 24,
                  ),
                  onPressed: () {
                    final txt = textController.text.trim();
                    if (txt.isNotEmpty) {
                      onSendText(txt);
                    }
                  },
                  tooltip: '發送訊息',
                ),
                IconButton(
                  icon: Icon(
                    Icons.sticky_note_2_rounded,
                    color: isStickerPanelOpen ? _brightCyan : _neonCyan,
                    size: 24,
                  ),
                  onPressed: onToggleStickerPanel,
                  tooltip: '貼圖面板',
                ),
                IconButton(
                  icon: Icon(
                    Icons.sentiment_satisfied_alt_rounded,
                    color: isEmojiPanelOpen ? _brightCyan : _neonCyan,
                    size: 24,
                  ),
                  onPressed: onToggleEmojiPanel,
                  tooltip: 'Emoji 表情',
                ),
                IconButton(
                  icon: Icon(
                    isPanelOpen ? Icons.keyboard_alt_rounded : Icons.add_circle,
                    color: _neonCyan,
                    size: 26,
                  ),
                  onPressed: onToggleFeaturePanel,
                  tooltip: '更多功能',
                ),
              ],
            ),
          ),
          // ---------------- 擴充功能面板（4 欄精準垂直對齊版） ----------------
          if (isPanelOpen)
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
                          iconColor: _brightCyan,
                          bgColor: const Color(0xFF102433),
                          onTap: () => onFeatureItemTap('照片'),
                        ),
                      ),
                      Expanded(
                        child: Opacity(
                          opacity: 0.4,
                          child: _buildPanelItem(
                            context,
                            Icons.location_on,
                            '定位',
                            iconColor: _neonCyan,
                            bgColor: const Color(0xFF102433),
                            onTap: () => onFeatureItemTap('定位'),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _buildPanelItem(
                          context,
                          Icons.card_giftcard,
                          '邀請',
                          iconColor: _brightCyan,
                          bgColor: const Color(0xFF102433),
                          onTap: () => onFeatureItemTap('邀請'),
                        ),
                      ),
                      Expanded(
                        child: _buildPanelItem(
                          context,
                          Icons.badge_rounded,
                          '名片',
                          iconColor: _neonCyan,
                          bgColor: const Color(0xFF102433),
                          onTap: () => onFeatureItemTap('名片'),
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
                          Icons.loyalty_rounded,
                          '禮物',
                          iconColor: _brightCyan,
                          bgColor: const Color(0xFF102433),
                          onTap: () => onFeatureItemTap('禮物'),
                        ),
                      ),
                      Expanded(
                        child: _buildPanelItem(
                          context,
                          Icons.grid_view_rounded,
                          '舒爾特方格',
                          iconColor: _neonYellow,
                          bgColor: const Color(0xFF1A2212),
                          onTap: () => _openSchulteGridGame(context),
                        ),
                      ),
                      const Expanded(child: SizedBox()),
                      const Expanded(child: SizedBox()),
                    ],
                  ),
                ],
              ),
            ),
          // ---------------- 互動表情包面板（12 格） ----------------
          if (isStickerPanelOpen)
            Container(
              height: 220,
              padding: const EdgeInsets.all(12),
              color: const Color(0xFF16161D),
              child: GridView.builder(
                itemCount: customStickers.length,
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
          // ---------------- Emoji 表情面板 ----------------
          if (isEmojiPanelOpen)
            Container(
              height: 200,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              color: const Color(0xFF16161D),
              child: GridView.builder(
                itemCount: emojiList.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                ),
                itemBuilder: (context, index) {
                  final emoji = emojiList[index].toString();
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => onEmojiTap(emoji),
                    child: Center(
                      child: Text(
                        emoji,
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPanelItem(
    BuildContext context,
    IconData icon,
    String label, {
    Color iconColor = _neonCyan,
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
              fontWeight: _thinWeight,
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

// -----------------------------------------------------------------------------
// 科技感 5x5 (1-50) 舒爾特方格彈窗遊戲
// 規則：點 1 開始計時，依序點完 1..25 後自動刷新 26..50，點到 50 停止並顯示流光通知
// -----------------------------------------------------------------------------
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
                                final msg =
                                    '我以${secStr}秒完成"遊戲圖標"誰來挑戰?';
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