import 'package:flutter/material.dart';
import 'shop_models.dart';

class ShopCategoryMeta {
  final ShopCategory category;
  final String label;
  final String defaultShopName;
  final String stallTagline;
  final IconData icon;
  final Color accentColor;

  const ShopCategoryMeta({
    required this.category,
    required this.label,
    required this.defaultShopName,
    required this.stallTagline,
    required this.icon,
    required this.accentColor,
  });
}

class ShopCatalog {
  ShopCatalog._();

  /// Unified 16x9 room grid (144 individual paintable floor tiles + 16 vertical wallpaper strips).
  static const int gridCols = 16;
  static const int gridRows = 9;
  static const int glassStorefrontUpgradeCost = 600;

  static const String roomStallAsset = 'assets/chahua_shop/rooms/room_stall_empty.jpg';
  static const String roomLuxeAsset = 'assets/chahua_shop/rooms/room_luxe_empty.jpg';

  static const List<ShopCategoryMeta> categories = [
    ShopCategoryMeta(
      category: ShopCategory.hair,
      label: '理髮店',
      defaultShopName: '街角理髮小攤',
      stallTagline: '一張折疊椅＋小鏡台起家',
      icon: Icons.content_cut_rounded,
      accentColor: Color(0xFFFFB266),
    ),
    ShopCategoryMeta(
      category: ShopCategory.tops,
      label: '上衣店',
      defaultShopName: '街頭上衣推車攤',
      stallTagline: '一車亂堆衣服的小販起家',
      icon: Icons.checkroom_rounded,
      accentColor: Color(0xFF00E5FF),
    ),
    ShopCategoryMeta(
      category: ShopCategory.bottoms,
      label: '下身裙褲店',
      defaultShopName: '裙褲紙箱地攤',
      stallTagline: '帆布地墊＋紙箱堆起家',
      icon: Icons.dry_cleaning_rounded,
      accentColor: Color(0xFFFF7EB6),
    ),
    ShopCategoryMeta(
      category: ShopCategory.shoes,
      label: '鞋子店',
      defaultShopName: '地布鞋盒小攤',
      stallTagline: '帆布地布擺鞋盒起家',
      icon: Icons.hiking_rounded,
      accentColor: Color(0xFFFFF01F),
    ),
    ShopCategoryMeta(
      category: ShopCategory.accessories,
      label: '飾品店',
      defaultShopName: '折疊桌飾品小攤',
      stallTagline: '折疊桌鋪絨布擺小飾品起家',
      icon: Icons.diamond_outlined,
      accentColor: Color(0xFFB388FF),
    ),
    ShopCategoryMeta(
      category: ShopCategory.beauty,
      label: '美容館',
      defaultShopName: '簡易美容小攤',
      stallTagline: '一張簡易折疊椅＋化妝箱起家',
      icon: Icons.spa_outlined,
      accentColor: Color(0xFFFFD1DC),
    ),
  ];

  static ShopCategoryMeta categoryMeta(ShopCategory cat) {
    return categories.firstWhere(
      (c) => c.category == cat,
      orElse: () => categories.first,
    );
  }

