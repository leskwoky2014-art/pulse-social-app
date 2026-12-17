import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import '../models/avatar_catalog.dart';
import '../models/avatar_config.dart';
import '../widgets/avatar_25d_view.dart';
import '../widgets/avatar_style_card.dart';

class ChahuaAvatarSaveResult {
  final AvatarConfig config;
  final int remainingPoints;
  final Set<String> ownedSkus;

  const ChahuaAvatarSaveResult({
    required this.config,
    required this.remainingPoints,
    required this.ownedSkus,
  });
}

/// Pure-black minimalist 2.5D Fashion Styling Studio:
/// - Left (46%): Full-height 9:16 Luxury Boutique Stage Card ("時尚封面") with
///   7-second top-to-bottom shimmer and Princess-Peach warm Rim Light.
/// - Right (54%): Ultra-clean borderless gallery wardrobe (only selected items show
///   a refined neutral grey frame with zero background fill) OR the unified Face &
///   Color Setup panel (free once on initial character creation, 5,000 pts thereafter).
class ChahuaAvatarStudioPage extends StatefulWidget {
  final AvatarConfig initialConfig;
  final int initialFashionPoints;
  final Set<String>? initialOwnedSkus;
  final ValueChanged<ChahuaAvatarSaveResult>? onSave;

  const ChahuaAvatarStudioPage({
    super.key,
    this.initialConfig = const AvatarConfig(),
    this.initialFashionPoints = AvatarCatalog.starterFashionPoints,
    this.initialOwnedSkus,
    this.onSave,
  });

  @override
  State<ChahuaAvatarStudioPage> createState() => _ChahuaAvatarStudioPageState();
}

