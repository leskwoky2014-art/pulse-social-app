import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../models/avatar_catalog.dart';
import '../models/avatar_config.dart';

/// Real 2.5D articulated avatar renderer (9:16 aspect ratio) featuring:
/// - 4 luxury boutique stage backgrounds with a 7-second diagonal shimmer sweep
/// - Unmistakable Princess-Peach-inspired backlit warm golden Rim Light contour
///   (soft halo + crisp silhouette edge light + rounded 3D cheek key-light)
/// - Mix-and-match clothing, hair/eye/skin tinting, 5 smooth 60fps actions,
///   automatic blinking, and tap-to-react sparkles.
class Avatar25DView extends StatefulWidget {
  final AvatarConfig config;
  final AvatarAction action;
  final bool showStageBackground;
  final bool enableTapReaction;
  final double borderRadius;
  final double characterScale;
  final Alignment characterAlignment;
  final VoidCallback? onTap;

  const Avatar25DView({
    super.key,
    required this.config,
    this.action = AvatarAction.idle,
    this.showStageBackground = true,
    this.enableTapReaction = true,
    this.borderRadius = 20,
    this.characterScale = 1.0,
    this.characterAlignment = Alignment.center,
    this.onTap,
  });

  @override
  State<Avatar25DView> createState() => _Avatar25DViewState();
}

