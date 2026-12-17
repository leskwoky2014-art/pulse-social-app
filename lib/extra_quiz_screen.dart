import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_shared_state.dart';

enum ExtraQuizMode { enneagram, iq }

class ExtraQuizStorage {
  ExtraQuizStorage._();

  static String _key(ExtraQuizMode mode, String uid) {
    final String cleanUid = uid.trim().isNotEmpty ? uid.trim() : 'guest';
    return mode == ExtraQuizMode.enneagram
        ? 'persisted_enneagram_v1_$cleanUid'
        : 'persisted_iq_v1_$cleanUid';
  }

  static Future<String> loadBadge(ExtraQuizMode mode, String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getString(_key(mode, uid)) ?? '').trim();
    } catch (_) {
      return '';
    }
  }

  static Future<void> saveBadge(
      ExtraQuizMode mode, String uid, String badge) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(mode, uid), badge.trim());
    } catch (_) {}
  }
}

class ExtraQuizScreen extends StatefulWidget {
  final ExtraQuizMode mode;
  final String userId;

  const ExtraQuizScreen({
    super.key,
    required this.mode,
    this.userId = '',
  });

  @override
  State<ExtraQuizScreen> createState() => _ExtraQuizScreenState();
}

class _ExtraQuizScreenState extends State<ExtraQuizScreen> {
  static const Color _bgDark = Color(0xFF070B14);
  static const Color _cardDark = Color(0xFF121826);
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);

  int _index = 0;
  bool _finished = false;
  bool _isSubmitting = false;
  final Map<int, int> _enneagramScores = {};
  int _iqCorrectCount = 0;
  String _resultBadge = '';
  String _resultTitle = '';
  String _resultDescription = '';

  static const List<Map<String, dynamic>> _enneagramQuestions = [
    {
      'q': '籌備一場朋友聚會時，你最在乎的是什麼？',
      'options': [
        {'text': '流程安排周全、細節到位、不失禮', 'type': 1},
        {'text': '每個人都被照顧到、玩得開心自在', 'type': 2},
        {'text': '氣氛夠高級、大家覺得這次聚會超有面子', 'type': 3},
      ],
    },
    {
      'q': '當你感到壓力很大時，最常出現的內心反應是？',
      'options': [
        {'text': '覺得沒人真正懂自己的感受，想躲起來沉澱', 'type': 4},
        {'text': '退一步冷靜分析、蒐集更多資訊才安心', 'type': 5},
        {'text': '腦中浮現各種可能出錯的狀況，想提前做好備案', 'type': 6},
      ],
    },
    {
      'q': '突然多出三天連假，你第一直覺想怎麼過？',
      'options': [
        {'text': '立刻探索沒去過的新餐廳、快閃旅行或新鮮活動', 'type': 7},
        {'text': '自己當主導者，約上熟人痛快局一場、說走就走', 'type': 8},
        {'text': '慢悠悠睡到自然醒，和舒服的人輕鬆吃頓飯', 'type': 9},
      ],
    },
    {
      'q': '朋友對你最多的正面評價通常是？',
      'options': [
        {'text': '很有原則又靠譜，交給你的事絕不馬虎', 'type': 1},
        {'text': '溫暖體貼、總能察覺別人的需要', 'type': 2},
        {'text': '效率超高、目標明確、做什麼都很亮眼', 'type': 3},
      ],
    },
    {
      'q': '面對一段新認識的社交關係，你比較偏向？',
      'options': [
        {'text': '重視靈魂共鳴與美感品味，不想流於表面客套', 'type': 4},
        {'text': '保持適當距離，喜歡聊有深度的知識或觀點', 'type': 5},
        {'text': '先觀察對方是否真誠可靠，建立信任後就超講義氣', 'type': 6},
      ],
    },
    {
      'q': '在群組討論意見分歧時，你通常扮演什麼角色？',
      'options': [
        {'text': '拋出幽默點子或新方案，讓大家別卡在負面情緒裡', 'type': 7},
        {'text': '直接點出核心問題、拍板做決定帶大家往前走', 'type': 8},
        {'text': '聽完各方想法後溫和協調，找出大家都舒服的共識', 'type': 9},
      ],
    },
    {
      'q': '以下哪一句話最能打中你內心的渴望？',
      'options': [
        {'text': '把事情做到對、做到好，活得問心無愧', 'type': 1},
        {'text': '被需要、被珍惜，讓身邊的人因我而幸福', 'type': 2},
        {'text': '活出獨一無二的風格與深刻的人生體驗', 'type': 4},
      ],
    },
    {
      'q': '遇到不熟悉的新領域時，你習慣怎麼切入？',
      'options': [
        {'text': '快速抓重點、先做出可見成果再持續優化', 'type': 3},
        {'text': '把底層原理研究透徹，確保自己完全掌握', 'type': 5},
        {'text': '確認風險與規則，找信任的夥伴一起推進', 'type': 6},
      ],
    },
    {
      'q': '理想中的週末生活節奏更接近哪一種？',
      'options': [
        {'text': '豐富多彩、充滿驚喜與好玩的新鮮體驗', 'type': 7},
        {'text': '爽快俐落、有掌控感，和真性情的人直來直往', 'type': 8},
        {'text': '平靜和諧、無壓力，靜靜享受當下的小確幸', 'type': 9},
      ],
    },
  ];

  static const Map<int, Map<String, String>> _enneagramMeta = {
    1: {
      'badge': '1號 完美家',
      'title': '1號 · 理想原則完美家',
      'desc': '注重品質與誠信，做事有條理又有審美要求，是團隊裡最令人安心的品質把關者。',
    },
    2: {
      'badge': '2號 暖心家',
      'title': '2號 · 溫暖共情助人者',
      'desc': '天生敏銳體貼，擅長照顧氣氛與他人的感受，在社交場合裡總能散發親切魅力。',
    },
    3: {
      'badge': '3號 成就家',
      'title': '3號 · 閃耀行動成就者',
      'desc': '目標感強、執行力滿分，懂得展現個人亮點，總能把生活與社交經營得光彩奪目。',
    },
    4: {
      'badge': '4號 藝術家',
      'title': '4號 · 獨具美感浪漫家',
      'desc': '情感細膩、品味獨特，不隨波逐流，最看重真誠的靈魂交流與生活美學。',
    },
    5: {
      'badge': '5號 觀察家',
      'title': '5號 · 深度洞察思考家',
      'desc': '冷靜理性、知識淵博，喜歡探索事物本質，總能在關鍵時刻說出精闢見解。',
    },
    6: {
      'badge': '6號 守護者',
      'title': '6號 · 忠誠可靠守護者',
      'desc': '思慮周全、重視承諾與信任，一旦認定朋友就極度講義氣，是最佳同行夥伴。',
    },
    7: {
      'badge': '7號 冒險家',
      'title': '7號 · 樂觀靈感享樂家',
      'desc': '好奇心旺盛、點子源源不絕，熱愛探索美食與新奇活動，走到哪都是開心果。',
    },
    8: {
      'badge': '8號 領袖家',
      'title': '8號 · 果敢真性情領袖',
      'desc': '直率有魄力、保護欲強，遇事敢擔當不拖泥帶水，天生帶著強大氣場與號召力。',
    },
    9: {
      'badge': '9號 調和者',
      'title': '9號 · 溫柔治癒和平家',
      'desc': '包容大度、情緒穩定，與你相處毫無壓力，是大家最喜歡傾訴心事的治癒系搭子。',
    },
  };

  static const List<Map<String, dynamic>> _iqQuestions = [
    {
      'q': '找出數列下一個數字：\n2, 6, 12, 20, 30, ( ? )',
      'options': ['40', '42', '44', '46'],
      'answer': 1, // +4, +6, +8, +10, +12 -> 42
    },
    {
      'q': '如果所有 A 都是 B，且部分 B 是 C，以下哪項一定正確？',
      'options': [
        '所有 A 都是 C',
        '部分 A 是 C',
        '所有 C 都是 B',
        '以上皆不一定成立',
      ],
      'answer': 3,
    },
    {
      'q': '找出數列下一個數字：\n3, 9, 27, 81, ( ? )',
      'options': ['162', '216', '243', '324'],
      'answer': 2, // x3 -> 243
    },
    {
      'q': '「時鐘」之於「時間」，如同「溫度計」之於？',
      'options': ['天氣', '熱量', '溫度', '季節'],
      'answer': 2,
    },
    {
      'q': '5 台機器 5 分鐘可以製造 5 個零件，請問 100 台機器製造 100 個零件需要幾分鐘？',
      'options': ['1 分鐘', '5 分鐘', '20 分鐘', '100 分鐘'],
      'answer': 1,
    },
    {
      'q': '找出規律填入空格：\n1, 1, 2, 3, 5, 8, 13, ( ? )',
      'options': ['18', '20', '21', '26'],
      'answer': 2, // Fibonacci -> 21
    },
    {
      'q': '比賽中你超過了原本排第 2 名的人，你現在是第幾名？',
      'options': ['第 1 名', '第 2 名', '第 3 名', '無法判斷'],
      'answer': 1,
    },
    {
      'q': '一個正方體六個面全部塗成藍色後，切成 27 個相同小正方體，請問「完全沒塗到藍色」的小正方體有幾個？',
      'options': ['0 個', '1 個', '3 個', '6 個'],
      'answer': 1,
    },
    {
      'q': '找出數列下一個數字：\n100, 95, 85, 70, 50, ( ? )',
      'options': ['20', '25', '30', '35'],
      'answer': 1, // -5, -10, -15, -20, -25 -> 25
    },
    {
      'q': '若今天的前天是星期三，請問明天的後天是星期幾？',
      'options': ['星期日', '星期一', '星期二', '星期三'],
      'answer': 1, // 前天=三 -> 今天=五 -> 明天=六 -> 後天=一
    },
  ];

  bool get _isEnneagram => widget.mode == ExtraQuizMode.enneagram;

  int get _totalQuestions =>
      _isEnneagram ? _enneagramQuestions.length : _iqQuestions.length;

  Future<void> _selectEnneagramOption(int type) async {
    if (_isSubmitting || _finished) return;
    _enneagramScores[type] = (_enneagramScores[type] ?? 0) + 1;
    if (_index + 1 < _enneagramQuestions.length) {
      setState(() => _index++);
      return;
    }
    _isSubmitting = true;
    try {
      int bestType = 7;
      int bestScore = -1;
      for (final entry in _enneagramScores.entries) {
        if (entry.value > bestScore) {
          bestScore = entry.value;
          bestType = entry.key;
        }
      }
      final meta = _enneagramMeta[bestType] ?? _enneagramMeta[7]!;
      final String badge = meta['badge']!;
      await ExtraQuizStorage.saveBadge(
        ExtraQuizMode.enneagram,
        widget.userId,
        badge,
      );
      if (!mounted) return;
      setState(() {
        _finished = true;
        _resultBadge = badge;
        _resultTitle = meta['title']!;
        _resultDescription = meta['desc']!;
      });
      AppSharedState.instance.showTechBanner(
        '九型人格測驗完成：$badge',
        accentColor: _neonCyan,
      );
    } finally {
      _isSubmitting = false;
    }
  }

  Future<void> _selectIqOption(int optionIdx, int correctIdx) async {
    if (_isSubmitting || _finished) return;
    if (optionIdx == correctIdx) {
      _iqCorrectCount++;
    }
    if (_index + 1 < _iqQuestions.length) {
      setState(() => _index++);
      return;
    }
    _isSubmitting = true;
    try {
      final String badge;
      final String title;
      final String desc;
      if (_iqCorrectCount >= 9) {
        badge = 'IQ 135+';
        title = 'IQ 135+ · 頂尖邏輯天才';
        desc = '答對 $_iqCorrectCount / 10 題！你的數理推理、空間想像與反直覺判斷力皆屬極高水準。';
      } else if (_iqCorrectCount >= 7) {
        badge = 'IQ 125';
        title = 'IQ 125 · 敏銳策略思考家';
        desc = '答對 $_iqCorrectCount / 10 題！思維清晰敏捷，能快速抓出複雜問題的關鍵規律。';
      } else if (_iqCorrectCount >= 5) {
        badge = 'IQ 115';
        title = 'IQ 115 · 穩健邏輯推理者';
        desc = '答對 $_iqCorrectCount / 10 題！邏輯結構扎實，在日常分析與決策中表現優秀。';
      } else {
        badge = 'IQ 105';
        title = 'IQ 105 · 靈感直覺探索者';
        desc = '答對 $_iqCorrectCount / 10 題！偏重靈感與直覺思維，多玩邏輯題可迅速拉升敏捷度。';
      }
      await ExtraQuizStorage.saveBadge(
        ExtraQuizMode.iq,
        widget.userId,
        badge,
      );
      if (!mounted) return;
      setState(() {
        _finished = true;
        _resultBadge = badge;
        _resultTitle = title;
        _resultDescription = desc;
      });
      AppSharedState.instance.showTechBanner(
        'IQ 測試完成：$badge',
        accentColor: _neonYellow,
      );
    } finally {
      _isSubmitting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String pageTitle = _isEnneagram ? '九型人格測試' : 'IQ 智商測試';
    final Color accent = _isEnneagram ? _neonCyan : _neonYellow;

    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _bgDark,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: accent, size: 18),
          onPressed: () => Navigator.pop(context, _finished ? _resultBadge : null),
        ),
        title: Text(
          pageTitle,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          child: _finished ? _buildResultView(accent) : _buildQuestionView(accent),
        ),
      ),
    );
  }

  Widget _buildQuestionView(Color accent) {
    final double progress = (_index + 1) / _totalQuestions;
    final Map<String, dynamic> qData =
        _isEnneagram ? _enneagramQuestions[_index] : _iqQuestions[_index];
    final String questionText = (qData['q'] ?? '').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '第 ${_index + 1} / $_totalQuestions 題',
              style: TextStyle(color: accent, fontSize: 13),
            ),
            Text(
              '${(progress * 100).round()}%',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation(accent),
          ),
        ),
        const SizedBox(height: 24),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _cardDark,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.38)),
          ),
          child: Text(
            questionText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              height: 1.5,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Expanded(
          child: ListView(
            children: _isEnneagram
                ? [
                    for (final opt in (qData['options'] as List))
                      _buildOptionTile(
                        label: (opt as Map)['text'].toString(),
                        accent: accent,
                        onTap: () => _selectEnneagramOption(opt['type'] as int),
                      ),
                  ]
                : [
                    for (int i = 0; i < (qData['options'] as List).length; i++)
                      _buildOptionTile(
                        label:
                            '${String.fromCharCode(65 + i)}. ${(qData['options'] as List)[i]}',
                        accent: accent,
                        onTap: () =>
                            _selectIqOption(i, qData['answer'] as int),
                      ),
                  ],
          ),
        ),
      ],
    );
  }

  Widget _buildOptionTile({
    required String label,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            color: _cardDark,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.28)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: accent.withValues(alpha: 0.8), size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultView(Color accent) {
    return Center(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: _cardDark,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.65), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.18),
              blurRadius: 20,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _isEnneagram ? Icons.auto_awesome_rounded : Icons.psychology_rounded,
              color: accent,
              size: 46,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: accent),
              ),
              child: Text(
                _resultBadge,
                style: TextStyle(
                  color: accent,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _resultTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _resultDescription,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13.5,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context, _resultBadge),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent.withValues(alpha: 0.16),
                  side: BorderSide(color: accent),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  '完成並返回主頁',
                  style: TextStyle(color: accent, fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
