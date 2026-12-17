import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../chahua_avatar/chahua_avatar.dart';
import '../models/shop_catalog.dart';
import '../models/shop_models.dart';
import 'shop_furniture_painter.dart';

enum ShopInteractMode { walk, furniture, floorTiles, wallStrips }

/// Unified 16x9 Real-Asset 2.5D Boutique Room Stage.
/// - Displays the real 16:9 empty room photograph (`room_stall_empty.jpg` or `room_luxe_empty.jpg`)
///   with pixel-measured trapezoid perspective mapping (`16 x 9` = 144 individual tiles).
/// - Supports per-tile custom floor painting (tap or drag), 16 vertical back-wall wallpaper strips
///   (with window cutout preservation), transparent PNG furniture sprites, Y-sorted 2.5D avatar
///   walking (tap + joystick), and 3 autonomous chibi customers entering from the left glass door.
class ShopRoomView extends StatefulWidget {
  final ShopLayoutConfig layout;
  final Map<String, String> displayFloorTiles;
  final Map<int, String> displayWallStrips;
  final AvatarConfig avatarConfig;
  final ShopInteractMode mode;
  final String? selectedInstanceId;
  final String? pendingPlaceItemId;
  final Offset joystickVector; // -1..1 in x & y
  final AvatarAction? overrideAction;
  final ValueChanged<String?>? onSelectFurniture;
  final void Function(int gridX, int gridY)? onTapGridCellInEdit;
  final void Function(int gridX, int gridY)? onPaintFloorTile;
  final ValueChanged<int>? onPaintWallStrip;

  const ShopRoomView({
    super.key,
    required this.layout,
    required this.displayFloorTiles,
    required this.displayWallStrips,
    required this.avatarConfig,
    this.mode = ShopInteractMode.walk,
    this.selectedInstanceId,
    this.pendingPlaceItemId,
    this.joystickVector = Offset.zero,
    this.overrideAction,
    this.onSelectFurniture,
    this.onTapGridCellInEdit,
    this.onPaintFloorTile,
    this.onPaintWallStrip,
  });

  @override
  State<ShopRoomView> createState() => _ShopRoomViewState();
}

class _Room16x9Geometry {
  final Size size;
  final bool hasGlassStorefront;
  late final double wallTopY;
  late final double wallCeilLeftX;
  late final double wallCeilRightX;
  late final double floorTopY;
  late final double floorBotY;
  late final double topLeftX;
  late final double topRightX;
  late final double botLeftX;
  late final double botRightX;

  _Room16x9Geometry(this.size, {required this.hasGlassStorefront}) {
    final w = size.width;
    final h = size.height;
    wallTopY = 0.0;
    wallCeilLeftX = w * 0.1490;
    wallCeilRightX = w * 0.8380;
    // Pixel-exact coordinates measured from the user's 1024x576 room images!
    if (hasGlassStorefront) {
      floorTopY = h * 0.2639;
      floorBotY = h * 0.7500;
      topLeftX = w * 0.1992;
      topRightX = w * 0.8066;
      botLeftX = w * 0.1289;
      botRightX = w * 0.8994;
    } else {
      floorTopY = h * 0.2587;
      floorBotY = h * 0.7500;
      topLeftX = w * 0.1982;
      topRightX = w * 0.8145;
      botLeftX = w * 0.1240;
      botRightX = w * 0.9033;
    }
  }

  Offset gridToScreen(double gx, double gy) {
    final double v = (gy / ShopCatalog.gridRows).clamp(0.0, 1.0);
    final double u = (gx / ShopCatalog.gridCols).clamp(0.0, 1.0);
    final double y = lerpDouble(floorTopY, floorBotY, v)!;
    final double lx = lerpDouble(topLeftX, botLeftX, v)!;
    final double rx = lerpDouble(topRightX, botRightX, v)!;
    return Offset(lerpDouble(lx, rx, u)!, y);
  }

  Offset? screenToGrid(Offset pt) {
    if (size.isEmpty) return null;
    final double spanY = floorBotY - floorTopY;
    if (spanY <= 0 || pt.dy < floorTopY || pt.dy > floorBotY) return null;
    final double v = (pt.dy - floorTopY) / spanY;
    final double lx = lerpDouble(topLeftX, botLeftX, v)!;
    final double rx = lerpDouble(topRightX, botRightX, v)!;
    final double spanX = rx - lx;
    if (spanX <= 0 || pt.dx < lx || pt.dx > rx) return null;
    final double u = (pt.dx - lx) / spanX;
    return Offset(u * ShopCatalog.gridCols, v * ShopCatalog.gridRows);
  }

  /// Returns a screen point on the perspective back wall where u in [0..1] (16 cols) and v in [0..1] (ceiling..floor).
  Offset wallToScreen(double u, double v) {
    final double y = lerpDouble(wallTopY, floorTopY, v)!;
    final double lx = lerpDouble(wallCeilLeftX, topLeftX, v)!;
    final double rx = lerpDouble(wallCeilRightX, topRightX, v)!;
    return Offset(lerpDouble(lx, rx, u)!, y);
  }