  /// Individual floor tile brushes (users buy & combine tile-by-tile across the 16x9 floor!).
  static const List<ShopTileBrush> floorTileBrushes = [
    ShopTileBrush(
      id: 'tile_original',
      name: '原木還原',
      pricePerTile: 0,
      color: Color(0xFFD99A4E),
      accentColor: Color(0xFFC48236),
      pattern: 'original',
    ),
    ShopTileBrush(
      id: 'tile_cream_marble',
      name: '奶油大理石',
      pricePerTile: 15,
      color: Color(0xFFF5EFE4),
      accentColor: Color(0xFFD8C6AA),
      pattern: 'marble',
    ),
    ShopTileBrush(
      id: 'tile_mint',
      name: '薄荷柔釉磚',
      pricePerTile: 15,
      color: Color(0xFFAAD9C3),
      accentColor: Color(0xFF83BDA3),
      pattern: 'solid',
    ),
    ShopTileBrush(
      id: 'tile_blush',
      name: '櫻花粉陶磚',
      pricePerTile: 15,
      color: Color(0xFFF5C6CE),
      accentColor: Color(0xFFE09EAA),
      pattern: 'solid',
    ),
    ShopTileBrush(
      id: 'tile_butter',
      name: '奶黃奶油磚',
      pricePerTile: 15,
      color: Color(0xFFFBE6A2),
      accentColor: Color(0xFFE5C874),
      pattern: 'solid',
    ),
    ShopTileBrush(
      id: 'tile_sky',
      name: '晴空霧藍磚',
      pricePerTile: 15,
      color: Color(0xFFB8DCF0),
      accentColor: Color(0xFF8BBBD9),
      pattern: 'solid',
    ),
    ShopTileBrush(
      id: 'tile_terrazzo',
      name: '水磨石花磚',
      pricePerTile: 20,
      color: Color(0xFFECE5DA),
      accentColor: Color(0xFFE07A5F),
      pattern: 'terrazzo',
    ),
    ShopTileBrush(
      id: 'tile_blackgold',
      name: '黑金奢華磚',
      pricePerTile: 25,
      color: Color(0xFF1F2430),
      accentColor: Color(0xFFE5B962),
      pattern: 'blackgold',
    ),
  ];

  /// Individual vertical wallpaper strip brushes (16 vertical columns along the back wall!).
  static const List<ShopWallStripBrush> wallStripBrushes = [
    ShopWallStripBrush(
      id: 'wall_original',
      name: '原牆還原',
      pricePerStrip: 0,
      upperColor: Color(0xFFF4EBDC),
      lowerColor: Color(0xFF9AC9A8),
      trimColor: Color(0xFF7CB28D),
      pattern: 'original',
    ),
    ShopWallStripBrush(
      id: 'wall_cream',
      name: '奶油奶白條',
      pricePerStrip: 35,
      upperColor: Color(0xFFFFF8EC),
      lowerColor: Color(0xFFE8DAC4),
      trimColor: Color(0xFFD5BE9E),
      pattern: 'solid',
    ),
    ShopWallStripBrush(
      id: 'wall_mint',
      name: '薄荷清新條',
      pricePerStrip: 35,
      upperColor: Color(0xFFD5EFE2),
      lowerColor: Color(0xFF8DC4A8),
      trimColor: Color(0xFF6DA88B),
      pattern: 'fluted',
    ),
    ShopWallStripBrush(
      id: 'wall_peach',
      name: '蜜桃珊瑚條',
      pricePerStrip: 35,
      upperColor: Color(0xFFFCE0D8),
      lowerColor: Color(0xFFF0A696),
      trimColor: Color(0xFFD98777),
      pattern: 'solid',
    ),
    ShopWallStripBrush(
      id: 'wall_lavender',
      name: '香芋淡紫條',
      pricePerStrip: 40,
      upperColor: Color(0xFFE8DFF5),
      lowerColor: Color(0xFFC2B0E0),
      trimColor: Color(0xFFA28EC7),
      pattern: 'fluted',
    ),
    ShopWallStripBrush(
      id: 'wall_sky',
      name: '霧霾淺藍條',
      pricePerStrip: 40,
      upperColor: Color(0xFFDCEEF8),
      lowerColor: Color(0xFF9AC4DC),
      trimColor: Color(0xFF7AA7C2),
      pattern: 'solid',
    ),
    ShopWallStripBrush(
      id: 'wall_brick',
      name: '復古紅磚條',
      pricePerStrip: 50,
      upperColor: Color(0xFFB56956),
      lowerColor: Color(0xFF8C4A3B),
      trimColor: Color(0xFF5D3228),
      pattern: 'brick',
    ),
    ShopWallStripBrush(
      id: 'wall_blackgold',
      name: '黑金豎紋條',
      pricePerStrip: 60,
      upperColor: Color(0xFF232836),
      lowerColor: Color(0xFF161923),
      trimColor: Color(0xFFE5B962),
      pattern: 'blackgold',
    ),
  ];

