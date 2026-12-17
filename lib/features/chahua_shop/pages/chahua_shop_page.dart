import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../app_shared_state.dart';
import '../../chahua_avatar/chahua_avatar.dart';
import '../models/shop_catalog.dart';
import '../models/shop_models.dart';
import '../widgets/shop_furniture_painter.dart';
import '../widgets/shop_room_view.dart';

/// Phase 2 Personal Boutique Shop Studio (16x9 Real-Asset Diorama + Landscape Support).
/// Supports:
/// - All 6 uniform-size shop categories (Lv.1 open street stall -> glass-door boutique)
/// - Tile-by-tile 16x9 (144 tiles) custom floor painting (tap or drag brush!)
/// - Column-by-column 16 vertical back-wall wallpaper strips (mix & match colors!)
/// - Portrait & Landscape phone play (`橫屏模式` toggle + auto-responsive layout)
/// - Dual-mode 4-direction walking (tap-to-walk + virtual joystick) & Y-sorted 2.5D PNG furniture!
class ChahuaShopPage extends StatefulWidget {
  final ShopCategory initialCategory;

  const ChahuaShopPage({
    super.key,
    this.initialCategory = ShopCategory.tops,
  });

  @override
  State<ChahuaShopPage> createState() => _ChahuaShopPageState();
}

