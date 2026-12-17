import 'dart:convert';
import 'package:flutter/material.dart';
import 'avatar_config.dart';

class AvatarStoreItem {
  final String sku;
  final String slotId;
  final String name;
  final String subtitle;
  final int price;
  final bool isOveralls;

  const AvatarStoreItem({
    required this.sku,
    required this.slotId,
    required this.name,
    required this.subtitle,
    required this.price,
    this.isOveralls = false,
  });

  bool get isFree => price <= 0;
}

class StageBoutiqueMeta {
  final AvatarStageTheme theme;
  final String name;
  final String assetPath;
  final String legacyCoverAsset;
  final Color rimPrimaryColor;
  final Color rimGlowColor;
  final Color keyLightColor;
  final Color bokehWarmColor;
  final Color sunbeamColor;

  const StageBoutiqueMeta({
    required this.theme,
    required this.name,
    required this.assetPath,
    required this.legacyCoverAsset,
    required this.rimPrimaryColor,
    required this.rimGlowColor,
    required this.keyLightColor,
    required this.bokehWarmColor,
    required this.sunbeamColor,
  });
}

class AvatarCatalog {
  static const int starterFashionPoints = 10000;
  static const int faceRecustomizeCost = 5000;
  static const int qrScanRewardPoints = 600;
  static const int qrScanDailyLimit = 10;
  static const int qrScanMonthlyLimit = 100;

  static const Set<String> defaultOwnedSkus = {
    'hat:none',
    'top:base',
    'bottom:base',
    'shoes:none',
    'action:idle',
    'action:wave',
  };

  static const List<StageBoutiqueMeta> stageBoutiques = [
    StageBoutiqueMeta(
      theme: AvatarStageTheme.shoesLuxe,
      name: '黑金精品鞋店',
      assetPath: 'assets/chahua_avatar/stages/stage_shoes_luxe.jpg',
      legacyCoverAsset: 'assets/images/shoes_shop.jpg',
      rimPrimaryColor: Color(0xFFFFF4CC),
      rimGlowColor: Color(0xFFFFB24A),
      keyLightColor: Color(0xFFFFE4AE),
      bokehWarmColor: Color(0xFFFFC266),
      sunbeamColor: Color(0xFFFFE8B3),
    ),
    StageBoutiqueMeta(
      theme: AvatarStageTheme.fashionBoutique,
      name: '歐風精品服飾店',
      assetPath: 'assets/chahua_avatar/stages/stage_fashion_boutique.jpg',
      legacyCoverAsset: 'assets/images/dress_shop.jpg',
      rimPrimaryColor: Color(0xFFFFF5D4),
      rimGlowColor: Color(0xFFFFA85C),
      keyLightColor: Color(0xFFFFE6BE),
      bokehWarmColor: Color(0xFFFFCC80),
      sunbeamColor: Color(0xFFFFEFC7),
    ),
    StageBoutiqueMeta(
      theme: AvatarStageTheme.hairStudio,
      name: '紅磚美髮沙龍',
      assetPath: 'assets/chahua_avatar/stages/stage_hair_studio.jpg',
      legacyCoverAsset: 'assets/images/hair_shop.jpg',
      rimPrimaryColor: Color(0xFFFFF0C8),
      rimGlowColor: Color(0xFFFF9A4D),
      keyLightColor: Color(0xFFFFE0B2),
      bokehWarmColor: Color(0xFFFFB266),
      sunbeamColor: Color(0xFFFFE5B8),
    ),
    StageBoutiqueMeta(
      theme: AvatarStageTheme.auraSpa,
      name: '奶油大理石美學館',
      assetPath: 'assets/chahua_avatar/stages/stage_aura_spa.jpg',
      legacyCoverAsset: 'assets/images/beauty_shop.jpg',
      rimPrimaryColor: Color(0xFFFFFFFF),
      rimGlowColor: Color(0xFFFFD59E),
      keyLightColor: Color(0xFFFFF7EA),
      bokehWarmColor: Color(0xFFFFE4AE),
      sunbeamColor: Color(0xFFFFF7E3),
    ),
  ];

