import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';
import 'features/chahua_avatar/chahua_avatar.dart';
import 'features/chahua_shop/chahua_shop.dart';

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
  final SupabaseClient _supabase = Supabase.instance.client;
  final InAppPurchase _iap = InAppPurchase.instance;

  bool _isProcessingPurchase = false;
  bool _storeAvailable = false;
  bool _isLoadingRecords = false;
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

  int _walletMonthlyPassCount = 0;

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

  Future<void> _syncWalletProfileToSupabase() async {
    final String uid = _shared.resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return;
    final int safePoints = _shared.pointsBalance < 0 ? 0 : _shared.pointsBalance;
    _shared.pointsBalance = safePoints;
    try {
      await _supabase.from('profiles').update({
        'points': safePoints,
        'monthly_card_days': _shared.monthlyCardDays,
        'is_monthly_active':
            _shared.isMonthlyCardActive || _shared.monthlyCardDays > 0,
      }).eq('id', uid);
    } catch (e) {
      debugPrint('❌ [Wallet] 同步 profiles 失敗: $e');
    }
  }

  Future<void> _insertPurchaseRecord({
    required String itemType,
    required String itemId,
    required String itemName,
    required int pointsCost,
  }) async {
    final String uid = _shared.resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return;
    try {
      await _supabase.from('purchase_records').insert({
        'id': 'pr_${DateTime.now().microsecondsSinceEpoch}',
        'user_id': uid,
        'item_type': itemType,
        'item_id': itemId,
        'item_name': itemName,
        'points_cost': pointsCost,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      debugPrint('❌ [Wallet] 寫入 purchase_records 失敗: $e');
    }
  }

  String _formatCloudTime(dynamic rawTime) {
    if (rawTime == null) return '';
    final String str = rawTime.toString().trim();
    if (str.isEmpty) return '';
    final DateTime? parsed = DateTime.tryParse(str)?.toLocal();
    if (parsed == null) return str;
    final String mm = parsed.month.toString().padLeft(2, '0');
    final String dd = parsed.day.toString().padLeft(2, '0');
    final String hh = parsed.hour.toString().padLeft(2, '0');
    final String min = parsed.minute.toString().padLeft(2, '0');
    return '$mm/$dd $hh:$min';
  }

  String _resolveRecordDisplayTitle(Map row) {
    final String itemName = (row['item_name'] ?? '').toString().trim();
    final String itemType = (row['item_type'] ?? '').toString().trim();
    if (itemName.isNotEmpty) {
      if (itemType == 'emoji_pack') return '表情包 · $itemName';
      if (itemType == 'sticker_pack') return '互動短片包 · $itemName';
      return itemName;
    }
    if (itemType == 'recharge') return '點數充值';
    if (itemType == 'monthly_card') return 'PULSE 月卡 (+30天)';
    if (itemType == 'mbti_quiz') return 'MBTI 心理測驗';
    return '點數交易';
  }

  Future<void> _loadPurchaseRecordsFromSupabase() async {
    final String uid = _shared.resolveActiveUserIdentity().trim();
    if (uid.isEmpty || _isDisposed) return;
    if (mounted) setState(() => _isLoadingRecords = true);
    try {
      final res = await _supabase
          .from('purchase_records')
          .select()
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(50);
      if (_isDisposed || !mounted) return;
      final List loaded = [];
      for (final item in (res as List)) {
        if (item is! Map) continue;
        final String itemType = (item['item_type'] ?? '').toString().trim();
        final int cost = (item['points_cost'] as num?)?.toInt() ?? 0;
        final bool isIncome = itemType == 'recharge';
        final String amountText = isIncome
            ? '+${cost.abs()} 點'
            : (cost > 0 ? '-$cost 點' : '-1 張');
        loaded.add({
          'title': _resolveRecordDisplayTitle(item),
          'amount': amountText,
          'isIncome': isIncome,
          'time': _formatCloudTime(item['created_at']),
        });
      }
      setState(() {
        _localTransactions
          ..clear()
          ..addAll(loaded);
      });
    } catch (e) {
      debugPrint('❌ [Wallet] 讀取 purchase_records 失敗: $e');
    } finally {
      if (!_isDisposed && mounted) {
        setState(() => _isLoadingRecords = false);
      }
    }
  }

  Future<void> _refreshFromSupabase() async {
    final String uid = _shared.resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return;
    try {
      await _shared.initOrSyncWithSupabase(uid);
      await _loadPurchaseRecordsFromSupabase();
    } catch (e) {
      debugPrint('ℹ️ 錢包同步略過: $e');
    } finally {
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

  Future<void> _exchangeAndActivateMonthlyPass({int costPoints = 38}) async {
    if (_isProcessingPurchase) return;
    _isProcessingPurchase = true;
    try {
      if (_shared.pointsBalance < costPoints) {
        _showFlyBanner(
          '點數不足請先充值',
          accentColor: const Color(0xFFFF4B2B),
        );
        return;
      }
      setState(() {
        _shared.pointsBalance -= costPoints;
        _shared.monthlyCardDays += 30;
        _shared.isMonthlyCardActive = _shared.monthlyCardDays > 0;
        _appendTransaction(
          title: '兌換並啟用 PULSE 月卡 (+30天)',
          amount: '-$costPoints 點',
          isIncome: false,
        );
      });
      await _syncWalletProfileToSupabase();
      await _insertPurchaseRecord(
        itemType: 'monthly_card',
        itemId: 'monthly_card_30d',
        itemName: 'PULSE 月卡 (+30天)',
        pointsCost: costPoints,
      );
      _showFlyBanner(
        '已啟用月卡+30天',
        accentColor: _neonYellow,
      );
    } finally {
      if (!_isDisposed && mounted) {
        setState(() => _isProcessingPurchase = false);
      }
    }
  }

  Future<void> _activateStoredMonthlyPass() async {
    if (_walletMonthlyPassCount <= 0) return;
    setState(() {
      _walletMonthlyPassCount -= 1;
      _shared.monthlyCardDays += 30;
      _shared.isMonthlyCardActive = _shared.monthlyCardDays > 0;
      _appendTransaction(
        title: '啟用 PULSE 月卡 (+30天)',
        amount: '-1 張',
        isIncome: false,
      );
    });
    await _syncWalletProfileToSupabase();
    await _insertPurchaseRecord(
      itemType: 'monthly_card_use',
      itemId: 'monthly_card_pass',
      itemName: '啟用庫存 PULSE 月卡 (+30天)',
      pointsCost: 0,
    );
    _showFlyBanner(
      '已啟用月卡+30天',
      accentColor: _neonYellow,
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
              final double plateT = const Interval(
                0.0,
                0.85,
                curve: Curves.easeOutCubic,
              ).transform(enterP);
              final double textT = const Interval(
                0.20,
                1.0,
                curve: Curves.easeOutCubic,
              ).transform(enterP);
              plateX = screenW * (1.0 - plateT);
              textX = screenW * (1.0 - textT);
              plateOpacity = (enterP * 2.5).clamp(0.0, 1.0);
              textOpacity = (textT * 2.0).clamp(0.0, 1.0);
            } else {
              final double textOutT = const Interval(
                0.0,
                0.75,
                curve: Curves.easeInCubic,
              ).transform(exitP);
              final double plateOutT = const Interval(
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
          '點數錢包與會員權益',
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
            tooltip: '重新同步雲端資料',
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
                          '選擇充值方案：',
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
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(16),
                      border:
                          Border.all(color: _neonBlue.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'PULSE 會員月卡 (+30 天)',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _walletMonthlyPassCount > 0
                                    ? '可用月卡：$_walletMonthlyPassCount 張（或使用 38 點兌換）'
                                    : '使用 38 點兌換並延長 30 天有效天數',
                                style: const TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11.5,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0A2E42),
                            foregroundColor: _neonYellow,
                            side: const BorderSide(color: _neonYellow),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: _isProcessingPurchase
                              ? null
                              : (_walletMonthlyPassCount > 0
                                  ? _activateStoredMonthlyPass
                                  : () => _exchangeAndActivateMonthlyPass(
                                      costPoints: 38)),
                          child: Text(
                            _walletMonthlyPassCount > 0
                                ? '啟用月卡'
                                : '38 點啟用',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // [CHAHUA AVATAR TEST ENTRY - START]
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _neonBlue.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '✨ 2.5D 時尚造型間',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '目前時尚積分：${_shared.fashionPoints} 分 ・ 試穿換裝與招牌動作',
                                style: const TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11.5,
                                  fontWeight: _thinWeight,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0A2E42),
                            foregroundColor: _neonBlue,
                            side: const BorderSide(color: _neonBlue),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChahuaAvatarStudioPage(
                                  initialConfig: _shared.currentAvatarConfig,
                                  initialFashionPoints: _shared.fashionPoints,
                                  initialOwnedSkus: Set<String>.from(
                                      _shared.ownedAvatarSkus),
                                  onSave: (result) {
                                    unawaited(
                                      _shared.saveCurrentAvatarToSupabase(
                                        config: result.config,
                                        remainingPoints: result.remainingPoints,
                                        ownedSkus: result.ownedSkus,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            );
                          },
                          child: const Text(
                            '進入造型',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (kDebugMode)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _cardDark,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _neonYellow.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '🏪 我的時尚舖面',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  '6 大主題地攤起家・自由走動與精品裝潢',
                                  style: TextStyle(
                                    color: Colors.white60,
                                    fontSize: 11.5,
                                    fontWeight: _thinWeight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF241E0A),
                              foregroundColor: _neonYellow,
                              side: const BorderSide(color: _neonYellow),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ChahuaShopPage(),
                                ),
                              );
                            },
                            child: const Text(
                              '進入舖面',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              // [CHAHUA AVATAR TEST ENTRY - END]
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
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
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              '交易紀錄：',
                              style: TextStyle(
                                color: _neonBlue,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (_isLoadingRecords)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: _neonBlue,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_localTransactions.isEmpty)
                          const Text(
                            '暫無交易紀錄',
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
        amount: '+$points 點',
        isIncome: true,
      );
    });
    _showFlyBanner(
      '已成功充值 $points 點',
      accentColor: _neonBlue,
    );
    await _syncWalletProfileToSupabase();
    await _insertPurchaseRecord(
      itemType: 'recharge',
      itemId: productId,
      itemName: '充值 \$$price 點數套餐',
      pointsCost: points,
    );
    if (!_isDisposed && mounted) setState(() {});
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