class _ChahuaAvatarStudioPageState extends State<ChahuaAvatarStudioPage> {
  static const Color _bgBlack = Color(0xFF05070B);
  static const Color _cardBg = Color(0xFF0B1019);
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);

  // Refined neutral greys for the right gallery panel so the left cover pops cleanly
  static const Color _selectedGreyFrame = Color(0xFF9AA3B2);
  static const Color _sectionLabelGrey = Color(0xFFC2C9D6);
  static const Color _mutedGrey = Color(0xFF6B7280);

  late AvatarConfig _config;
  late int _points;
  late Set<String> _ownedSkus;
  AvatarAction _previewAction = AvatarAction.idle;
  Timer? _actionCycleTimer;
  int _activeCycleSlot = 0; // 0 = 1s slot, 1 = 3s slot

  // Unified Face & Color Setup editor state (in-place right panel so avatar stays 100% visible)
  bool _isFaceEditorOpen = false;
  AvatarConfig? _lockedAppearanceSnapshot;
  AvatarStageTheme? _stageBeforeFaceEditor;

  @override
  void initState() {
    super.initState();
    _config = widget.initialConfig;
    _points = widget.initialFashionPoints;
    _ownedSkus = {
      ...AvatarCatalog.defaultOwnedSkus,
      ...?widget.initialOwnedSkus,
    };
    _previewAction = _config.featuredActions.isNotEmpty
        ? _config.featuredActions.first
        : AvatarAction.idle;
    _restartActionCycle(startSlot: 0);
  }

  @override
  void dispose() {
    _actionCycleTimer?.cancel();
    super.dispose();
  }

  /// Alternates the 2 chosen profile actions with a lively 1s -> 3s rhythm:
  /// Slot 0 ("1秒") plays for 1 second, then Slot 1 ("3秒") plays for 3 seconds.
  void _restartActionCycle({required int startSlot}) {
    _actionCycleTimer?.cancel();
    final actions = _config.featuredActions;
    if (actions.isEmpty) return;

    final clampedSlot = startSlot.clamp(0, actions.length - 1);
    _activeCycleSlot = clampedSlot;
    _previewAction = actions[clampedSlot];

    if (actions.length < 2) return;

    final waitSeconds = clampedSlot == 0 ? 1 : 3;
    _actionCycleTimer = Timer(Duration(seconds: waitSeconds), () {
      if (!mounted) return;
      final latest = _config.featuredActions;
      if (latest.length < 2) return;
      final nextSlot = (_activeCycleSlot + 1) % 2;
      setState(() {
        _restartActionCycle(startSlot: nextSlot);
      });
    });
  }

  List<AvatarStoreItem> get _unownedSelectedItems {
    final activeSkus = <String>{
      'hat:${_config.hatId}',
      'top:${_config.topId}',
      'bottom:${_config.bottomId}',
      'shoes:${_config.shoesId}',
      for (final a in _config.featuredActions) 'action:${a.name}',
    };
    final result = <AvatarStoreItem>[];
    for (final sku in activeSkus) {
      if (_ownedSkus.contains(sku)) continue;
      final item = AvatarCatalog.findBySku(sku);
      if (item != null && !item.isFree) result.add(item);
    }
    return result;
  }

  int get _cartTotal =>
      _unownedSelectedItems.fold(0, (sum, item) => sum + item.price);

  bool _isOwned(String sku) => _ownedSkus.contains(sku);

  bool get _hasUnsavedFaceEdits {
    final snap = _lockedAppearanceSnapshot;
    if (snap == null) return false;
    return !_config.hasSameFaceAppearance(snap);
  }

  void _cycleBoutiqueStage() {
    const list = AvatarStageTheme.values;
    final nextIdx = (list.indexOf(_config.stageTheme) + 1) % list.length;
    setState(() => _config = _config.copyWith(stageTheme: list[nextIdx]));
  }

  void _openFaceEditor() {
    if (_isFaceEditorOpen) return;
    setState(() {
      _stageBeforeFaceEditor = _config.stageTheme;
      _lockedAppearanceSnapshot = _config;
      _isFaceEditorOpen = true;
      // Bright luxury mirror spa lighting makes skin/eye/hair colors crystal clear
      _config = _config.copyWith(stageTheme: AvatarStageTheme.auraSpa);
    });
  }

  /// Exits the Face & Color Editor. If the character's initial face was already locked,
  /// any unpaid preview changes are cleanly reverted to [_lockedAppearanceSnapshot].
  void _closeFaceEditor({required bool revertIfLocked}) {
    setState(() {
      var next = _config;
      if (revertIfLocked &&
          next.hasCompletedInitialFaceSetup &&
          _lockedAppearanceSnapshot != null) {
        final snap = _lockedAppearanceSnapshot!;
        next = next.copyWith(
          gender: snap.gender,
          hairstyleIndex: snap.hairstyleIndex,
          eyeStyleIndex: snap.eyeStyleIndex,
          mouthStyleIndex: snap.mouthStyleIndex,
          earStyleIndex: snap.earStyleIndex,
          hairColorIndex: snap.hairColorIndex,
          irisColorIndex: snap.irisColorIndex,
          skinPresetIndex: snap.skinPresetIndex,
        );
      }
      if (_stageBeforeFaceEditor != null) {
        next = next.copyWith(stageTheme: _stageBeforeFaceEditor);
      }
      _config = next;
      _isFaceEditorOpen = false;
      _lockedAppearanceSnapshot = null;
      _stageBeforeFaceEditor = null;
    });
  }

  Future<void> _confirmFaceSetupOrRecustomize() async {
    final isLocked = _config.hasCompletedInitialFaceSetup;

    if (!isLocked) {
      // First-time character creation: FREE, then locks for future 5,000-pt edits
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF0E1522),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _neonCyan.withAlpha(140)),
          ),
          title: const Text(
            '鎖定初始五官與調色？',
            style: TextStyle(
                color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: const Text(
            '首次建立角色設定完全免費！\n\n鎖定後，日後若想再更改性別、髮型、髮色、瞳色或膚色，每次重塑將消耗 5,000 時尚積分。',
            style: TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('再調整一下', style: TextStyle(color: Colors.white60)),
            ),
            _NeonFlashButton(
              color: _neonYellow,
              label: '免費鎖定形象',
              compact: true,
              onTap: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      setState(() {
        _config = _config.copyWith(
          hasCompletedInitialFaceSetup: true,
          stageTheme: _stageBeforeFaceEditor ?? _config.stageTheme,
        );
        _isFaceEditorOpen = false;
        _lockedAppearanceSnapshot = null;
        _stageBeforeFaceEditor = null;
      });
      _showNeonToast('初始五官與調色已免費鎖定！✨');
      return;
    }

    // Already locked: requires 5,000 Fashion Points to apply any face/color/gender change
    if (!_hasUnsavedFaceEdits) {
      _closeFaceEditor(revertIfLocked: true);
      return;
    }

    const cost = AvatarCatalog.faceRecustomizeCost;
    if (_points < cost) {
      _showNeonToast(
        '時尚積分不足（重塑五官需 $cost 分，目前餘 $_points 分），快去線下掃碼 +600 分！',
        isError: true,
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0E1522),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: _neonYellow.withAlpha(140)),
        ),
        title: const Text(
          '確認重塑五官與調色',
          style: TextStyle(
              color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '本次重塑將套用你剛剛預覽的新性別／髮色／瞳色／膚色設定：',
              style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.45),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('重塑費用',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
                Text(
                  '-$cost 分（餘 ${_points - cost}）',
                  style: const TextStyle(
                      color: _neonYellow, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('先不改', style: TextStyle(color: Colors.white60)),
          ),
          _NeonFlashButton(
            color: _neonYellow,
            label: '確認扣 $cost 分',
            compact: true,
            onTap: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _points -= cost;
      _config = _config.copyWith(
        hasCompletedInitialFaceSetup: true,
        stageTheme: _stageBeforeFaceEditor ?? _config.stageTheme,
      );
      _isFaceEditorOpen = false;
      _lockedAppearanceSnapshot = null;
      _stageBeforeFaceEditor = null;
    });
    _showNeonToast('重塑五官完成！已扣除 $cost 分 ✨');
  }

  Future<void> _handleConfirmAndSave() async {
    final cart = _unownedSelectedItems;
    final cost = _cartTotal;
    final lockingInitialFaceNow = !_config.hasCompletedInitialFaceSetup;

    if (cart.isNotEmpty) {
      if (_points < cost) {
        _showNeonToast(
          '時尚積分不足（需 $cost 分，餘 $_points 分），快去線下掃碼 +600 分！',
          isError: true,
        );
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF0E1522),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _neonCyan.withAlpha(140)),
          ),
          title: const Text(
            '解鎖試穿單品並儲存',
            style: TextStyle(
                color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...cart.map(
                (i) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('• ${i.name}',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 13)),
                      Text(
                        '${i.price} 分',
                        style: const TextStyle(
                            color: _neonYellow,
                            fontSize: 13,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
              if (lockingInitialFaceNow) ...[
                const SizedBox(height: 10),
                Text(
                  '• 同步鎖定初始五官與調色（首次免費，日後再改需 5,000 分）',
                  style: TextStyle(
                      color: _neonCyan.withAlpha(220), fontSize: 11.5),
                ),
              ],
              const Divider(color: Colors.white12, height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('合計扣除',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                  Text(
                    '-$cost 分（餘 ${_points - cost}）',
                    style: const TextStyle(
                        color: _neonCyan, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('繼續試穿', style: TextStyle(color: Colors.white60)),
            ),
            _NeonFlashButton(
              color: _neonYellow,
              label: '確認解鎖',
              compact: true,
              onTap: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      setState(() {
        _points -= cost;
        for (final item in cart) {
          _ownedSkus.add(item.sku);
        }
        _config = _config.copyWith(hasCompletedInitialFaceSetup: true);
      });
    } else if (lockingInitialFaceNow) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF0E1522),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _neonCyan.withAlpha(140)),
          ),
          title: const Text(
            '儲存造型並鎖定初始形象？',
            style: TextStyle(
                color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: const Text(
            '首次儲存將一併免費鎖定目前的性別與五官調色。\n鎖定後，日後若想重塑五官或調色，每次需消耗 5,000 時尚積分。',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('再調整一下', style: TextStyle(color: Colors.white60)),
            ),
            _NeonFlashButton(
              color: _neonYellow,
              label: '確認儲存',
              compact: true,
              onTap: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      setState(() {
        _config = _config.copyWith(hasCompletedInitialFaceSetup: true);
      });
    }

    final result = ChahuaAvatarSaveResult(
      config: _config,
      remainingPoints: _points,
      ownedSkus: Set<String>.from(_ownedSkus),
    );
    widget.onSave?.call(result);

    if (!mounted) return;
    _showNeonToast('已儲存你的 2.5D 時尚造型！✨');
    Navigator.of(context).maybePop(result);
  }

  void _openProfileCardPreview() {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AvatarStyleCard(
              config: _config,
              isOwnProfile: false,
              title: '時尚封面（別人主頁看到的樣子）',
              height: 430,
            ),
            const SizedBox(height: 14),
            _NeonFlashButton(
              color: _neonCyan,
              label: '關閉預覽',
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  void _showNeonToast(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor:
            isError ? const Color(0xFFB91C1C) : const Color(0xFF0E293B),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stageMeta = AvatarCatalog.stageMeta(_config.stageTheme);
    final cart = _unownedSelectedItems;
    final cost = _cartTotal;
    final faceLocked = _config.hasCompletedInitialFaceSetup;

    return Theme(
      data: ThemeData.dark().copyWith(scaffoldBackgroundColor: _bgBlack),
      child: Scaffold(
        backgroundColor: _bgBlack,
        appBar: AppBar(
          backgroundColor: _bgBlack,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                color: Colors.white, size: 18),
            onPressed: () {
              if (_isFaceEditorOpen) {
                _closeFaceEditor(revertIfLocked: true);
              } else {
                Navigator.pop(context);
              }
            },
          ),
          title: Text(
            _isFaceEditorOpen ? '五官與形象設定' : '時尚造型間',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          actions: [
            // Fashion Points Neon Capsule
            Container(
              margin: const EdgeInsets.symmetric(vertical: 11),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF1F1224),
                borderRadius: BorderRadius.circular(999),
                border:
                    Border.all(color: const Color(0xFFFF6EA8).withAlpha(170)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('✨ ', style: TextStyle(fontSize: 11)),
                  Text(
                    '$_points 分',
                    style: const TextStyle(
                      color: Color(0xFFFFC1DA),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: '預覽主頁時尚封面',
              icon:
                  const Icon(Icons.visibility_outlined, color: Colors.white70),
              onPressed: _openProfileCardPreview,
            ),
          ],
        ),
        body: ScrollConfiguration(
          behavior: const _MouseDragScrollBehavior(),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // LEFT PANEL (46%): 9:16 Luxury Boutique Stage Card ("時尚封面")
                  Expanded(
                    flex: 46,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _neonCyan.withAlpha(115),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _neonCyan.withAlpha(32),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Live 2.5D Avatar + 4 Boutiques + 7s Top-to-Bottom Shimmer + Rim Light
                          Avatar25DView(
                            config: _config,
                            action: _previewAction,
                            borderRadius: 19,
                          ),

                          // Top Header Overlay: 時尚封面 + 換風格 + 統一五官形象按鈕
                          Positioned(
                            top: 12,
                            left: 8,
                            right: 8,
                            child: Column(
                              children: [
                                Text(
                                  '時尚封面',
                                  style: TextStyle(
                                    color: const Color(0xFFD8FCFF),
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.5,
                                    shadows: [
                                      Shadow(
                                        color: _neonCyan.withAlpha(210),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _NeonFlashButton(
                                      color: _neonCyan,
                                      label: '換風格',
                                      compact: true,
                                      onTap: _cycleBoutiqueStage,
                                    ),
                                    _NeonFlashButton(
                                      color: faceLocked
                                          ? _selectedGreyFrame
                                          : _neonYellow,
                                      label: _isFaceEditorOpen
                                          ? '返回換裝'
                                          : (faceLocked
                                              ? '🔒 重塑五官'
                                              : '✨ 設定五官'),
                                      compact: true,
                                      onTap: () {
                                        if (_isFaceEditorOpen) {
                                          _closeFaceEditor(
                                              revertIfLocked: true);
                                        } else {
                                          _openFaceEditor();
                                        }
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  stageMeta.name,
                                  style: TextStyle(
                                    color: Colors.white.withAlpha(185),
                                    fontSize: 10.5,
                                    shadows: const [
                                      Shadow(
                                          color: Colors.black, blurRadius: 6),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Bottom Confirm / Unlock Button (hidden in face-editor preview mode to prevent bypass)
                          if (!_isFaceEditorOpen)
                            Positioned(
                              bottom: 14,
                              left: 10,
                              right: 10,
                              child: Center(
                                child: _NeonFlashButton(
                                  color: _neonYellow,
                                  label: cart.isEmpty
                                      ? '確認儲存造型'
                                      : '解鎖 ${cart.length} 件 (-$cost 分)',
                                  onTap: _handleConfirmAndSave,
                                ),
                              ),
                            )
                          else
                            Positioned(
                              bottom: 14,
                              left: 10,
                              right: 10,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withAlpha(170),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                        color: _selectedGreyFrame
                                            .withAlpha(150)),
                                  ),
                                  child: Text(
                                    faceLocked
                                        ? '重塑預覽中 · 右側確認扣 5000 分'
                                        : '首次開角免費設定中',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  // RIGHT PANEL (54%): Minimalist Gallery Wardrobe OR Unified Face/Color Setup
                  Expanded(
                    flex: 54,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _isFaceEditorOpen
                          ? _buildUnifiedFaceEditorPanel()
                          : _buildMinimalistWardrobePanel(),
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

  Widget _buildMinimalistWardrobePanel() {
    return SingleChildScrollView(
      key: const ValueKey('wardrobe_panel'),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Hats
          _buildWardrobeCarouselRow(
            label: '頭飾 / 帽子',
            slotKind: _ThumbSlot.hat,
            items: AvatarCatalog.hats,
            selectedId: _config.hatId,
            onSelect: (id) => setState(() {
              _config = _config.copyWith(
                hatId: id,
                stageTheme: AvatarStageTheme.fashionBoutique,
              );
            }),
          ),
          const SizedBox(height: 12),

          // Row 2: Tops
          _buildWardrobeCarouselRow(
            label: '上衣',
            slotKind: _ThumbSlot.top,
            items: AvatarCatalog.tops,
            selectedId: _config.topId,
            onSelect: (id) => setState(() {
              _config = _config.copyWith(
                topId: id,
                stageTheme: AvatarStageTheme.fashionBoutique,
              );
            }),
          ),
          const SizedBox(height: 12),

          // Row 3: Bottoms
          _buildWardrobeCarouselRow(
            label: '下身（吊帶可疊穿）',
            slotKind: _ThumbSlot.bottom,
            items: AvatarCatalog.bottoms,
            selectedId: _config.bottomId,
            onSelect: (id) => setState(() {
              _config = _config.copyWith(
                bottomId: id,
                stageTheme: AvatarStageTheme.fashionBoutique,
              );
            }),
          ),
          const SizedBox(height: 12),

          // Row 4: Shoes -> auto-focus LUXE FOOTWEAR!
          _buildWardrobeCarouselRow(
            label: '鞋子',
            slotKind: _ThumbSlot.shoes,
            items: AvatarCatalog.shoes,
            selectedId: _config.shoesId,
            onSelect: (id) => setState(() {
              _config = _config.copyWith(
                shoesId: id,
                stageTheme: AvatarStageTheme.shoesLuxe,
              );
            }),
          ),
          const SizedBox(height: 12),

          // Row 5: Pure Actions Row (select 2 profile showcase actions)
          _buildPureActionsRow(),
        ],
      ),
    );
  }

  /// Unified Stage 3 Face & Color Customization Panel:
  /// Gender + Starter Hairstyle (Stage 4 ready) + Hair Color + Eye Color + Skin Tone
  /// are all governed together: free once upon initial creation, 5,000 pts thereafter.
  Widget _buildUnifiedFaceEditorPanel() {
    final faceLocked = _config.hasCompletedInitialFaceSetup;
    final hasChanges = _hasUnsavedFaceEdits;

    return Container(
      key: const ValueKey('face_editor_panel'),
      padding: const EdgeInsets.fromLTRB(4, 2, 2, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status Header Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _selectedGreyFrame.withAlpha(130)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  faceLocked ? '🔒 五官形象已鎖定' : '✨ 首次建立角色（免費）',
                  style: TextStyle(
                    color: faceLocked ? _sectionLabelGrey : _neonYellow,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  faceLocked
                      ? '可自由預覽性別與五官調色；確認套用每次扣 5,000 分，取消則自動還原。'
                      : '性別、髮型與五官調色為一體設定，首次免費鎖定，日後重塑需 5,000 分。',
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 10.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Scrollable Face & Color Controls
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Gender (Unified inside Face Setup so users cannot switch for free after lock!)
                  const Text('角色性別',
                      style: TextStyle(
                          color: _sectionLabelGrey,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildMinimalistChoiceChip(
                        label: '👧 女生',
                        selected: _config.gender == AvatarGender.female,
                        onTap: () => setState(() => _config =
                            _config.copyWith(gender: AvatarGender.female)),
                      ),
                      const SizedBox(width: 10),
                      _buildMinimalistChoiceChip(
                        label: '👦 男生',
                        selected: _config.gender == AvatarGender.male,
                        onTap: () => setState(() => _config =
                            _config.copyWith(gender: AvatarGender.male)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 2. Starter Hairstyles (3 real 2.5D styles per gender!)
                  const Text('初始髮型（3 款）',
                      style: TextStyle(
                          color: _sectionLabelGrey,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(
                      AvatarCatalog.hairstyleNames(_config.gender).length,
                      (i) => _buildMinimalistChoiceChip(
                        label: AvatarCatalog.hairstyleNames(_config.gender)[i],
                        selected: _config.hairstyleIndex == i,
                        onTap: () => setState(() => _config = _config.copyWith(
                              hairstyleIndex: i,
                              stageTheme: AvatarStageTheme.hairStudio,
                            )),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2b. Eyes Style (3 real 2.5D styles!)
                  const Text('眼睛造型（3 款）',
                      style: TextStyle(
                          color: _sectionLabelGrey,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(
                      AvatarCatalog.eyeStyleNames.length,
                      (i) => _buildMinimalistChoiceChip(
                        label: AvatarCatalog.eyeStyleNames[i],
                        selected: _config.eyeStyleIndex == i,
                        onTap: () => setState(() => _config = _config.copyWith(
                              eyeStyleIndex: i,
                              stageTheme: AvatarStageTheme.auraSpa,
                            )),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2c. Mouth Style (3 real 2.5D styles!)
                  const Text('嘴巴造型（3 款）',
                      style: TextStyle(
                          color: _sectionLabelGrey,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(
                      AvatarCatalog.mouthStyleNames.length,
                      (i) => _buildMinimalistChoiceChip(
                        label: AvatarCatalog.mouthStyleNames[i],
                        selected: _config.mouthStyleIndex == i,
                        onTap: () => setState(() => _config = _config.copyWith(
                              mouthStyleIndex: i,
                              stageTheme: AvatarStageTheme.auraSpa,
                            )),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2d. Ear Style (2 real 2.5D styles!)
                  const Text('耳朵造型（2 款）',
                      style: TextStyle(
                          color: _sectionLabelGrey,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(
                      AvatarCatalog.earStyleNames.length,
                      (i) => _buildMinimalistChoiceChip(
                        label: AvatarCatalog.earStyleNames[i],
                        selected: _config.earStyleIndex == i,
                        onTap: () => setState(() => _config = _config.copyWith(
                              earStyleIndex: i,
                              stageTheme: AvatarStageTheme.auraSpa,
                            )),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 3. Hair Color
                  const Text('髮色',
                      style: TextStyle(
                          color: _sectionLabelGrey,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 11,
                    runSpacing: 11,
                    children: List.generate(AvatarCatalog.hairColors.length, (i) {
                      final opt = AvatarCatalog.hairColors[i];
                      final active = _config.hairColorIndex == i;
                      return _MinimalistColorDot(
                        color: opt.swatchColor,
                        label: opt.name,
                        active: active,
                        ringColor: _selectedGreyFrame,
                        onTap: () => setState(() =>
                            _config = _config.copyWith(hairColorIndex: i)),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),

                  // 4. Iris Color
                  const Text('瞳色（保留眼神高光）',
                      style: TextStyle(
                          color: _sectionLabelGrey,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 11,
                    runSpacing: 11,
                    children: List.generate(AvatarCatalog.irisColors.length, (i) {
                      final opt = AvatarCatalog.irisColors[i];
                      final active = _config.irisColorIndex == i;
                      return _MinimalistColorDot(
                        color: opt.swatchColor,
                        label: opt.name,
                        active: active,
                        ringColor: _selectedGreyFrame,
                        onTap: () => setState(() =>
                            _config = _config.copyWith(irisColorIndex: i)),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),

                  // 5. Skin Tone
                  const Text('膚色跨度',
                      style: TextStyle(
                          color: _sectionLabelGrey,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(AvatarCatalog.skinOptions.length, (i) {
                      final opt = AvatarCatalog.skinOptions[i];
                      final active = _config.skinPresetIndex == i;
                      return _buildMinimalistChoiceChip(
                        label: opt.name,
                        leadingDot: opt.swatchColor,
                        selected: active,
                        onTap: () => setState(() =>
                            _config = _config.copyWith(skinPresetIndex: i)),
                      );
                    }),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),

          // Bottom Action Buttons for Face Editor
          const SizedBox(height: 8),
          if (!faceLocked) ...[
            SizedBox(
              width: double.infinity,
              child: Center(
                child: _NeonFlashButton(
                  color: _neonYellow,
                  label: '確認鎖定初始形象（免費）',
                  onTap: _confirmFaceSetupOrRecustomize,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: () => _closeFaceEditor(revertIfLocked: false),
                child: const Text(
                  '先去試穿衣服（暫不鎖定）',
                  style: TextStyle(color: Colors.white54, fontSize: 11.5),
                ),
              ),
            ),
          ] else ...[
            SizedBox(
              width: double.infinity,
              child: Center(
                child: hasChanges
                    ? _NeonFlashButton(
                        color: _neonYellow,
                        label: '確認重塑五官（-5000 分）',
                        onTap: _confirmFaceSetupOrRecustomize,
                      )
                    : Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                              color: _mutedGrey.withAlpha(110), width: 1.1),
                        ),
                        child: const Text(
                          '尚未變更五官設定',
                          style: TextStyle(
                              color: Colors.white38,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: () => _closeFaceEditor(revertIfLocked: true),
                child: Text(
                  hasChanges ? '取消預覽並還原原形象' : '返回服飾換裝',
                  style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMinimalistChoiceChip({
    required String label,
    Color? leadingDot,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          border: selected
              ? Border.all(color: _selectedGreyFrame, width: 1.45)
              : Border.all(color: Colors.transparent, width: 1.45),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leadingDot != null) ...[
              CircleAvatar(backgroundColor: leadingDot, radius: 6.5),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : Colors.white60,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWardrobeCarouselRow({
    required String label,
    required _ThumbSlot slotKind,
    required List<AvatarStoreItem> items,
    required String selectedId,
    required ValueChanged<String> onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: _sectionLabelGrey,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                '← 左右滑動 →',
                style: TextStyle(
                  color: Colors.white.withAlpha(75),
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 106,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final item = items[index];
              final selected = item.slotId == selectedId;
              final owned = _isOwned(item.sku);
              return _MinimalistWardrobeTile(
                frameColor: _selectedGreyFrame,
                selected: selected,
                owned: owned,
                item: item,
                thumbnail: _buildRealItemThumbnail(slotKind, item.slotId),
                onTap: () => onSelect(item.slotId),
              );
            },
          ),
        ),
      ],
    );
  }

  void _onTapActionTile(AvatarAction act) {
    setState(() {
      final next = List<AvatarAction>.from(_config.featuredActions);
      final existingIdx = next.indexOf(act);
      int startSlot = 0;

      if (existingIdx >= 0) {
        if (_previewAction == act && next.length > 1) {
          next.removeAt(existingIdx);
          startSlot = 0;
        } else {
          startSlot = existingIdx;
        }
      } else {
        if (next.length >= 2) next.removeAt(0);
        next.add(act);
        startSlot = next.length - 1;
      }

      _config = _config.copyWith(featuredActions: next);
      _restartActionCycle(startSlot: startSlot);
    });
  }

  Widget _buildPureActionsRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '主頁展示動作（1秒 / 3秒輪播）',
                style: TextStyle(
                  color: _sectionLabelGrey,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '← 左右滑動 →',
                style: TextStyle(
                  color: Colors.white.withAlpha(75),
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 102,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: AvatarCatalog.actions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final actItem = AvatarCatalog.actions[index];
              final act = AvatarAction.values.firstWhere(
                (a) => a.name == actItem.slotId,
                orElse: () => AvatarAction.idle,
              );
              final featuredIdx = _config.featuredActions.indexOf(act);
              final isFeatured = featuredIdx >= 0;
              final isPreviewing = _previewAction == act;
              final owned = _isOwned(actItem.sku);
              return _MinimalistActionTile(
                frameColor: _selectedGreyFrame,
                selected: isPreviewing || isFeatured,
                badgeText: isFeatured ? (featuredIdx == 0 ? '1秒' : '3秒') : null,
                icon: _actionEmoji(act),
                title: actItem.name,
                subtitle: owned
                    ? (actItem.isFree ? '免費' : '已擁有 ✓')
                    : '${actItem.price} 分',
                subtitleColor: owned
                    ? const Color(0xFF6EE7B7)
                    : const Color(0xFFFFF01F),
                onTap: () => _onTapActionTile(act),
              );
            },
          ),
        ),
      ],
    );
  }

  String _actionEmoji(AvatarAction act) {
    switch (act) {
      case AvatarAction.idle:
        return '😌';
      case AvatarAction.wave:
        return '👋';
      case AvatarAction.jump:
        return '⭐';
      case AvatarAction.walk:
        return '🚶';
      case AvatarAction.hips:
        return '💅';
    }
  }

  /// Centers and zooms directly onto the COMPLETE garment (both sleeves, both pant legs,
  /// full hat crown, or both shoes) inside the 432x768 transparent PNG canvas.
  Widget _buildRealItemThumbnail(_ThumbSlot slot, String slotId) {
    final g = _config.gender;
    if (slotId == 'none') {
      return Icon(
        slot == _ThumbSlot.hat
            ? Icons.do_not_disturb_alt_rounded
            : Icons.accessibility_new_rounded,
        color: Colors.white38,
        size: 28,
      );
    }

    final layers = <String>[];
    void addOpt(String? p) {
      if (p != null) layers.add(p);
    }

    double centerY = 0.50;
    double zoom = 2.8;

    switch (slot) {
      case _ThumbSlot.hat:
        addOpt(AvatarCatalog.outfitPath(g, slotId, 'hat.png'));
        centerY = 0.190;
        zoom = 2.55;
        break;
      case _ThumbSlot.top:
        if (slotId == 'base') {
          layers.add(AvatarCatalog.rigPath(g, 'torso.png'));
          centerY = 0.560;
          zoom = 3.1;
        } else {
          addOpt(AvatarCatalog.outfitPath(g, slotId, 'top_sleeve_l.png'));
          addOpt(AvatarCatalog.outfitPath(g, slotId, 'top_sleeve_r.png'));
          addOpt(AvatarCatalog.outfitPath(g, slotId, 'top_torso.png'));
          centerY = 0.555;
          zoom = 2.85;
        }
        break;
      case _ThumbSlot.bottom:
        if (slotId == 'base') {
          layers.add(AvatarCatalog.rigPath(g, 'torso.png'));
          centerY = 0.640;
          zoom = 3.4;
        } else if (slotId == 'o3') {
          addOpt(AvatarCatalog.outfitPath(g, slotId, 'bottom_leg_l.png'));
          addOpt(AvatarCatalog.outfitPath(g, slotId, 'bottom_leg_r.png'));
          addOpt(AvatarCatalog.outfitPath(g, slotId, 'overalls_bib.png'));
          centerY = 0.665;
          zoom = 2.30;
        } else if (slotId == 'o1' && g == AvatarGender.female) {
          addOpt(AvatarCatalog.outfitPath(g, slotId, 'bottom_waist.png'));
          centerY = 0.675;
          zoom = 3.55;
        } else {
          addOpt(AvatarCatalog.outfitPath(g, slotId, 'bottom_leg_l.png'));
          addOpt(AvatarCatalog.outfitPath(g, slotId, 'bottom_leg_r.png'));
          addOpt(AvatarCatalog.outfitPath(g, slotId, 'bottom_waist.png'));
          centerY = 0.735;
          zoom = 3.15;
        }
        break;
      case _ThumbSlot.shoes:
        addOpt(AvatarCatalog.outfitPath(g, slotId, 'shoe_l.png'));
        addOpt(AvatarCatalog.outfitPath(g, slotId, 'shoe_r.png'));
        centerY = 0.855;
        zoom = 5.2;
        break;
    }

    return ClipRect(
      child: Transform.scale(
        scale: zoom,
        alignment: Alignment.center,
        child: FractionalTranslation(
          translation: Offset(0.0, 0.5 - centerY),
          child: Stack(
            fit: StackFit.expand,
            children: layers
                .map(
                  (path) => Image.asset(
                    path,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }
}

enum _ThumbSlot { hat, top, bottom, shoes }

/// Neon-border button that ignites with a crisp lamp-flash pulse when tapped!
class _NeonFlashButton extends StatefulWidget {
  final Color color;
  final String label;
  final VoidCallback onTap;
  final bool compact;

  const _NeonFlashButton({
    required this.color,
    required this.label,
    required this.onTap,
    this.compact = false,
  });

  @override
  State<_NeonFlashButton> createState() => _NeonFlashButtonState();
}

class _NeonFlashButtonState extends State<_NeonFlashButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flashCtrl;

  @override
  void initState() {
    super.initState();
    _flashCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
  }

  @override
  void dispose() {
    _flashCtrl.dispose();
    super.dispose();
  }

  void _trigger() {
    _flashCtrl.forward(from: 0.0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _trigger,
      child: AnimatedBuilder(
        animation: _flashCtrl,
        builder: (context, _) {
          final v = _flashCtrl.value;
          double flash = 0.0;
          if (v > 0 && v < 0.35) {
            flash = v / 0.35;
          } else if (v >= 0.35 && v < 0.55) {
            flash = 1.0 - (v - 0.35) / 0.20 * 0.65;
          } else if (v >= 0.55 && v < 0.78) {
            flash = 0.35 + (v - 0.55) / 0.23 * 0.65;
          } else if (v >= 0.78) {
            flash = (1.0 - v) / 0.22;
          }

          return Container(
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 11 : 18,
              vertical: widget.compact ? 5 : 8,
            ),
            decoration: BoxDecoration(
              color: Color.lerp(
                Colors.black.withAlpha(165),
                widget.color.withAlpha(155),
                flash,
              ),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: Color.lerp(widget.color, Colors.white, flash * 0.7)!,
                width: 1.25 + flash * 0.9,
              ),
              boxShadow: [
                BoxShadow(
                  color: widget.color.withAlpha((65 + flash * 175).round()),
                  blurRadius: 8 + flash * 18,
                  spreadRadius: flash * 2.5,
                ),
              ],
            ),
            child: Text(
              widget.label,
              style: TextStyle(
                color: Color.lerp(widget.color, Colors.white, flash * 0.85),
                fontSize: widget.compact ? 11.5 : 13.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                shadows: [
                  Shadow(
                    color: widget.color.withAlpha((120 + flash * 135).round()),
                    blurRadius: 6 + flash * 10,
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

/// Ultra-clean gallery garment tile:
/// - Unselected: zero border, zero background box (garment floats cleanly on dark studio)
/// - Selected: refined neutral grey frame ONLY (zero background tint/fill) + brief silver flash on tap
class _MinimalistWardrobeTile extends StatefulWidget {
  final Color frameColor;
  final bool selected;
  final bool owned;
  final AvatarStoreItem item;
  final Widget thumbnail;
  final VoidCallback onTap;

  const _MinimalistWardrobeTile({
    required this.frameColor,
    required this.selected,
    required this.owned,
    required this.item,
    required this.thumbnail,
    required this.onTap,
  });

  @override
  State<_MinimalistWardrobeTile> createState() =>
      _MinimalistWardrobeTileState();
}

class _MinimalistWardrobeTileState extends State<_MinimalistWardrobeTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flashCtrl;

  @override
  void initState() {
    super.initState();
    _flashCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
  }

  @override
  void dispose() {
    _flashCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _flashCtrl.forward(from: 0.0);
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _flashCtrl,
        builder: (context, _) {
          final f = _flashCtrl.value < 0.5
              ? _flashCtrl.value * 2
              : (1.0 - _flashCtrl.value) * 2;
          final showBorder = widget.selected || f > 0.05;
          final borderColor = showBorder
              ? Color.lerp(widget.frameColor, Colors.white, f * 0.75)!
              : Colors.transparent;

          return Container(
            width: 94,
            padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: borderColor,
                width: widget.selected ? 1.45 : 1.1,
              ),
              boxShadow: f > 0.05
                  ? [
                      BoxShadow(
                        color: Colors.white.withAlpha((f * 95).round()),
                        blurRadius: 10 * f,
                      ),
                    ]
                  : null,
            ),
            child: Column(
              children: [
                Expanded(
                  child: Center(child: widget.thumbnail),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: widget.selected ? Colors.white : Colors.white70,
                    fontSize: 10.5,
                    fontWeight:
                        widget.selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                Text(
                  widget.owned
                      ? (widget.item.isFree ? '免費' : '已擁有 ✓')
                      : '${widget.item.price} 分',
                  style: TextStyle(
                    color: widget.owned
                        ? const Color(0xFF6EE7B7)
                        : const Color(0xFFFFF01F),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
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

/// Ultra-clean gallery action tile matching the borderless unselected / grey-frame selected style.
class _MinimalistActionTile extends StatefulWidget {
  final Color frameColor;
  final bool selected;
  final String? badgeText;
  final String icon;
  final String title;
  final String subtitle;
  final Color? subtitleColor;
  final VoidCallback onTap;

  const _MinimalistActionTile({
    required this.frameColor,
    required this.selected,
    this.badgeText,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.subtitleColor,
    required this.onTap,
  });

  @override
  State<_MinimalistActionTile> createState() => _MinimalistActionTileState();
}

class _MinimalistActionTileState extends State<_MinimalistActionTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flashCtrl;

  @override
  void initState() {
    super.initState();
    _flashCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
  }

  @override
  void dispose() {
    _flashCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _flashCtrl.forward(from: 0.0);
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _flashCtrl,
        builder: (context, _) {
          final f = _flashCtrl.value < 0.5
              ? _flashCtrl.value * 2
              : (1.0 - _flashCtrl.value) * 2;
          final showBorder = widget.selected || f > 0.05;
          final borderColor = showBorder
              ? Color.lerp(widget.frameColor, Colors.white, f * 0.75)!
              : Colors.transparent;

          return Container(
            width: 94,
            padding: const EdgeInsets.fromLTRB(7, 6, 7, 6),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: borderColor,
                width: widget.selected ? 1.45 : 1.1,
              ),
              boxShadow: f > 0.05
                  ? [
                      BoxShadow(
                        color: Colors.white.withAlpha((f * 95).round()),
                        blurRadius: 10 * f,
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: [
                if (widget.badgeText != null)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: widget.frameColor.withAlpha(200),
                            width: 0.9),
                      ),
                      child: Text(
                        widget.badgeText!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 6),
                      Text(widget.icon, style: const TextStyle(fontSize: 21)),
                      const SizedBox(height: 4),
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color:
                                widget.selected ? Colors.white : Colors.white70,
                            fontSize: 11,
                            fontWeight: widget.selected
                                ? FontWeight.w700
                                : FontWeight.w500),
                      ),
                      Text(
                        widget.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.subtitleColor ?? Colors.white60,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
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

class _MinimalistColorDot extends StatelessWidget {
  final Color color;
  final String label;
  final bool active;
  final Color ringColor;
  final VoidCallback onTap;

  const _MinimalistColorDot({
    required this.color,
    required this.label,
    required this.active,
    required this.ringColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: active
                  ? Border.all(color: Colors.white, width: 2.2)
                  : null,
              boxShadow: active
                  ? [
                      BoxShadow(
                          color: ringColor.withAlpha(140), blurRadius: 7),
                    ]
                  : null,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : Colors.white54,
              fontSize: 10,
              fontWeight: active ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

/// Enables mouse click-and-drag horizontal swiping on Flutter Web (Chrome)
/// so desktop testing feels identical to phone swiping.
class _MouseDragScrollBehavior extends MaterialScrollBehavior {
  const _MouseDragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}
