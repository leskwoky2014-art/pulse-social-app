import 'package:flutter/material.dart';

// -----------------------------------------------------------------------------
// 個人簽名、等級月卡與出生日期/星座/生肖版塊 (profile_bio_zodiac_section.dart)
// -----------------------------------------------------------------------------
class ProfileBioZodiacSection extends StatelessWidget {
  final String bioText;
  final bool isPlaceholderBio;
  final VoidCallback? onTapBio;
  final String levelText;
  final double levelProgress;
  final Color primaryColor;
  final bool isSelf;
  final int monthlyCardDays;
  final bool isMonthlyCardActive;
  final VoidCallback? onTapMonthlyCard;
  final bool showBirthdayConstellation;
  final String birthdayText;
  final String zodiacText;
  final String chineseZodiacText;

  const ProfileBioZodiacSection({
    super.key,
    required this.bioText,
    this.isPlaceholderBio = false,
    this.onTapBio,
    required this.levelText,
    required this.levelProgress,
    required this.primaryColor,
    this.isSelf = true,
    this.monthlyCardDays = 26,
    this.isMonthlyCardActive = true,
    this.onTapMonthlyCard,
    this.showBirthdayConstellation = true,
    required this.birthdayText,
    required this.zodiacText,
    required this.chineseZodiacText,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: onTapBio,
          child: Text(
            bioText,
            style: TextStyle(
              color: isPlaceholderBio ? Colors.white38 : Colors.white70,
              fontSize: 11,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              levelText,
              style: TextStyle(
                color: primaryColor,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: levelProgress.clamp(0.0, 1.0),
                  minHeight: 4,
                  backgroundColor: Colors.white12,
                  valueColor: AlwaysStoppedAnimation(primaryColor),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (isSelf)
          GestureDetector(
            onTap: onTapMonthlyCard,
            child: Row(
              children: [
                const Text('月卡還剩', style: TextStyle(color: Colors.white70, fontSize: 11)),
                const SizedBox(width: 2),
                Text(
                  '$monthlyCardDays',
                  style: const TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 2),
                const Text('天', style: TextStyle(color: Colors.white70, fontSize: 11)),
              ],
            ),
          )
        else
          Row(
            children: [
              const Text('月卡會員', style: TextStyle(color: Colors.white54, fontSize: 11)),
              const SizedBox(width: 6),
              Text(
                isMonthlyCardActive ? '👑 尊貴生效中' : '未生效',
                style: TextStyle(
                  color: isMonthlyCardActive ? const Color(0xFFFFD700) : Colors.white38,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        if (showBirthdayConstellation)
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Text(
                '出生日期 : $birthdayText',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              const SizedBox(width: 16),
              Text(
                '星座 : $zodiacText',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              const SizedBox(width: 16),
              Text(
                '生肖 : $chineseZodiacText',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          )
        else
          const Text(
            '🔒 出生日期、星座與生肖已依隱私設定隱藏',
            style: TextStyle(color: Colors.white38, fontSize: 10.5),
          ),
      ],
    );
  }
}