import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Illustrated 2.5D sprite renderer for all 6 shop categories' furniture items.
/// Renders crisp transparent PNG assets when [assetPath] is provided, falling back
/// cleanly to the stylized clay-diorama vector painter for items awaiting PNG art.
class ShopFurnitureSprite extends StatelessWidget {
  final String styleKey;
  final String? assetPath;
  final bool flipped;

  const ShopFurnitureSprite({
    super.key,
    required this.styleKey,
    this.assetPath,
    this.flipped = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasPng = assetPath != null && assetPath!.trim().isNotEmpty;
    final Widget content = hasPng
        ? Stack(
            fit: StackFit.expand,
            children: [
              // Clean dark charcoal/black ground shadow beneath transparent PNG furniture feet
              if (styleKey != 'shared_rug')
                CustomPaint(
                  painter: _PngGroundShadowPainter(),
                  size: Size.infinite,
                ),
              Image.asset(
                assetPath!,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => CustomPaint(
                  painter: _ShopFurniturePainter(styleKey: styleKey),
                  size: Size.infinite,
                ),
              ),
            ],
          )
        : CustomPaint(
            painter: _ShopFurniturePainter(styleKey: styleKey),
            size: Size.infinite,
          );
    if (!flipped) return content;
    return Transform.flip(flipX: true, child: content);
  }
}

class _PngGroundShadowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final double w = size.width;
    final double h = size.height;
    // Soft outer ambient dark shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.91),
        width: w * 0.86,
        height: h * 0.16,
      ),
      Paint()
        ..color = const Color(0xFF1A1410).withAlpha(64)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5),
    );
    // Crisp contact shadow right under furniture feet
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.92),
        width: w * 0.74,
        height: h * 0.09,
      ),
      Paint()
        ..color = const Color(0xFF120E0B).withAlpha(84)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );
  }

  @override
  bool shouldRepaint(covariant _PngGroundShadowPainter oldDelegate) => false;
}

class _ShopFurniturePainter extends CustomPainter {
  final String styleKey;

  const _ShopFurniturePainter({required this.styleKey});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final double w = size.width;
    final double h = size.height;

