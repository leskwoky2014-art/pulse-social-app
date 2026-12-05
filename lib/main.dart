import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';
import 'auth_screen.dart';
import 'square_screen.dart';
import 'chat_screen.dart';
import 'team_screen.dart';
import 'friends_screen.dart';
import 'profile_screen.dart';

class TechFlyBannerController {
  _TechFlyBannerOverlayState? _state;

  void _attach(_TechFlyBannerOverlayState state) {
    _state = state;
  }

  void _detach(_TechFlyBannerOverlayState state) {
    if (_state == state) {
      _state = null;
    }
  }

  void show(
    String message, {
    Duration holdDuration = const Duration(seconds: 2),
    Color accentColor = const Color(0xFF00E5FF),
  }) {
    _state?.triggerBanner(
      message,
      holdDuration: holdDuration,
      accentColor: accentColor,
    );
  }
}

class TechFlyBannerOverlay extends StatefulWidget {
  final TechFlyBannerController controller;
  final Widget child;

  const TechFlyBannerOverlay({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  State<TechFlyBannerOverlay> createState() => _TechFlyBannerOverlayState();
}

class _TechFlyBannerOverlayState extends State<TechFlyBannerOverlay>
    with TickerProviderStateMixin {
  static const int _maxBannerLineChars = 13;
  late final AnimationController _enterController;
  late final AnimationController _shimmerController;
  late final AnimationController _exitController;
  Timer? _holdTimer;
  bool _isDisposed = false;
  String _message = '';
  Color _accentColor = const Color(0xFF00E5FF);
  bool _isVisible = false;
  bool _isExiting = false;

  String _clampBannerText13(String raw) {
    final String clean = raw.trim().replaceAll('\n', ' ');
    if (clean.length <= _maxBannerLineChars) return clean;
    return clean.substring(0, _maxBannerLineChars);
  }

  Future<void> _safeForward(AnimationController controller) async {
    if (_isDisposed || !mounted) return;
    try {
      await controller.forward(from: 0.0);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    widget.controller._attach(this);
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didUpdateWidget(covariant TechFlyBannerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._detach(this);
      widget.controller._attach(this);
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _holdTimer?.cancel();
    widget.controller._detach(this);
    _enterController.dispose();
    _shimmerController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  Future<void> triggerBanner(
    String message, {
    required Duration holdDuration,
    required Color accentColor,
  }) async {
    final String clean = _clampBannerText13(message);
    if (clean.isEmpty || _isDisposed || !mounted) return;
    _holdTimer?.cancel();
    _enterController.stop();
    _shimmerController.stop();
    _exitController.stop();
    setState(() {
      _message = clean;
      _accentColor = accentColor;
      _isVisible = true;
      _isExiting = false;
    });
    _exitController.value = 0.0;
    _shimmerController.value = 0.0;
    await _safeForward(_enterController);
    if (_isDisposed || !mounted || !_isVisible) return;
    _safeForward(_shimmerController);
    _bannerHoldTimerStart(holdDuration);
  }

  void _bannerHoldTimerStart(Duration holdDuration) {
    _holdTimer = Timer(holdDuration, () async {
      if (_isDisposed || !mounted || !_isVisible) return;
      setState(() {
        _isExiting = true;
      });
      await _safeForward(_exitController);
      if (_isDisposed || !mounted) return;
      setState(() {
        _isVisible = false;
        _isExiting = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_isVisible)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: Listenable.merge(
                  [_enterController, _shimmerController, _exitController],
                ),
                builder: (context, _) {
                  final double screenW = MediaQuery.of(context).size.width;
                  final double enterP = _enterController.value;
                  final double exitP = _exitController.value;
                  final double shimmerP = _shimmerController.value;
                  double plateX = 0.0;
                  double textX = 0.0;
                  double plateOpacity = 1.0;
                  double textOpacity = 1.0;
                  if (!_isExiting) {
                    final double plateT = Interval(
                      0.0,
                      0.85,
                      curve: Curves.easeOutCubic,
                    ).transform(enterP);
                    final double textT = Interval(
                      0.20,
                      1.0,
                      curve: Curves.easeOutCubic,
                    ).transform(enterP);
                    plateX = screenW * (1.0 - plateT);
                    textX = screenW * (1.0 - textT);
                    plateOpacity = (enterP * 2.5).clamp(0.0, 1.0);
                    textOpacity = (textT * 2.0).clamp(0.0, 1.0);
                  } else {
                    final double textOutT = Interval(
                      0.0,
                      0.75,
                      curve: Curves.easeInCubic,
                    ).transform(exitP);
                    final double plateOutT = Interval(
                      0.25,
                      1.0,
                      curve: Curves.easeInCubic,
                    ).transform(exitP);
                    textX = -screenW * textOutT * 1.15;
                    plateX = -screenW * plateOutT * 1.15;
                    textOpacity = (1.0 - textOutT * 1.25).clamp(0.0, 1.0);
                    plateOpacity = (1.0 - plateOutT * 1.15).clamp(0.0, 1.0);
                  }
                  return Center(
                    child: SizedBox(
                      width: double.infinity,
                      height: 96,
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _TechStreamLinesPainter(
                                progress: !_isExiting
                                    ? enterP
                                    : (0.5 + exitP * 0.5),
                                isLeaving: _isExiting,
                                accentColor: _accentColor,
                              ),
                            ),
                          ),
                          Transform.translate(
                            offset: Offset(plateX, 0),
                            child: Opacity(
                              opacity: plateOpacity,
                              child: Container(
                                width: double.infinity,
                                height: 64,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    colors: [
                                      Colors.transparent,
                                      const Color(0xFF172C46).withValues(
                                        alpha: 0.58,
                                      ),
                                      const Color(0xFF223E60).withValues(
                                        alpha: 0.68,
                                      ),
                                      const Color(0xFF172C46).withValues(
                                        alpha: 0.58,
                                      ),
                                      Colors.transparent,
                                    ],
                                    stops: const [0.0, 0.15, 0.5, 0.85, 1.0],
                                  ),
                                  border: Border(
                                    top: BorderSide(
                                      color: _accentColor.withValues(
                                        alpha: 0.88,
                                      ),
                                      width: 1.2,
                                    ),
                                    bottom: BorderSide(
                                      color: _accentColor.withValues(
                                        alpha: 0.88,
                                      ),
                                      width: 1.2,
                                    ),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _accentColor.withValues(
                                        alpha: 0.25,
                                      ),
                                      blurRadius: 18,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Transform.translate(
                            offset: Offset(textX, 0),
                            child: Opacity(
                              opacity: textOpacity,
                              child: ShaderMask(
                                shaderCallback: (bounds) {
                                  final double sweep = (shimmerP * 2.6 - 0.8);
                                  return LinearGradient(
                                    begin: Alignment(sweep - 0.5, 0),
                                    end: Alignment(sweep + 0.5, 0),
                                    colors: const [
                                      Colors.white,
                                      Colors.white,
                                      Color(0xFFFFF07A),
                                      Colors.white,
                                      Colors.white,
                                    ],
                                    stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                                  ).createShader(bounds);
                                },
                                blendMode: BlendMode.srcIn,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  child: Text(
                                    _message,
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.clip,
                                    style: TextStyle(
                                      fontSize: 21.5,
                                      fontWeight: FontWeight.w400,
                                      letterSpacing: 1.0,
                                      shadows: [
                                        Shadow(
                                          color: _accentColor.withValues(
                                            alpha: 0.85,
                                          ),
                                          blurRadius: 12,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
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
    );
  }
}

class _TechStreamLinesPainter extends CustomPainter {
  final double progress;
  final bool isLeaving;
  final Color accentColor;

  _TechStreamLinesPainter({
    required this.progress,
    required this.isLeaving,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final List yRatios = [0.16, 0.34, 0.52, 0.70, 0.86];
    final List lenRatios = [0.45, 0.65, 0.38, 0.68, 0.42];
    final List speeds = [1.15, 0.95, 1.25, 1.05, 1.20];
    final List alphas = [0.35, 0.50, 0.30, 0.45, 0.32];
    final List strokes = [1.2, 1.4, 1.0, 1.3, 1.1];
    for (int i = 0; i < yRatios.length; i++) {
      final double y = h * (yRatios[i] as double);
      final double len = w * (lenRatios[i] as double);
      final double speed = speeds[i] as double;
      final double baseAlpha = alphas[i] as double;
      final double strokeW = strokes[i] as double;
      double headX;
      if (!isLeaving) {
        final double t = (progress * speed).clamp(0.0, 1.0);
        headX = w * 1.20 - t * (w * 0.90) + (i % 2 == 0 ? 20 : -16);
      } else {
        final double t = (progress * speed).clamp(0.0, 1.0);
        headX = w * 0.50 - t * (w * 1.40) + 40;
      }
      final double tailX = headX + len;
      final Paint paint = Paint()
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            accentColor.withValues(alpha: baseAlpha),
            accentColor.withValues(alpha: baseAlpha * 0.35),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromLTRB(
            math.min(headX, tailX),
            y - 2,
            math.max(headX, tailX),
            y + 2,
          ),
        );
      canvas.drawLine(Offset(headX, y), Offset(tailX, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TechStreamLinesPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isLeaving != isLeaving ||
        oldDelegate.accentColor != accentColor;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );
  try {
    await Supabase.initialize(
      url: 'https://igcfxhpuigwwgpwbdzuy.supabase.co',
      anonKey: 'sb_publishable_wji227WARGTSPgUs-ziCKA_7lNhMz-w',
    );
  } catch (e) {
    debugPrint('ℹ️ Supabase 初始化略過: $e');
  }
  await AppSharedState.instance.restoreLastLoginSession();
  runApp(const MySocialApp());
}

class MySocialApp extends StatelessWidget {
  const MySocialApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Social App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF121214),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF6B8B),
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          ),
        ),
      ),
      home: const MainNavigationScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  static const double _navBarHeight = 64.0;
  final TechFlyBannerController _flyBannerController = TechFlyBannerController();
  final AppSharedState _shared = AppSharedState.instance;
  int _currentIndex = 2;

  final List<Widget> _pages = const [
    SquareScreen(),
    ChatScreen(),
    TeamScreen(),
    FriendsListScreen(),
    MyProfileScreen(),
  ];

  void _handleGlobalTechBanner(
    String message, {
    Duration holdDuration = const Duration(seconds: 2),
    Color accentColor = const Color(0xFF00E5FF),
  }) {
    if (!mounted) return;
    _flyBannerController.show(
      message,
      holdDuration: holdDuration,
      accentColor: accentColor,
    );
  }

  void _handleSharedStateChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _shared.addListener(_handleSharedStateChanged);
    _shared.setSquareActive(_currentIndex == 0);
    _shared.onTechBannerRequested = _handleGlobalTechBanner;
    if (!_shared.isAuthenticated) {
      unawaited(_shared.restoreLastLoginSession());
    }
  }

  @override
  void dispose() {
    _shared.removeListener(_handleSharedStateChanged);
    if (identical(_shared.onTechBannerRequested, _handleGlobalTechBanner)) {
      _shared.onTechBannerRequested = null;
    }
    super.dispose();
  }

  Future<void> _selectTab(int index) async {
    if (index < 0 || index >= _pages.length) return;
    if (index == _currentIndex) return;

    if (index == 1 && !_shared.isAuthenticated) {
      final bool authorized = await _shared.requireLoginForAction(
        context,
        authPage: const AuthScreen(),
        message: '請先登入或註冊以查看聊天',
      );
      if (!mounted || !authorized || !_shared.isAuthenticated) return;
    }

    if (!mounted) return;
    setState(() {
      _currentIndex = index;
    });
    _shared.setSquareActive(index == 0);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: TechFlyBannerOverlay(
        controller: _flyBannerController,
        child: Scaffold(
          body: IndexedStack(
            index: _currentIndex,
            children: _pages,
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              height: _navBarHeight,
              width: double.infinity,
              color: const Color(0xFF16161A),
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildTextNavItem(0, '廣場'),
                    _buildTextNavItem(1, '聊天'),
                    _buildTextNavItem(2, '組局'),
                    _buildTextNavItem(3, '好友'),
                    _buildTextNavItem(4, '個人'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextNavItem(int index, String title) {
    final bool isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () => _selectTab(index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: isSelected ? 1.32 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: Colors.black,
              shadows: const [
                Shadow(color: Colors.white, offset: Offset(1, 1), blurRadius: 2),
                Shadow(
                  color: Colors.white,
                  offset: Offset(-1, -1),
                  blurRadius: 2,
                ),
                Shadow(
                  color: Colors.white,
                  offset: Offset(1, -1),
                  blurRadius: 2,
                ),
                Shadow(
                  color: Colors.white,
                  offset: Offset(-1, 1),
                  blurRadius: 2,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}