class _ChahuaShopPageState extends State<ChahuaShopPage> {
  static const Color _bgBlack = Color(0xFF060912);
  static const Color _panelDark = Color(0xFF101624);
  static const Color _cardDark = Color(0xFF161E2F);
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);

  final AppSharedState _shared = AppSharedState.instance;
  late ShopCategory _activeCategory;
  final Map<ShopCategory, ShopLayoutConfig> _layoutsByCategory = {};

  ShopInteractMode _mode = ShopInteractMode.walk;
  int _furnitureSubTab = 0; // 0: 招牌設備, 1: 通用家具
  bool _isPurchasing = false;
  bool _isLandscapeLocked = false;

  String? _selectedInstanceId;
  String? _pendingPlaceItemId;
  Offset _joystickVector = Offset.zero;
  AvatarAction? _emoteAction;
  Timer? _emoteResetTimer;

  // Live paint-brush draft state for zero-spam batch tile & wallpaper strip purchase!
  String _activeTileBrushId = 'tile_cream_marble';
  String _activeWallBrushId = 'wall_mint';
  Map<String, String>? _draftFloorTiles;
  Map<int, String>? _draftWallStrips;

  String get _uid {
    final id = _shared.resolveActiveUserIdentity().trim();
    return id.isNotEmpty ? id : 'guest';
  }

  ShopLayoutConfig get _currentLayout =>
      _layoutsByCategory[_activeCategory] ??
      ShopCatalog.starterLayoutFor(_activeCategory);

  Map<String, String> get _effectiveFloorTiles =>
      _draftFloorTiles ?? _currentLayout.customFloorTiles;

  Map<int, String> get _effectiveWallStrips =>
      _draftWallStrips ?? _currentLayout.customWallStrips;

  @override
  void initState() {
    super.initState();
    _activeCategory = widget.initialCategory;
    for (final cat in ShopCategory.values) {
      _layoutsByCategory[cat] = ShopCatalog.starterLayoutFor(cat);
    }
    _shared.addListener(_onSharedChanged);
    unawaited(_loadAllShopLayouts());
  }

  @override
  void dispose() {
    _emoteResetTimer?.cancel();
    _shared.removeListener(_onSharedChanged);
    if (_isLandscapeLocked && !kIsWeb) {
      unawaited(SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]));
    }
    super.dispose();
  }

  void _onSharedChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleLandscapeOrientation() async {
    if (kIsWeb) {
      _shared.showTechBanner(
        '電腦版可直接拉寬瀏覽器視窗即自動切換橫屏滿版！',
        accentColor: _neonCyan,
      );
      return;
    }
    final bool nextLandscape = !_isLandscapeLocked;
    setState(() => _isLandscapeLocked = nextLandscape);
    await SystemChrome.setPreferredOrientations(
      nextLandscape
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : const [DeviceOrientation.portraitUp],
    );
  }

  String _prefsKeyFor(String uid, ShopCategory cat) =>
      'persisted_chahua_shop_v2_${uid}_${cat.name}';

  Future<void> _loadAllShopLayouts() async {
    final String loadedUid = _uid;
    try {
      final prefs = await SharedPreferences.getInstance();
      final Map<ShopCategory, ShopLayoutConfig> loaded = {};
      for (final cat in ShopCategory.values) {
        final fallback = ShopCatalog.starterLayoutFor(cat);
        final raw = prefs.getString(_prefsKeyFor(loadedUid, cat));
        if (raw != null && raw.trim().isNotEmpty) {
          try {
            final decoded = jsonDecode(raw);
            if (decoded is Map) {
              loaded[cat] = ShopLayoutConfig.fromJson(
                Map<String, dynamic>.from(decoded),
                fallback: fallback,
              );
              continue;
            }
          } catch (_) {}
        }
        loaded[cat] = fallback;
      }
      if (!mounted || _uid != loadedUid) return;
      setState(() {
        _layoutsByCategory.addAll(loaded);
      });
    } catch (_) {}
  }

  Future<void> _saveLayout({
    required String uid,
    required ShopCategory category,
    required ShopLayoutConfig layout,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKeyFor(uid, category),
        jsonEncode(layout.toJson()),
      );
    } catch (_) {}
  }

  void _updateLayout(ShopLayoutConfig next) {
    final String saveUid = _uid;
    final ShopCategory saveCat = _activeCategory;
    setState(() {
      _layoutsByCategory[saveCat] = next;
    });
    unawaited(_saveLayout(uid: saveUid, category: saveCat, layout: next));
  }

  void _switchCategory(ShopCategory next) {
    if (next == _activeCategory) return;
    final nextLayout =
        _layoutsByCategory[next] ?? ShopCatalog.starterLayoutFor(next);
    final ShopInteractMode nextMode =
        (_mode == ShopInteractMode.wallStrips && !nextLayout.hasGlassStorefront)
            ? ShopInteractMode.walk
            : _mode;
    setState(() {
      _activeCategory = next;
      _mode = nextMode;
      _selectedInstanceId = null;
      _pendingPlaceItemId = null;
      _draftFloorTiles = nextMode == ShopInteractMode.floorTiles
          ? Map<String, String>.from(nextLayout.customFloorTiles)
          : null;
      _draftWallStrips = nextMode == ShopInteractMode.wallStrips
          ? Map<int, String>.from(nextLayout.customWallStrips)
          : null;
      _joystickVector = Offset.zero;
    });
  }

  void _switchMode(ShopInteractMode nextMode) {
    if (nextMode == _mode) return;
    if (nextMode == ShopInteractMode.wallStrips &&
        !_currentLayout.hasGlassStorefront) {
      _shared.showTechBanner(
        '請先升級「玻璃門精品店外殼」即可拼貼 16 條垂直牆紙！',
        accentColor: _neonYellow,
      );
      return;
    }
    setState(() {
      _mode = nextMode;
      _selectedInstanceId = null;
      _pendingPlaceItemId = null;
      _joystickVector = Offset.zero;
      _draftFloorTiles = nextMode == ShopInteractMode.floorTiles
          ? Map<String, String>.from(_currentLayout.customFloorTiles)
          : null;
      _draftWallStrips = nextMode == ShopInteractMode.wallStrips
          ? Map<int, String>.from(_currentLayout.customWallStrips)
          : null;
    });
  }

  void _triggerEmote(AvatarAction action) {
    _emoteResetTimer?.cancel();
    setState(() => _emoteAction = action);
    _emoteResetTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _emoteAction = null);
    });
  }

  // --- Batch Tile & Wall Strip Painting ---
  int _computeDraftTileCost() {
    final draft = _draftFloorTiles;
    if (draft == null) return 0;
    final saved = _currentLayout.customFloorTiles;
    int cost = 0;
    for (final entry in draft.entries) {
      if (saved[entry.key] != entry.value) {
        cost += ShopCatalog.tileBrushById(entry.value).pricePerTile;
      }
    }
    return cost;
  }

  int _computeDraftTileChangedCount() {
    final draft = _draftFloorTiles;
    if (draft == null) return 0;
    final saved = _currentLayout.customFloorTiles;
    final keys = {...saved.keys, ...draft.keys};
    int count = 0;
    for (final k in keys) {
      if (saved[k] != draft[k]) count++;
    }
    return count;
  }

  int _computeDraftWallCost() {
    final draft = _draftWallStrips;
    if (draft == null) return 0;
    final saved = _currentLayout.customWallStrips;
    int cost = 0;
    for (final entry in draft.entries) {
      if (saved[entry.key] != entry.value) {
        cost += ShopCatalog.wallStripBrushById(entry.value).pricePerStrip;
      }
    }
    return cost;
  }

  int _computeDraftWallChangedCount() {
    final draft = _draftWallStrips;
    if (draft == null) return 0;
    final saved = _currentLayout.customWallStrips;
    final keys = {...saved.keys, ...draft.keys};
    int count = 0;
    for (final k in keys) {
      if (saved[k] != draft[k]) count++;
    }
    return count;
  }

  void _paintFloorTileAt(int cx, int cy) {
    final Map<String, String> next =
        Map<String, String>.from(_effectiveFloorTiles);
    final String key = '$cx,$cy';
    final brush = ShopCatalog.tileBrushById(_activeTileBrushId);
    if (brush.isEraser) {
      next.remove(key);
    } else {
      next[key] = brush.id;
    }
    setState(() => _draftFloorTiles = next);
  }

  void _paintWallStripAt(int col) {
    final Map<int, String> next = Map<int, String>.from(_effectiveWallStrips);
    final brush = ShopCatalog.wallStripBrushById(_activeWallBrushId);
    if (brush.isEraser) {
      next.remove(col);
    } else {
      next[col] = brush.id;
    }
    setState(() => _draftWallStrips = next);
  }

  void _commitTileDraft() {
    final draft = _draftFloorTiles;
    if (draft == null) return;
    final int cost = _computeDraftTileCost();
    final int changed = _computeDraftTileChangedCount();
    if (changed == 0) {
      _shared.showTechBanner('尚未變更任何地磚', accentColor: _neonCyan);
      return;
    }
    if (cost > _shared.fashionPoints) {
      _shared.showTechBanner(
        '時尚積分不足（需 $cost 分，餘 ${_shared.fashionPoints} 分）',
        accentColor: const Color(0xFFFF4B72),
      );
      return;
    }
    final int nextPoints = (_shared.fashionPoints - cost).clamp(0, 99999999);
    _updateLayout(
      _currentLayout.copyWith(
        customFloorTiles: Map<String, String>.from(draft),
      ),
    );
    setState(() {
      _draftFloorTiles = Map<String, String>.from(draft);
    });
    if (cost > 0) {
      unawaited(
        _shared.saveCurrentAvatarToSupabase(
          config: _shared.currentAvatarConfig,
          remainingPoints: nextPoints,
          ownedSkus: Set<String>.from(_shared.ownedAvatarSkus),
        ),
      );
    }
    _shared.showTechBanner(
      cost > 0 ? '已完成 $changed 格地磚鋪設（-$cost 分）✨' : '已還原 $changed 格原木地板',
      accentColor: _neonYellow,
    );
  }

  void _commitWallDraft() {
    final draft = _draftWallStrips;
    if (draft == null) return;
    final int cost = _computeDraftWallCost();
    final int changed = _computeDraftWallChangedCount();
    if (changed == 0) {
      _shared.showTechBanner('尚未變更任何垂直牆紙', accentColor: _neonCyan);
      return;
    }
    if (cost > _shared.fashionPoints) {
      _shared.showTechBanner(
        '時尚積分不足（需 $cost 分，餘 ${_shared.fashionPoints} 分）',
        accentColor: const Color(0xFFFF4B72),
      );
      return;
    }
    final int nextPoints = (_shared.fashionPoints - cost).clamp(0, 99999999);
    _updateLayout(
      _currentLayout.copyWith(
        customWallStrips: Map<int, String>.from(draft),
      ),
    );
    setState(() {
      _draftWallStrips = Map<int, String>.from(draft);
    });
    if (cost > 0) {
      unawaited(
        _shared.saveCurrentAvatarToSupabase(
          config: _shared.currentAvatarConfig,
          remainingPoints: nextPoints,
          ownedSkus: Set<String>.from(_shared.ownedAvatarSkus),
        ),
      );
    }
    _shared.showTechBanner(
      cost > 0 ? '已完成 $changed 條垂直牆紙拼色（-$cost 分）✨' : '已還原 $changed 條牆面',
      accentColor: _neonYellow,
    );
  }

  Future<void> _upgradeOrToggleGlassStorefront() async {
    const String shellKey = 'shell_glass_storefront';
    final bool alreadyOwned =
        _currentLayout.ownedItemIds.contains(shellKey) ||
            _currentLayout.hasGlassStorefront;
    if (alreadyOwned) {
      final bool next = !_currentLayout.hasGlassStorefront;
      _updateLayout(_currentLayout.copyWith(hasGlassStorefront: next));
      if (!next && _mode == ShopInteractMode.wallStrips) {
        setState(() {
          _mode = ShopInteractMode.walk;
          _draftWallStrips = null;
        });
      }
      _shared.showTechBanner(
        next ? '已切換為「玻璃門精品店」✨' : '已切換回「街邊地攤空地」',
        accentColor: _neonCyan,
      );
      return;
    }

    final bool ok = await _purchaseIfNeeded(
      itemId: shellKey,
      itemName: '玻璃門精品店建築外殼（開通 16 條垂直牆紙）',
      price: ShopCatalog.glassStorefrontUpgradeCost,
    );
    if (!ok || !mounted) return;
    _updateLayout(_currentLayout.copyWith(hasGlassStorefront: true));
  }

  // --- Furniture Placement & Purchase ---
  bool _canPlaceAt({
    required int gridX,
    required int gridY,
    required int widthCells,
    required int depthCells,
    required bool isWalkable,
    String? ignoreInstanceId,
  }) {
    if (gridX < 0 ||
        gridY < 0 ||
        gridX + widthCells > ShopCatalog.gridCols ||
        gridY + depthCells > ShopCatalog.gridRows) {
      return false;
    }
    for (final existing in _currentLayout.placedItems) {
      if (ignoreInstanceId != null && existing.instanceId == ignoreInstanceId) {
        continue;
      }
      final meta = ShopCatalog.furnitureById(existing.itemId);
      if (meta == null) continue;
      if (meta.isWalkable != isWalkable) continue;
      final bool overlapX = gridX < existing.gridX + meta.widthCells &&
          gridX + widthCells > existing.gridX;
      final bool overlapY = gridY < existing.gridY + meta.depthCells &&
          gridY + depthCells > existing.gridY;
      if (overlapX && overlapY) return false;
    }
    return true;
  }

  void _handleGridTapInFurnitureMode(int cellX, int cellY) {
    if (_pendingPlaceItemId != null) {
      final meta = ShopCatalog.furnitureById(_pendingPlaceItemId!);
      if (meta == null) return;
      final int clampedX =
          cellX.clamp(0, ShopCatalog.gridCols - meta.widthCells);
      final int clampedY =
          cellY.clamp(0, ShopCatalog.gridRows - meta.depthCells);
      if (!_canPlaceAt(
        gridX: clampedX,
        gridY: clampedY,
        widthCells: meta.widthCells,
        depthCells: meta.depthCells,
        isWalkable: meta.isWalkable,
      )) {
        _shared.showTechBanner('該位置已有其他家具，請選空格',
            accentColor: const Color(0xFFFF4B72));
        return;
      }
      final newInstance = PlacedFurniture(
        instanceId: 'pf_${DateTime.now().microsecondsSinceEpoch}',
        itemId: meta.id,
        gridX: clampedX,
        gridY: clampedY,
      );
      _updateLayout(_currentLayout.copyWith(
        placedItems: [..._currentLayout.placedItems, newInstance],
      ));
      setState(() {
        _pendingPlaceItemId = null;
        _selectedInstanceId = newInstance.instanceId;
      });
      _shared.showTechBanner('已擺放「${meta.name}」', accentColor: _neonCyan);
      return;
    }

    if (_selectedInstanceId != null) {
      final idx = _currentLayout.placedItems
          .indexWhere((e) => e.instanceId == _selectedInstanceId);
      if (idx < 0) return;
      final current = _currentLayout.placedItems[idx];
      final meta = ShopCatalog.furnitureById(current.itemId);
      if (meta == null) return;
      final int clampedX =
          cellX.clamp(0, ShopCatalog.gridCols - meta.widthCells);
      final int clampedY =
          cellY.clamp(0, ShopCatalog.gridRows - meta.depthCells);
      if (!_canPlaceAt(
        gridX: clampedX,
        gridY: clampedY,
        widthCells: meta.widthCells,
        depthCells: meta.depthCells,
        isWalkable: meta.isWalkable,
        ignoreInstanceId: current.instanceId,
      )) {
        _shared.showTechBanner('該格已被佔用，請選其他空格',
            accentColor: const Color(0xFFFF4B72));
        return;
      }
      final nextList = List<PlacedFurniture>.from(_currentLayout.placedItems);
      nextList[idx] = current.copyWith(gridX: clampedX, gridY: clampedY);
      _updateLayout(_currentLayout.copyWith(placedItems: nextList));
    }
  }

  void _flipSelectedFurniture() {
    if (_selectedInstanceId == null) return;
    final idx = _currentLayout.placedItems
        .indexWhere((e) => e.instanceId == _selectedInstanceId);
    if (idx < 0) return;
    final nextList = List<PlacedFurniture>.from(_currentLayout.placedItems);
    nextList[idx] = nextList[idx].copyWith(flipped: !nextList[idx].flipped);
    _updateLayout(_currentLayout.copyWith(placedItems: nextList));
  }

  void _removeSelectedFurniture() {
    if (_selectedInstanceId == null) return;
    final nextList = _currentLayout.placedItems
        .where((e) => e.instanceId != _selectedInstanceId)
        .toList();
    _updateLayout(_currentLayout.copyWith(placedItems: nextList));
    setState(() => _selectedInstanceId = null);
    _shared.showTechBanner('已收回家具倉庫', accentColor: _neonCyan);
  }

  Future<bool> _purchaseIfNeeded({
    required String itemId,
    required String itemName,
    required int price,
  }) async {
    if (price <= 0 || _currentLayout.ownedItemIds.contains(itemId)) {
      return true;
    }
    if (_isPurchasing) return false;
    if (_shared.fashionPoints < price) {
      _shared.showTechBanner(
        '時尚積分不足（需 $price 分，餘 ${_shared.fashionPoints} 分）',
        accentColor: const Color(0xFFFF4B72),
      );
      return false;
    }
    _isPurchasing = true;
    final ShopCategory purchaseCat = _activeCategory;
    try {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _panelDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.45)),
          ),
          title: const Text(
            '解鎖舖面裝修單品',
            style: TextStyle(color: Colors.white, fontSize: 15.5),
          ),
          content: Text(
            '確定使用 $price 時尚積分購買「$itemName」？\n（購買後餘額：${_shared.fashionPoints - price} 分）',
            style: const TextStyle(
                color: Colors.white70, fontSize: 13, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF133345),
                side: const BorderSide(color: _neonYellow),
              ),
              child: const Text('確認購買', style: TextStyle(color: _neonYellow)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted || _activeCategory != purchaseCat) {
        return false;
      }
      if (_currentLayout.ownedItemIds.contains(itemId)) {
        return true;
      }
      if (_shared.fashionPoints < price) {
        _shared.showTechBanner(
          '時尚積分不足（需 $price 分，餘 ${_shared.fashionPoints} 分）',
          accentColor: const Color(0xFFFF4B72),
        );
        return false;
      }
      final int nextPoints = (_shared.fashionPoints - price).clamp(0, 99999999);
      final Set<String> nextOwned = {..._currentLayout.ownedItemIds, itemId};
      _updateLayout(_currentLayout.copyWith(ownedItemIds: nextOwned));
      unawaited(
        _shared.saveCurrentAvatarToSupabase(
          config: _shared.currentAvatarConfig,
          remainingPoints: nextPoints,
          ownedSkus: Set<String>.from(_shared.ownedAvatarSkus),
        ),
      );
      _shared.showTechBanner('已解鎖「$itemName」✨', accentColor: _neonYellow);
      return true;
    } finally {
      _isPurchasing = false;
    }
  }

  Future<void> _onTapCatalogFurniture(ShopFurnitureItem item) async {
    final bool ok = await _purchaseIfNeeded(
      itemId: item.id,
      itemName: item.name,
      price: item.price,
    );
    if (!ok || !mounted) return;
    setState(() {
      _selectedInstanceId = null;
      _pendingPlaceItemId = item.id;
    });
    _shared.showTechBanner('請點擊 16×9 空格擺放「${item.name}」',
        accentColor: _neonCyan);
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.of(context).size;
    final bool isWideLandscape = screen.width > screen.height;
    final layout = _currentLayout;
    final tier = ShopCatalog.computeShopTier(layout);
    final int score = ShopCatalog.computeDecorScore(layout);
    final Color tierColor = tier == ShopTier.luxuryBoutique
        ? _neonYellow
        : (tier == ShopTier.cozyShop ? _neonCyan : Colors.white70);

    return Scaffold(
      backgroundColor: _bgBlack,
      body: SafeArea(
        child: Column(
          children: [
            // Compact Top Bar (works cleanly in BOTH portrait and landscape!)
            _buildTopBar(
              tier: tier,
              score: score,
              tierColor: tierColor,
              isWide: isWideLandscape,
            ),

            // 6-Shop Switcher + Glass Storefront Upgrade Strip
            _buildCategoryAndShellStrip(layout, isWideLandscape),

            // Main 16:9 Real-Asset Room Stage
            Expanded(
              child: Stack(
                children: [
                  Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isWideLandscape ? 8 : 6,
                        vertical: 4,
                      ),
                      child: ShopRoomView(
                        layout: layout,
                        displayFloorTiles: _effectiveFloorTiles,
                        displayWallStrips: _effectiveWallStrips,
                        avatarConfig: _shared.currentAvatarConfig,
                        mode: _mode,
                        selectedInstanceId: _selectedInstanceId,
                        pendingPlaceItemId: _pendingPlaceItemId,
                        joystickVector: _joystickVector,
                        overrideAction: _emoteAction,
                        onSelectFurniture: (id) {
                          setState(() {
                            _selectedInstanceId = id;
                            _pendingPlaceItemId = null;
                          });
                        },
                        onTapGridCellInEdit: _handleGridTapInFurnitureMode,
                        onPaintFloorTile: _paintFloorTileAt,
                        onPaintWallStrip: _paintWallStripAt,
                      ),
                    ),
                  ),
                  // Floating Virtual Joystick in Landscape Walk Mode so the 16:9 room stays HUGE!
                  if (isWideLandscape && _mode == ShopInteractMode.walk) ...[
                    Positioned(
                      left: 14,
                      bottom: 10,
                      child: _ShopVirtualJoystick(
                        compact: true,
                        onChanged: (vec) {
                          if (mounted) setState(() => _joystickVector = vec);
                        },
                      ),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 14,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _floatingEmoteChip('揮手', AvatarAction.wave),
                          const SizedBox(width: 6),
                          _floatingEmoteChip('開心跳', AvatarAction.jump),
                          const SizedBox(width: 6),
                          _floatingEmoteChip('叉腰', AvatarAction.hips),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Bottom Panel (compact in landscape, roomy in portrait)
            if (_mode == ShopInteractMode.walk && !isWideLandscape)
              _buildPortraitWalkControls()
            else if (_mode == ShopInteractMode.furniture)
              _buildFurnitureDrawer(isWideLandscape)
            else if (_mode == ShopInteractMode.floorTiles)
              _buildFloorTileBrushDrawer(isWideLandscape)
            else if (_mode == ShopInteractMode.wallStrips)
              _buildWallStripBrushDrawer(isWideLandscape),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required ShopTier tier,
    required int score,
    required Color tierColor,
    required bool isWide,
  }) {
    final String tierShort = tier == ShopTier.luxuryBoutique
        ? 'Lv.3 奢華'
        : (tier == ShopTier.cozyShop ? 'Lv.2 精品' : 'Lv.1 地攤');
    return Container(
      padding: EdgeInsets.fromLTRB(6, isWide ? 4 : 6, 10, 4),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: _neonCyan, size: 17),
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _modeTabPill(ShopInteractMode.walk, '逛店'),
                  const SizedBox(width: 5),
                  _modeTabPill(ShopInteractMode.furniture, '擺家具'),
                  const SizedBox(width: 5),
                  _modeTabPill(ShopInteractMode.floorTiles, '鋪地磚'),
                  const SizedBox(width: 5),
                  _modeTabPill(ShopInteractMode.wallStrips, '貼牆紙'),
                ],
              ),
            ),
          ),
          if (isWide) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: _cardDark,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: tierColor.withValues(alpha: 0.55)),
              ),
              child: Text(
                '$tierShort · $score',
                style: TextStyle(
                  color: tierColor,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _cardDark,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: _neonYellow.withValues(alpha: 0.55)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.auto_awesome, color: _neonYellow, size: 11),
                const SizedBox(width: 3),
                Text(
                  '${_shared.fashionPoints}',
                  style: const TextStyle(
                    color: _neonYellow,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () => unawaited(_toggleLandscapeOrientation()),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: _cardDark,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: _neonCyan.withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isLandscapeLocked
                        ? Icons.stay_current_portrait_rounded
                        : Icons.stay_current_landscape_rounded,
                    color: _neonCyan,
                    size: 14,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    _isLandscapeLocked ? '直屏' : '橫屏',
                    style: const TextStyle(color: _neonCyan, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeTabPill(ShopInteractMode targetMode, String label) {
    final bool active = _mode == targetMode;
    return GestureDetector(
      onTap: () => _switchMode(targetMode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? _neonCyan.withValues(alpha: 0.18) : _cardDark,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: active ? _neonCyan : Colors.white12,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? _neonCyan : Colors.white70,
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryAndShellStrip(ShopLayoutConfig layout, bool isWide) {
    final bool hasGlass = layout.hasGlassStorefront;
    final bool ownsGlass =
        layout.ownedItemIds.contains('shell_glass_storefront') || hasGlass;
    return SizedBox(
      height: isWide ? 32 : 36,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        scrollDirection: Axis.horizontal,
        children: [
          for (final meta in ShopCatalog.categories) ...[
            GestureDetector(
              onTap: () => _switchCategory(meta.category),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: meta.category == _activeCategory
                      ? meta.accentColor.withValues(alpha: 0.16)
                      : _cardDark,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: meta.category == _activeCategory
                        ? meta.accentColor
                        : Colors.white12,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(meta.icon,
                        color: meta.category == _activeCategory
                            ? meta.accentColor
                            : Colors.white54,
                        size: 13),
                    const SizedBox(width: 4),
                    Text(
                      meta.label,
                      style: TextStyle(
                        color: meta.category == _activeCategory
                            ? Colors.white
                            : Colors.white60,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          GestureDetector(
            onTap: () => unawaited(_upgradeOrToggleGlassStorefront()),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: hasGlass
                    ? _neonYellow.withValues(alpha: 0.14)
                    : const Color(0xFF152938),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: hasGlass ? _neonYellow : _neonCyan,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    hasGlass
                        ? Icons.storefront_rounded
                        : Icons.upgrade_rounded,
                    color: hasGlass ? _neonYellow : _neonCyan,
                    size: 13,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    ownsGlass
                        ? (hasGlass ? '玻璃門店(點切地攤)' : '切回玻璃門店')
                        : '升級玻璃門店(${ShopCatalog.glassStorefrontUpgradeCost}分)',
                    style: TextStyle(
                      color: hasGlass ? _neonYellow : _neonCyan,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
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

  Widget _floatingEmoteChip(String label, AvatarAction action) {
    final bool active = _emoteAction == action;
    return GestureDetector(
      onTap: () => _triggerEmote(action),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: (active ? _neonCyan : Colors.black).withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: active ? _neonCyan : Colors.white30),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.black : Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildPortraitWalkControls() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: _panelDark,
        border: Border(top: BorderSide(color: _neonCyan.withValues(alpha: 0.2))),
      ),
      child: Row(
        children: [
          _ShopVirtualJoystick(
            onChanged: (vec) {
              if (mounted) setState(() => _joystickVector = vec);
            },
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '點 16×9 地板或拉搖桿走動（左門出入）',
                  style: TextStyle(color: Colors.white60, fontSize: 11),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _emotePill('揮手', AvatarAction.wave),
                    const SizedBox(width: 6),
                    _emotePill('開心跳', AvatarAction.jump),
                    const SizedBox(width: 6),
                    _emotePill('叉腰', AvatarAction.hips),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _switchMode(ShopInteractMode.floorTiles),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                              color: _neonYellow.withValues(alpha: 0.7)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('拼 16×9 地磚',
                            style:
                                TextStyle(color: _neonYellow, fontSize: 11.5)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _switchMode(ShopInteractMode.furniture),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                              color: _neonCyan.withValues(alpha: 0.7)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('擺放家具',
                            style: TextStyle(color: _neonCyan, fontSize: 11.5)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emotePill(String label, AvatarAction action) {
    final bool active = _emoteAction == action;
    return Expanded(
      child: GestureDetector(
        onTap: () => _triggerEmote(action),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? _neonCyan.withValues(alpha: 0.2) : _cardDark,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: active ? _neonCyan : Colors.white12),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? _neonCyan : Colors.white70,
              fontSize: 11.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFurnitureDrawer(bool isWide) {
    final List<ShopFurnitureItem> items = _furnitureSubTab == 0
        ? ShopCatalog.exclusiveItemsFor(_activeCategory)
        : ShopCatalog.sharedItems();

    return Container(
      height: isWide ? 118 : 182,
      decoration: BoxDecoration(
        color: _panelDark,
        border: Border(top: BorderSide(color: _neonCyan.withValues(alpha: 0.28))),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
            child: Row(
              children: [
                _subTabChip('招牌設備', _furnitureSubTab == 0,
                    () => setState(() => _furnitureSubTab = 0)),
                const SizedBox(width: 6),
                _subTabChip('通用家具', _furnitureSubTab == 1,
                    () => setState(() => _furnitureSubTab = 1)),
                const Spacer(),
                if (_selectedInstanceId != null) ...[
                  GestureDetector(
                    onTap: _flipSelectedFurniture,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      child: Text('翻轉',
                          style: TextStyle(color: _neonCyan, fontSize: 11.5)),
                    ),
                  ),
                  GestureDetector(
                    onTap: _removeSelectedFurniture,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      child: Text('收回',
                          style: TextStyle(
                              color: Color(0xFFFF6B81), fontSize: 11.5)),
                    ),
                  ),
                ] else
                  Text(
                    _pendingPlaceItemId != null ? '點空格放置' : '點家具移動/收回',
                    style:
                        const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final item = items[i];
                final bool owned = item.isFree ||
                    _currentLayout.ownedItemIds.contains(item.id);
                final bool pending = _pendingPlaceItemId == item.id;
                return GestureDetector(
                  onTap: () => unawaited(_onTapCatalogFurniture(item)),
                  child: Container(
                    width: isWide ? 96 : 106,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: pending
                            ? _neonYellow
                            : (owned
                                ? _neonCyan.withValues(alpha: 0.4)
                                : Colors.white12),
                        width: pending ? 1.5 : 1.0,
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: ShopFurnitureSprite(
                            styleKey: item.styleKey,
                            assetPath: item.assetPath,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10.5),
                        ),
                        Text(
                          owned ? '點擺放' : '${item.price} 分',
                          style: TextStyle(
                            color: owned ? _neonCyan : _neonYellow,
                            fontSize: 9.5,
                          ),
                        ),
                      ],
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

  Widget _subTabChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? _neonCyan.withValues(alpha: 0.16) : _cardDark,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? _neonCyan : Colors.white12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? _neonCyan : Colors.white60,
            fontSize: 11,
          ),
        ),
      ),
    );
  }

  Widget _buildFloorTileBrushDrawer(bool isWide) {
    final int cost = _computeDraftTileCost();
    final int changed = _computeDraftTileChangedCount();

    return Container(
      height: isWide ? 128 : 148,
      decoration: BoxDecoration(
        color: _panelDark,
        border: Border(
            top: BorderSide(color: _neonYellow.withValues(alpha: 0.35))),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    changed > 0
                        ? '已選 $changed 格地磚 · 需 $cost 積分（可點擊或拖曳刷鋪）'
                        : '點擊或拖曳 16×9 地板，逐塊自由拼色組合！',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
                if (changed > 0) ...[
                  GestureDetector(
                    onTap: () => setState(() {
                      _draftFloorTiles = Map<String, String>.from(
                          _currentLayout.customFloorTiles);
                    }),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      child: Text('還原',
                          style:
                              TextStyle(color: Colors.white54, fontSize: 11.5)),
                    ),
                  ),
                  GestureDetector(
                    onTap: _commitTileDraft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _neonYellow.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _neonYellow),
                      ),
                      child: Text(
                        cost > 0 ? '確認鋪設(-$cost)' : '確認還原',
                        style: const TextStyle(
                          color: _neonYellow,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              scrollDirection: Axis.horizontal,
              itemCount: ShopCatalog.floorTileBrushes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final b = ShopCatalog.floorTileBrushes[i];
                final bool selected = _activeTileBrushId == b.id;
                return GestureDetector(
                  onTap: () => setState(() => _activeTileBrushId = b.id),
                  child: Container(
                    width: 82,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected ? _neonYellow : Colors.white12,
                        width: selected ? 1.6 : 1.0,
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: b.color,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: b.accentColor ?? Colors.white24,
                                width: 1.2,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          b.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10, height: 1.15),
                        ),
                        Text(
                          b.pricePerTile == 0 ? '免費' : '${b.pricePerTile}分/格',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: b.pricePerTile == 0
                                ? _neonCyan
                                : _neonYellow,
                            fontSize: 9.5,
                            height: 1.15,
                          ),
                        ),
                      ],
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

  Widget _buildWallStripBrushDrawer(bool isWide) {
    final int cost = _computeDraftWallCost();
    final int changed = _computeDraftWallChangedCount();

    return Container(
      height: isWide ? 128 : 148,
      decoration: BoxDecoration(
        color: _panelDark,
        border: Border(
            top: BorderSide(color: _neonCyan.withValues(alpha: 0.35))),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    changed > 0
                        ? '已選 $changed 條垂直牆紙 · 需 $cost 積分'
                        : '點擊或拖曳後牆 16 條垂直區塊，自由拼出專屬撞色牆！',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
                if (changed > 0) ...[
                  GestureDetector(
                    onTap: () => setState(() {
                      _draftWallStrips = Map<int, String>.from(
                          _currentLayout.customWallStrips);
                    }),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      child: Text('還原',
                          style:
                              TextStyle(color: Colors.white54, fontSize: 11.5)),
                    ),
                  ),
                  GestureDetector(
                    onTap: _commitWallDraft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _neonCyan.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _neonCyan),
                      ),
                      child: Text(
                        cost > 0 ? '確認貼牆(-$cost)' : '確認還原',
                        style: const TextStyle(
                          color: _neonCyan,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              scrollDirection: Axis.horizontal,
              itemCount: ShopCatalog.wallStripBrushes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final b = ShopCatalog.wallStripBrushes[i];
                final bool selected = _activeWallBrushId == b.id;
                return GestureDetector(
                  onTap: () => setState(() => _activeWallBrushId = b.id),
                  child: Container(
                    width: 82,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected ? _neonCyan : Colors.white12,
                        width: selected ? 1.6 : 1.0,
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [b.upperColor, b.lowerColor],
                                stops: const [0.65, 0.65],
                              ),
                              border: Border.all(color: b.trimColor, width: 1.2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          b.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10, height: 1.15),
                        ),
                        Text(
                          b.pricePerStrip == 0
                              ? '免費'
                              : '${b.pricePerStrip}分/條',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: b.pricePerStrip == 0
                                ? _neonCyan
                                : _neonYellow,
                            fontSize: 9.5,
                            height: 1.15,
                          ),
                        ),
                      ],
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
}

class _ShopVirtualJoystick extends StatefulWidget {
  final ValueChanged<Offset> onChanged;
  final bool compact;

  const _ShopVirtualJoystick({
    required this.onChanged,
    this.compact = false,
  });

  @override
  State<_ShopVirtualJoystick> createState() => _ShopVirtualJoystickState();
}

class _ShopVirtualJoystickState extends State<_ShopVirtualJoystick> {
  Offset _knobOffset = Offset.zero;

  double get _size => widget.compact ? 74 : 84;
  double get _maxRadius => widget.compact ? 22 : 25;

  void _updateFromLocal(Offset localPos) {
    final center = Offset(_size / 2, _size / 2);
    Offset delta = localPos - center;
    if (delta.distance > _maxRadius) {
      delta = Offset.fromDirection(delta.direction, _maxRadius);
    }
    setState(() => _knobOffset = delta);
    widget.onChanged(Offset(delta.dx / _maxRadius, delta.dy / _maxRadius));
  }

  void _reset() {
    setState(() => _knobOffset = Offset.zero);
    widget.onChanged(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: (d) => _updateFromLocal(d.localPosition),
      onPanUpdate: (d) => _updateFromLocal(d.localPosition),
      onPanEnd: (_) => _reset(),
      onPanCancel: _reset,
      child: Container(
        width: _size,
        height: _size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF0C1220).withValues(alpha: 0.78),
          border: Border.all(
            color: const Color(0xFF00E5FF).withValues(alpha: 0.5),
            width: 1.4,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Positioned(
                top: 3,
                child: Icon(Icons.keyboard_arrow_up,
                    color: Colors.white24, size: 13)),
            const Positioned(
                bottom: 3,
                child: Icon(Icons.keyboard_arrow_down,
                    color: Colors.white24, size: 13)),
            const Positioned(
                left: 3,
                child: Icon(Icons.keyboard_arrow_left,
                    color: Colors.white24, size: 13)),
            const Positioned(
                right: 3,
                child: Icon(Icons.keyboard_arrow_right,
                    color: Colors.white24, size: 13)),
            Transform.translate(
              offset: _knobOffset,
              child: Container(
                width: widget.compact ? 26 : 30,
                height: widget.compact ? 26 : 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.28),
                  border:
                      Border.all(color: const Color(0xFF00E5FF), width: 1.6),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