  static ShopTileBrush tileBrushById(String id) {
    return floorTileBrushes.firstWhere(
      (b) => b.id == id,
      orElse: () => floorTileBrushes.first,
    );
  }

  static ShopWallStripBrush wallStripBrushById(String id) {
    return wallStripBrushes.firstWhere(
      (b) => b.id == id,
      orElse: () => wallStripBrushes.first,
    );
  }

  static const List<ShopFurnitureItem> furnitureItems = [
    // 1. 理髮店（頭髮）
    ShopFurnitureItem(
      id: 'hair_stall_chair',
      name: '簡易理髮折疊凳',
      subtitle: 'Lv.1 地攤起家免費配',
      exclusiveCategory: ShopCategory.hair,
      tier: ShopTier.streetStall,
      price: 0,
      decorScore: 5,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'hair_stall_chair',
    ),
    ShopFurnitureItem(
      id: 'hair_stall_desk',
      name: '簡陋木桌鏡子台',
      subtitle: 'Lv.1 地攤小鏡與剪刀',
      exclusiveCategory: ShopCategory.hair,
      tier: ShopTier.streetStall,
      price: 0,
      decorScore: 5,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'hair_stall_desk',
    ),
    ShopFurnitureItem(
      id: 'hair_luxe_mirror',
      name: '金框發光美髮鏡台',
      subtitle: 'Lv.3 沙龍招牌工作台',
      exclusiveCategory: ShopCategory.hair,
      tier: ShopTier.luxuryBoutique,
      price: 1400,
      decorScore: 35,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'hair_luxe_mirror',
    ),
    ShopFurnitureItem(
      id: 'hair_luxe_chair',
      name: '黑金油壓旋轉理髮椅',
      subtitle: 'Lv.3 沙龍主理人座椅',
      exclusiveCategory: ShopCategory.hair,
      tier: ShopTier.luxuryBoutique,
      price: 950,
      decorScore: 25,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'hair_luxe_chair',
    ),

    // 2. 上衣店（起始小販架採用實拍去背透明 PNG；精品架帶暖光燈效！）
    ShopFurnitureItem(
      id: 'tops_stall_cart',
      name: '原木小販掛衣架',
      subtitle: 'Lv.1 起始起家實拍木衣架',
      exclusiveCategory: ShopCategory.tops,
      tier: ShopTier.streetStall,
      price: 0,
      decorScore: 5,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'tops_stall_cart',
      assetPath: 'assets/chahua_shop/furniture/tops_stall_rack.png',
    ),
    ShopFurnitureItem(
      id: 'tops_luxe_rack',
      name: '暖光燈效精品衣架',
      subtitle: 'Lv.3 奢華LED射燈陳列架',
      exclusiveCategory: ShopCategory.tops,
      tier: ShopTier.luxuryBoutique,
      price: 1200,
      decorScore: 35,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'tops_luxe_rack',
    ),
    ShopFurnitureItem(
      id: 'tops_mannequin',
      name: '高訂櫥窗模特人台',
      subtitle: 'Lv.3 鎮店視覺焦點',
      exclusiveCategory: ShopCategory.tops,
      tier: ShopTier.luxuryBoutique,
      price: 1000,
      decorScore: 26,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'tops_mannequin',
    ),

    // 3. 下身裙褲店
    ShopFurnitureItem(
      id: 'bottoms_stall_boxes',
      name: '亂疊裙褲紙箱地攤',
      subtitle: 'Lv.1 紙箱地墊起家攤',
      exclusiveCategory: ShopCategory.bottoms,
      tier: ShopTier.streetStall,
      price: 0,
      decorScore: 5,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'bottoms_stall_boxes',
    ),
    ShopFurnitureItem(
      id: 'bottoms_luxe_table',
      name: '雙層裙褲精品展示台',
      subtitle: 'Lv.3 牛仔與百褶專屬台',
      exclusiveCategory: ShopCategory.bottoms,
      tier: ShopTier.luxuryBoutique,
      price: 1350,
      decorScore: 35,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'bottoms_luxe_table',
    ),
    ShopFurnitureItem(
      id: 'bottoms_mirror',
      name: '弧形金邊全身穿衣鏡',
      subtitle: 'Lv.3 試穿拍照神器',
      exclusiveCategory: ShopCategory.bottoms,
      tier: ShopTier.luxuryBoutique,
      price: 900,
      decorScore: 24,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'bottoms_mirror',
    ),

    // 4. 鞋子店
    ShopFurnitureItem(
      id: 'shoes_stall_mat',
      name: '地布散擺鞋盒小攤',
      subtitle: 'Lv.1 街邊擺攤鞋盒墊',
      exclusiveCategory: ShopCategory.shoes,
      tier: ShopTier.streetStall,
      price: 0,
      decorScore: 5,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'shoes_stall_mat',
    ),
    ShopFurnitureItem(
      id: 'shoes_luxe_wall',
      name: '黑金燈帶鞋履展示櫃',
      subtitle: 'Lv.3 潮流球鞋精品牆',
      exclusiveCategory: ShopCategory.shoes,
      tier: ShopTier.luxuryBoutique,
      price: 1450,
      decorScore: 36,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'shoes_luxe_wall',
    ),
    ShopFurnitureItem(
      id: 'shoes_try_bench',
      name: '絲絨圓形試鞋皮凳',
      subtitle: 'Lv.2 尊榮試穿座位',
      exclusiveCategory: ShopCategory.shoes,
      tier: ShopTier.cozyShop,
      price: 750,
      decorScore: 20,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'shoes_try_bench',
    ),

    // 5. 飾品店
    ShopFurnitureItem(
      id: 'acc_stall_table',
      name: '折疊桌絨布飾品攤',
      subtitle: 'Lv.1 夜市折疊小桌起家',
      exclusiveCategory: ShopCategory.accessories,
      tier: ShopTier.streetStall,
      price: 0,
      decorScore: 5,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'acc_stall_table',
    ),
    ShopFurnitureItem(
      id: 'acc_luxe_case',
      name: '水晶發光珠寶展示櫃',
      subtitle: 'Lv.3 高訂帽飾包包櫃',
      exclusiveCategory: ShopCategory.accessories,
      tier: ShopTier.luxuryBoutique,
      price: 1500,
      decorScore: 38,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'acc_luxe_case',
    ),
    ShopFurnitureItem(
      id: 'acc_hat_stand',
      name: '黃銅高腳帽包陳列架',
      subtitle: 'Lv.2 質感配飾立架',
      exclusiveCategory: ShopCategory.accessories,
      tier: ShopTier.cozyShop,
      price: 800,
      decorScore: 22,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'acc_hat_stand',
    ),

    // 6. 美容館
    ShopFurnitureItem(
      id: 'beauty_stall_chair',
      name: '簡易折疊美容座椅',
      subtitle: 'Lv.1 簡易折疊椅起家',
      exclusiveCategory: ShopCategory.beauty,
      tier: ShopTier.streetStall,
      price: 0,
      decorScore: 5,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'beauty_stall_chair',
    ),
    ShopFurnitureItem(
      id: 'beauty_stall_cart',
      name: '小化妝箱手推車',
      subtitle: 'Lv.1 基礎瓶罐小推車',
      exclusiveCategory: ShopCategory.beauty,
      tier: ShopTier.streetStall,
      price: 0,
      decorScore: 5,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'beauty_stall_cart',
    ),
    ShopFurnitureItem(
      id: 'beauty_luxe_bed',
      name: '奶油雲朵美容護理床',
      subtitle: 'Lv.3 頂級 SPA 護理床',
      exclusiveCategory: ShopCategory.beauty,
      tier: ShopTier.luxuryBoutique,
      price: 1500,
      decorScore: 38,
      widthCells: 4,
      depthCells: 2,
      styleKey: 'beauty_luxe_bed',
    ),
    ShopFurnitureItem(
      id: 'beauty_serum_shelf',
      name: '發光護膚精品陳列架',
      subtitle: 'Lv.3 貴婦保養品牆櫃',
      exclusiveCategory: ShopCategory.beauty,
      tier: ShopTier.luxuryBoutique,
      price: 1150,
      decorScore: 28,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'beauty_serum_shelf',
    ),

    // 7. 六店通用家具
    ShopFurnitureItem(
      id: 'shared_cashier_wood',
      name: '簡約木質收銀台',
      subtitle: 'Lv.2 開店必備收銀櫃',
      tier: ShopTier.cozyShop,
      price: 700,
      decorScore: 20,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'shared_cashier_wood',
    ),
    ShopFurnitureItem(
      id: 'shared_cashier_marble',
      name: '大理石金邊收銀台',
      subtitle: 'Lv.3 輕奢品牌櫃台',
      tier: ShopTier.luxuryBoutique,
      price: 1400,
      decorScore: 34,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'shared_cashier_marble',
    ),
    ShopFurnitureItem(
      id: 'shared_chair',
      name: '輕奢絲絨單人客椅',
      subtitle: 'Lv.2 舒適迎賓座椅',
      tier: ShopTier.cozyShop,
      price: 450,
      decorScore: 14,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'shared_chair',
    ),
    ShopFurnitureItem(
      id: 'shared_sofa',
      name: '奶油雲朵貴賓沙發',
      subtitle: 'Lv.3 VIP 打卡沙發',
      tier: ShopTier.luxuryBoutique,
      price: 1100,
      decorScore: 28,
      widthCells: 4,
      depthCells: 2,
      styleKey: 'shared_sofa',
    ),
    ShopFurnitureItem(
      id: 'shared_plant',
      name: '法式龜背竹大盆栽',
      subtitle: 'Lv.2 空間生機綠植',
      tier: ShopTier.cozyShop,
      price: 380,
      decorScore: 12,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'shared_plant',
    ),
    ShopFurnitureItem(
      id: 'shared_lamp',
      name: '流金弧形落地氛圍燈',
      subtitle: 'Lv.3 電影暖光加持',
      tier: ShopTier.luxuryBoutique,
      price: 650,
      decorScore: 18,
      widthCells: 2,
      depthCells: 2,
      styleKey: 'shared_lamp',
    ),
    ShopFurnitureItem(
      id: 'shared_rug',
      name: '奶油花朵編織圓地毯',
      subtitle: 'Lv.2 可踩踏柔和焦點',
      tier: ShopTier.cozyShop,
      price: 520,
      decorScore: 18,
      widthCells: 4,
      depthCells: 3,
      isWalkable: true,
      styleKey: 'shared_rug',
    ),
    ShopFurnitureItem(
      id: 'shared_round_table',
      name: '法式奶油雙人圓茶桌',
      subtitle: 'Lv.2 溫馨閨蜜休憩角',
      tier: ShopTier.cozyShop,
      price: 680,
      decorScore: 20,
      widthCells: 3,
      depthCells: 2,
      styleKey: 'shared_round_table',
    ),
  ];