  static AvatarStageTheme stageThemeFromLegacyAsset(String rawAsset) {
    final lower = rawAsset.trim().toLowerCase();
    if (lower.contains('beauty_shop') || lower.contains('aura_spa')) {
      return AvatarStageTheme.auraSpa;
    }
    if (lower.contains('hair_shop') || lower.contains('hair_studio')) {
      return AvatarStageTheme.hairStudio;
    }
    if (lower.contains('shoes_shop') || lower.contains('shoes_luxe')) {
      return AvatarStageTheme.shoesLuxe;
    }
    return AvatarStageTheme.fashionBoutique;
  }

  static String legacyAssetFromStageTheme(AvatarStageTheme theme) {
    return stageMeta(theme).legacyCoverAsset;
  }

  /// Parses an [AvatarConfig] from a Supabase `profiles` row, falling back gracefully
  /// to the user's gender & legacy `fashion_cover` stage if `avatar_config` is not yet saved.
  static AvatarConfig parseAvatarConfigFromProfile(
      Map<dynamic, dynamic>? profileRow) {
    if (profileRow == null) return const AvatarConfig();
    final rawCfg = profileRow['avatar_config'];
    if (rawCfg is Map) {
      return AvatarConfig.fromJson(Map<String, dynamic>.from(rawCfg));
    }
    if (rawCfg is String && rawCfg.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCfg);
        if (decoded is Map) {
          return AvatarConfig.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }
    final String genderStr = (profileRow['gender'] ?? '').toString().trim();
    final AvatarGender gender =
        genderStr == '男' ? AvatarGender.male : AvatarGender.female;
    final String legacyCover =
        (profileRow['fashion_cover'] ?? '').toString().trim();
    final AvatarStageTheme stage = legacyCover.isNotEmpty
        ? stageThemeFromLegacyAsset(legacyCover)
        : AvatarStageTheme.fashionBoutique;
    return AvatarConfig(
      gender: gender,
      stageTheme: stage,
    );
  }

