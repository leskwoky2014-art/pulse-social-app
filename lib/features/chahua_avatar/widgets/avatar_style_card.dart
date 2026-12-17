import 'dart:async';
import 'package:flutter/material.dart';
import '../models/avatar_catalog.dart';
import '../models/avatar_config.dart';
import 'avatar_25d_view.dart';

/// Drop-in dark-neon "時尚風格欄" card for [ProfileScreen] & [OtherUserProfileScreen].
/// Shows the user's 2.5D avatar inside their chosen luxury boutique with 7-second shimmer,
/// Princess-Peach warm Rim Light, and automatic cycling of their 2 signature actions.
class AvatarStyleCard extends StatefulWidget {
  final AvatarConfig config;
  final bool isOwnProfile;
  final String? title;
  final VoidCallback? onEditTap;
  final double height;

  const AvatarStyleCard({
    super.key,
    required this.config,
    this.isOwnProfile = false,
    this.title,
    this.onEditTap,
    this.height = 360,
  });

  @override
  State<AvatarStyleCard> createState() => _AvatarStyleCardState();
}

class _AvatarStyleCardState extends State<AvatarStyleCard> {
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);

  Timer? _cycleTimer;
  int _actionIdx = 0;

  List<AvatarAction> get _actions => widget.config.featuredActions.isEmpty
      ? const [AvatarAction.idle, AvatarAction.wave]
      : widget.config.featuredActions;

  @override
  void initState() {
    super.initState();
    _scheduleNextCycle();
  }

  @override
  void didUpdateWidget(covariant AvatarStyleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config.featuredActions != widget.config.featuredActions) {
      _actionIdx = 0;
      _scheduleNextCycle();
    }
  }

  /// Alternates Action 1 (1 second) and Action 2 (3 seconds) for lively rhythm.
  void _scheduleNextCycle() {
    _cycleTimer?.cancel();
    if (_actions.length <= 1) return;
    final slot = _actionIdx % _actions.length;
    final waitSeconds = slot == 0 ? 1 : 3;
    _cycleTimer = Timer(Duration(seconds: waitSeconds), () {
      if (!mounted || _actions.length <= 1) return;
      setState(() => _actionIdx = (_actionIdx + 1) % _actions.length);
      _scheduleNextCycle();
    });
  }

  @override
  void dispose() {
    _cycleTimer?.cancel();
    super.dispose();
  }

  void _nextAction() {
    if (_actions.length <= 1) return;
    setState(() => _actionIdx = (_actionIdx + 1) % _actions.length);
    _scheduleNextCycle();
  }

  @override
  Widget build(BuildContext context) {
    final currentAction = _actions[_actionIdx % _actions.length];

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFF070C14),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _neonCyan.withAlpha(140), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: _neonCyan.withAlpha(45),
            blurRadius: 18,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Avatar25DView(
            config: widget.config,
            action: currentAction,
            showStageBackground: true,
            enableTapReaction: true,
            borderRadius: 21,
            onTap: _nextAction,
          ),

          // Top neon title & edit pill
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.title ?? '時尚封面',
                  style: TextStyle(
                    color: _neonCyan,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    shadows: [
                      Shadow(color: _neonCyan.withAlpha(180), blurRadius: 10),
                    ],
                  ),
                ),
                if (widget.isOwnProfile && widget.onEditTap != null)
                  GestureDetector(
                    onTap: widget.onEditTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(155),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _neonYellow, width: 1.1),
                        boxShadow: [
                          BoxShadow(
                            color: _neonYellow.withAlpha(70),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: const Text(
                        '換裝造型',
                        style: TextStyle(
                          color: _neonYellow,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                else
                  GestureDetector(
                    onTap: _nextAction,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(145),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                            color: _neonCyan.withAlpha(140), width: 1),
                      ),
                      child: Text(
                        '${AvatarCatalog.actionLabel(currentAction)} ・ 點擊互動',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Bottom dot indicator
          if (_actions.length > 1)
            Positioned(
              bottom: 10,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_actions.length, (i) {
                  final active = i == (_actionIdx % _actions.length);
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 20 : 6,
                    height: 5,
                    decoration: BoxDecoration(
                      color: active ? _neonCyan : Colors.white.withAlpha(110),
                      borderRadius: BorderRadius.circular(99),
                      boxShadow: active
                          ? [BoxShadow(color: _neonCyan.withAlpha(160), blurRadius: 6)]
                          : null,
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }
}

/// Self-contained 412px narrow-column 2.5D Fashion Cover pane designed for
/// [ProfileScreen] & [OtherUserProfileScreen].
/// Runs its own lightweight 1s/3s showcase action alternation timer so parent
/// profile screens never rebuild when the avatar switches poses.
class AvatarProfileCoverPane extends StatefulWidget {
  final AvatarConfig config;
  final double height;
  final double borderRadius;
  final Color borderColor;
  final Widget? topOverlay;
  final Widget? bottomOverlay;

  const AvatarProfileCoverPane({
    super.key,
    required this.config,
    this.height = 412,
    this.borderRadius = 14,
    this.borderColor = const Color(0x4700E5FF),
    this.topOverlay,
    this.bottomOverlay,
  });

  @override
  State<AvatarProfileCoverPane> createState() => _AvatarProfileCoverPaneState();
}

class _AvatarProfileCoverPaneState extends State<AvatarProfileCoverPane> {
  Timer? _cycleTimer;
  int _actionIdx = 0;

  List<AvatarAction> get _actions => widget.config.featuredActions.isEmpty
      ? const [AvatarAction.idle, AvatarAction.wave]
      : widget.config.featuredActions;

  @override
  void initState() {
    super.initState();
    _scheduleNextCycle();
  }

  @override
  void didUpdateWidget(covariant AvatarProfileCoverPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameActionList(
        oldWidget.config.featuredActions, widget.config.featuredActions)) {
      _actionIdx = 0;
      _scheduleNextCycle();
    }
  }

  bool _sameActionList(List<AvatarAction> a, List<AvatarAction> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _scheduleNextCycle() {
    _cycleTimer?.cancel();
    if (_actions.length <= 1) return;
    final int slot = _actionIdx % _actions.length;
    final int waitSeconds = slot == 0 ? 1 : 3;
    _cycleTimer = Timer(Duration(seconds: waitSeconds), () {
      if (!mounted || _actions.length <= 1) return;
      setState(() => _actionIdx = (_actionIdx + 1) % _actions.length);
      _scheduleNextCycle();
    });
  }

  @override
  void dispose() {
    _cycleTimer?.cancel();
    super.dispose();
  }

  void _cycleOnTap() {
    if (_actions.length <= 1) return;
    setState(() => _actionIdx = (_actionIdx + 1) % _actions.length);
    _scheduleNextCycle();
  }

  @override
  Widget build(BuildContext context) {
    final AvatarAction currentAction = _actions[_actionIdx % _actions.length];

    return Container(
      height: widget.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF060912),
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(color: widget.borderColor),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00E5FF).withAlpha(24),
            blurRadius: 14,
            spreadRadius: 0.5,
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Avatar25DView(
            config: widget.config,
            action: currentAction,
            showStageBackground: true,
            enableTapReaction: true,
            borderRadius: widget.borderRadius,
            characterScale: 1.06,
            characterAlignment: const Alignment(0.0, 0.05),
            onTap: _cycleOnTap,
          ),
          // Gentle top & bottom edge scrims only so the center lit character shines at 100% brilliance
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withAlpha(142),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withAlpha(156),
                    ],
                    stops: const [0.0, 0.21, 0.80, 1.0],
                  ),
                ),
              ),
            ),
          ),
          if (widget.topOverlay != null)
            Align(
              alignment: Alignment.topCenter,
              child: widget.topOverlay!,
            ),
          if (widget.bottomOverlay != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: widget.bottomOverlay!,
            ),
        ],
      ),
    );
  }
}
