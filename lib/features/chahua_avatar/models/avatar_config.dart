import 'package:flutter/material.dart';

enum AvatarGender { female, male }

enum AvatarAction { idle, wave, jump, walk, hips }

/// The 4 signature luxury boutique stages.
enum AvatarStageTheme {
  fashionBoutique,
  shoesLuxe,
  hairStudio,
  auraSpa,
}

/// Lightweight JSON-serializable user avatar styling profile (< 300 bytes).
class AvatarConfig {
  final AvatarGender gender;
  final String hatId; // 'none', 'o2', 'o3', 'o4'
  final String topId; // 'base', 'o1', 'o2', 'o3', 'o4'
  final String bottomId; // 'base', 'o1', 'o2', 'o3', 'o4'
  final String shoesId; // 'none', 'o1', 'o2', 'o3', 'o4'
  final int hairstyleIndex; // 0..2 (3 hairstyles per gender)
  final int eyeStyleIndex; // 0..2 (round / cat / half-lidded)
  final int mouthStyleIndex; // 0..2 (gentle smile / open laugh / petite smile)
  final int earStyleIndex; // 0..1 (standard round / fantasy elf)
  final int hairColorIndex;
  final int irisColorIndex;
  final int skinPresetIndex;
  final double skinGlow; // 0.0 .. 1.0
  final AvatarStageTheme stageTheme;
  final double rimLightIntensity; // 0.0 .. 1.0 (Princess-Peach Rim Light)
  final List<AvatarAction> featuredActions; // 2 signature actions shown on Profile
  final bool hasCompletedInitialFaceSetup; // Free once on creation, 5000 pts after

  const AvatarConfig({
    this.gender = AvatarGender.female,
    this.hatId = 'none',
    this.topId = 'base',
    this.bottomId = 'base',
    this.shoesId = 'none',
    this.hairstyleIndex = 0,
    this.eyeStyleIndex = 0,
    this.mouthStyleIndex = 0,
    this.earStyleIndex = 0,
    this.hairColorIndex = 0,
    this.irisColorIndex = 0,
    this.skinPresetIndex = 1,
    this.skinGlow = 0.45,
    this.stageTheme = AvatarStageTheme.shoesLuxe,
    this.rimLightIntensity = 0.88,
    this.featuredActions = const [AvatarAction.idle, AvatarAction.wave],
    this.hasCompletedInitialFaceSetup = false,
  });

  bool hasSameFaceAppearance(AvatarConfig other) =>
      gender == other.gender &&
      hairstyleIndex == other.hairstyleIndex &&
      eyeStyleIndex == other.eyeStyleIndex &&
      mouthStyleIndex == other.mouthStyleIndex &&
      earStyleIndex == other.earStyleIndex &&
      hairColorIndex == other.hairColorIndex &&
      irisColorIndex == other.irisColorIndex &&
      skinPresetIndex == other.skinPresetIndex;