  /// Maps a tap/drag point on the back wall to one of the 16 vertical wallpaper columns (0..15).
  int? screenToWallStrip(Offset pt) {
    if (size.isEmpty || !hasGlassStorefront) return null;
    final double spanY = floorTopY - wallTopY;
    if (spanY <= 0 || pt.dy < wallTopY || pt.dy > floorTopY) return null;
    final double v = (pt.dy - wallTopY) / spanY;
    final double lx = lerpDouble(wallCeilLeftX, topLeftX, v)!;
    final double rx = lerpDouble(wallCeilRightX, topRightX, v)!;
    final double wallSpan = rx - lx;
    if (wallSpan <= 0 || pt.dx < lx || pt.dx > rx) return null;
    final double u = (pt.dx - lx) / wallSpan;
    return (u * ShopCatalog.gridCols).floor().clamp(0, ShopCatalog.gridCols - 1);
  }

  double cellWidthAtRow(double gy) {
    final double v = (gy / ShopCatalog.gridRows).clamp(0.0, 1.0);
    final double lx = lerpDouble(topLeftX, botLeftX, v)!;
    final double rx = lerpDouble(topRightX, botRightX, v)!;
    return (rx - lx) / ShopCatalog.gridCols;
  }

  double get avgCellHeight => (floorBotY - floorTopY) / ShopCatalog.gridRows;
}

class _ShopNpcVisitor {
  double x;
  double y;
  double targetX;
  double targetY;
  double pauseTimer;
  double walkPhase;
  bool facingLeft;
  final Color hairColor;
  final Color shirtColor;
  final Color pantsColor;
  final String bubbleEmoji;
  double bubbleTimer;

  _ShopNpcVisitor({
    required this.x,
    required this.y,
    required this.targetX,
    required this.targetY,
    required this.pauseTimer,
    required this.hairColor,
    required this.shirtColor,
    required this.pantsColor,
    required this.bubbleEmoji,
  })  : walkPhase = 0.0,
        facingLeft = false,
        bubbleTimer = 0.0;
}

