import 'package:flutter/material.dart';

/// The 6 unified boutique shop categories — all share the exact same 16x9 room geometry
/// so 4 neighbor shops can seamlessly align side-by-side with primary left-door entry.
enum ShopCategory {
  hair, // 理髮（頭髮）
  tops, // 上衣
  bottoms, // 下身裙褲
  shoes, // 鞋子
  accessories, // 飾品
  beauty, // 美容
}

enum ShopTier {
  streetStall, // Lv.1 街邊地攤空地
  cozyShop, // Lv.2 玻璃門精品小店
  luxuryBoutique, // Lv.3 輕奢精品旗艦
}

/// Paintable single floor tile brush (1 of 16x9 = 144 individual tiles).
class ShopTileBrush {
  final String id;
  final String name;
  final int pricePerTile;
  final Color color;
  final Color? accentColor;
  final String pattern; // 'original', 'solid', 'marble', 'terrazzo', 'blackgold'

  const ShopTileBrush({
    required this.id,
    required this.name,
    required this.pricePerTile,
    required this.color,
    this.accentColor,
    required this.pattern,
  });

  bool get isEraser => id == 'tile_original';
}

/// Paintable vertical wallpaper strip brush (1 of 16 vertical columns along back wall).
class ShopWallStripBrush {
  final String id;
  final String name;
  final int pricePerStrip;
  final Color upperColor;
  final Color lowerColor;
  final Color trimColor;
  final String pattern; // 'original', 'solid', 'brick', 'fluted', 'blackgold'

  const ShopWallStripBrush({
    required this.id,
    required this.name,
    required this.pricePerStrip,
    required this.upperColor,
    required this.lowerColor,
    required this.trimColor,
    required this.pattern,
  });

  bool get isEraser => id == 'wall_original';
}

class ShopFurnitureItem {
  final String id;
  final String name;
  final String subtitle;
  final ShopCategory? exclusiveCategory; // null = shared across all 6 shops
  final ShopTier tier;
  final int price;
  final int decorScore;
  final int widthCells; // on 16x9 grid (typically 2..4)
  final int depthCells; // on 16x9 grid (typically 1..3)
  final bool isWalkable; // true for floor rugs that sit under feet
  final String styleKey; // fallback vector sprite identifier
  final String? assetPath; // optional high-res transparent PNG asset

  const ShopFurnitureItem({
    required this.id,
    required this.name,
    required this.subtitle,
    this.exclusiveCategory,
    required this.tier,
    required this.price,
    required this.decorScore,
    this.widthCells = 2,
    this.depthCells = 2,
    this.isWalkable = false,
    required this.styleKey,
    this.assetPath,
  });

  bool get isShared => exclusiveCategory == null;
  bool get isFree => price <= 0;
}

class PlacedFurniture {
  final String instanceId;
  final String itemId;
  final int gridX; // 0 .. 16 - widthCells
  final int gridY; // 0 .. 9 - depthCells
  final bool flipped;

  const PlacedFurniture({
    required this.instanceId,
    required this.itemId,
    required this.gridX,
    required this.gridY,
    this.flipped = false,
  });

  PlacedFurniture copyWith({
    int? gridX,
    int? gridY,
    bool? flipped,
  }) {
    return PlacedFurniture(
      instanceId: instanceId,
      itemId: itemId,
      gridX: gridX ?? this.gridX,
      gridY: gridY ?? this.gridY,
      flipped: flipped ?? this.flipped,
    );
  }

  Map<String, dynamic> toJson() => {
        'instanceId': instanceId,
        'itemId': itemId,
        'gridX': gridX,
        'gridY': gridY,
        'flipped': flipped,
      };

  factory PlacedFurniture.fromJson(Map<String, dynamic> json) {
    return PlacedFurniture(
      instanceId: (json['instanceId'] ?? '').toString(),
      itemId: (json['itemId'] ?? '').toString(),
      gridX: (json['gridX'] is num) ? (json['gridX'] as num).toInt() : 0,
      gridY: (json['gridY'] is num) ? (json['gridY'] as num).toInt() : 0,
      flipped: json['flipped'] == true,
    );
  }
}