  AvatarConfig copyWith({
    AvatarGender? gender,
    String? hatId,
    String? topId,
    String? bottomId,
    String? shoesId,
    int? hairstyleIndex,
    int? eyeStyleIndex,
    int? mouthStyleIndex,
    int? earStyleIndex,
    int? hairColorIndex,
    int? irisColorIndex,
    int? skinPresetIndex,
    double? skinGlow,
    AvatarStageTheme? stageTheme,
    double? rimLightIntensity,
    List<AvatarAction>? featuredActions,
    bool? hasCompletedInitialFaceSetup,
  }) {
    return AvatarConfig(
      gender: gender ?? this.gender,
      hatId: hatId ?? this.hatId,
      topId: topId ?? this.topId,
      bottomId: bottomId ?? this.bottomId,
      shoesId: shoesId ?? this.shoesId,
      hairstyleIndex: hairstyleIndex ?? this.hairstyleIndex,
      eyeStyleIndex: eyeStyleIndex ?? this.eyeStyleIndex,
      mouthStyleIndex: mouthStyleIndex ?? this.mouthStyleIndex,
      earStyleIndex: earStyleIndex ?? this.earStyleIndex,
      hairColorIndex: hairColorIndex ?? this.hairColorIndex,
      irisColorIndex: irisColorIndex ?? this.irisColorIndex,
      skinPresetIndex: skinPresetIndex ?? this.skinPresetIndex,
      skinGlow: skinGlow ?? this.skinGlow,
      stageTheme: stageTheme ?? this.stageTheme,
      rimLightIntensity: rimLightIntensity ?? this.rimLightIntensity,
      featuredActions: featuredActions ?? this.featuredActions,
      hasCompletedInitialFaceSetup:
          hasCompletedInitialFaceSetup ?? this.hasCompletedInitialFaceSetup,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'gender': gender.name,
      'hatId': hatId,
      'topId': topId,
      'bottomId': bottomId,
      'shoesId': shoesId,
      'hairstyleIndex': hairstyleIndex,
      'eyeStyleIndex': eyeStyleIndex,
      'mouthStyleIndex': mouthStyleIndex,
      'earStyleIndex': earStyleIndex,
      'hairColorIndex': hairColorIndex,
      'irisColorIndex': irisColorIndex,
      'skinPresetIndex': skinPresetIndex,
      'skinGlow': double.parse(skinGlow.toStringAsFixed(2)),
      'stageTheme': stageTheme.name,
      'rimLightIntensity': double.parse(rimLightIntensity.toStringAsFixed(2)),
      'featuredActions': featuredActions.map((a) => a.name).toList(),
      'hasCompletedInitialFaceSetup': hasCompletedInitialFaceSetup,
    };
  }

  factory AvatarConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AvatarConfig();
    final rawActions = (json['featuredActions'] as List?)
            ?.map((e) => AvatarAction.values.firstWhere(
                  (v) => v.name == e.toString(),
                  orElse: () => AvatarAction.idle,
                ))
            .toList() ??
        const [AvatarAction.idle, AvatarAction.wave];

    return AvatarConfig(
      gender: AvatarGender.values.firstWhere(
        (v) => v.name == json['gender'],
        orElse: () => AvatarGender.female,
      ),
      hatId: (json['hatId'] as String?) ?? 'none',
      topId: (json['topId'] as String?) ?? 'base',
      bottomId: (json['bottomId'] as String?) ?? 'base',
      shoesId: (json['shoesId'] as String?) ?? 'none',
      hairstyleIndex: (json['hairstyleIndex'] as num?)?.toInt() ?? 0,
      eyeStyleIndex: (json['eyeStyleIndex'] as num?)?.toInt() ?? 0,
      mouthStyleIndex: (json['mouthStyleIndex'] as num?)?.toInt() ?? 0,
      earStyleIndex: (json['earStyleIndex'] as num?)?.toInt() ?? 0,
      hairColorIndex: (json['hairColorIndex'] as num?)?.toInt() ?? 0,
      irisColorIndex: (json['irisColorIndex'] as num?)?.toInt() ?? 0,
      skinPresetIndex: (json['skinPresetIndex'] as num?)?.toInt() ?? 1,
      skinGlow: ((json['skinGlow'] as num?)?.toDouble() ?? 0.45).clamp(0.0, 1.0),
      stageTheme: AvatarStageTheme.values.firstWhere(
        (v) => v.name == json['stageTheme'],
        orElse: () => AvatarStageTheme.shoesLuxe,
      ),
      rimLightIntensity:
          ((json['rimLightIntensity'] as num?)?.toDouble() ?? 0.88)
              .clamp(0.0, 1.0),
      featuredActions: rawActions.isEmpty
          ? const [AvatarAction.idle, AvatarAction.wave]
          : rawActions.take(2).toList(),
      hasCompletedInitialFaceSetup:
          (json['hasCompletedInitialFaceSetup'] as bool?) ?? false,
    );
  }
}

class AvatarColorOption {
  final String name;
  final Color? tintColor;
  final Color swatchColor;

  const AvatarColorOption({
    required this.name,
    required this.tintColor,
    required this.swatchColor,
  });
}

enum SkinTintMode { lighten, original, tint }

class AvatarSkinOption {
  final String name;
  final SkinTintMode mode;
  final Color? color;
  final double strength;
  final Color swatchColor;

  const AvatarSkinOption({
    required this.name,
    required this.mode,
    required this.color,
    required this.strength,
    required this.swatchColor,
  });
}