class _Avatar25DViewState extends State<Avatar25DView>
    with TickerProviderStateMixin {
  late final AnimationController _loopCtrl;
  late final AnimationController _blinkCtrl;
  late final AnimationController _shimmerCtrl;
  late final AnimationController _sparkCtrl;
  bool _tempJump = false;
  Offset _sparkOrigin = const Offset(0.5, 0.45);

  @override
  void initState() {
    super.initState();
    _loopCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    _blinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4600),
    )..repeat();

    // Every 7 seconds: 1.45s full top-to-bottom luxury shimmer sweeps the entire cover
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 7000),
    )..repeat();

    _sparkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _loopCtrl.dispose();
    _blinkCtrl.dispose();
    _shimmerCtrl.dispose();
    _sparkCtrl.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details, Size size) {
    widget.onTap?.call();
    if (!widget.enableTapReaction) return;
    setState(() {
      _sparkOrigin = Offset(
        (details.localPosition.dx / size.width).clamp(0.15, 0.85),
        (details.localPosition.dy / size.height).clamp(0.15, 0.85),
      );
      _tempJump = true;
    });
    _sparkCtrl.forward(from: 0.0);
    Future.delayed(const Duration(milliseconds: 950), () {
      if (mounted) setState(() => _tempJump = false);
    });
  }

  AvatarAction get _effectiveAction =>
      _tempJump ? AvatarAction.jump : widget.action;

  @override
  Widget build(BuildContext context) {
    final stageMeta = AvatarCatalog.stageMeta(widget.config.stageTheme);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return RepaintBoundary(
          child: GestureDetector(
            onTapDown: (d) => _handleTapDown(d, size),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(
                  widget.showStageBackground ? widget.borderRadius : 0),
              child: AnimatedBuilder(
                animation: Listenable.merge(
                    [_loopCtrl, _blinkCtrl, _shimmerCtrl, _sparkCtrl]),
                builder: (context, _) {
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      if (widget.showStageBackground)
                        _buildLuxuryStageBackground(stageMeta),
                      // Center 9:16 avatar stage cleanly inside container
                      Align(
                        alignment: widget.characterAlignment,
                        child: Transform.scale(
                          scale: widget.characterScale,
                          child: AspectRatio(
                            aspectRatio: 9 / 16,
                            child: LayoutBuilder(
                              builder: (ctx, rigBox) =>
                                  _buildLitCharacter(rigBox.biggest, stageMeta),
                            ),
                          ),
                        ),
                      ),
                      // Cinematic foreground sunlight wrap & drifting golden dust motes
                      if (widget.showStageBackground)
                        _buildForegroundAtmosphere(stageMeta),
                      // Subtle full-cover top-to-bottom luxury card sheen in sync with backdrop sweep
                      if (widget.showStageBackground)
                        _buildCoverShimmerOverlay(stageMeta, isForeground: true),
                      if (_sparkCtrl.isAnimating) _buildSparkles(size),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLuxuryStageBackground(StageBoutiqueMeta meta) {
    final double rimStr = widget.config.rimLightIntensity.clamp(0.0, 1.0);
    final double breath =
        0.88 + 0.12 * math.sin(_loopCtrl.value * math.pi * 2);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Real hand-drawn luxury boutique backdrop
        Image.asset(
          meta.assetPath,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
        // Cinematic cool-to-warm depth grade (recesses background so 2.5D character pops in 3D!)
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.08, -0.14),
              radius: 1.02,
              colors: [
                meta.sunbeamColor.withAlpha((rimStr * 28).round()),
                const Color(0xFF0A0E18).withAlpha(54),
                const Color(0xFF060912).withAlpha(132),
              ],
              stops: const [0.0, 0.56, 1.0],
            ),
          ),
        ),
        // Creamy f/1.4 golden bokeh depth-of-field orbs (pure Canvas radial shaders -> 60fps!)
        if (rimStr > 0.08)
          IgnorePointer(
            child: CustomPaint(
              painter: _CinematicBokehPainter(
                phase: _loopCtrl.value,
                intensity: rimStr,
                bokehWarmColor: meta.bokehWarmColor,
                highlightColor: meta.rimPrimaryColor,
              ),
            ),
          ),
        // Diagonal volumetric sunbeams & backlit golden sunburst core behind character's shoulders/hair
        if (rimStr > 0.08)
          IgnorePointer(
            child: CustomPaint(
              painter: _VolumetricLightRaysPainter(
                phase: _loopCtrl.value,
                intensity: rimStr * breath,
                sunbeamColor: meta.sunbeamColor,
                glowColor: meta.rimGlowColor,
              ),
            ),
          ),
        // Warm overhead chandelier & backlit golden aura hugging behind the character
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.14, -0.22),
              radius: 0.64,
              colors: [
                meta.rimPrimaryColor.withAlpha((rimStr * 125 * breath).round()),
                meta.rimGlowColor.withAlpha((rimStr * 98 * breath).round()),
                meta.rimGlowColor.withAlpha(0),
              ],
              stops: const [0.0, 0.36, 1.0],
            ),
          ),
        ),
        // Primary 7-second full top-to-bottom golden light sweep across the boutique stage
        _buildCoverShimmerOverlay(meta, isForeground: false),
      ],
    );
  }

  /// Delicate cinematic foreground atmospheric light-wrap & floating sunlit dust motes
  /// so the character sits naturally INSIDE the sunlit boutique rather than pasted on top.
  Widget _buildForegroundAtmosphere(StageBoutiqueMeta meta) {
    final double rimStr = widget.config.rimLightIntensity.clamp(0.0, 1.0);
    if (rimStr <= 0.08) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        painter: _ForegroundAtmospherePainter(
          phase: _loopCtrl.value,
          intensity: rimStr,
          sunbeamColor: meta.sunbeamColor,
          glowColor: meta.rimGlowColor,
          highlightColor: meta.rimPrimaryColor,
        ),
      ),
    );
  }

  /// Sweeps a full-width, softly angled luminous ribbon all the way from the very top
  /// edge (-1.65) to the very bottom edge (+1.65) of the Fashion Cover every 7 seconds.
  Widget _buildCoverShimmerOverlay(
    StageBoutiqueMeta meta, {
    required bool isForeground,
  }) {
    final p = _shimmerCtrl.value;
    // Active during the first ~21% (~1.47s) of each 7-second cycle
    if (p >= 0.21) return const SizedBox.shrink();
    final rawT = (p / 0.21).clamp(0.0, 1.0);
    final easedT = Curves.easeInOutCubic.transform(rawT);
    final sweepY = -1.68 + easedT * 3.36;

    // Rich beam over boutique backdrop + delicate silky foil sheen over the entire card
    final coreAlpha = isForeground ? 46 : 138;
    final edgeAlpha = isForeground ? 18 : 54;

    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(-0.32, sweepY - 0.36),
            end: Alignment(0.32, sweepY + 0.36),
            colors: [
              Colors.transparent,
              meta.rimPrimaryColor.withAlpha(edgeAlpha),
              Colors.white.withAlpha(coreAlpha),
              meta.rimPrimaryColor.withAlpha(edgeAlpha),
              Colors.transparent,
            ],
            stops: const [0.0, 0.32, 0.50, 0.68, 1.0],
          ),
        ),
      ),
    );
  }

  Widget _buildLitCharacter(Size size, StageBoutiqueMeta stageMeta) {
    final pose = _computePose(size);
    final rimStrength = widget.config.rimLightIntensity.clamp(0.0, 1.0);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Ground contact shadow + warm golden floor bounce anchoring feet to the boutique floor
        if (widget.showStageBackground)
          Align(
            alignment: const Alignment(0, 0.835),
            child: Transform.scale(
              scale: pose.shadowScale,
              child: Container(
                width: size.width * 0.56,
                height: size.height * 0.052,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: RadialGradient(
                    colors: [
                      Colors.black.withAlpha(148),
                      stageMeta.rimGlowColor
                          .withAlpha((rimStrength * 36).round()),
                      Colors.black.withAlpha(0),
                    ],
                    stops: const [0.0, 0.62, 1.0],
                  ),
                ),
              ),
            ),
          ),

        // CINEMATIC VOLUMETRIC RIM LIGHT LAYER 1: Single GPU-friendly wide golden-amber backlit bloom
        if (rimStrength > 0.05)
          Opacity(
            opacity: (rimStrength * 0.80).clamp(0.0, 0.90),
            child: Transform.translate(
              offset: const Offset(-3.2, -2.6),
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 7.4, sigmaY: 7.4),
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    stageMeta.rimGlowColor,
                    BlendMode.srcATop,
                  ),
                  child: _buildArticulatedBody(pose, isSilhouettePass: true),
                ),
              ),
            ),
          ),

        // CINEMATIC VOLUMETRIC RIM LIGHT LAYER 2: Zero-blur crisp sun-kissed champagne key rim (left-top)
        if (rimStrength > 0.05)
          Opacity(
            opacity: (rimStrength * 0.96).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: const Offset(-2.6, -2.0),
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(
                  stageMeta.rimPrimaryColor,
                  BlendMode.srcATop,
                ),
                child: _buildArticulatedBody(pose, isSilhouettePass: true),
              ),
            ),
          ),

        // CINEMATIC VOLUMETRIC RIM LIGHT LAYER 3: Zero-blur warm golden counter-rim on right cheek/hair edge
        if (rimStrength > 0.05)
          Opacity(
            opacity: (rimStrength * 0.72).clamp(0.0, 0.86),
            child: Transform.translate(
              offset: const Offset(2.2, -1.0),
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(
                  stageMeta.rimGlowColor,
                  BlendMode.srcATop,
                ),
                child: _buildArticulatedBody(pose, isSilhouettePass: true),
              ),
            ),
          ),

        // MAIN 2.5D ARTICULATED CHARACTER (with rounded 3D cheek & top warm key-light)
        _buildArticulatedBody(pose, isSilhouettePass: false, stageMeta: stageMeta),
      ],
    );
  }

  _RigPose _computePose(Size size) {
    final t = _loopCtrl.value;
    final act = _effectiveAction;
    const twoPi = math.pi * 2;

    double rootDy = 0.0;
    double rootScaleX = 1.0;
    double rootScaleY = 1.0;
    double rootRot = 0.0;
    double headRot = 0.0;
    double armLRot = 0.0;
    double armRRot = 0.0;
    double armLScale = 1.0;
    double armRScale = 1.0;
    double forearmLRot = 0.0;
    double forearmRRot = 0.0;
    double legLRot = 0.0;
    double legRRot = 0.0;
    double legLDy = 0.0;
    double legRDy = 0.0;
    double legLScale = 1.0;
    double legRScale = 1.0;
    double shoeLRot = 0.0;
    double shoeRRot = 0.0;
    double shoeLDy = 0.0;
    double shoeRDy = 0.0;
    double shoeLScale = 1.0;
    double shoeRScale = 1.0;
    double shadowScale = 1.0;

    switch (act) {
      case AvatarAction.idle:
        final s1 = math.sin(t * twoPi);
        final s2 = math.sin(t * twoPi * 0.5);
        rootDy = -size.height * 0.004 * (s1 + 1) * 0.5;
        rootScaleY = 1.0 + 0.008 * (s1 + 1) * 0.5;
        headRot = _deg(2.0 * s2);
        armLRot = _deg(2.8 * (s1 + 1) * 0.5);
        armRRot = _deg(-2.8 * (s1 + 1) * 0.5);
        break;

      case AvatarAction.wave:
        final s = math.sin(t * twoPi * 2);
        final wave = math.sin(t * twoPi * 4);
        rootRot = _deg(1.2 * s);
        rootDy = -size.height * 0.005 * (s + 1) * 0.5;
        headRot = _deg(4.2 * s);
        armLRot = _deg(96.0 + 12.0 * wave);
        armRRot = _deg(-5.0 - 3.0 * s);
        break;

      case AvatarAction.jump:
        final phase = (t * 2.5) % 1.0;
        final jumpCurve = math.sin(phase * math.pi);
        rootDy = -size.height * 0.058 * math.pow(jumpCurve, 1.3);
        rootScaleX = 1.0 + 0.04 * (1 - jumpCurve) - 0.02 * jumpCurve;
        rootScaleY = 1.0 - 0.04 * (1 - jumpCurve) + 0.03 * jumpCurve;
        headRot = _deg(-3.5 * jumpCurve);
        armLRot = _deg(8.0 + 88.0 * jumpCurve);
        armRRot = _deg(-8.0 - 88.0 * jumpCurve);
        legLRot = _deg(9.0 * jumpCurve);
        legRRot = _deg(-9.0 * jumpCurve);
        shoeLRot = _deg(-7.0 * jumpCurve);
        shoeRRot = _deg(7.0 * jumpCurve);
        shadowScale = 1.0 - 0.32 * jumpCurve;
        break;

      case AvatarAction.walk:
        // Lively 2.5D forward runway walk: bold leg stride, toe-lift shoe kick,
        // perspective depth scaling, counter-swinging arms & bouncy torso rhythm
        final phase = t * twoPi * 3;
        final s = math.sin(phase);
        final bounce = (math.sin(phase * 2 - math.pi * 0.5) + 1.0) * 0.5;
        final lStep = math.max(0.0, s);
        final rStep = math.max(0.0, -s);
        final lBack = rStep;
        final rBack = lStep;

        rootDy = -size.height * 0.022 * bounce;
        rootRot = _deg(2.6 * s);
        headRot = _deg(-3.6 * s);

        // Counter-swinging arms with subtle depth scale & relaxed elbow flex
        armLRot = _deg(4.0 - 15.0 * s);
        armRRot = _deg(-4.0 - 15.0 * s);
        armLScale = 1.0 - 0.06 * s;
        armRScale = 1.0 + 0.06 * s;
        forearmLRot = _deg(-10.0 * rStep);
        forearmRRot = _deg(10.0 * lStep);

        // Bold alternating forward stride + high lift + receding push-off
        legLDy = -size.height * 0.044 * math.pow(lStep, 0.85) +
            size.height * 0.012 * lBack;
        legRDy = -size.height * 0.044 * math.pow(rStep, 0.85) +
            size.height * 0.012 * rBack;
        legLScale = 1.0 + 0.14 * lStep - 0.11 * lBack;
        legRScale = 1.0 + 0.14 * rStep - 0.11 * rBack;
        legLRot = _deg(10.5 * lStep - 5.5 * lBack);
        legRRot = _deg(-10.5 * rStep + 5.5 * rBack);

        // Expressive unlocked shoe/ankle kick & forward toe lift
        shoeLDy = -size.height * 0.008 * lStep + size.height * 0.004 * lBack;
        shoeRDy = -size.height * 0.008 * rStep + size.height * 0.004 * rBack;
        shoeLScale = 1.0 + 0.08 * lStep - 0.05 * lBack;
        shoeRScale = 1.0 + 0.08 * rStep - 0.05 * rBack;
        shoeLRot = _deg(-9.5 * lStep + 6.0 * lBack);
        shoeRRot = _deg(9.5 * rStep - 6.0 * rBack);

        shadowScale = 0.94 + 0.11 * (1.0 - bounce);
        break;

      case AvatarAction.hips:
        // Confident hands-on-hips pose with smooth circular elbow pivot
        final s = math.sin(t * twoPi);
        rootDy = -size.height * 0.004 * (s + 1) * 0.5;
        rootRot = _deg(1.1 * s);
        headRot = _deg(3.2 * s);
        armLRot = _deg(16.0 + 1.5 * s);
        armRRot = _deg(-16.0 - 1.5 * s);
        forearmLRot = _deg(-74.0);
        forearmRRot = _deg(74.0);
        legLRot = _deg(7.5);
        legRRot = _deg(-7.5);
        break;
    }

    final blinkOp =
        (_blinkCtrl.value > 0.93 && _blinkCtrl.value < 0.97) ? 1.0 : 0.0;

    return _RigPose(
      rootDy: rootDy,
      rootScaleX: rootScaleX,
      rootScaleY: rootScaleY,
      rootRot: rootRot,
      headRot: headRot,
      armLRot: armLRot,
      armRRot: armRRot,
      armLScale: armLScale,
      armRScale: armRScale,
      forearmLRot: forearmLRot,
      forearmRRot: forearmRRot,
      legLRot: legLRot,
      legRRot: legRRot,
      legLDy: legLDy,
      legRDy: legRDy,
      legLScale: legLScale,
      legRScale: legRScale,
      shoeLRot: shoeLRot,
      shoeRRot: shoeRRot,
      shoeLDy: shoeLDy,
      shoeRDy: shoeRDy,
      shoeLScale: shoeLScale,
      shoeRScale: shoeRScale,
      shadowScale: shadowScale,
      blinkOp: blinkOp,
    );
  }

  Widget _buildArticulatedBody(
    _RigPose pose, {
    required bool isSilhouettePass,
    StageBoutiqueMeta? stageMeta,
  }) {
    final g = widget.config.gender;
    final hIdx = widget.config.hairstyleIndex.clamp(0, 2);
    final eyeIdx = widget.config.eyeStyleIndex.clamp(0, 2);
    final mouthIdx = widget.config.mouthStyleIndex.clamp(0, 2);
    final earIdx = widget.config.earStyleIndex.clamp(0, 1);
    final hairBack = AvatarCatalog.hairBackPath(g, hIdx);
    final hairBackMask = AvatarCatalog.hairBackMaskPath(g, hIdx);
    final eyesOverlay = AvatarCatalog.eyesOverlayPath(eyeIdx);
    final eyesSkinMask = AvatarCatalog.eyesSkinMaskPath(eyeIdx);
    final mouthOverlay = AvatarCatalog.mouthOverlayPath(mouthIdx);
    final mouthFgOverlay = AvatarCatalog.mouthFgOverlayPath(mouthIdx);
    final earsOverlay = AvatarCatalog.earsOverlayPath(earIdx);
    final earsSkinMask = AvatarCatalog.earsSkinMaskPath(earIdx);
    final hairTint = _safeHairColor(widget.config.hairColorIndex).tintColor;
    final irisTint = _safeIrisColor(widget.config.irisColorIndex).tintColor;
    final skinOpt = _safeSkinOption(widget.config.skinPresetIndex);
    final glow = widget.config.skinGlow;
    final rimStr = widget.config.rimLightIntensity;

    Widget buildLeg({
      required bool isLeft,
      required double dy,
      required double rot,
      required double scale,
      required double shoeDy,
      required double shoeRot,
      required double shoeScale,
    }) {
      final hipAlign = isLeft
          ? const Alignment(-0.132, 0.376)
          : const Alignment(0.132, 0.376);
      final ankleAlign = isLeft
          ? const Alignment(-0.150, 0.680)
          : const Alignment(0.150, 0.680);
      final shoePath = AvatarCatalog.outfitPath(
          g, widget.config.shoesId, isLeft ? 'shoe_l.png' : 'shoe_r.png');
      return Transform(
        alignment: hipAlign,
        transform: Matrix4.identity()
          ..translateByDouble(0.0, dy, 0.0, 1.0)
          ..rotateZ(rot)
          ..scaleByDouble(scale, scale, 1.0, 1.0),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _asset(AvatarCatalog.rigPath(
                g, isLeft ? 'leg_left.png' : 'leg_right.png')),
            if (!isSilhouettePass)
              _skinMask(
                  AvatarCatalog.rigPath(
                      g, isLeft ? 'skin_legl.png' : 'skin_legr.png'),
                  skinOpt,
                  glow),
            if (shoePath != null)
              Transform(
                alignment: ankleAlign,
                transform: Matrix4.identity()
                  ..translateByDouble(0.0, shoeDy, 0.0, 1.0)
                  ..rotateZ(shoeRot)
                  ..scaleByDouble(shoeScale, shoeScale, 1.0, 1.0),
                child: _asset(shoePath),
              ),
            _optAsset(AvatarCatalog.outfitPath(g, widget.config.bottomId,
                isLeft ? 'bottom_leg_l.png' : 'bottom_leg_r.png')),
          ],
        ),
      );
    }

    final leftLeg = buildLeg(
      isLeft: true,
      dy: pose.legLDy,
      rot: pose.legLRot,
      scale: pose.legLScale,
      shoeDy: pose.shoeLDy,
      shoeRot: pose.shoeLRot,
      shoeScale: pose.shoeLScale,
    );
    final rightLeg = buildLeg(
      isLeft: false,
      dy: pose.legRDy,
      rot: pose.legRRot,
      scale: pose.legRScale,
      shoeDy: pose.shoeRDy,
      shoeRot: pose.shoeRRot,
      shoeScale: pose.shoeRScale,
    );
    final leftInFront = pose.legLScale >= pose.legRScale;

    return Transform(
      alignment: const Alignment(0.0, 0.808),
      transform: Matrix4.identity()
        ..translateByDouble(0.0, pose.rootDy, 0.0, 1.0)
        ..rotateZ(pose.rootRot)
        ..scaleByDouble(pose.rootScaleX, pose.rootScaleY, 1.0, 1.0),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 0. Flowing Back Hair (for long hairstyles, renders cleanly behind arms & torso!)
          if (hairBack != null)
            Transform(
              alignment: const Alignment(0.0, -0.074),
              transform: Matrix4.identity()..rotateZ(pose.headRot),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _asset(hairBack),
                  if (!isSilhouettePass &&
                      hairTint != null &&
                      hairBackMask != null)
                    Opacity(
                      opacity: 0.92,
                      child: ColorFiltered(
                        colorFilter:
                            ColorFilter.mode(hairTint, BlendMode.modulate),
                        child: _asset(hairBackMask),
                      ),
                    ),
                ],
              ),
            ),

          // 1. Limbs (render forward-striding leg in front for crisp 2.5D depth)
          if (leftInFront) ...[rightLeg, leftLeg] else ...[leftLeg, rightLeg],
          _buildArticulatedArm(
            isLeft: true,
            shoulderAlign: const Alignment(-0.222, 0.014),
            elbowNorm: const Offset(0.328, 0.578),
            upperRot: pose.armLRot,
            armScale: pose.armLScale,
            forearmRot: pose.forearmLRot,
            armPath: AvatarCatalog.rigPath(g, 'arm_left.png'),
            skinPath: AvatarCatalog.rigPath(g, 'skin_arml.png'),
            sleevePath: AvatarCatalog.outfitPath(
                g, widget.config.topId, 'top_sleeve_l.png'),
            skinOpt: skinOpt,
            glow: glow,
            isSilhouettePass: isSilhouettePass,
          ),
          _buildArticulatedArm(
            isLeft: false,
            shoulderAlign: const Alignment(0.222, 0.014),
            elbowNorm: const Offset(0.672, 0.578),
            upperRot: pose.armRRot,
            armScale: pose.armRScale,
            forearmRot: pose.forearmRRot,
            armPath: AvatarCatalog.rigPath(g, 'arm_right.png'),
            skinPath: AvatarCatalog.rigPath(g, 'skin_armr.png'),
            sleevePath: AvatarCatalog.outfitPath(
                g, widget.config.topId, 'top_sleeve_r.png'),
            skinOpt: skinOpt,
            glow: glow,
            isSilhouettePass: isSilhouettePass,
          ),

          // 2. Torso (skip interior clothing layers during silhouette Rim Light pass for 2x GPU speed)
          Stack(
            fit: StackFit.expand,
            children: [
              _asset(AvatarCatalog.rigPath(g, 'torso.png')),
              if (!isSilhouettePass)
                _skinMask(
                    AvatarCatalog.rigPath(g, 'skin_torso.png'), skinOpt, glow),
              if (!isSilhouettePass || widget.config.bottomId == 'o1')
                _optAsset(AvatarCatalog.outfitPath(
                    g, widget.config.bottomId, 'bottom_waist.png')),
              if (!isSilhouettePass)
                _optAsset(AvatarCatalog.outfitPath(
                    g, widget.config.topId, 'top_torso.png')),
              if (!isSilhouettePass)
                _optAsset(AvatarCatalog.outfitPath(
                    g, widget.config.bottomId, 'overalls_bib.png')),
            ],
          ),

          // 3. Head + Single-Pass Unified Skin Tint + Princess-Peach Rounded Cheek Warm Key-Light
          Transform(
            alignment: const Alignment(0.0, -0.074),
            transform: Matrix4.identity()..rotateZ(pose.headRot),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Base peach head + peach elf ears + peach eye/mouth base patches composed BEFORE skin tint!
                _asset(AvatarCatalog.headPath(g, hIdx)),
                if (earsOverlay != null) _asset(earsOverlay),
                if (!isSilhouettePass && eyesOverlay != null)
                  _asset(eyesOverlay),
                if (!isSilhouettePass && mouthOverlay != null)
                  _asset(mouthOverlay),
                // ONE unified single-pass skin tint over merged [skin_head, skin_ears, skin_eyes] -> ZERO seams, ZERO raccoon rings!
                if (!isSilhouettePass)
                  _skinMaskGroup(
                    [
                      AvatarCatalog.skinHeadPath(g, hIdx),
                      if (earsSkinMask != null) earsSkinMask,
                      if (eyesSkinMask != null) eyesSkinMask,
                    ],
                    skinOpt,
                    glow,
                  ),
                // Post-skin vibrant mouth foreground (pink tongue, white teeth, crisp lip line)
                if (!isSilhouettePass && mouthFgOverlay != null)
                  _asset(mouthFgOverlay),
                // Soft Princess-Peach warm 3D cheek & forehead luminous key-light clipped strictly to face skin!
                if (!isSilhouettePass && stageMeta != null && rimStr > 0.05)
                  Opacity(
                    opacity: (rimStr * 0.48).clamp(0.0, 0.60),
                    child: ShaderMask(
                      blendMode: BlendMode.srcATop,
                      shaderCallback: (bounds) => RadialGradient(
                        center: const Alignment(-0.28, -0.20),
                        radius: 0.56,
                        colors: [
                          stageMeta.rimPrimaryColor,
                          stageMeta.keyLightColor,
                          stageMeta.rimGlowColor.withAlpha(105),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.34, 0.70, 1.0],
                      ).createShader(bounds),
                      child: _asset(AvatarCatalog.skinHeadPath(g, hIdx)),
                    ),
                  ),
                if (!isSilhouettePass && hairTint != null)
                  Opacity(
                    opacity: 0.92,
                    child: ColorFiltered(
                      colorFilter:
                          ColorFilter.mode(hairTint, BlendMode.modulate),
                      child: _asset(AvatarCatalog.hairMaskPath(g, hIdx)),
                    ),
                  ),
                // Sunlit hair-crown golden sheen clipped strictly to hair silhouette (cinematic backlit hair glow!)
                if (!isSilhouettePass && stageMeta != null && rimStr > 0.08)
                  Opacity(
                    opacity: (rimStr * 0.34).clamp(0.0, 0.42),
                    child: ShaderMask(
                      blendMode: BlendMode.srcATop,
                      shaderCallback: (bounds) => LinearGradient(
                        begin: const Alignment(-0.85, -0.95),
                        end: const Alignment(0.55, 0.35),
                        colors: [
                          stageMeta.rimPrimaryColor,
                          stageMeta.rimGlowColor.withAlpha(140),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.42, 0.85],
                      ).createShader(bounds),
                      child: _asset(AvatarCatalog.hairMaskPath(g, hIdx)),
                    ),
                  ),
                if (!isSilhouettePass && irisTint != null)
                  Opacity(
                    opacity: 0.86,
                    child: ColorFiltered(
                      colorFilter:
                          ColorFilter.mode(irisTint, BlendMode.modulate),
                      child: _asset(AvatarCatalog.irisMaskPath(g, eyeIdx)),
                    ),
                  ),
                if (!isSilhouettePass && pose.blinkOp > 0)
                  Opacity(
                    opacity: pose.blinkOp,
                    child: _asset(AvatarCatalog.rigPath(g, 'blink.png')),
                  ),
                _optAsset(AvatarCatalog.outfitPath(
                    g, widget.config.hatId, 'hat.png')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArticulatedArm({
    required bool isLeft,
    required Alignment shoulderAlign,
    required Offset elbowNorm,
    required double upperRot,
    required double armScale,
    required double forearmRot,
    required String armPath,
    required String skinPath,
    required String? sleevePath,
    required AvatarSkinOption skinOpt,
    required double glow,
    required bool isSilhouettePass,
  }) {
    Widget armStack() => Stack(
          fit: StackFit.expand,
          children: [
            _asset(armPath),
            if (!isSilhouettePass) _skinMask(skinPath, skinOpt, glow),
            _optAsset(sleevePath),
          ],
        );

    final elbowAlign = Alignment(elbowNorm.dx * 2 - 1, elbowNorm.dy * 2 - 1);

    return Transform(
      alignment: shoulderAlign,
      transform: Matrix4.identity()
        ..rotateZ(upperRot)
        ..scaleByDouble(armScale, armScale, 1.0, 1.0),
      child: forearmRot.abs() < 0.001
          ? armStack()
          : Stack(
              fit: StackFit.expand,
              children: [
                // Upper arm clipped perpendicular to arm axis with circular elbow dome
                ClipPath(
                  clipper: _RoundedElbowClipper(
                    elbowNorm: elbowNorm,
                    isLeft: isLeft,
                    isUpperArm: true,
                  ),
                  child: armStack(),
                ),
                // Forearm pivots around the exact same elbow circle center -> zero sharp corners!
                Transform(
                  alignment: elbowAlign,
                  transform: Matrix4.identity()..rotateZ(forearmRot),
                  child: ClipPath(
                    clipper: _RoundedElbowClipper(
                      elbowNorm: elbowNorm,
                      isLeft: isLeft,
                      isUpperArm: false,
                    ),
                    child: armStack(),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _asset(String path) => Image.asset(
        path,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
      );

  Widget _optAsset(String? path) =>
      path == null ? const SizedBox.shrink() : _asset(path);

  Widget _skinMask(String path, AvatarSkinOption opt, double glow) =>
      _skinMaskGroup([path], opt, glow);

  /// Applies ONE single Opacity + ColorFiltered skin tint across merged skin masks
  /// so adjacent face/eyelid/ear masks blend with ZERO 1px seam and ZERO double-tinting!
  Widget _skinMaskGroup(
      List<String> paths, AvatarSkinOption opt, double glow) {
    if (paths.isEmpty) return const SizedBox.shrink();
    if (opt.mode == SkinTintMode.original && glow <= 0.05) {
      return const SizedBox.shrink();
    }
    final child = paths.length == 1
        ? _asset(paths.first)
        : Stack(
            fit: StackFit.expand,
            children: paths.map(_asset).toList(),
          );
    if (opt.mode == SkinTintMode.tint && opt.color != null) {
      return Opacity(
        opacity: opt.strength,
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(opt.color!, BlendMode.modulate),
          child: child,
        ),
      );
    }
    final alpha = opt.mode == SkinTintMode.lighten
        ? (opt.strength + glow * 0.18).clamp(0.0, 0.65)
        : (glow * 0.34).clamp(0.0, 0.4);
    return Opacity(
      opacity: alpha,
      child: ColorFiltered(
        colorFilter:
            const ColorFilter.mode(Color(0xFFFFF5EE), BlendMode.srcATop),
        child: child,
      ),
    );
  }

  Widget _buildSparkles(Size size) {
    final v = _sparkCtrl.value;
    final opacity = (v < 0.25 ? v / 0.25 : (1.0 - v) / 0.75).clamp(0.0, 1.0);
    const icons = ['✨', '💛', '⭐'];
    return IgnorePointer(
      child: Stack(
        children: List.generate(icons.length, (i) {
          final dx = _sparkOrigin.dx * size.width + (i - 1) * 22.0;
          final dy = _sparkOrigin.dy * size.height - 10.0 - v * 58.0;
          return Positioned(
            left: dx - 10,
            top: dy - 10,
            child: Opacity(
              opacity: opacity,
              child: Text(icons[i], style: const TextStyle(fontSize: 18)),
            ),
          );
        }),
      ),
    );
  }

  double _deg(double d) => d * math.pi / 180.0;

  AvatarColorOption _safeHairColor(int idx) => AvatarCatalog
      .hairColors[idx.clamp(0, AvatarCatalog.hairColors.length - 1)];

  AvatarColorOption _safeIrisColor(int idx) => AvatarCatalog
      .irisColors[idx.clamp(0, AvatarCatalog.irisColors.length - 1)];

  AvatarSkinOption _safeSkinOption(int idx) => AvatarCatalog
      .skinOptions[idx.clamp(0, AvatarCatalog.skinOptions.length - 1)];
}

class _RigPose {
  final double rootDy, rootScaleX, rootScaleY, rootRot, headRot;
  final double armLRot, armRRot, armLScale, armRScale, forearmLRot, forearmRRot;
  final double legLRot, legRRot, legLDy, legRDy, legLScale, legRScale;
  final double shoeLRot, shoeRRot, shoeLDy, shoeRDy, shoeLScale, shoeRScale;
  final double shadowScale, blinkOp;

  const _RigPose({
    required this.rootDy,
    required this.rootScaleX,
    required this.rootScaleY,
    required this.rootRot,
    required this.headRot,
    required this.armLRot,
    required this.armRRot,
    required this.armLScale,
    required this.armRScale,
    required this.forearmLRot,
    required this.forearmRRot,
    required this.legLRot,
    required this.legRRot,
    required this.legLDy,
    required this.legRDy,
    required this.legLScale,
    required this.legRScale,
    required this.shoeLRot,
    required this.shoeRRot,
    required this.shoeLDy,
    required this.shoeRDy,
    required this.shoeLScale,
    required this.shoeRScale,
    required this.shadowScale,
    required this.blinkOp,
  });
}

/// Clips an arm perpendicular to its natural A-pose axis with a circular cap centered
/// on the exact elbow pivot, so bending the forearm creates a silky-smooth cartoon elbow
/// with zero poking corners across Chrome, iOS, and Android.
class _RoundedElbowClipper extends CustomClipper<Path> {
  final Offset elbowNorm;
  final bool isLeft;
  final bool isUpperArm;

  const _RoundedElbowClipper({
    required this.elbowNorm,
    required this.isLeft,
    required this.isUpperArm,
  });

  @override
  Path getClip(Size size) {
    final ex = elbowNorm.dx * size.width;
    final ey = elbowNorm.dy * size.height;

    // Unit vector pointing from shoulder -> hand along the arm centerline
    final double ux = isLeft ? -0.518 : 0.518;
    const double uy = 0.855;
    // Perpendicular unit vector across arm thickness
    const double px = -uy;
    final double py = ux;

    final double dir = isUpperArm ? -1.0 : 1.0;
    final double span = math.max(size.width, size.height);
    final double capRadius = size.width * 0.044;

    final p1 = Offset(ex + px * span, ey + py * span);
    final p2 = Offset(ex - px * span, ey - py * span);
    final p3 = Offset(p2.dx + ux * dir * span, p2.dy + uy * dir * span);
    final p4 = Offset(p1.dx + ux * dir * span, p1.dy + uy * dir * span);

    final path = Path()..fillType = PathFillType.nonZero;
    // Keep strictly clockwise winding (matching addOval) so nonZero fill is always a solid union
    if (dir > 0) {
      path
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p3.dx, p3.dy)
        ..lineTo(p4.dx, p4.dy)
        ..close();
    } else {
      path
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(p4.dx, p4.dy)
        ..lineTo(p3.dx, p3.dy)
        ..lineTo(p2.dx, p2.dy)
        ..close();
    }
    path.addOval(Rect.fromCircle(center: Offset(ex, ey), radius: capRadius));
    return path;
  }

  @override
  bool shouldReclip(covariant _RoundedElbowClipper oldClipper) =>
      oldClipper.elbowNorm != elbowNorm ||
      oldClipper.isLeft != isLeft ||
      oldClipper.isUpperArm != isUpperArm;
}

/// Creamy f/1.4 golden bokeh depth-of-field orbs painted purely with fast radial shaders
/// (zero expensive ImageFilter.blur cost -> locked 60fps on iOS, Android & Chrome).
class _CinematicBokehPainter extends CustomPainter {
  final double phase;
  final double intensity;
  final Color bokehWarmColor;
  final Color highlightColor;

  const _CinematicBokehPainter({
    required this.phase,
    required this.intensity,
    required this.bokehWarmColor,
    required this.highlightColor,
  });

  // (nx, ny, radiusFactor, alphaFactor, speedMul, phaseOffset, isWarmCore)
  static const List<List<double>> _orbs = [
    // Lower-left creamy bokeh cluster (inspired by warm golden city-light bokeh)
    [0.10, 0.60, 0.088, 0.42, 1.0, 0.10, 1.0],
    [0.21, 0.66, 0.064, 0.52, 1.0, 0.42, 0.0],
    [0.06, 0.72, 0.072, 0.38, 1.0, 0.73, 1.0],
    [0.28, 0.74, 0.048, 0.46, 1.0, 0.25, 0.0],
    [0.15, 0.80, 0.056, 0.34, 1.0, 0.88, 1.0],
    // Mid-right boutique chandelier bokeh pearls
    [0.86, 0.54, 0.082, 0.38, 1.0, 0.31, 1.0],
    [0.77, 0.62, 0.052, 0.48, 1.0, 0.64, 0.0],
    [0.92, 0.68, 0.066, 0.36, 1.0, 0.17, 1.0],
    [0.82, 0.75, 0.044, 0.42, 1.0, 0.52, 0.0],
    // High soft sunlight bokeh halos near upper frame
    [0.16, 0.20, 0.095, 0.30, 1.0, 0.05, 0.0],
    [0.29, 0.14, 0.058, 0.36, 1.0, 0.49, 1.0],
    [0.84, 0.19, 0.074, 0.28, 1.0, 0.78, 0.0],
    [0.72, 0.27, 0.042, 0.32, 1.0, 0.37, 1.0],
    // Delicate mid-frame depth accents
    [0.14, 0.43, 0.038, 0.36, 1.0, 0.61, 0.0],
    [0.88, 0.39, 0.036, 0.34, 1.0, 0.92, 1.0],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final double baseDim = math.min(size.width, size.height);
    const double twoPi = math.pi * 2;

    for (final orb in _orbs) {
      final double nx = orb[0];
      final double ny = orb[1];
      final double r = baseDim * orb[2];
      final double baseAlpha = orb[3];
      final double pOff = orb[5];
      final bool isWarm = orb[6] > 0.5;

      final double wave = math.sin((phase + pOff) * twoPi);
      final double driftX = math.cos((phase + pOff * 1.3) * twoPi) * r * 0.16;
      final double driftY = wave * r * 0.22;
      final double pulse = 0.80 + 0.20 * (wave * 0.5 + 0.5);
      final double alpha = (baseAlpha * intensity * pulse).clamp(0.0, 0.72);

      final Offset center = Offset(nx * size.width + driftX, ny * size.height + driftY);
      final Color coreColor = isWarm ? bokehWarmColor : highlightColor;
      final Rect rect = Rect.fromCircle(center: center, radius: r);

      // Anamorphic lens bokeh disc: luminous soft core + delicate bright aperture rim
      final Paint paint = Paint()
        ..blendMode = BlendMode.screen
        ..shader = ui.Gradient.radial(
          center,
          r,
          [
            coreColor.withAlpha((alpha * 175).round()),
            coreColor.withAlpha((alpha * 120).round()),
            highlightColor.withAlpha((alpha * 165).round()),
            coreColor.withAlpha(0),
          ],
          const [0.0, 0.58, 0.80, 1.0],
        );
      canvas.drawOval(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CinematicBokehPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.intensity != intensity ||
      oldDelegate.bokehWarmColor != bokehWarmColor ||
      oldDelegate.highlightColor != highlightColor;
}

/// Diagonal volumetric golden sunbeams streaming down from upper-left across the stage,
/// giving dramatic anime film-still depth & atmospheric backlight.
class _VolumetricLightRaysPainter extends CustomPainter {
  final double phase;
  final double intensity;
  final Color sunbeamColor;
  final Color glowColor;

  const _VolumetricLightRaysPainter({
    required this.phase,
    required this.intensity,
    required this.sunbeamColor,
    required this.glowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final double w = size.width;
    final double h = size.height;
    final double sway = math.sin(phase * math.pi * 2) * 0.025;

    // 4 soft diagonal volumetric god-ray shafts
    final List<List<double>> rays = [
      // [topStartX, topEndX, bottomStartX, bottomEndX, opacity]
      [-0.18, 0.14, 0.24 + sway, 0.62 + sway, 0.22],
      [0.06, 0.28, 0.46 - sway, 0.78 - sway, 0.16],
      [0.24, 0.44, 0.66 + sway * 0.7, 0.98 + sway * 0.7, 0.13],
      [-0.26, -0.02, 0.04 - sway * 0.6, 0.34 - sway * 0.6, 0.14],
    ];

    for (final ray in rays) {
      final double alpha = (ray[4] * intensity).clamp(0.0, 0.35);
      final Path path = Path()
        ..moveTo(w * ray[0], -h * 0.05)
        ..lineTo(w * ray[1], -h * 0.05)
        ..lineTo(w * ray[3], h * 0.88)
        ..lineTo(w * ray[2], h * 0.88)
        ..close();

      final Paint paint = Paint()
        ..blendMode = BlendMode.screen
        ..shader = ui.Gradient.linear(
          Offset(w * ((ray[0] + ray[1]) * 0.5), 0),
          Offset(w * ((ray[2] + ray[3]) * 0.5), h * 0.86),
          [
            sunbeamColor.withAlpha((alpha * 255).round()),
            glowColor.withAlpha((alpha * 140).round()),
            glowColor.withAlpha(0),
          ],
          const [0.0, 0.52, 1.0],
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VolumetricLightRaysPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.intensity != intensity ||
      oldDelegate.sunbeamColor != sunbeamColor ||
      oldDelegate.glowColor != glowColor;
}

/// Foreground atmospheric light-wrap & gently drifting golden sunlit dust motes
/// tying the character seamlessly into the stage illumination.
class _ForegroundAtmospherePainter extends CustomPainter {
  final double phase;
  final double intensity;
  final Color sunbeamColor;
  final Color glowColor;
  final Color highlightColor;

  const _ForegroundAtmospherePainter({
    required this.phase,
    required this.intensity,
    required this.sunbeamColor,
    required this.glowColor,
    required this.highlightColor,
  });

  // (baseX, baseY, sizePx, phaseOffset, driftScale)
  static const List<List<double>> _motes = [
    [0.18, 0.22, 2.2, 0.05, 1.0],
    [0.34, 0.31, 1.7, 0.28, 0.8],
    [0.74, 0.26, 2.0, 0.51, 1.1],
    [0.83, 0.42, 1.6, 0.72, 0.9],
    [0.24, 0.54, 2.4, 0.19, 1.2],
    [0.68, 0.58, 1.8, 0.63, 0.85],
    [0.14, 0.72, 2.1, 0.41, 1.0],
    [0.79, 0.74, 2.3, 0.85, 1.15],
    [0.44, 0.16, 1.5, 0.33, 0.75],
    [0.61, 0.38, 1.6, 0.94, 0.9],
    [0.30, 0.81, 1.8, 0.12, 0.85],
    [0.88, 0.60, 1.5, 0.57, 0.8],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final double w = size.width;
    final double h = size.height;
    const double twoPi = math.pi * 2;

    // 1. Whisper-soft upper-left sunlight air-wrap tying character into the room
    final Paint wrapPaint = Paint()
      ..blendMode = BlendMode.screen
      ..shader = ui.Gradient.radial(
        Offset(w * 0.12, h * 0.12),
        math.max(w, h) * 0.68,
        [
          sunbeamColor.withAlpha((intensity * 52).round().clamp(0, 255)),
          glowColor.withAlpha((intensity * 22).round().clamp(0, 255)),
          glowColor.withAlpha(0),
        ],
        const [0.0, 0.45, 1.0],
      );
    canvas.drawRect(Offset.zero & size, wrapPaint);

    // 2. Subtle warm lens-flare kiss near upper-left shoulder/hair crown
    final double flarePulse = 0.82 + 0.18 * math.sin(phase * twoPi);
    final Offset flareCenter = Offset(w * 0.24, h * 0.30);
    final double flareRadius = math.min(w, h) * 0.30;
    final Paint flarePaint = Paint()
      ..blendMode = BlendMode.screen
      ..shader = ui.Gradient.radial(
        flareCenter,
        flareRadius,
        [
          highlightColor
              .withAlpha((intensity * 48 * flarePulse).round().clamp(0, 255)),
          glowColor
              .withAlpha((intensity * 20 * flarePulse).round().clamp(0, 255)),
          glowColor.withAlpha(0),
        ],
        const [0.0, 0.44, 1.0],
      );
    canvas.drawCircle(flareCenter, flareRadius, flarePaint);

    // 3. Drifting golden sunlit dust motes
    for (final m in _motes) {
      final double t = (phase + m[3]) % 1.0;
      final double fade = math.sin(t * math.pi).clamp(0.0, 1.0);
      final double dx = math.sin((phase + m[3]) * twoPi) * 10.0 * m[4];
      final double dy = -t * h * 0.10 * m[4];
      final Offset pos = Offset(w * m[0] + dx, h * m[1] + dy);
      final double r = m[2];
      final int coreAlpha = (fade * intensity * 215).round().clamp(0, 255);
      final int haloAlpha = (fade * intensity * 95).round().clamp(0, 255);

      final Paint haloPaint = Paint()
        ..blendMode = BlendMode.screen
        ..shader = ui.Gradient.radial(
          pos,
          r * 3.4,
          [
            highlightColor.withAlpha(haloAlpha),
            glowColor.withAlpha(0),
          ],
        );
      canvas.drawCircle(pos, r * 3.4, haloPaint);

      final Paint corePaint = Paint()
        ..blendMode = BlendMode.screen
        ..color = highlightColor.withAlpha(coreAlpha);
      canvas.drawCircle(pos, r, corePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ForegroundAtmospherePainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.intensity != intensity ||
      oldDelegate.sunbeamColor != sunbeamColor ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.highlightColor != highlightColor;
}