    // Soft dark charcoal floor contact shadow beneath standing furniture
    if (styleKey != 'shared_rug') {
      final Paint shadowPaint = Paint()
        ..color = const Color(0xFF1C1612).withAlpha(78)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.89),
          width: w * 0.84,
          height: h * 0.19,
        ),
        shadowPaint,
      );
    }

    switch (styleKey) {
      // 1. Hair Salon
      case 'hair_stall_chair':
        _paintFoldingChair(canvas, w, h, const Color(0xFF4F5D75), false);
        break;
      case 'hair_stall_desk':
        _paintStallMirrorDesk(canvas, w, h);
        break;
      case 'hair_luxe_mirror':
        _paintLuxeHairMirror(canvas, w, h);
        break;
      case 'hair_luxe_chair':
        _paintLuxeBarberChair(canvas, w, h);
        break;

      // 2. Tops Boutique
      case 'tops_stall_cart':
        _paintMessyClothesCart(canvas, w, h);
        break;
      case 'tops_luxe_rack':
        _paintLuxeClothingRack(canvas, w, h);
        break;
      case 'tops_mannequin':
        _paintMannequin(canvas, w, h);
        break;

      // 3. Bottoms Boutique
      case 'bottoms_stall_boxes':
        _paintCardboardBottomsStall(canvas, w, h);
        break;
      case 'bottoms_luxe_table':
        _paintLuxeBottomsTable(canvas, w, h);
        break;
      case 'bottoms_mirror':
        _paintArchMirror(canvas, w, h);
        break;

      // 4. Shoes Boutique
      case 'shoes_stall_mat':
        _paintStreetShoeMat(canvas, w, h);
        break;
      case 'shoes_luxe_wall':
        _paintLuxeShoeWall(canvas, w, h);
        break;
      case 'shoes_try_bench':
        _paintVelvetBench(canvas, w, h);
        break;

      // 5. Accessories Boutique
      case 'acc_stall_table':
        _paintFoldingAccessoryStall(canvas, w, h);
        break;
      case 'acc_luxe_case':
        _paintLuxeJewelryCase(canvas, w, h);
        break;
      case 'acc_hat_stand':
        _paintHatBagStand(canvas, w, h);
        break;

      // 6. Beauty Spa
      case 'beauty_stall_chair':
        _paintFoldingChair(canvas, w, h, const Color(0xFFD9A6B5), true);
        break;
      case 'beauty_stall_cart':
        _paintBeautyTrolley(canvas, w, h);
        break;
      case 'beauty_luxe_bed':
        _paintLuxeSpaBed(canvas, w, h);
        break;
      case 'beauty_serum_shelf':
        _paintSerumShelf(canvas, w, h);
        break;

      // 7. Shared Furniture
      case 'shared_cashier_wood':
        _paintCashierDesk(canvas, w, h, isMarble: false);
        break;
      case 'shared_cashier_marble':
        _paintCashierDesk(canvas, w, h, isMarble: true);
        break;
      case 'shared_chair':
        _paintVelvetGuestChair(canvas, w, h);
        break;
      case 'shared_sofa':
        _paintCloudSofa(canvas, w, h);
        break;
      case 'shared_plant':
        _paintPottedPlant(canvas, w, h);
        break;
      case 'shared_lamp':
        _paintFloorLamp(canvas, w, h);
        break;
      case 'shared_rug':
        _paintFlowerRug(canvas, w, h);
        break;
      case 'shared_round_table':
        _paintRoundTeaTable(canvas, w, h);
        break;

      default:
        _paintCashierDesk(canvas, w, h, isMarble: false);
    }
  }

  // --- Helper primitives ---
  void _rrect(Canvas c, Rect r, double radius, Color fill,
      {Color? stroke, double strokeWidth = 1.2}) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(radius));
    c.drawRRect(rr, Paint()..color = fill);
    if (stroke != null) {
      c.drawRRect(
        rr,
        Paint()
          ..color = stroke
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
    }
  }

  // --- Lv.1 Hair / Beauty Folding Chair ---
  void _paintFoldingChair(
      Canvas c, double w, double h, Color seatColor, bool reclined) {
    final metal = Paint()
      ..color = const Color(0xFF9EA7B8)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(w * 0.28, h * 0.54), Offset(w * 0.72, h * 0.88), metal);
    c.drawLine(Offset(w * 0.72, h * 0.54), Offset(w * 0.28, h * 0.88), metal);
    // Backrest
    _rrect(
      c,
      Rect.fromLTWH(w * 0.22, reclined ? h * 0.20 : h * 0.24, w * 0.56,
          reclined ? h * 0.30 : h * 0.26),
      6,
      seatColor,
      stroke: Colors.white24,
    );
    // Cushion seat
    _rrect(
      c,
      Rect.fromLTWH(w * 0.20, h * 0.50, w * 0.60, h * 0.14),
      5,
      Color.lerp(seatColor, Colors.white, 0.14)!,
      stroke: Colors.black26,
    );
  }

  // --- Lv.1 Hair Stall Wooden Mirror Desk ---
  void _paintStallMirrorDesk(Canvas c, double w, double h) {
    // Simple wooden legs
    _rrect(c, Rect.fromLTWH(w * 0.12, h * 0.55, w * 0.08, h * 0.33), 2,
        const Color(0xFF6B4C35));
    _rrect(c, Rect.fromLTWH(w * 0.80, h * 0.55, w * 0.08, h * 0.33), 2,
        const Color(0xFF6B4C35));
    // Tabletop
    _rrect(c, Rect.fromLTWH(w * 0.08, h * 0.48, w * 0.84, h * 0.12), 4,
        const Color(0xFF9C724E),
        stroke: const Color(0xFF5A3D28));
    // Small propped mirror
    _rrect(c, Rect.fromLTWH(w * 0.28, h * 0.12, w * 0.44, h * 0.36), 6,
        const Color(0xFFB7D3E3),
        stroke: const Color(0xFF7B573C), strokeWidth: 2.4);
    // Mirror reflection slash
    c.drawLine(
      Offset(w * 0.36, h * 0.40),
      Offset(w * 0.56, h * 0.18),
      Paint()
        ..color = Colors.white70
        ..strokeWidth = 2.0,
    );
    // Comb & spray bottle on table
    _rrect(c, Rect.fromLTWH(w * 0.75, h * 0.34, w * 0.08, h * 0.14), 3,
        const Color(0xFFFF7A59));
  }

  // --- Lv.3 Luxe Hair Salon Mirror Station ---
  void _paintLuxeHairMirror(Canvas c, double w, double h) {
    // Marble console desk
    _rrect(c, Rect.fromLTWH(w * 0.08, h * 0.56, w * 0.84, h * 0.30), 7,
        const Color(0xFF232734),
        stroke: const Color(0xFFE5B962), strokeWidth: 1.8);
    // Warm glow behind arched mirror
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.20, h * 0.06, w * 0.60, h * 0.50),
        const Radius.circular(28),
      ),
      Paint()
        ..color = const Color(0xFFFFD885).withAlpha(115)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    // Arched luxury gold mirror
    _rrect(c, Rect.fromLTWH(w * 0.23, h * 0.09, w * 0.54, h * 0.46), 24,
        const Color(0xFFD9EEF8),
        stroke: const Color(0xFFE5B962), strokeWidth: 2.6);
    c.drawLine(
      Offset(w * 0.34, h * 0.46),
      Offset(w * 0.60, h * 0.16),
      Paint()
        ..color = Colors.white.withAlpha(190)
        ..strokeWidth = 2.5,
    );
  }

  // --- Lv.3 Luxe Hydraulic Barber Chair ---
  void _paintLuxeBarberChair(Canvas c, double w, double h) {
    // Chrome round hydraulic base
    c.drawOval(Rect.fromLTWH(w * 0.22, h * 0.77, w * 0.56, h * 0.12),
        Paint()..color = const Color(0xFFD8B064));
    _rrect(c, Rect.fromLTWH(w * 0.44, h * 0.62, w * 0.12, h * 0.18), 3,
        const Color(0xFFC5C9D4));
    // Plush black-gold leather chair
    _rrect(c, Rect.fromLTWH(w * 0.20, h * 0.20, w * 0.60, h * 0.34), 10,
        const Color(0xFF1F232F),
        stroke: const Color(0xFFE5B962), strokeWidth: 1.6);
    _rrect(c, Rect.fromLTWH(w * 0.16, h * 0.48, w * 0.68, h * 0.16), 8,
        const Color(0xFF2B3040),
        stroke: const Color(0xFFE5B962), strokeWidth: 1.5);
  }

  // --- Lv.1 Tops Messy Street Hawker Clothes Cart ---
  void _paintMessyClothesCart(Canvas c, double w, double h) {
    // Wheels
    final wheel = Paint()..color = const Color(0xFF20242E);
    c.drawCircle(Offset(w * 0.20, h * 0.84), h * 0.08, wheel);
    c.drawCircle(Offset(w * 0.80, h * 0.84), h * 0.08, wheel);
    c.drawCircle(Offset(w * 0.20, h * 0.84), h * 0.03,
        Paint()..color = Colors.white54);
    c.drawCircle(Offset(w * 0.80, h * 0.84), h * 0.03,
        Paint()..color = Colors.white54);
    // Push handle
    c.drawLine(
      Offset(w * 0.86, h * 0.52),
      Offset(w * 0.94, h * 0.36),
      Paint()
        ..color = const Color(0xFFA0A8B8)
        ..strokeWidth = 2.6,
    );
    // Messy overflowing clothes mound (colorful hawker pile!)
    final List<List<dynamic>> pile = [
      [0.24, 0.42, 0.28, 0.22, const Color(0xFFFF6B81)],
      [0.48, 0.34, 0.32, 0.24, const Color(0xFFFFD166)],
      [0.68, 0.44, 0.26, 0.20, const Color(0xFF4CC9F0)],
      [0.38, 0.46, 0.30, 0.22, const Color(0xFFA8E6CF)],
      [0.58, 0.40, 0.26, 0.20, const Color(0xFFC77DFF)],
    ];
    for (final p in pile) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(w * (p[0] as double), h * (p[1] as double)),
          width: w * (p[2] as double),
          height: h * (p[3] as double),
        ),
        Paint()..color = p[4] as Color,
      );
    }
    // Metal wire cart bin
    _rrect(c, Rect.fromLTWH(w * 0.12, h * 0.46, w * 0.76, h * 0.32), 6,
        const Color(0xFF5D6778).withAlpha(220),
        stroke: const Color(0xFFB5BECE), strokeWidth: 1.8);
    // Promo cardboard sign "$20!"
    _rrect(c, Rect.fromLTWH(w * 0.36, h * 0.54, w * 0.28, h * 0.16), 3,
        const Color(0xFFFFE066),
        stroke: const Color(0xFFD62828), strokeWidth: 1.2);
  }

  // --- Lv.3 Luxe Lit Boutique Clothing Rack (with warm LED top bar & spotlight beams!) ---
  void _paintLuxeClothingRack(Canvas c, double w, double h) {
    // Cream-marble display plinth base
    _rrect(c, Rect.fromLTWH(w * 0.08, h * 0.74, w * 0.84, h * 0.13), 5,
        const Color(0xFFF3EFE8),
        stroke: const Color(0xFFD9AE58), strokeWidth: 1.5);

    // Warm golden LED spotlight cone shining down on garments
    final Path lightCone = Path()
      ..moveTo(w * 0.16, h * 0.16)
      ..lineTo(w * 0.84, h * 0.16)
      ..lineTo(w * 0.92, h * 0.76)
      ..lineTo(w * 0.08, h * 0.76)
      ..close();
    c.drawPath(
      lightCone,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFFFE599).withAlpha(110),
            const Color(0xFFFFD875).withAlpha(32),
            const Color(0xFFFFD875).withAlpha(0),
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.15, w, h * 0.62)),
    );

    // Brushed champagne-gold arch frame
    final gold = Paint()
      ..color = const Color(0xFFE5B962)
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke;
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, h * 0.14, w * 0.76, h * 0.64),
        const Radius.circular(8),
      ),
      gold,
    );

    // Glowing warm LED strip + 3 mini gallery spotlights along the top bar
    c.drawLine(
      Offset(w * 0.16, h * 0.16),
      Offset(w * 0.84, h * 0.16),
      Paint()
        ..color = const Color(0xFFFFF4C2)
        ..strokeWidth = 2.6
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    for (final double sx in [0.28, 0.50, 0.72]) {
      c.drawCircle(
        Offset(w * sx, h * 0.16),
        2.4,
        Paint()..color = const Color(0xFFFFFAE0),
      );
    }

    // Neatly spaced hanging designer tops
    final colors = [
      const Color(0xFFF7EDE2),
      const Color(0xFFF28482),
      const Color(0xFF84A59D),
      const Color(0xFF2B2D42),
    ];
    for (int i = 0; i < colors.length; i++) {
      final double x = w * (0.20 + i * 0.165);
      _rrect(
        c,
        Rect.fromLTWH(x, h * 0.24, w * 0.12, h * 0.40),
        5,
        colors[i],
        stroke: Colors.white30,
      );
    }
  }

  // --- Lv.3 Couture Mannequin ---
  void _paintMannequin(Canvas c, double w, double h) {
    final gold = Paint()
      ..color = const Color(0xFFE5B962)
      ..strokeWidth = 2.4;
    c.drawLine(Offset(w * 0.5, h * 0.58), Offset(w * 0.5, h * 0.85), gold);
    c.drawLine(Offset(w * 0.30, h * 0.86), Offset(w * 0.70, h * 0.86), gold);
    // Sculpted couture torso dress
    final path = Path()
      ..moveTo(w * 0.34, h * 0.20)
      ..lineTo(w * 0.66, h * 0.20)
      ..lineTo(w * 0.60, h * 0.46)
      ..lineTo(w * 0.72, h * 0.64)
      ..lineTo(w * 0.28, h * 0.64)
      ..lineTo(w * 0.40, h * 0.46)
      ..close();
    c.drawPath(path, Paint()..color = const Color(0xFFF5E6D3));
    c.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFD9B26F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    c.drawCircle(
        Offset(w * 0.5, h * 0.15), h * 0.05, Paint()..color = const Color(0xFFE5B962));
  }

  // --- Lv.1 Bottoms Cardboard Box Street Stall ---
  void _paintCardboardBottomsStall(Canvas c, double w, double h) {
    // Blue-grey canvas tarp on floor
    _rrect(c, Rect.fromLTWH(w * 0.06, h * 0.60, w * 0.88, h * 0.26), 6,
        const Color(0xFF456990),
        stroke: Colors.white24);
    // Cardboard boxes
    _rrect(c, Rect.fromLTWH(w * 0.14, h * 0.36, w * 0.36, h * 0.34), 4,
        const Color(0xFFC49A6C),
        stroke: const Color(0xFF8B633C));
    _rrect(c, Rect.fromLTWH(w * 0.52, h * 0.42, w * 0.34, h * 0.28), 4,
        const Color(0xFFB5895A),
        stroke: const Color(0xFF7D5733));
    // Folded jeans & skirts spilling out
    _rrect(c, Rect.fromLTWH(w * 0.18, h * 0.26, w * 0.26, h * 0.14), 5,
        const Color(0xFF3A6EA5));
    _rrect(c, Rect.fromLTWH(w * 0.55, h * 0.32, w * 0.24, h * 0.14), 5,
        const Color(0xFFE07A5F));
  }

  // --- Lv.3 Luxe Bottoms Display Table ---
  void _paintLuxeBottomsTable(Canvas c, double w, double h) {
    _rrect(c, Rect.fromLTWH(w * 0.10, h * 0.42, w * 0.80, h * 0.42), 8,
        const Color(0xFFEDE4D5),
        stroke: const Color(0xFFD9B26F), strokeWidth: 1.8);
    // Crisp folded denim & pleated stacks
    _rrect(c, Rect.fromLTWH(w * 0.18, h * 0.26, w * 0.26, h * 0.16), 4,
        const Color(0xFF3D5A80));
    _rrect(c, Rect.fromLTWH(w * 0.20, h * 0.18, w * 0.22, h * 0.10), 4,
        const Color(0xFF98C1D9));
    _rrect(c, Rect.fromLTWH(w * 0.54, h * 0.26, w * 0.26, h * 0.16), 4,
        const Color(0xFFE5989B));
  }

  // --- Lv.3 Arch Full-Length Mirror ---
  void _paintArchMirror(Canvas c, double w, double h) {
    _rrect(c, Rect.fromLTWH(w * 0.22, h * 0.08, w * 0.56, h * 0.78), 26,
        const Color(0xFFD8ECF8),
        stroke: const Color(0xFFE5B962), strokeWidth: 2.8);
    c.drawLine(
      Offset(w * 0.32, h * 0.72),
      Offset(w * 0.66, h * 0.22),
      Paint()
        ..color = Colors.white70
        ..strokeWidth = 2.4,
    );
  }

  // --- Lv.1 Shoes Street Mat + Boxes ---
  void _paintStreetShoeMat(Canvas c, double w, double h) {
    _rrect(c, Rect.fromLTWH(w * 0.06, h * 0.52, w * 0.88, h * 0.34), 6,
        const Color(0xFF6C757D),
        stroke: Colors.white24);
    // Scattered shoe boxes & sneakers
    _rrect(c, Rect.fromLTWH(w * 0.12, h * 0.36, w * 0.24, h * 0.22), 3,
        const Color(0xFFE76F51));
    _rrect(c, Rect.fromLTWH(w * 0.42, h * 0.44, w * 0.20, h * 0.18), 5,
        const Color(0xFFF4F1DE));
    _rrect(c, Rect.fromLTWH(w * 0.66, h * 0.38, w * 0.22, h * 0.22), 3,
        const Color(0xFF2A9D8F));
  }

  // --- Lv.3 Luxe Black-Gold Illuminated Shoe Wall ---
  void _paintLuxeShoeWall(Canvas c, double w, double h) {
    _rrect(c, Rect.fromLTWH(w * 0.08, h * 0.10, w * 0.84, h * 0.76), 8,
        const Color(0xFF171B26),
        stroke: const Color(0xFFE5B962), strokeWidth: 2.0);
    for (int row = 0; row < 3; row++) {
      final double y = h * (0.28 + row * 0.22);
      c.drawLine(
        Offset(w * 0.13, y),
        Offset(w * 0.87, y),
        Paint()
          ..color = const Color(0xFFFFD873)
          ..strokeWidth = 2.0,
      );
      // Display sneakers on glowing shelves
      for (int col = 0; col < 3; col++) {
        final double x = w * (0.18 + col * 0.24);
        _rrect(
          c,
          Rect.fromLTWH(x, y - h * 0.11, w * 0.15, h * 0.09),
          4,
          col == 1 ? const Color(0xFFFF6B81) : Colors.white,
        );
      }
    }
  }

  // --- Lv.2 Velvet Shoe Try-On Bench ---
  void _paintVelvetBench(Canvas c, double w, double h) {
    _rrect(c, Rect.fromLTWH(w * 0.20, h * 0.64, w * 0.60, h * 0.20), 6,
        const Color(0xFFD9B26F));
    _rrect(c, Rect.fromLTWH(w * 0.14, h * 0.42, w * 0.72, h * 0.28), 14,
        const Color(0xFF8E5572),
        stroke: Colors.white24);
  }

  // --- Lv.1 Folding Accessory Stall ---
  void _paintFoldingAccessoryStall(Canvas c, double w, double h) {
    final leg = Paint()
      ..color = const Color(0xFF9EA7B8)
      ..strokeWidth = 2.2;
    c.drawLine(Offset(w * 0.16, h * 0.56), Offset(w * 0.24, h * 0.86), leg);
    c.drawLine(Offset(w * 0.84, h * 0.56), Offset(w * 0.76, h * 0.86), leg);
    _rrect(c, Rect.fromLTWH(w * 0.08, h * 0.42, w * 0.84, h * 0.20), 4,
        const Color(0xFF4A3B5C),
        stroke: Colors.white24);
    // Tiny sparkling trinkets laid out on velvet cloth
    for (int i = 0; i < 4; i++) {
      c.drawCircle(
        Offset(w * (0.22 + i * 0.18), h * 0.40),
        h * 0.055,
        Paint()..color = i.isEven ? const Color(0xFFFFD166) : const Color(0xFF00E5FF),
      );
    }
  }

  // --- Lv.3 Luxe Crystal Jewelry Showcase ---
  void _paintLuxeJewelryCase(Canvas c, double w, double h) {
    _rrect(c, Rect.fromLTWH(w * 0.08, h * 0.48, w * 0.84, h * 0.38), 7,
        const Color(0xFF202534),
        stroke: const Color(0xFFE5B962), strokeWidth: 1.8);
    // Illuminated glass display dome
    _rrect(c, Rect.fromLTWH(w * 0.10, h * 0.18, w * 0.80, h * 0.32), 6,
        const Color(0xFF90E0EF).withAlpha(110),
        stroke: const Color(0xFFE5B962), strokeWidth: 1.6);
    for (int i = 0; i < 3; i++) {
      c.drawCircle(
        Offset(w * (0.26 + i * 0.24), h * 0.36),
        h * 0.065,
        Paint()..color = const Color(0xFFFFE599),
      );
    }
  }

  // --- Lv.2 Brass Hat & Bag Stand ---
  void _paintHatBagStand(Canvas c, double w, double h) {
    final gold = Paint()
      ..color = const Color(0xFFE5B962)
      ..strokeWidth = 2.6;
    c.drawLine(Offset(w * 0.5, h * 0.22), Offset(w * 0.5, h * 0.85), gold);
    c.drawOval(Rect.fromLTWH(w * 0.26, h * 0.78, w * 0.48, h * 0.10),
        Paint()..color = const Color(0xFFD9B26F));
    // Boutique hat on top
    c.drawOval(Rect.fromLTWH(w * 0.18, h * 0.16, w * 0.64, h * 0.18),
        Paint()..color = const Color(0xFFF4D35E));
    c.drawArc(
      Rect.fromLTWH(w * 0.28, h * 0.06, w * 0.44, h * 0.24),
      math.pi,
      math.pi,
      true,
      Paint()..color = const Color(0xFFEE964B),
    );
  }

  // --- Lv.1 Beauty Cosmetics Trolley ---
  void _paintBeautyTrolley(Canvas c, double w, double h) {
    _rrect(c, Rect.fromLTWH(w * 0.18, h * 0.32, w * 0.64, h * 0.50), 6,
        const Color(0xFFECE4E8),
        stroke: const Color(0xFFB5A8B0), strokeWidth: 1.6);
    c.drawLine(Offset(w * 0.18, h * 0.56), Offset(w * 0.82, h * 0.56),
        Paint()..color = const Color(0xFFB5A8B0)..strokeWidth = 1.6);
    // Tiny skincare bottles
    _rrect(c, Rect.fromLTWH(w * 0.26, h * 0.16, w * 0.16, h * 0.16), 3,
        const Color(0xFFFFB5C2));
    _rrect(c, Rect.fromLTWH(w * 0.52, h * 0.14, w * 0.18, h * 0.18), 3,
        const Color(0xFFA8DADC));
  }

  // --- Lv.3 Luxe Cream Spa Bed ---
  void _paintLuxeSpaBed(Canvas c, double w, double h) {
    _rrect(c, Rect.fromLTWH(w * 0.10, h * 0.58, w * 0.80, h * 0.26), 6,
        const Color(0xFFD9B26F));
    _rrect(c, Rect.fromLTWH(w * 0.08, h * 0.34, w * 0.84, h * 0.30), 12,
        const Color(0xFFFFF6EB),
        stroke: const Color(0xFFE0C9A6), strokeWidth: 1.6);
    // Soft plush headrest pillow
    _rrect(c, Rect.fromLTWH(w * 0.12, h * 0.24, w * 0.22, h * 0.16), 8,
        const Color(0xFFFFD8E4));
  }

  // --- Lv.3 Illuminated Skincare Serum Shelf ---
  void _paintSerumShelf(Canvas c, double w, double h) {
    _rrect(c, Rect.fromLTWH(w * 0.08, h * 0.10, w * 0.84, h * 0.76), 8,
        const Color(0xFFF6EFE6),
        stroke: const Color(0xFFD9B26F), strokeWidth: 2.0);
    for (int row = 0; row < 3; row++) {
      final double y = h * (0.28 + row * 0.22);
      c.drawLine(
        Offset(w * 0.13, y),
        Offset(w * 0.87, y),
        Paint()..color = const Color(0xFFD9B26F)..strokeWidth = 1.8,
      );
      for (int col = 0; col < 4; col++) {
        _rrect(
          c,
          Rect.fromLTWH(w * (0.16 + col * 0.18), y - h * 0.12, w * 0.10, h * 0.11),
          3,
          col.isEven ? const Color(0xFFFFC8DD) : const Color(0xFFFFE5B4),
        );
      }
    }
  }

  // --- Shared Cashier Desk (Wood / Marble) ---
  void _paintCashierDesk(Canvas c, double w, double h, {required bool isMarble}) {
    _rrect(
      c,
      Rect.fromLTWH(w * 0.08, h * 0.36, w * 0.84, h * 0.50),
      8,
      isMarble ? const Color(0xFFF4EFE6) : const Color(0xFF9C724E),
      stroke: isMarble ? const Color(0xFFE5B962) : const Color(0xFF5A3D28),
      strokeWidth: 2.0,
    );
    // POS monitor screen
    _rrect(c, Rect.fromLTWH(w * 0.36, h * 0.16, w * 0.28, h * 0.20), 4,
        const Color(0xFF141E30),
        stroke: const Color(0xFF00E5FF), strokeWidth: 1.4);
  }

  // --- Shared Velvet Guest Chair ---
  void _paintVelvetGuestChair(Canvas c, double w, double h) {
    final gold = Paint()
      ..color = const Color(0xFFE5B962)
      ..strokeWidth = 2.2;
    c.drawLine(Offset(w * 0.28, h * 0.64), Offset(w * 0.24, h * 0.86), gold);
    c.drawLine(Offset(w * 0.72, h * 0.64), Offset(w * 0.76, h * 0.86), gold);
    _rrect(c, Rect.fromLTWH(w * 0.18, h * 0.22, w * 0.64, h * 0.44), 14,
        const Color(0xFFD8A7B1),
        stroke: Colors.white30);
  }

  // --- Shared Cream Cloud Sofa ---
  void _paintCloudSofa(Canvas c, double w, double h) {
    _rrect(c, Rect.fromLTWH(w * 0.08, h * 0.24, w * 0.84, h * 0.40), 16,
        const Color(0xFFF6EFE6),
        stroke: const Color(0xFFD9C7B2), strokeWidth: 1.5);
    _rrect(c, Rect.fromLTWH(w * 0.06, h * 0.46, w * 0.88, h * 0.32), 14,
        const Color(0xFFFFFAF2),
        stroke: const Color(0xFFD9B26F), strokeWidth: 1.4);
    // Accent throw pillows
    _rrect(c, Rect.fromLTWH(w * 0.16, h * 0.34, w * 0.18, h * 0.18), 6,
        const Color(0xFFE8B4BC));
    _rrect(c, Rect.fromLTWH(w * 0.66, h * 0.34, w * 0.18, h * 0.18), 6,
        const Color(0xFFFFD885));
  }

  // --- Shared Potted Olive / Monstera Plant ---
  void _paintPottedPlant(Canvas c, double w, double h) {
    // Cream ceramic planter
    _rrect(c, Rect.fromLTWH(w * 0.26, h * 0.56, w * 0.48, h * 0.30), 8,
        const Color(0xFFEDE3D4),
        stroke: const Color(0xFFD9B26F), strokeWidth: 1.4);
    // Lush tropical leaves
    c.drawOval(Rect.fromLTWH(w * 0.16, h * 0.24, w * 0.38, h * 0.34),
        Paint()..color = const Color(0xFF40916C));
    c.drawOval(Rect.fromLTWH(w * 0.46, h * 0.22, w * 0.38, h * 0.34),
        Paint()..color = const Color(0xFF52B788));
    c.drawOval(Rect.fromLTWH(w * 0.30, h * 0.10, w * 0.40, h * 0.34),
        Paint()..color = const Color(0xFF74C69D));
  }

  // --- Shared Warm Golden Arch Floor Lamp ---
  void _paintFloorLamp(Canvas c, double w, double h) {
    final gold = Paint()
      ..color = const Color(0xFFE5B962)
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke;
    c.drawOval(Rect.fromLTWH(w * 0.28, h * 0.78, w * 0.44, h * 0.10),
        Paint()..color = const Color(0xFFD9B26F));
    final path = Path()
      ..moveTo(w * 0.50, h * 0.82)
      ..lineTo(w * 0.50, h * 0.24)
      ..quadraticBezierTo(w * 0.50, h * 0.10, w * 0.68, h * 0.16);
    c.drawPath(path, gold);
    // Warm sunlit bulb glow
    c.drawCircle(
      Offset(w * 0.68, h * 0.22),
      h * 0.18,
      Paint()
        ..color = const Color(0xFFFFDE8A).withAlpha(110)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    c.drawCircle(Offset(w * 0.68, h * 0.22), h * 0.08,
        Paint()..color = const Color(0xFFFFF8DC));
  }

  // --- Shared Creamy Mint Flower Rug (walkable floor layer!) ---
  void _paintFlowerRug(Canvas c, double w, double h) {
    final Offset center = Offset(w * 0.5, h * 0.56);
    final double rx = w * 0.44;
    final double ry = h * 0.34;
    // Soft pastel mint scalloped cloud petals
    final Paint outerMint = Paint()..color = const Color(0xFFC9EAE0);
    for (int i = 0; i < 8; i++) {
      final double a = (i / 8) * math.pi * 2;
      c.drawOval(
        Rect.fromCenter(
          center: Offset(
            center.dx + math.cos(a) * rx * 0.55,
            center.dy + math.sin(a) * ry * 0.55,
          ),
          width: rx * 0.95,
          height: ry * 0.95,
        ),
        outerMint,
      );
    }
    // Warm ivory inner circle
    c.drawOval(
      Rect.fromCenter(center: center, width: rx * 1.42, height: ry * 1.38),
      Paint()..color = const Color(0xFFFFF8EB),
    );
    // Cute pastel yellow daisy flower center
    final Paint petal = Paint()..color = const Color(0xFFFFE599);
    for (int i = 0; i < 6; i++) {
      final double a = (i / 6) * math.pi * 2;
      c.drawOval(
        Rect.fromCenter(
          center: Offset(
            center.dx + math.cos(a) * rx * 0.22,
            center.dy + math.sin(a) * ry * 0.22,
          ),
          width: rx * 0.36,
          height: ry * 0.36,
        ),
        petal,
      );
    }
    c.drawOval(
      Rect.fromCenter(center: center, width: rx * 0.32, height: ry * 0.28),
      Paint()..color = const Color(0xFFFFB5C2),
    );
  }

  // --- Shared French Pastel Round Tea Table + Two Chairs ---
  void _paintRoundTeaTable(Canvas c, double w, double h) {
    // Left & right mint pastel café chairs
    _rrect(c, Rect.fromLTWH(w * 0.08, h * 0.42, w * 0.22, h * 0.32), 8,
        const Color(0xFF9ED5C5),
        stroke: Colors.white54);
    _rrect(c, Rect.fromLTWH(w * 0.70, h * 0.42, w * 0.22, h * 0.32), 8,
        const Color(0xFF9ED5C5),
        stroke: Colors.white54);
    // Table pedestal
    _rrect(c, Rect.fromLTWH(w * 0.46, h * 0.54, w * 0.08, h * 0.30), 3,
        const Color(0xFFD9C7B2));
    // Round cream tabletop
    c.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.48), width: w * 0.48, height: h * 0.26),
      Paint()..color = const Color(0xFFFFFAF0),
    );
    c.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.48), width: w * 0.48, height: h * 0.26),
      Paint()
        ..color = const Color(0xFFE2D4C0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    // Tiny dessert plate & mint tablecloth runner
    c.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.47), width: w * 0.24, height: h * 0.13),
      Paint()..color = const Color(0xFFB5E2D6),
    );
    c.drawCircle(Offset(w * 0.5, h * 0.46), h * 0.038,
        Paint()..color = const Color(0xFFFFA5B8));
  }

  @override
  bool shouldRepaint(covariant _ShopFurniturePainter oldDelegate) =>
      oldDelegate.styleKey != styleKey;
}