  static Set<String> parseOwnedSkusFromProfile(
      Map<dynamic, dynamic>? profileRow) {
    final Set<String> result = {...defaultOwnedSkus};
    if (profileRow == null) return result;
    final raw = profileRow['owned_avatar_skus'];
    if (raw is List) {
      for (final item in raw) {
        final s = item.toString().trim();
        if (s.isNotEmpty) result.add(s);
      }
    } else if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            final s = item.toString().trim();
            if (s.isNotEmpty) result.add(s);
          }
        }
      } catch (_) {}
    }
    return result;
  }

  static int parseFashionPointsFromProfile(Map<dynamic, dynamic>? profileRow) {
    if (profileRow == null) return starterFashionPoints;
    final raw = profileRow['fashion_points'];
    if (raw is int) return raw < 0 ? 0 : raw;
    if (raw is num) return raw.toInt() < 0 ? 0 : raw.toInt();
    final parsed = int.tryParse((raw ?? '').toString().trim());
    if (parsed != null) return parsed < 0 ? 0 : parsed;
    return starterFashionPoints;
  }

  static StageBoutiqueMeta stageMeta(AvatarStageTheme theme) {
    return stageBoutiques.firstWhere(
      (s) => s.theme == theme,
      orElse: () => stageBoutiques.first,
    );
  }

  static const List<AvatarStoreItem> hats = [
    AvatarStoreItem(sku: 'hat:none', slotId: 'none', name: '無帽子', subtitle: '預設免費', price: 0),
    AvatarStoreItem(sku: 'hat:o4', slotId: 'o4', name: '卡其報童帽', subtitle: '日系休閒', price: 900),
    AvatarStoreItem(sku: 'hat:o3', slotId: 'o3', name: '牛仔報童帽', subtitle: '元氣牛仔', price: 1000),
    AvatarStoreItem(sku: 'hat:o2', slotId: 'o2', name: '淺藍蝴蝶結帽', subtitle: '溫柔小香風', price: 1200),
  ];

  static const List<AvatarStoreItem> tops = [
    AvatarStoreItem(sku: 'top:base', slotId: 'base', name: '基礎打底衫', subtitle: '預設免費', price: 0),
    AvatarStoreItem(sku: 'top:o3', slotId: 'o3', name: '領巾白短袖T', subtitle: '元氣百搭', price: 1400),
    AvatarStoreItem(sku: 'top:o4', slotId: 'o4', name: '櫻桃連帽T', subtitle: '日系清新', price: 1600),
    AvatarStoreItem(sku: 'top:o2', slotId: 'o2', name: '藍花毛絨背心', subtitle: '精緻刺繡', price: 2000),
    AvatarStoreItem(sku: 'top:o1', slotId: 'o1', name: '黑毛絨長袖', subtitle: '酷甜朋克', price: 2200),
  ];

  static const List<AvatarStoreItem> bottoms = [
    AvatarStoreItem(sku: 'bottom:base', slotId: 'base', name: '基礎短褲', subtitle: '預設免費', price: 0),
    AvatarStoreItem(sku: 'bottom:o4', slotId: 'o4', name: '焦糖燈芯絨褲', subtitle: '日系闊腿', price: 1500),
    AvatarStoreItem(
      sku: 'bottom:o3',
      slotId: 'o3',
      name: '牛仔吊帶褲',
      subtitle: '可疊穿任意上衣',
      price: 1800,
      isOveralls: true,
    ),
    AvatarStoreItem(sku: 'bottom:o2', slotId: 'o2', name: '淺藍格紋褲', subtitle: '溫柔小香風', price: 1900),
    AvatarStoreItem(sku: 'bottom:o1', slotId: 'o1', name: '紅格百褶/工裝', subtitle: '酷甜朋克', price: 2200),
  ];

  static const List<AvatarStoreItem> shoes = [
    AvatarStoreItem(sku: 'shoes:none', slotId: 'none', name: '赤腳', subtitle: '預設免費', price: 0),
    AvatarStoreItem(sku: 'shoes:o3', slotId: 'o3', name: '經典白帆布鞋', subtitle: '百搭必備', price: 900),
    AvatarStoreItem(sku: 'shoes:o4', slotId: 'o4', name: '奶茶帆布鞋', subtitle: '暖色日系', price: 1000),
    AvatarStoreItem(sku: 'shoes:o2', slotId: 'o2', name: '珍珠帆布鞋', subtitle: '精緻珍珠', price: 1200),
    AvatarStoreItem(sku: 'shoes:o1', slotId: 'o1', name: '黑搭扣皮靴', subtitle: '帥氣焦點', price: 1700),
  ];

  static const List<AvatarStoreItem> actions = [
    AvatarStoreItem(sku: 'action:idle', slotId: 'idle', name: '待機呼吸', subtitle: '預設免費', price: 0),
    AvatarStoreItem(sku: 'action:wave', slotId: 'wave', name: '揮手招呼', subtitle: '預設免費', price: 0),
    AvatarStoreItem(sku: 'action:jump', slotId: 'jump', name: '開心跳躍', subtitle: '活力彈跳', price: 1200),
    AvatarStoreItem(sku: 'action:walk', slotId: 'walk', name: '向前行走', subtitle: '走秀踏步', price: 1200),
    AvatarStoreItem(sku: 'action:hips', slotId: 'hips', name: '自信叉腰', subtitle: '時尚招牌', price: 1200),
  ];

  static const List<AvatarColorOption> hairColors = [
    AvatarColorOption(name: '原色霧藍', tintColor: null, swatchColor: Color(0xFF6B8494)),
    AvatarColorOption(name: '奶油金', tintColor: Color(0xFFF0C674), swatchColor: Color(0xFFF0C674)),
    AvatarColorOption(name: '炭黑茶', tintColor: Color(0xFF464A58), swatchColor: Color(0xFF464A58)),
    AvatarColorOption(name: '焦糖棕', tintColor: Color(0xFFB57B5A), swatchColor: Color(0xFFB57B5A)),
    AvatarColorOption(name: '櫻花粉', tintColor: Color(0xFFE89CB4), swatchColor: Color(0xFFE89CB4)),
    AvatarColorOption(name: '薰衣草紫', tintColor: Color(0xFFB29CE0), swatchColor: Color(0xFFB29CE0)),
    AvatarColorOption(name: '薄荷銀灰', tintColor: Color(0xFF88BDB5), swatchColor: Color(0xFF88BDB5)),
    AvatarColorOption(name: '酒紅栗', tintColor: Color(0xFFA85263), swatchColor: Color(0xFFA85263)),
  ];

  static const List<AvatarColorOption> irisColors = [
    AvatarColorOption(name: '原色霧紫灰', tintColor: null, swatchColor: Color(0xFF8E7FB5)),
    AvatarColorOption(name: '星海深藍', tintColor: Color(0xFF5A8BE0), swatchColor: Color(0xFF5A8BE0)),
    AvatarColorOption(name: '蜜茶琥珀', tintColor: Color(0xFFD9964E), swatchColor: Color(0xFFD9964E)),
    AvatarColorOption(name: '翡翠綠', tintColor: Color(0xFF52BA94), swatchColor: Color(0xFF52BA94)),
    AvatarColorOption(name: '莓果粉', tintColor: Color(0xFFE67FA6), swatchColor: Color(0xFFE67FA6)),
    AvatarColorOption(name: '暖琉璃金', tintColor: Color(0xFFE8B84A), swatchColor: Color(0xFFE8B84A)),
    AvatarColorOption(name: '冰晶淺藍', tintColor: Color(0xFF7CC6EB), swatchColor: Color(0xFF7CC6EB)),
    AvatarColorOption(name: '暗夜黑曜', tintColor: Color(0xFF4A4E5E), swatchColor: Color(0xFF4A4E5E)),
  ];

  static const List<AvatarSkinOption> skinOptions = [
    AvatarSkinOption(
      name: '極白雪瓷',
      mode: SkinTintMode.lighten,
      color: Color(0xFFFFF8F5),
      strength: 0.42,
      swatchColor: Color(0xFFFFF5F0),
    ),
    AvatarSkinOption(
      name: '自然粉嫩',
      mode: SkinTintMode.original,
      color: null,
      strength: 0.0,
      swatchColor: Color(0xFFFDE2D2),
    ),
    AvatarSkinOption(
      name: '暖杏蜜桃',
      mode: SkinTintMode.tint,
      color: Color(0xFFEBB18B),
      strength: 0.72,
      swatchColor: Color(0xFFEBB18B),
    ),
    AvatarSkinOption(
      name: '陽光小麥',
      mode: SkinTintMode.tint,
      color: Color(0xFFC98256),
      strength: 0.84,
      swatchColor: Color(0xFFC98256),
    ),
    AvatarSkinOption(
      name: '健康古銅',
      mode: SkinTintMode.tint,
      color: Color(0xFF9E5D3B),
      strength: 0.88,
      swatchColor: Color(0xFF9E5D3B),
    ),
  ];

  static List<AvatarStoreItem> get allItems => [
        ...hats,
        ...tops,
        ...bottoms,
        ...shoes,
        ...actions,
      ];

  static AvatarStoreItem? findBySku(String sku) {
    for (final item in allItems) {
      if (item.sku == sku) return item;
    }
    return null;
  }

  static String actionLabel(AvatarAction action) {
    return actions
        .firstWhere((e) => e.slotId == action.name, orElse: () => actions.first)
        .name;
  }

  static const List<String> femaleHairstyleNames = [
    '微捲鮑伯頭',
    '柔順波浪長髮',
    '元氣雙馬尾',
  ];

  static const List<String> maleHairstyleNames = [
    '微中分短髮',
    '韓系逗號短髮',
    '清爽碎蓋短髮',
  ];

  static List<String> hairstyleNames(AvatarGender gender) =>
      gender == AvatarGender.female ? femaleHairstyleNames : maleHairstyleNames;

  static String rigPath(AvatarGender gender, String filename) =>
      'assets/chahua_avatar/${gender.name}/rig/$filename';

  static String headPath(AvatarGender gender, int hairstyleIndex) {
    final idx = hairstyleIndex.clamp(0, 2);
    if (idx == 0) return rigPath(gender, 'head.png');
    return rigPath(gender, 'head_h${idx + 1}.png');
  }

  static String hairMaskPath(AvatarGender gender, int hairstyleIndex) {
    final idx = hairstyleIndex.clamp(0, 2);
    if (idx == 0) return rigPath(gender, 'hair_mask.png');
    return rigPath(gender, 'hair_mask_h${idx + 1}.png');
  }

  static String skinHeadPath(AvatarGender gender, int hairstyleIndex) {
    final idx = hairstyleIndex.clamp(0, 2);
    if (idx == 0) return rigPath(gender, 'skin_head.png');
    return rigPath(gender, 'skin_head_h${idx + 1}.png');
  }

  static String? hairBackPath(AvatarGender gender, int hairstyleIndex) {
    if (gender == AvatarGender.female && hairstyleIndex == 1) {
      return rigPath(gender, 'hair_back_h2.png');
    }
    return null;
  }

  static const List<String> eyeStyleNames = [
    '圓亮大眼',
    '元氣貓眼',
    '酷帥半瞇眼',
  ];

  static const List<String> mouthStyleNames = [
    '自然淺笑',
    '開心大笑',
    '可愛小微笑',
  ];

  static const List<String> earStyleNames = [
    '標準圓耳',
    '奇幻精靈耳',
  ];

  static String sharedFacePath(String filename) =>
      'assets/chahua_avatar/shared_face/$filename';

  static String? eyesOverlayPath(int eyeStyleIndex) {
    final idx = eyeStyleIndex.clamp(0, 2);
    if (idx == 0) return null;
    return sharedFacePath('eyes_e${idx + 1}.png');
  }

  static String? eyesSkinMaskPath(int eyeStyleIndex) {
    final idx = eyeStyleIndex.clamp(0, 2);
    if (idx == 0) return null;
    return sharedFacePath('skin_eyes_e${idx + 1}.png');
  }

  static String irisMaskPath(AvatarGender gender, int eyeStyleIndex) {
    final idx = eyeStyleIndex.clamp(0, 2);
    if (idx == 0) return rigPath(gender, 'iris_mask.png');
    return sharedFacePath('iris_mask_e${idx + 1}.png');
  }

  static String? mouthOverlayPath(int mouthStyleIndex) {
    final idx = mouthStyleIndex.clamp(0, 2);
    if (idx == 0) return null;
    return sharedFacePath('mouth_m${idx + 1}.png');
  }

  static String? mouthFgOverlayPath(int mouthStyleIndex) {
    final idx = mouthStyleIndex.clamp(0, 2);
    if (idx == 0) return null;
    return sharedFacePath('mouth_fg_m${idx + 1}.png');
  }

  static String? earsOverlayPath(int earStyleIndex) {
    final idx = earStyleIndex.clamp(0, 1);
    if (idx == 0) return null;
    return sharedFacePath('ears_e2.png');
  }

  static String? earsSkinMaskPath(int earStyleIndex) {
    final idx = earStyleIndex.clamp(0, 1);
    if (idx == 0) return null;
    return sharedFacePath('skin_ears_e2.png');
  }

  static String? hairBackMaskPath(AvatarGender gender, int hairstyleIndex) {
    if (gender == AvatarGender.female && hairstyleIndex == 1) {
      return rigPath(gender, 'hair_back_mask_h2.png');
    }
    return null;
  }

  static String? outfitPath(
      AvatarGender gender, String outfitCode, String filename) {
    final folder = _outfitFolder(outfitCode);
    if (folder == null) return null;
    if (outfitCode == 'o1' && filename == 'hat.png') return null;
    if (outfitCode == 'o1' &&
        gender == AvatarGender.female &&
        (filename == 'bottom_leg_l.png' || filename == 'bottom_leg_r.png')) {
      return null;
    }
    if (outfitCode == 'o2' &&
        gender == AvatarGender.female &&
        (filename == 'top_sleeve_l.png' || filename == 'top_sleeve_r.png')) {
      return null;
    }
    if (outfitCode == 'o3' && filename == 'bottom_waist.png') return null;
    if (outfitCode != 'o3' && filename == 'overalls_bib.png') return null;
    return 'assets/chahua_avatar/${gender.name}/$folder/$filename';
  }

  static String? _outfitFolder(String code) {
    switch (code) {
      case 'o1':
        return 'outfit_01';
      case 'o2':
        return 'outfit_02';
      case 'o3':
        return 'outfit_03';
      case 'o4':
        return 'outfit_04';
      default:
        return null;
    }
  }
}