  static ShopFurnitureItem? furnitureById(String id) {
    for (final item in furnitureItems) {
      if (item.id == id) return item;
    }
    return null;
  }

  static List<ShopFurnitureItem> exclusiveItemsFor(ShopCategory cat) {
    return furnitureItems.where((i) => i.exclusiveCategory == cat).toList();
  }

  static List<ShopFurnitureItem> sharedItems() {
    return furnitureItems.where((i) => i.isShared).toList();
  }

  /// Creates the humble Lv.1 street-stall starter layout on the 16x9 floor.
  static ShopLayoutConfig starterLayoutFor(ShopCategory category) {
    final meta = categoryMeta(category);
    final List<PlacedFurniture> starterPlaced;
    final Set<String> starterOwned = {};

    switch (category) {
      case ShopCategory.hair:
        starterPlaced = const [
          PlacedFurniture(
            instanceId: 'init_hair_desk',
            itemId: 'hair_stall_desk',
            gridX: 6,
            gridY: 1,
          ),
          PlacedFurniture(
            instanceId: 'init_hair_chair',
            itemId: 'hair_stall_chair',
            gridX: 6,
            gridY: 3,
          ),
        ];
        starterOwned.addAll(['hair_stall_desk', 'hair_stall_chair']);
        break;
      case ShopCategory.tops:
        starterPlaced = const [
          PlacedFurniture(
            instanceId: 'init_tops_cart',
            itemId: 'tops_stall_cart',
            gridX: 6,
            gridY: 2,
          ),
        ];
        starterOwned.add('tops_stall_cart');
        break;
      case ShopCategory.bottoms:
        starterPlaced = const [
          PlacedFurniture(
            instanceId: 'init_bottoms_boxes',
            itemId: 'bottoms_stall_boxes',
            gridX: 6,
            gridY: 2,
          ),
        ];
        starterOwned.add('bottoms_stall_boxes');
        break;
      case ShopCategory.shoes:
        starterPlaced = const [
          PlacedFurniture(
            instanceId: 'init_shoes_mat',
            itemId: 'shoes_stall_mat',
            gridX: 6,
            gridY: 2,
          ),
        ];
        starterOwned.add('shoes_stall_mat');
        break;
      case ShopCategory.accessories:
        starterPlaced = const [
          PlacedFurniture(
            instanceId: 'init_acc_table',
            itemId: 'acc_stall_table',
            gridX: 6,
            gridY: 2,
          ),
        ];
        starterOwned.add('acc_stall_table');
        break;
      case ShopCategory.beauty:
        starterPlaced = const [
          PlacedFurniture(
            instanceId: 'init_beauty_chair',
            itemId: 'beauty_stall_chair',
            gridX: 6,
            gridY: 2,
          ),
          PlacedFurniture(
            instanceId: 'init_beauty_cart',
            itemId: 'beauty_stall_cart',
            gridX: 8,
            gridY: 2,
          ),
        ];
        starterOwned.addAll(['beauty_stall_chair', 'beauty_stall_cart']);
        break;
    }

    return ShopLayoutConfig(
      category: category,
      shopName: meta.defaultShopName,
      hasGlassStorefront: false,
      customFloorTiles: const {},
      customWallStrips: const {},
      placedItems: starterPlaced,
      ownedItemIds: starterOwned,
    );
  }

  static int computeDecorScore(ShopLayoutConfig layout) {
    int total = layout.hasGlassStorefront ? 35 : 0;
    total += layout.customFloorTiles.length * 2;
    total += layout.customWallStrips.length * 4;
    for (final p in layout.placedItems) {
      final meta = furnitureById(p.itemId);
      if (meta != null) total += meta.decorScore;
    }
    return total;
  }

  static ShopTier computeShopTier(ShopLayoutConfig layout) {
    final int score = computeDecorScore(layout);
    if (layout.hasGlassStorefront && score >= 120) {
      return ShopTier.luxuryBoutique;
    }
    if (layout.hasGlassStorefront || score >= 45) {
      return ShopTier.cozyShop;
    }
    return ShopTier.streetStall;
  }

  static String tierBadgeLabel(ShopTier tier) {
    switch (tier) {
      case ShopTier.streetStall:
        return 'Lv.1 街邊地攤';
      case ShopTier.cozyShop:
        return 'Lv.2 玻璃門小店';
      case ShopTier.luxuryBoutique:
        return 'Lv.3 輕奢旗艦';
    }
  }
}