/// Complete JSON-serializable state for one 16x9 boutique shop.
/// Stores per-tile custom flooring ("x,y" -> tileId) and per-column vertical
/// wallpaper strips (0..15 -> stripId) alongside placed furniture & unlocked shell.
class ShopLayoutConfig {
  final ShopCategory category;
  final String shopName;
  final bool hasGlassStorefront; // false = Lv.1 open street stall, true = glass-door room
  final Map<String, String> customFloorTiles; // "x,y" -> ShopTileBrush.id
  final Map<int, String> customWallStrips; // 0..15 -> ShopWallStripBrush.id
  final List<PlacedFurniture> placedItems;
  final Set<String> ownedItemIds;

  const ShopLayoutConfig({
    required this.category,
    required this.shopName,
    this.hasGlassStorefront = false,
    this.customFloorTiles = const {},
    this.customWallStrips = const {},
    required this.placedItems,
    required this.ownedItemIds,
  });

  ShopLayoutConfig copyWith({
    ShopCategory? category,
    String? shopName,
    bool? hasGlassStorefront,
    Map<String, String>? customFloorTiles,
    Map<int, String>? customWallStrips,
    List<PlacedFurniture>? placedItems,
    Set<String>? ownedItemIds,
  }) {
    return ShopLayoutConfig(
      category: category ?? this.category,
      shopName: shopName ?? this.shopName,
      hasGlassStorefront: hasGlassStorefront ?? this.hasGlassStorefront,
      customFloorTiles: customFloorTiles ?? this.customFloorTiles,
      customWallStrips: customWallStrips ?? this.customWallStrips,
      placedItems: placedItems ?? this.placedItems,
      ownedItemIds: ownedItemIds ?? this.ownedItemIds,
    );
  }

  Map<String, dynamic> toJson() => {
        'category': category.name,
        'shopName': shopName,
        'hasGlassStorefront': hasGlassStorefront,
        'customFloorTiles': customFloorTiles,
        'customWallStrips':
            customWallStrips.map((k, v) => MapEntry(k.toString(), v)),
        'placedItems': placedItems.map((e) => e.toJson()).toList(),
        'ownedItemIds': ownedItemIds.toList(),
      };

  factory ShopLayoutConfig.fromJson(
    Map<String, dynamic> json, {
    required ShopLayoutConfig fallback,
  }) {
    final ShopCategory cat = ShopCategory.values.firstWhere(
      (c) => c.name == (json['category'] ?? '').toString(),
      orElse: () => fallback.category,
    );
    final bool hasPlacedItemsField = json['placedItems'] is List;
    final List<PlacedFurniture> items = [];
    if (hasPlacedItemsField) {
      for (final raw in (json['placedItems'] as List)) {
        if (raw is Map) {
          final parsed =
              PlacedFurniture.fromJson(Map<String, dynamic>.from(raw));
          if (parsed.instanceId.isNotEmpty && parsed.itemId.isNotEmpty) {
            items.add(parsed);
          }
        }
      }
    }
    final Map<String, String> tiles = {};
    if (json['customFloorTiles'] is Map) {
      (json['customFloorTiles'] as Map).forEach((k, v) {
        final ks = k.toString().trim();
        final vs = v.toString().trim();
        if (ks.isNotEmpty && vs.isNotEmpty) tiles[ks] = vs;
      });
    }
    final Map<int, String> strips = {};
    if (json['customWallStrips'] is Map) {
      (json['customWallStrips'] as Map).forEach((k, v) {
        final ki = int.tryParse(k.toString().trim());
        final vs = v.toString().trim();
        if (ki != null && ki >= 0 && ki < 16 && vs.isNotEmpty) {
          strips[ki] = vs;
        }
      });
    }
    final Set<String> owned = {...fallback.ownedItemIds};
    if (json['ownedItemIds'] is List) {
      for (final raw in (json['ownedItemIds'] as List)) {
        final s = raw.toString().trim();
        if (s.isNotEmpty) owned.add(s);
      }
    }
    final String name = (json['shopName'] ?? '').toString().trim();
    return ShopLayoutConfig(
      category: cat,
      shopName: name.isNotEmpty ? name : fallback.shopName,
      hasGlassStorefront: json['hasGlassStorefront'] == true,
      customFloorTiles: tiles,
      customWallStrips: strips,
      placedItems: hasPlacedItemsField ? items : fallback.placedItems,
      ownedItemIds: owned,
    );
  }
}