class _ShopRoomViewState extends State<ShopRoomView>
    with SingleTickerProviderStateMixin {
  static const int _cols = ShopCatalog.gridCols; // 16
  static const int _rows = ShopCatalog.gridRows; // 9
  static const double _moveSpeedCellsPerSec = 5.4;

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  final math.Random _rng = math.Random(42);

  // User avatar continuous logical position in 16x9 grid space (starts near left door entrance!)
  double _avatarX = 3.2;
  double _avatarY = 5.8;
  double? _targetX;
  double? _targetY;
  bool _facingLeft = false;
  bool _isWalking = false;

  // Deduplicates drag-painting so dragging across one tile doesn't spam callbacks
  String? _lastPaintedCellKey;
  int? _lastPaintedStripCol;

  late final List<_ShopNpcVisitor> _npcs;

  bool get _isWalkMode => widget.mode == ShopInteractMode.walk;

  @override
  void initState() {
    super.initState();
    _npcs = [
      _ShopNpcVisitor(
        x: 1.5,
        y: 5.2,
        targetX: 5.5,
        targetY: 4.5,
        pauseTimer: 0.6,
        hairColor: const Color(0xFFE07A5F),
        shirtColor: const Color(0xFFFFD166),
        pantsColor: const Color(0xFF457B9D),
        bubbleEmoji: '💖',
      ),
      _ShopNpcVisitor(
        x: 12.2,
        y: 6.4,
        targetX: 9.8,
        targetY: 4.2,
        pauseTimer: 1.4,
        hairColor: const Color(0xFF3D2B1F),
        shirtColor: const Color(0xFF9ED5C5),
        pantsColor: const Color(0xFF2B2D42),
        bubbleEmoji: '✨',
      ),
      _ShopNpcVisitor(
        x: 4.2,
        y: 7.4,
        targetX: 11.6,
        targetY: 6.8,
        pauseTimer: 2.2,
        hairColor: const Color(0xFFF4A261),
        shirtColor: const Color(0xFFFFB5C2),
        pantsColor: const Color(0xFF5E6472),
        bubbleEmoji: '🛍️',
      ),
    ];
    _ensureAvatarUnstuck();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didUpdateWidget(covariant ShopRoomView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layout.category != widget.layout.category) {
      _targetX = null;
      _targetY = null;
      _isWalking = false;
      _avatarX = 3.2;
      _avatarY = 5.8;
      _ensureAvatarUnstuck();
    } else if (oldWidget.layout.placedItems != widget.layout.placedItems ||
        (oldWidget.mode != ShopInteractMode.walk && _isWalkMode)) {
      _ensureAvatarUnstuck();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _ensureAvatarUnstuck() {
    if (!_hitsSolidFurniture(_avatarX, _avatarY)) return;
    double bestX = 3.2;
    double bestY = 6.5;
    double bestDist = double.infinity;
    for (int r = _rows - 1; r >= 0; r--) {
      for (int c = 0; c < _cols; c++) {
        final double cx = c + 0.5;
        final double cy = r + 0.5;
        if (_hitsSolidFurniture(cx, cy)) continue;
        final double d =
            (cx - _avatarX) * (cx - _avatarX) + (cy - _avatarY) * (cy - _avatarY);
        if (d < bestDist) {
          bestDist = d;
          bestX = cx;
          bestY = cy;
        }
      }
    }
    _avatarX = bestX;
    _avatarY = bestY;
    _targetX = null;
    _targetY = null;
  }

  void _onTick(Duration elapsed) {
    final double dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastTick = elapsed;

    if (!_isWalkMode) {
      if (_isWalking) {
        setState(() {
          _isWalking = false;
          _targetX = null;
          _targetY = null;
        });
      }
      return;
    }

    bool needsRepaint = false;

    // 1. User 2.5D avatar movement
    double vx = 0.0;
    double vy = 0.0;
    final Offset joy = widget.joystickVector;
    if (joy.distance > 0.12) {
      _targetX = null;
      _targetY = null;
      final double mag = joy.distance.clamp(0.0, 1.0);
      vx = (joy.dx / joy.distance) * mag * _moveSpeedCellsPerSec;
      vy = (joy.dy / joy.distance) * mag * _moveSpeedCellsPerSec;
    } else if (_targetX != null && _targetY != null) {
      final double dx = _targetX! - _avatarX;
      final double dy = _targetY! - _avatarY;
      final double dist = math.sqrt(dx * dx + dy * dy);
      if (dist < 0.12) {
        _targetX = null;
        _targetY = null;
        needsRepaint = true;
      } else {
        vx = (dx / dist) * _moveSpeedCellsPerSec;
        vy = (dy / dist) * _moveSpeedCellsPerSec;
      }
    }

    final bool wantsMove = vx.abs() > 0.02 || vy.abs() > 0.02;
    if (wantsMove) {
      final double nextX = (_avatarX + vx * dt).clamp(0.65, _cols - 0.65);
      final double nextY = (_avatarY + vy * dt).clamp(0.85, _rows - 0.45);
      final bool currentlyStuck = _hitsSolidFurniture(_avatarX, _avatarY);
      double resolvedX = _avatarX;
      double resolvedY = _avatarY;
      if (currentlyStuck || !_hitsSolidFurniture(nextX, _avatarY)) {
        resolvedX = nextX;
      }
      if (currentlyStuck || !_hitsSolidFurniture(resolvedX, nextY)) {
        resolvedY = nextY;
      }
      final bool moved = (resolvedX - _avatarX).abs() > 0.0001 ||
          (resolvedY - _avatarY).abs() > 0.0001;
      if (_targetX != null && !moved) {
        _targetX = null;
        _targetY = null;
      }
      final bool nextFacingLeft = vx.abs() > 0.15 ? vx < 0 : _facingLeft;
      _avatarX = resolvedX;
      _avatarY = resolvedY;
      _facingLeft = nextFacingLeft;
      _isWalking = moved;
      needsRepaint = true;
    } else if (_isWalking) {
      _isWalking = false;
      needsRepaint = true;
    }

    // 2. Autonomous chibi customer visitors (favoring left door & furniture browsing)
    for (final npc in _npcs) {
      if (npc.bubbleTimer > 0) {
        npc.bubbleTimer = math.max(0.0, npc.bubbleTimer - dt);
        if (npc.bubbleTimer == 0.0) {
          needsRepaint = true;
        }
      }
      if (npc.pauseTimer > 0) {
        npc.pauseTimer -= dt;
        if (npc.pauseTimer <= 0) {
          _pickNextNpcTarget(npc);
        }
        continue;
      }
      final double dx = npc.targetX - npc.x;
      final double dy = npc.targetY - npc.y;
      final double dist = math.sqrt(dx * dx + dy * dy);
      if (dist < 0.14) {
        npc.pauseTimer = 2.0 + _rng.nextDouble() * 2.5;
        npc.bubbleTimer = 1.8;
        needsRepaint = true;
      } else {
        const double npcSpeed = 2.1;
        final double stepX = (dx / dist) * npcSpeed * dt;
        final double stepY = (dy / dist) * npcSpeed * dt;
        final double prevX = npc.x;
        final double prevY = npc.y;
        final double nx = (npc.x + stepX).clamp(0.8, _cols - 0.8);
        final double ny = (npc.y + stepY).clamp(1.2, _rows - 0.5);
        final bool stuck = _hitsSolidFurniture(npc.x, npc.y);
        if (stuck || !_hitsSolidFurniture(nx, npc.y)) {
          npc.x = nx;
        }
        if (stuck || !_hitsSolidFurniture(npc.x, ny)) {
          npc.y = ny;
        }
        final bool movedNpc = (npc.x - prevX).abs() > 0.0001 ||
            (npc.y - prevY).abs() > 0.0001;
        if (!movedNpc) {
          npc.pauseTimer = 1.1;
          _pickNextNpcTarget(npc);
        } else {
          if (stepX.abs() > 0.002) npc.facingLeft = stepX < 0;
          npc.walkPhase = (npc.walkPhase + dt * 7.5) % (math.pi * 2);
          needsRepaint = true;
        }
      }
    }

    if (needsRepaint && mounted) {
      setState(() {});
    }
  }

  void _pickNextNpcTarget(_ShopNpcVisitor npc) {
    // 20% stroll toward left glass door entrance, 50% browse placed furniture, 30% open stroll
    final double roll = _rng.nextDouble();
    if (roll < 0.20) {
      const double doorX = 1.2;
      const double doorY = 5.4;
      if (!_hitsSolidFurniture(doorX, doorY)) {
        npc.targetX = doorX;
        npc.targetY = doorY;
        return;
      }
    } else if (roll < 0.70 && widget.layout.placedItems.isNotEmpty) {
      final pick = widget.layout.placedItems[
          _rng.nextInt(widget.layout.placedItems.length)];
      final meta = ShopCatalog.furnitureById(pick.itemId);
      if (meta != null) {
        final double candidateX =
            (pick.gridX + meta.widthCells * 0.5).clamp(1.0, _cols - 1.0);
        final double candidateY =
            (pick.gridY + meta.depthCells + 0.65).clamp(1.5, _rows - 0.6);
        if (!_hitsSolidFurniture(candidateX, candidateY)) {
          npc.targetX = candidateX;
          npc.targetY = candidateY;
          return;
        }
      }
    }
    for (int tries = 0; tries < 6; tries++) {
      final double cx = 1.2 + _rng.nextDouble() * (_cols - 2.4);
      final double cy = 2.0 + _rng.nextDouble() * (_rows - 2.8);
      if (!_hitsSolidFurniture(cx, cy)) {
        npc.targetX = cx;
        npc.targetY = cy;
        return;
      }
    }
  }

  bool _hitsSolidFurniture(double x, double y) {
    for (final p in widget.layout.placedItems) {
      final meta = ShopCatalog.furnitureById(p.itemId);
      if (meta == null || meta.isWalkable) continue;
      final double left = p.gridX.toDouble() + 0.22;
      final double right = (p.gridX + meta.widthCells).toDouble() - 0.22;
      final double top = p.gridY.toDouble() + 0.30;
      final double bottom = (p.gridY + meta.depthCells).toDouble() - 0.20;
      if (x >= left && x <= right && y >= top && y <= bottom) {
        return true;
      }
    }
    return false;
  }

  void _handlePaintAt(Offset localPos, _Room16x9Geometry geo) {
    if (widget.mode == ShopInteractMode.floorTiles) {
      final Offset? gridPt = geo.screenToGrid(localPos);
      if (gridPt == null) return;
      final int cx = gridPt.dx.floor().clamp(0, _cols - 1);
      final int cy = gridPt.dy.floor().clamp(0, _rows - 1);
      final String key = '$cx,$cy';
      if (_lastPaintedCellKey == key) return;
      _lastPaintedCellKey = key;
      widget.onPaintFloorTile?.call(cx, cy);
    } else if (widget.mode == ShopInteractMode.wallStrips) {
      final int? col = geo.screenToWallStrip(localPos);
      if (col == null || _lastPaintedStripCol == col) return;
      _lastPaintedStripCol = col;
      widget.onPaintWallStrip?.call(col);
    }
  }

  void _handleStageTapDown(TapDownDetails details, _Room16x9Geometry geo) {
    if (widget.mode == ShopInteractMode.floorTiles ||
        widget.mode == ShopInteractMode.wallStrips) {
      _lastPaintedCellKey = null;
      _lastPaintedStripCol = null;
      _handlePaintAt(details.localPosition, geo);
      return;
    }

    final Offset? gridPt = geo.screenToGrid(details.localPosition);
    if (gridPt == null) return;

    if (widget.mode == ShopInteractMode.furniture) {
      final int cellX = gridPt.dx.floor().clamp(0, _cols - 1);
      final int cellY = gridPt.dy.floor().clamp(0, _rows - 1);
      final String? hitId = _findFurnitureAtCell(cellX, cellY);
      if (hitId != null && widget.pendingPlaceItemId == null) {
        if (widget.selectedInstanceId != null &&
            hitId != widget.selectedInstanceId &&
            _areOppositeLayers(widget.selectedInstanceId!, hitId)) {
          widget.onTapGridCellInEdit?.call(cellX, cellY);
          return;
        }
        widget.onSelectFurniture?.call(
          hitId == widget.selectedInstanceId ? null : hitId,
        );
      } else {
        widget.onTapGridCellInEdit?.call(cellX, cellY);
      }
      return;
    }

    // Walk mode: tap-to-walk target!
    setState(() {
      _targetX = gridPt.dx.clamp(0.65, _cols - 0.65);
      _targetY = gridPt.dy.clamp(0.85, _rows - 0.45);
    });
  }

  bool _areOppositeLayers(String instanceA, String instanceB) {
    ShopFurnitureItem? metaA;
    ShopFurnitureItem? metaB;
    for (final p in widget.layout.placedItems) {
      if (p.instanceId == instanceA) {
        metaA = ShopCatalog.furnitureById(p.itemId);
      } else if (p.instanceId == instanceB) {
        metaB = ShopCatalog.furnitureById(p.itemId);
      }
    }
    return metaA != null && metaB != null && metaA.isWalkable != metaB.isWalkable;
  }

  String? _findFurnitureAtCell(int cellX, int cellY) {
    for (int pass = 0; pass < 2; pass++) {
      final bool wantWalkable = pass == 1;
      for (int i = widget.layout.placedItems.length - 1; i >= 0; i--) {
        final p = widget.layout.placedItems[i];
        final meta = ShopCatalog.furnitureById(p.itemId);
        if (meta == null || meta.isWalkable != wantWalkable) continue;
        if (cellX >= p.gridX &&
            cellX < p.gridX + meta.widthCells &&
            cellY >= p.gridY &&
            cellY < p.gridY + meta.depthCells) {
          return p.instanceId;
        }
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bool hasGlass = widget.layout.hasGlassStorefront;
    final String roomAsset =
        hasGlass ? ShopCatalog.roomLuxeAsset : ShopCatalog.roomStallAsset;
    final bool isPaintMode = widget.mode == ShopInteractMode.floorTiles ||
        widget.mode == ShopInteractMode.wallStrips;

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final Size size = constraints.biggest;
          final geo = _Room16x9Geometry(size, hasGlassStorefront: hasGlass);

          final List<Widget> rugLayer = [];
          final List<_DepthSortableItem> drawList = [];

          // 1. Placed furniture (walkable rugs flat underneath; solid items in Y-sort!)
          for (final placed in widget.layout.placedItems) {
            final meta = ShopCatalog.furnitureById(placed.itemId);
            if (meta == null) continue;
            final bool isSelected = widget.mode == ShopInteractMode.furniture &&
                widget.selectedInstanceId == placed.instanceId;

            if (meta.isWalkable) {
              final double centerGx = placed.gridX + meta.widthCells * 0.5;
              final double centerGy = placed.gridY + meta.depthCells * 0.5;
              final Offset centerPt = geo.gridToScreen(centerGx, centerGy);
              final double cw = geo.cellWidthAtRow(centerGy);
              final double rw = cw * meta.widthCells * 1.05;
              final double rh = geo.avgCellHeight * meta.depthCells * 1.04;
              rugLayer.add(
                Positioned(
                  left: centerPt.dx - rw * 0.5,
                  top: centerPt.dy - rh * 0.5,
                  width: rw,
                  height: rh,
                  child: IgnorePointer(
                    child: Container(
                      decoration: isSelected
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: const Color(0xFF00E5FF), width: 1.8),
                            )
                          : null,
                      child: ShopFurnitureSprite(
                        styleKey: meta.styleKey,
                        assetPath: meta.assetPath,
                        flipped: placed.flipped,
                      ),
                    ),
                  ),
                ),
              );
              continue;
            }

            final double baseGy = placed.gridY + meta.depthCells.toDouble();
            final double centerGx = placed.gridX + meta.widthCells * 0.5;
            final Offset footPt = geo.gridToScreen(centerGx, baseGy);
            final double cw = geo.cellWidthAtRow(baseGy);
            final double spriteW = meta.assetPath != null
                ? cw * meta.widthCells * 0.94
                : cw * meta.widthCells * 1.06;
            final double spriteH = meta.assetPath != null
                ? spriteW * 0.86
                : geo.avgCellHeight * (meta.depthCells + 1.48);

            drawList.add(
              _DepthSortableItem(
                sortY: baseGy - 0.15,
                widget: Positioned(
                  left: footPt.dx - spriteW * 0.5,
                  top: footPt.dy - spriteH * 0.94,
                  width: spriteW,
                  height: spriteH,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: isPaintMode ? 0.55 : 1.0,
                      child: Container(
                        decoration: isSelected
                            ? BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF00E5FF),
                                  width: 1.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        const Color(0xFF00E5FF).withAlpha(90),
                                    blurRadius: 12,
                                  ),
                                ],
                              )
                            : null,
                        child: ShopFurnitureSprite(
                          styleKey: meta.styleKey,
                          assetPath: meta.assetPath,
                          flipped: placed.flipped,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          // 2. Cute Autonomous Chibi Customers (visible cleanly in Walk Mode)
          if (_isWalkMode) {
            for (final npc in _npcs) {
              final Offset footPt = geo.gridToScreen(npc.x, npc.y);
              final double depthScale =
                  0.84 + (npc.y / _rows).clamp(0.0, 1.0) * 0.22;
              final double npcW = geo.avgCellHeight * 1.85 * depthScale;
              final double npcH = geo.avgCellHeight * 2.45 * depthScale;
              drawList.add(
                _DepthSortableItem(
                  sortY: npc.y,
                  widget: Positioned(
                    left: footPt.dx - npcW * 0.5,
                    top: footPt.dy - npcH * 0.90,
                    width: npcW,
                    height: npcH,
                    child: IgnorePointer(
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.bottomCenter,
                        children: [
                          Transform.flip(
                            flipX: npc.facingLeft,
                            child: CustomPaint(
                              size: Size(npcW, npcH),
                              painter: _CuteNpcChibiPainter(
                                hairColor: npc.hairColor,
                                shirtColor: npc.shirtColor,
                                pantsColor: npc.pantsColor,
                                walkPhase:
                                    npc.pauseTimer > 0 ? 0.0 : npc.walkPhase,
                              ),
                            ),
                          ),
                          if (npc.bubbleTimer > 0)
                            Positioned(
                              top: -12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: Colors.white.withAlpha(235),
                                  borderRadius: BorderRadius.circular(99),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withAlpha(35),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  npc.bubbleEmoji,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
          }

          // 3. User's Real 2.5D Dressed-Up Avatar
          if (!isPaintMode) {
            final Offset avatarFoot = geo.gridToScreen(_avatarX, _avatarY);
            final double depthFactor =
                0.86 + (_avatarY / _rows).clamp(0.0, 1.0) * 0.24;
            final double avatarH = geo.avgCellHeight * 4.25 * depthFactor;
            final double avatarW = avatarH * (9 / 16);
            final AvatarAction effectiveAction = widget.overrideAction ??
                (_isWalking ? AvatarAction.walk : AvatarAction.idle);

            drawList.add(
              _DepthSortableItem(
                sortY: _avatarY,
                widget: Positioned(
                  left: avatarFoot.dx - avatarW * 0.5,
                  top: avatarFoot.dy - avatarH * 0.87,
                  width: avatarW,
                  height: avatarH,
                  child: IgnorePointer(
                    child: Transform.flip(
                      flipX: _facingLeft,
                      child: Avatar25DView(
                        config: widget.avatarConfig,
                        action: effectiveAction,
                        showStageBackground: false,
                        enableTapReaction: false,
                        borderRadius: 0,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          drawList.sort((a, b) => a.sortY.compareTo(b.sortY));

          final Offset? targetPt =
              (_isWalkMode && _targetX != null && _targetY != null)
                  ? geo.gridToScreen(_targetX!, _targetY!)
                  : null;

          return ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _handleStageTapDown(d, geo),
              onPanStart: isPaintMode
                  ? (d) {
                      _lastPaintedCellKey = null;
                      _lastPaintedStripCol = null;
                      _handlePaintAt(d.localPosition, geo);
                    }
                  : null,
              onPanUpdate: isPaintMode
                  ? (d) => _handlePaintAt(d.localPosition, geo)
                  : null,
              onPanEnd: isPaintMode
                  ? (_) {
                      _lastPaintedCellKey = null;
                      _lastPaintedStripCol = null;
                    }
                  : null,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Real High-Res 16:9 Empty Boutique / Street-Stall Photo
                  Image.asset(
                    roomAsset,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                  ),

                  // 2. Per-Column Vertical Wallpaper Strips (0..15) + Per-Tile 16x9 Floor Tiles + Edit Grid
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _CustomTileAndWallOverlayPainter(
                        geo: geo,
                        floorTiles: widget.displayFloorTiles,
                        wallStrips: widget.displayWallStrips,
                        mode: widget.mode,
                      ),
                    ),
                  ),

                  // 3. Flat Walkable Floor Rugs
                  ...rugLayer,

                  // 4. Tap-to-walk glowing target ring
                  if (targetPt != null)
                    Positioned(
                      left: targetPt.dx - 11,
                      top: targetPt.dy - 6,
                      child: IgnorePointer(
                        child: Container(
                          width: 22,
                          height: 12,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: const Color(0xFF00E5FF),
                              width: 1.8,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // 5. Y-Sorted Furniture (real PNG + vector) + Chibi Customers + User 2.5D Avatar
                  for (final item in drawList) item.widget,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DepthSortableItem {
  final double sortY;
  final Widget widget;
  const _DepthSortableItem({required this.sortY, required this.widget});
}

/// Paints:
/// 1) 16 individual vertical wallpaper strips across the back wall (preserving the real left window!)
/// 2) 16x9 = 144 individual perspective floor tiles with bevels/marble/terrazzo/black-gold texture
/// 3) Clean edit-mode alignment grid for furniture, floor tiles, or vertical wall strips!
class _CustomTileAndWallOverlayPainter extends CustomPainter {
  final _Room16x9Geometry geo;
  final Map<String, String> floorTiles;
  final Map<int, String> wallStrips;
  final ShopInteractMode mode;

  const _CustomTileAndWallOverlayPainter({
    required this.geo,
    required this.floorTiles,
    required this.wallStrips,
    required this.mode,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // 1. Vertical Wallpaper Strips (16 perspective columns along back wall when glass storefront is active)
    if (geo.hasGlassStorefront && wallStrips.isNotEmpty) {
      const double wainscotV = 0.72;

      // Exact perspective back-wall trapezoid minus the real left sunlit window (zero bleed outside!)
      final Path wallPoly = Path()
        ..moveTo(geo.wallCeilLeftX, geo.wallTopY)
        ..lineTo(geo.wallCeilRightX, geo.wallTopY)
        ..lineTo(geo.topRightX, geo.floorTopY)
        ..lineTo(geo.topLeftX, geo.floorTopY)
        ..close();
      final Path windowPoly = Path()
        ..addRect(Rect.fromLTRB(
          size.width * 0.178,
          size.height * 0.032,
          size.width * 0.276,
          size.height * 0.188,
        ));
      final Path wallClip =
          Path.combine(PathOperation.difference, wallPoly, windowPoly);

      canvas.save();
      canvas.clipPath(wallClip);

      for (final entry in wallStrips.entries) {
        final int col = entry.key;
        if (col < 0 || col >= ShopCatalog.gridCols) continue;
        final brush = ShopCatalog.wallStripBrushById(entry.value);
        if (brush.isEraser) continue;

        final double u0 = col / ShopCatalog.gridCols;
        final double u1 = (col + 1) / ShopCatalog.gridCols;

        final pTL = geo.wallToScreen(u0, 0.0);
        final pTR = geo.wallToScreen(u1, 0.0);
        final pML = geo.wallToScreen(u0, wainscotV);
        final pMR = geo.wallToScreen(u1, wainscotV);
        final pBL = geo.wallToScreen(u0, 1.0);
        final pBR = geo.wallToScreen(u1, 1.0);

        final Path upperQuad = Path()
          ..moveTo(pTL.dx, pTL.dy)
          ..lineTo(pTR.dx, pTR.dy)
          ..lineTo(pMR.dx, pMR.dy)
          ..lineTo(pML.dx, pML.dy)
          ..close();
        final Path lowerQuad = Path()
          ..moveTo(pML.dx, pML.dy)
          ..lineTo(pMR.dx, pMR.dy)
          ..lineTo(pBR.dx, pBR.dy)
          ..lineTo(pBL.dx, pBL.dy)
          ..close();

        // Soft semi-opaque architectural tint so real sunlit shadows on the right wall still show!
        canvas.drawPath(upperQuad, Paint()..color = brush.upperColor.withAlpha(208));
        canvas.drawPath(lowerQuad, Paint()..color = brush.lowerColor.withAlpha(218));
        // Trim divider molding
        canvas.drawLine(
          pML,
          pMR,
          Paint()
            ..color = brush.trimColor.withAlpha(210)
            ..strokeWidth = 1.6,
        );
        // Pattern details per vertical strip
        if (brush.pattern == 'fluted' || brush.pattern == 'blackgold') {
          final Paint groove = Paint()
            ..color = brush.trimColor.withAlpha(115)
            ..strokeWidth = 0.9;
          final double uA = u0 + (u1 - u0) * 0.33;
          final double uB = u0 + (u1 - u0) * 0.67;
          canvas.drawLine(
              geo.wallToScreen(uA, 0.0), geo.wallToScreen(uA, 1.0), groove);
          canvas.drawLine(
              geo.wallToScreen(uB, 0.0), geo.wallToScreen(uB, 1.0), groove);
        } else if (brush.pattern == 'brick') {
          final Paint mortar = Paint()
            ..color = brush.trimColor.withAlpha(110)
            ..strokeWidth = 0.8;
          for (int r = 1; r < 6; r++) {
            final double v = r / 6.0;
            canvas.drawLine(
                geo.wallToScreen(u0, v), geo.wallToScreen(u1, v), mortar);
          }
        }
        // Subtle vertical panel seam
        canvas.drawLine(
          pTL,
          pBL,
          Paint()
            ..color = Colors.black.withAlpha(24)
            ..strokeWidth = 0.6,
        );
      }
      canvas.restore();
    }

    // 2. Individual 16x9 Perspective Floor Tiles
    if (floorTiles.isNotEmpty) {
      for (final entry in floorTiles.entries) {
        final parts = entry.key.split(',');
        if (parts.length != 2) continue;
        final int? c = int.tryParse(parts[0]);
        final int? r = int.tryParse(parts[1]);
        if (c == null ||
            r == null ||
            c < 0 ||
            c >= ShopCatalog.gridCols ||
            r < 0 ||
            r >= ShopCatalog.gridRows) {
          continue;
        }
        final brush = ShopCatalog.tileBrushById(entry.value);
        if (brush.isEraser) continue;

        final pTL = geo.gridToScreen(c.toDouble(), r.toDouble());
        final pTR = geo.gridToScreen(c + 1.0, r.toDouble());
        final pBR = geo.gridToScreen(c + 1.0, r + 1.0);
        final pBL = geo.gridToScreen(c.toDouble(), r + 1.0);
        final Path quad = Path()
          ..moveTo(pTL.dx, pTL.dy)
          ..lineTo(pTR.dx, pTR.dy)
          ..lineTo(pBR.dx, pBR.dy)
          ..lineTo(pBL.dx, pBL.dy)
          ..close();

        // Slight transparency lets the photo's real right-side window sunlight shadow shine naturally!
        canvas.drawPath(quad, Paint()..color = brush.color.withAlpha(224));

        if (brush.pattern == 'marble' && brush.accentColor != null) {
          canvas.drawLine(
            Offset(lerpDouble(pTL.dx, pBL.dx, 0.25)!,
                lerpDouble(pTL.dy, pBL.dy, 0.25)!),
            Offset(lerpDouble(pTR.dx, pBR.dx, 0.78)!,
                lerpDouble(pTR.dy, pBR.dy, 0.78)!),
            Paint()
              ..color = brush.accentColor!.withAlpha(115)
              ..strokeWidth = 0.9,
          );
        } else if (brush.pattern == 'terrazzo' && brush.accentColor != null) {
          final cx = (pTL.dx + pTR.dx + pBR.dx + pBL.dx) * 0.25;
          final cy = (pTL.dy + pTR.dy + pBR.dy + pBL.dy) * 0.25;
          canvas.drawCircle(
              Offset(cx - 3, cy - 2), 1.6, Paint()..color = brush.accentColor!);
          canvas.drawCircle(Offset(cx + 3, cy + 2), 1.4,
              Paint()..color = const Color(0xFF7CB28D));
        }

        // Crisp tile grout / gold border
        canvas.drawPath(
          quad,
          Paint()
            ..color = (brush.pattern == 'blackgold' && brush.accentColor != null)
                ? brush.accentColor!.withAlpha(140)
                : Colors.white.withAlpha(75)
            ..style = PaintingStyle.stroke
            ..strokeWidth = brush.pattern == 'blackgold' ? 0.9 : 0.65,
        );
      }
    }

    // 3. Edit-Mode Grids (Floor 16x9 grid or Back Wall 16 vertical strip guides)
    if (mode == ShopInteractMode.furniture ||
        mode == ShopInteractMode.floorTiles) {
      final Paint gridPaint = Paint()
        ..color = (mode == ShopInteractMode.floorTiles
                ? const Color(0xFFFFF01F)
                : const Color(0xFF00E5FF))
            .withAlpha(105)
        ..strokeWidth = 0.8;
      for (int c = 0; c <= ShopCatalog.gridCols; c++) {
        canvas.drawLine(
          geo.gridToScreen(c.toDouble(), 0),
          geo.gridToScreen(c.toDouble(), ShopCatalog.gridRows.toDouble()),
          gridPaint,
        );
      }
      for (int r = 0; r <= ShopCatalog.gridRows; r++) {
        canvas.drawLine(
          geo.gridToScreen(0, r.toDouble()),
          geo.gridToScreen(ShopCatalog.gridCols.toDouble(), r.toDouble()),
          gridPaint,
        );
      }
    } else if (mode == ShopInteractMode.wallStrips && geo.hasGlassStorefront) {
      final Paint wallGrid = Paint()
        ..color = const Color(0xFFFFF01F).withAlpha(155)
        ..strokeWidth = 1.0;
      for (int c = 0; c <= ShopCatalog.gridCols; c++) {
        final double u = c / ShopCatalog.gridCols;
        canvas.drawLine(
          geo.wallToScreen(u, 0.0),
          geo.wallToScreen(u, 1.0),
          wallGrid,
        );
      }
      final Path border = Path()
        ..moveTo(geo.wallCeilLeftX, geo.wallTopY)
        ..lineTo(geo.wallCeilRightX, geo.wallTopY)
        ..lineTo(geo.topRightX, geo.floorTopY)
        ..lineTo(geo.topLeftX, geo.floorTopY)
        ..close();
      canvas.drawPath(
        border,
        Paint()
          ..color = const Color(0xFF00E5FF).withAlpha(180)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CustomTileAndWallOverlayPainter oldDelegate) =>
      oldDelegate.floorTiles != floorTiles ||
      oldDelegate.wallStrips != wallStrips ||
      oldDelegate.mode != mode ||
      oldDelegate.geo.hasGlassStorefront != geo.hasGlassStorefront ||
      oldDelegate.geo.size != geo.size;
}

/// Adorable pastel clay-style chibi customer visitor painter.
class _CuteNpcChibiPainter extends CustomPainter {
  final Color hairColor;
  final Color shirtColor;
  final Color pantsColor;
  final double walkPhase;

  const _CuteNpcChibiPainter({
    required this.hairColor,
    required this.shirtColor,
    required this.pantsColor,
    required this.walkPhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final double bob = math.sin(walkPhase * 2).abs() * 2.0;
    final double legSwing = math.sin(walkPhase) * 2.4;

    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.92), width: w * 0.58, height: h * 0.14),
      Paint()..color = const Color(0xFF4A3525).withAlpha(65),
    );

    final legPaint = Paint()..color = pantsColor;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.34, h * 0.72 - legSwing, w * 0.13, h * 0.18),
        const Radius.circular(4),
      ),
      legPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.53, h * 0.72 + legSwing, w * 0.13, h * 0.18),
        const Radius.circular(4),
      ),
      legPaint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.26, h * 0.48 - bob, w * 0.48, h * 0.28),
        const Radius.circular(8),
      ),
      Paint()..color = shirtColor,
    );

    final Offset headC = Offset(w * 0.5, h * 0.31 - bob);
    final double headR = w * 0.30;
    canvas.drawCircle(headC, headR, Paint()..color = const Color(0xFFFFE0C8));
    canvas.drawArc(
      Rect.fromCircle(center: headC, radius: headR * 1.06),
      math.pi * 0.95,
      math.pi * 1.10,
      true,
      Paint()..color = hairColor,
    );
    final eyePaint = Paint()..color = const Color(0xFF2B2320);
    canvas.drawCircle(
        Offset(headC.dx - headR * 0.34, headC.dy + headR * 0.12), 1.5, eyePaint);
    canvas.drawCircle(
        Offset(headC.dx + headR * 0.34, headC.dy + headR * 0.12), 1.5, eyePaint);
    final blushPaint = Paint()..color = const Color(0xFFFF9AA2).withAlpha(130);
    canvas.drawCircle(
        Offset(headC.dx - headR * 0.52, headC.dy + headR * 0.28), 2.1, blushPaint);
    canvas.drawCircle(
        Offset(headC.dx + headR * 0.52, headC.dy + headR * 0.28), 2.1, blushPaint);
  }

  @override
  bool shouldRepaint(covariant _CuteNpcChibiPainter oldDelegate) =>
      oldDelegate.walkPhase != walkPhase ||
      oldDelegate.hairColor != hairColor ||
      oldDelegate.shirtColor != shirtColor ||
      oldDelegate.pantsColor != pantsColor;
}
