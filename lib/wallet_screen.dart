import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen>
    with TickerProviderStateMixin {
  static const Color _neonBlue = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const Color _bgDark = Color(0xFF070C14);
  static const Color _cardDark = Color(0xFF0E1826);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const int _maxBannerLineChars = 13;

  final AppSharedState _shared = AppSharedState.instance;
  final InAppPurchase _iap = InAppPurchase.instance;

  bool _isProcessingPurchase = false;
  bool _isScanningGifts = false;
  bool _storeAvailable = false;
  Map<String, ProductDetails> _productMap = {};
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  late final AnimationController _bannerEnterController;
  late final AnimationController _bannerShimmerController;
  late final AnimationController _bannerExitController;
  Timer? _bannerHoldTimer;
  bool _isDisposed = false;
  String _bannerMessage = '';
  Color _bannerAccentColor = _neonBlue;
  bool _bannerVisible = false;
  bool _bannerExiting = false;

  final List _rechargeTiers = const [
    {'price': 8, 'points': 8, 'productId': 'app.mysocial.points_8'},
    {'price': 38, 'points': 38, 'productId': 'app.mysocial.points_38'},
    {'price': 78, 'points': 78, 'productId': 'app.mysocial.points_78'},
    {'price': 228, 'points': 228, 'productId': 'app.mysocial.points_228'},
    {'price': 388, 'points': 388, 'productId': 'app.mysocial.points_388'},
    {'price': 788, 'points': 788, 'productId': 'app.mysocial.points_788'},
  ];

  final List _localTransactions = [];

  @override
  void initState() {
    super.initState();
    _shared.addListener(_onSharedStateChanged);
    _bannerEnterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _bannerShimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _bannerExitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _initStoreAndListen();
    _refreshFromSupabase();
  }

  void _onSharedStateChanged() {
    if (!_isDisposed && mounted) {
      setState(() {});
    }
  }

  Future<void> _initStoreAndListen() async {
    _purchaseSub = _iap.purchaseStream.listen(
      _onPurchaseUpdated,
      onError: (_) {
        if (!_isDisposed && mounted) {
          setState(() => _isProcessingPurchase = false);
          _showFlyBanner('交易監聽異常', accentColor: const Color(0xFFFF4B2B));
        }
      },
    );
    try {
      _storeAvailable = await _iap.isAvailable();
      if (!_storeAvailable) return;
      final Set<String> ids = _rechargeTiers
          .map((t) => (t['productId'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet();
      final ProductDetailsResponse response =
          await _iap.queryProductDetails(ids);
      if (_isDisposed || !mounted) return;
      final Map<String, ProductDetails> loaded = {};
      for (final ProductDetails p in response.productDetails) {
        loaded[p.id] = p;
      }
      setState(() => _productMap = loaded);
    } catch (_) {}
  }

  Future<void> _onPurchaseUpdated(List<PurchaseDetails> detailsList) async {
    for (final PurchaseDetails details in detailsList) {
      if (details.status == PurchaseStatus.pending) {
        if (!_isDisposed && mounted) {
          setState(() => _isProcessingPurchase = true);
        }
        continue;
      }
      if (details.status == PurchaseStatus.error ||
          details.status == PurchaseStatus.canceled) {
        if (details.pendingCompletePurchase) {
          await _iap.completePurchase(details);
        }
        if (!_isDisposed && mounted) {
          setState(() => _isProcessingPurchase = false);
          _showFlyBanner(
            details.status == PurchaseStatus.canceled ? '已取消付款' : '付款失敗',
            accentColor: const Color(0xFFFF4B2B),
          );
        }
        continue;
      }
      if (details.status == PurchaseStatus.purchased ||
          details.status == PurchaseStatus.restored) {
        final matchedTier = _rechargeTiers.firstWhere(
          (t) => t['productId'].toString() == details.productID,
          orElse: () =>
              {'price': 0, 'points': 0, 'productId': details.productID},
        );
        final int price = (matchedTier['price'] as int?) ?? 0;
        final int points = (matchedTier['points'] as int?) ?? 0;
        await _rechargePoints(
          price: price,
          points: points,
          productId: details.productID,
        );
        if (details.pendingCompletePurchase) {
          await _iap.completePurchase(details);
        }
        if (!_isDisposed && mounted) {
          setState(() => _isProcessingPurchase = false);
        }
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _shared.removeListener(_onSharedStateChanged);
    _purchaseSub?.cancel();
    _bannerHoldTimer?.cancel();
    _bannerEnterController.dispose();
    _bannerShimmerController.dispose();
    _bannerExitController.dispose();
    super.dispose();
  }

  String _clampBannerText13(String raw) {
    final String clean = raw.trim().replaceAll('\n', ' ');
    if (clean.length <= _maxBannerLineChars) return clean;
    return clean.substring(0, _maxBannerLineChars);
  }

  Future<void> _safeBannerForward(AnimationController controller) async {
    if (_isDisposed || !mounted) return;
    try {
      await controller.forward(from: 0.0);
    } catch (_) {}
  }

  Future<void> _showFlyBanner(
    String message, {
    Color accentColor = _neonBlue,
    Duration holdDuration = const Duration(seconds: 2),
  }) async {
    final String clean = _clampBannerText13(message);
    if (clean.isEmpty || _isDisposed || !mounted) return;
    _bannerHoldTimer?.cancel();
    _bannerEnterController.stop();
    _bannerShimmerController.stop();
    _bannerExitController.stop();
    setState(() {
      _bannerMessage = clean;
      _bannerAccentColor = accentColor;
      _bannerVisible = true;
      _bannerExiting = false;
    });
    _bannerExitController.value = 0.0;
    _bannerShimmerController.value = 0.0;
    await _safeBannerForward(_bannerEnterController);
    if (_isDisposed || !mounted || !_bannerVisible) return;
    _safeBannerForward(_bannerShimmerController);
    _bannerHoldTimer = Timer(holdDuration, () async {
      if (_isDisposed || !mounted || !_bannerVisible) return;
      setState(() => _bannerExiting = true);
      await _safeBannerForward(_bannerExitController);
      if (!_isDisposed && mounted) {
        setState(() {
          _bannerVisible = false;
          _bannerExiting = false;
        });
      }
    });
  }

  Future<void> _refreshFromSupabase() async {
    final String uid = _shared.resolveActiveUserIdentity();
    if (uid.isEmpty) return;

    if (_isScanningGifts) return;
    _isScanningGifts = true;

    try {
      await _shared.initOrSyncWithSupabase(uid);

      final profileRow = await Supabase.instance.client
          .from('profiles')
          .select('claimed_gift_ids')
          .eq('id', uid)
          .maybeSingle();

      final Set<String> claimedSet = <String>{};

      if (profileRow != null && profileRow['claimed_gift_ids'] != null) {
        final dynamic rawList = profileRow['claimed_gift_ids'];
        if (rawList is List) {
          for (final item in rawList) {
            final s = item.toString().trim();
            if (s.isNotEmpty) claimedSet.add(s);
          }
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final String storageKey = 'claimed_gift_msg_ids_$uid';
      final List<String> localList = prefs.getStringList(storageKey) ?? [];
      for (final s in localList) {
        if (s.trim().isNotEmpty) claimedSet.add(s.trim());
      }

      final List incomingGifts = await Supabase.instance.client
          .from('chat_messages')
          .select('id, gift_name')
          .or('recipient_id.eq.$uid,recipient_id.eq.${_shared.currentUserName}')
          .eq('msg_type', 'gift');

      if (incomingGifts.isNotEmpty) {
        int newlyClaimedCount = 0;
        bool hasStateUpdated = false;

        for (final g in incomingGifts) {
          if (g is! Map) continue;
          final String mid = (g['id'] ?? '').toString().trim();
          final String giftName = (g['gift_name'] ?? '').toString().trim();

          if (mid.isNotEmpty && !claimedSet.contains(mid)) {
            claimedSet.add(mid);
            if (giftName.isNotEmpty) {
              final asset = _shared.findAssetByTitle(giftName);
              if (asset != null) {
                asset['gifted'] = ((asset['gifted'] as int?) ?? 0) + 1;
                newlyClaimedCount++;
                hasStateUpdated = true;
              }
            }
          }
        }

        if (hasStateUpdated && newlyClaimedCount > 0) {
          final List<String> updatedList = claimedSet.toList();
          await prefs.setStringList(storageKey, updatedList);
          await _shared.syncGiftCountsToSupabase();

          try {
            await Supabase.instance.client
                .from('profiles')
                .update({'claimed_gift_ids': updatedList})
                .eq('id', uid);
          } catch (err) {
            debugPrint('ℹ️ 寫入 claimed_gift_ids 至 profiles 略過: $err');
          }

          _showFlyBanner('已自動入庫 $newlyClaimedCount 件受贈禮物',
              accentColor: _neonYellow);
        }
      }
    } catch (e) {
      debugPrint('ℹ️ 錢包收禮同步檢查略過: $e');
    } finally {
      _isScanningGifts = false;
      if (!_isDisposed && mounted) setState(() {});
    }
  }

  String _formatNowTime() {
    final now = DateTime.now();
    final String mm = now.month.toString().padLeft(2, '0');
    final String dd = now.day.toString().padLeft(2, '0');
    final String hh = now.hour.toString().padLeft(2, '0');
    final String min = now.minute.toString().padLeft(2, '0');
    return '$mm/$dd $hh:$min';
  }

  void _appendTransaction({
    required String title,
    required String amount,
    required bool isIncome,
  }) {
    _localTransactions.insert(0, {
      'title': title,
      'amount': amount,
      'isIncome': isIncome,
      'time': _formatNowTime(),
    });
    if (_localTransactions.length > 50) {
      _localTransactions.removeLast();
    }
  }

  Future<void> _activateMonthlyCardFromWallet() async {
    final bool activated =
        await _shared.activateMonthlyCardDirectly(addDays: 30);
    if (!activated) {
      _showFlyBanner(
        '倉庫無可用月卡',
        accentColor: const Color(0xFFFF4B2B),
      );
      return;
    }
    if (!_isDisposed && mounted) {
      setState(() {
        _appendTransaction(
          title: '啟用 1 張PULSE月卡 (+30天)',
          amount: '-1卡',
          isIncome: false,
        );
      });
    }
    _showFlyBanner(
      '已啟用月卡+30天',
      accentColor: _neonYellow,
    );
  }

  Widget _buildAssetImage(
    String path, {
    required double width,
    required double height,
    BoxFit fit = BoxFit.contain,
    int? cacheWidth,
  }) {
    return Image.asset(
      path,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      errorBuilder: (context, error, stackTrace) => Icon(
        Icons.card_giftcard,
        color: _neonBlue.withValues(alpha: 0.6),
        size: width < height ? width * 0.65 : height * 0.65,
      ),
    );
  }

  Widget _buildLocalTechFlyBannerLayer() {
    if (!_bannerVisible) return const SizedBox.shrink();
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _bannerEnterController,
            _bannerShimmerController,
            _bannerExitController,
          ]),
          builder: (context, _) {
            final double screenW = MediaQuery.of(context).size.width;
            final double enterP = _bannerEnterController.value;
            final double exitP = _bannerExitController.value;
            final double shimmerP = _bannerShimmerController.value;
            double plateX = 0.0;
            double textX = 0.0;
            double plateOpacity = 1.0;
            double textOpacity = 1.0;
            if (!_bannerExiting) {
              final double plateT =
                  Interval(0.0, 0.85, curve: Curves.easeOutCubic)
                      .transform(enterP);
              final double textT =
                  Interval(0.20, 1.0, curve: Curves.easeOutCubic)
                      .transform(enterP);
              plateX = screenW * (1.0 - plateT);
              textX = screenW * (1.0 - textT);
              plateOpacity = (enterP * 2.5).clamp(0.0, 1.0);
              textOpacity = (textT * 2.0).clamp(0.0, 1.0);
            } else {
              final double textOutT =
                  Interval(0.0, 0.75, curve: Curves.easeInCubic)
                      .transform(exitP);
              final double plateOutT =
                  Interval(0.25, 1.0, curve: Curves.easeInCubic)
                      .transform(exitP);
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
                        painter: _WalletTechStreamLinesPainter(
                          progress:
                              !_bannerExiting ? enterP : (0.5 + exitP * 0.5),
                          isLeaving: _bannerExiting,
                          accentColor: _bannerAccentColor,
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
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Colors.transparent,
                                const Color(0xFF172C46).withValues(alpha: 0.58),
                                const Color(0xFF223E60).withValues(alpha: 0.68),
                                const Color(0xFF172C46).withValues(alpha: 0.58),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.15, 0.5, 0.85, 1.0],
                            ),
                            border: Border(
                              top: BorderSide(
                                color: _bannerAccentColor
                                    .withValues(alpha: 0.88),
                                width: 1.2,
                              ),
                              bottom: BorderSide(
                                color: _bannerAccentColor
                                    .withValues(alpha: 0.88),
                                width: 1.2,
                              ),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _bannerAccentColor
                                    .withValues(alpha: 0.25),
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
                            final double sweep = shimmerP * 2.6 - 0.8;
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
                            padding:
                                const EdgeInsets.symmetric(horizontal: 20),
                            child: Text(
                              _bannerMessage,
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
                                    color: _bannerAccentColor
                                        .withValues(alpha: 0.85),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final List items = _shared.giftAssets;
    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _bgDark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: _neonBlue, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '點數商城與資產中心',
          style: TextStyle(
            color: _neonBlue,
            fontSize: 17,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded,
                color: _neonBlue, size: 20),
            onPressed: _refreshFromSupabase,
            tooltip: '重新同步雲端庫存',
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
              height: 1, color: _neonBlue.withValues(alpha: 0.28)),
        ),
      ),
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(16),
                      border:
                          Border.all(color: _neonBlue.withValues(alpha: 0.35)),
                      boxShadow: [
                        BoxShadow(
                          color: _neonBlue.withValues(alpha: 0.08),
                          blurRadius: 16,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              '目前點數餘額',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                fontWeight: _thinWeight,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0A2E42),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color:
                                        _neonYellow.withValues(alpha: 0.5)),
                              ),
                              child: Text(
                                '月卡剩餘 ${_shared.monthlyCardDays} 天',
                                style: const TextStyle(
                                  color: _neonYellow,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Text(
                              '⚡ ',
                              style: TextStyle(color: _neonBlue, fontSize: 26),
                            ),
                            Text(
                              '# ${_shared.pointsBalance}',
                              style: const TextStyle(
                                color: _neonBlue,
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'monospace',
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              '點',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                                fontWeight: _thinWeight,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          '選擇充值金額 (港幣 1:1 兌換點數)：',
                          style: TextStyle(
                            color: _neonBlue,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 2.2,
                          ),
                          itemCount: _rechargeTiers.length,
                          itemBuilder: (context, index) {
                            final tier = _rechargeTiers[index];
                            final int price = (tier['price'] as int?) ?? 0;
                            final int points = (tier['points'] as int?) ?? 0;
                            final String productId =
                                (tier['productId'] ?? '').toString();
                            final String displayPrice =
                                _productMap[productId]?.price ?? '\$$price';
                            return InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: _isProcessingPurchase
                                  ? null
                                  : () => _confirmAndRechargePoints(
                                        price: price,
                                        points: points,
                                        productId: productId,
                                        displayPrice: displayPrice,
                                      ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF07121E),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _neonBlue.withValues(alpha: 0.45),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      displayPrice,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '$points 點',
                                      style: const TextStyle(
                                        color: _neonYellow,
                                        fontSize: 11,
                                        fontWeight: _thinWeight,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
                sliver: const SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '💎 禮物卡商城與倉庫庫存 (真實雲端同步)',
                        style: TextStyle(
                          color: _neonBlue,
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '點「+」兌換自充庫存；點卡片查看自充與受贈明細（受贈不可轉贈）',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                          fontWeight: _thinWeight,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final item = items[index] as Map;
                      final String title = item['title'].toString();
                      final int price = (item['price'] as int?) ?? 0;
                      final originalPrice = item['originalPrice'];
                      final tag = item['tag'];
                      final String imgPath = (item['image'] ?? '').toString();
                      final int selfCount = (item['self'] as int?) ?? 0;
                      final int giftedCount = (item['gifted'] as int?) ?? 0;
                      final int totalCount = selfCount + giftedCount;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _showAssetDetailDialog(item),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _cardDark,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _neonBlue.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 56,
                                height: 56,
                                child: _buildAssetImage(
                                  imgPath,
                                  width: 52,
                                  height: 52,
                                  cacheWidth: 128,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            title,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (tag != null) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _neonBlue
                                                  .withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: _neonBlue
                                                    .withValues(alpha: 0.4),
                                              ),
                                            ),
                                            child: Text(
                                              tag.toString(),
                                              style: const TextStyle(
                                                color: _neonBlue,
                                                fontSize: 8.5,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Text(
                                          '$price 點',
                                          style: const TextStyle(
                                            color: _neonYellow,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        if (originalPrice != null) ...[
                                          const SizedBox(width: 5),
                                          Text(
                                            '$originalPrice',
                                            style: const TextStyle(
                                              color: Colors.white38,
                                              fontSize: 10.5,
                                              decoration:
                                                  TextDecoration.lineThrough,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(width: 10),
                                        Flexible(
                                          child: Text(
                                            '自充$selfCount · 受贈$giftedCount (共$totalCount)',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white60,
                                              fontSize: 10.5,
                                              fontWeight: _thinWeight,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(6),
                                icon: const FaIcon(
                                  FontAwesomeIcons.circlePlus,
                                  color: _neonBlue,
                                  size: 20,
                                ),
                                onPressed: () => _onTapBuyItem(item),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    childCount: items.length,
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(16),
                      border:
                          Border.all(color: _neonBlue.withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '交易紀錄：',
                          style: TextStyle(
                            color: _neonBlue,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_localTransactions.isEmpty)
                          const Text(
                            '暫無新交易紀錄',
                            style: TextStyle(
                                color: Colors.white38,
                                fontSize: 11.5,
                                fontWeight: _thinWeight),
                          )
                        else
                          ..._localTransactions.map((tx) {
                            final bool isIncome = tx['isIncome'] == true;
                            final String title =
                                (tx['title'] ?? '').toString();
                            final String amount =
                                (tx['amount'] ?? '').toString();
                            final String timeText =
                                (tx['time'] ?? '').toString();
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                            fontWeight: _thinWeight,
                                          ),
                                        ),
                                        if (timeText.isNotEmpty)
                                          Text(
                                            timeText,
                                            style: const TextStyle(
                                              color: Colors.white38,
                                              fontSize: 10,
                                              fontWeight: _thinWeight,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (amount.isNotEmpty)
                                    Text(
                                      amount,
                                      style: TextStyle(
                                        color: isIncome
                                            ? const Color(0xFF92FE9D)
                                            : const Color(0xFFFF6B8B),
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          _buildLocalTechFlyBannerLayer(),
        ],
      ),
    );
  }

  Future<void> _confirmAndRechargePoints({
    required int price,
    required int points,
    required String productId,
    required String displayPrice,
  }) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF0A1422),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _neonBlue, width: 1.2),
        ),
        title: const Text(
          '確認充值點數',
          style: TextStyle(
            color: _neonBlue,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '您確認要支付 $displayPrice，充值 $points 點數嗎？',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13.5,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF07121E),
              side: const BorderSide(color: _neonBlue),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              '確認購買',
              style: TextStyle(color: _neonBlue, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _startApplePurchase(
        price: price,
        points: points,
        productId: productId,
      );
    }
  }

  Future<void> _startApplePurchase({
    required int price,
    required int points,
    required String productId,
  }) async {
    if (_isProcessingPurchase) return;
    setState(() => _isProcessingPurchase = true);
    try {
      if (!_storeAvailable) {
        _storeAvailable = await _iap.isAvailable();
      }
      if (!_storeAvailable) {
        _showFlyBanner('商店服務未就緒', accentColor: const Color(0xFFFF4B2B));
        return;
      }
      ProductDetails? prod = _productMap[productId];
      if (prod == null) {
        final ProductDetailsResponse resp =
            await _iap.queryProductDetails({productId});
        if (resp.productDetails.isNotEmpty) {
          prod = resp.productDetails.first;
          if (!_isDisposed && mounted) {
            setState(() => _productMap[productId] = prod!);
          }
        }
      }
      if (prod == null) {
        _showFlyBanner('商品尚未生效', accentColor: const Color(0xFFFF4B2B));
        return;
      }
      final PurchaseParam purchaseParam = PurchaseParam(productDetails: prod);
      await _iap.buyConsumable(purchaseParam: purchaseParam, autoConsume: true);
    } catch (_) {
      _showFlyBanner('發起購買失敗', accentColor: const Color(0xFFFF4B2B));
    } finally {
      if (!_isDisposed && mounted) {
        setState(() => _isProcessingPurchase = false);
      }
    }
  }

  Future<void> _rechargePoints({
    required int price,
    required int points,
    required String productId,
  }) async {
    setState(() {
      _shared.pointsBalance += points;
      _appendTransaction(
        title: '充值 \$$price 點數套餐',
        amount: '+$points',
        isIncome: true,
      );
    });
    _showFlyBanner(
      '已成功充值 $points 點',
      accentColor: _neonBlue,
    );
    await _shared.syncGiftCountsToSupabase();
    if (!_isDisposed && mounted) setState(() {});
  }

  void _onTapBuyItem(Map item) {
    if (_isProcessingPurchase) return;
    _buyItem(item);
  }

  Future<void> _buyItem(Map item) async {
    if (_isProcessingPurchase) return;
    _isProcessingPurchase = true;
    try {
      final int price = (item['price'] as int?) ?? 0;
      final String itemTitle = item['title'].toString();
      if (_shared.pointsBalance >= price) {
        setState(() {
          _shared.pointsBalance -= price;
          final targetAsset = _shared.findAssetByTitle(itemTitle);
          if (targetAsset != null) {
            targetAsset['self'] = ((targetAsset['self'] as int?) ?? 0) + 1;
          }
          _appendTransaction(
            title: '使用 $price 點數兌換 $itemTitle',
            amount: '-$price',
            isIncome: false,
          );
        });
        _showFlyBanner(
          '已成功兌換 $itemTitle',
          accentColor: _neonBlue,
        );
        await _shared.syncGiftCountsToSupabase();
        if (!_isDisposed && mounted) setState(() {});
      } else {
        _showFlyBanner(
          '點數不足請先充值',
          accentColor: const Color(0xFFFF4B2B),
        );
      }
    } finally {
      _isProcessingPurchase = false;
    }
  }

  void _showAssetDetailDialog(Map asset) {
    final int self = (asset['self'] as int?) ?? 0;
    final int gifted = (asset['gifted'] as int?) ?? 0;
    final String title = asset['title'].toString();
    final bool isMonthlyCard = title == 'PULSE月卡';
    final bool canActivate = isMonthlyCard && (self + gifted > 0);
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xFF0A1422),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _neonBlue, width: 1.5),
        ),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0D1B2E), Color(0xFF080E18)],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildAssetImage(
                    (asset['image'] ?? '').toString(),
                    width: 28,
                    height: 28,
                    cacheWidth: 64,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: const TextStyle(
                      color: _neonBlue,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                '資產來源明細：',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                  fontWeight: _thinWeight,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '• 自充可用數量：$self 張 (可使用、可轉贈)',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: _thinWeight,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '• 他人贈送數量：$gifted 張 (僅限自己使用，不可轉贈)',
                style: const TextStyle(
                  color: _neonYellow,
                  fontSize: 13,
                  fontWeight: _thinWeight,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('關閉',
                        style: TextStyle(
                            color: Colors.white54, fontWeight: _thinWeight)),
                  ),
                  if (canActivate) ...[
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0A2E42),
                        foregroundColor: _neonYellow,
                        side: const BorderSide(color: _neonYellow),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(dialogContext);
                        _activateMonthlyCardFromWallet();
                      },
                      child: const Text(
                        '啟用月卡 (+30天)',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletTechStreamLinesPainter extends CustomPainter {
  final double progress;
  final bool isLeaving;
  final Color accentColor;
  _WalletTechStreamLinesPainter({
    required this.progress,
    required this.isLeaving,
    required this.accentColor,
  });
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    const List<double> yRatios = [0.16, 0.34, 0.52, 0.70, 0.86];
    const List<double> lenRatios = [0.45, 0.65, 0.38, 0.68, 0.42];
    const List<double> speeds = [1.15, 0.95, 1.25, 1.05, 1.20];
    const List<double> alphas = [0.35, 0.50, 0.30, 0.45, 0.32];
    const List<double> strokes = [1.2, 1.4, 1.0, 1.3, 1.1];
    for (int i = 0; i < yRatios.length; i++) {
      final double y = h * yRatios[i];
      final double len = w * lenRatios[i];
      final double speed = speeds[i];
      final double baseAlpha = alphas[i];
      final double strokeW = strokes[i];
      final double t = (progress * speed).clamp(0.0, 1.0);
      final double headX = !isLeaving
          ? w * 1.20 - t * (w * 0.90) + (i % 2 == 0 ? 20 : -16)
          : w * 0.50 - t * (w * 1.40) + 40;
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
        ).createShader(Rect.fromLTRB(
          math.min(headX, tailX),
          y - 2,
          math.max(headX, tailX),
          y + 2,
        ));
      canvas.drawLine(Offset(headX, y), Offset(tailX, y), paint);
    }
  }
  @override
  bool shouldRepaint(covariant _WalletTechStreamLinesPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isLeaving != isLeaving ||
        oldDelegate.accentColor != accentColor;
  }
}