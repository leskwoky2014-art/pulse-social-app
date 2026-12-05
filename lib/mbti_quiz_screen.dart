import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';

class MbtiQuizScreen extends StatefulWidget {
  const MbtiQuizScreen({super.key});
  @override
  State<MbtiQuizScreen> createState() => _MbtiQuizScreenState();
}

class _MbtiQuizScreenState extends State<MbtiQuizScreen>
    with TickerProviderStateMixin {
  final AppSharedState _shared = AppSharedState.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  int _currentIndex = 0;
  final List _selectedAnswers = [];
  bool _isQuizFinished = false;
  String _calculatedMbti = '';
  String _flashingChoice = '';
  bool _isAdvancing = false;
  late AnimationController _flashController;
  late Animation _flashOpacity;
  late AnimationController _bgFlowController;

  final List _questions = [
    {
      'title': '週末剛結束一場熱鬧的聚會，接下來一天你更傾向怎麼過？',
      'dim': 'EI',
      'optionA': '趁著氣氛還在，約另一群朋友續攤或去新地方走走',
      'optionB': '留在家裡獨處、看書／追劇或整理自己的事，把電量充滿',
    },
    {
      'title': '走進一個完全不熟但大家聊得正嗨的場合時，你的第一反應通常是？',
      'dim': 'EI',
      'optionA': '很快找到切入點加入對話，邊聊邊熟絡',
      'optionB': '先在旁邊觀察氣氛與人物關係，等合適時機再開口',
    },
    {
      'title': '當你腦中冒出一個新點子或正在煩惱某件事時，你習慣怎麼處理？',
      'dim': 'EI',
      'optionA': '找人聊出來，在對話和討論中把想法理清',
      'optionB': '先自己在心裡反覆推演、沉澱，想清楚了再說',
    },
    {
      'title': '連續好幾天行程滿檔、一直和不同人互動，你會有什麼感覺？',
      'dim': 'EI',
      'optionA': '覺得充實有活力，只要有休息空檔就能很快恢復',
      'optionB': '即使聊得很開心，也會覺得社交能量被抽乾，急需獨處安靜一下',
    },
    {
      'title': '在一個聚會或小群體裡，你通常更偏向是？',
      'dim': 'EI',
      'optionA': '主動拋話題、帶動節奏，讓氣氛熱起來的人',
      'optionB': '聽大家說完後，給出精簡、關鍵或深思熟慮回應的人',
    },
    {
      'title': '聽別人分享一趟旅行或一段經歷時，你更容易記住什麼？',
      'dim': 'SN',
      'optionA': '具體細節：去了哪裡、吃了什麼、花了多少時間、發生了什麼事',
      'optionB': '整體氛圍與意義：那趟旅程帶來的感覺、轉折或背後的啟發',
    },
    {
      'title': '面對一項全新的任務或工具，你比較喜歡哪種開始方式？',
      'dim': 'SN',
      'optionA': '先看清楚現有做法、步驟或範例，踏實照著走再調整',
      'optionB': '先看整體方向與可能性，喜歡自己摸索或跳躍式發想',
    },
    {
      'title': '看電影、影集或故事時，你更容易被哪一種情節吸引？',
      'dim': 'SN',
      'optionA': '寫實細膩、貼近現實生活、因果清楚的描寫',
      'optionB': '伏筆很深、充滿隱喻、世界觀宏大或腦洞很大的設定',
    },
    {
      'title': '做計畫時，你通常更看重哪一部分？',
      'dim': 'SN',
      'optionA': '眼下可執行的步驟、資源條件與實際可行性',
      'optionB': '長遠願景、未來趨勢以及「如果這樣做會變成什麼樣」的想像',
    },
    {
      'title': '別人形容你「想法很有特色」時，通常是指你？',
      'dim': 'SN',
      'optionA': '觀察很敏銳，總能注意到別人忽略的具體細節與現實盲點',
      'optionB': '聯想力很強，常把看似不相關的事串在一起看到新格局',
    },
    {
      'title': '朋友跟你傾訴一個兩難抉擇時，你第一時間更想做的是？',
      'dim': 'TF',
      'optionA': '幫他拆解利弊、分析後果，找出最客觀合理的做法',
      'optionB': '先同理他的感受與處境，讓他覺得被理解、被接住',
    },
    {
      'title': '在團隊合作中遇到意見不合，你更看重什麼？',
      'dim': 'TF',
      'optionA': '規則是否公平、邏輯是否站得住腳、方案是否有效率',
      'optionB': '大家的情緒是否受影響、關係是否和諧、每個人是否被尊重',
    },
    {
      'title': '當有人指出你某個做法有問題時，你心裡最先在意的通常是？',
      'dim': 'TF',
      'optionA': '對方的論點有沒有道理、事實根據是否充足',
      'optionB': '對方的語氣與動機是否善意，這會不會影響彼此關係',
    },
    {
      'title': '做重要決定（例如換工作、投資或重大合作）時，最後拍板的關鍵通常是？',
      'dim': 'TF',
      'optionA': '數據、風險評估與冷靜權衡後的利害得失',
      'optionB': '內心的價值觀、直覺喜好以及這件事帶給自己的意義感',
    },
    {
      'title': '你認為「成熟」在很大程度上代表？',
      'dim': 'TF',
      'optionA': '能夠抽離情緒、保持理性，用客觀標準處理問題',
      'optionB': '懂得體察人心、顧全大局，在堅持原則時保有溫度',
    },
    {
      'title': '面對出遊、聚會或專案截止日，你比較習慣哪種節奏？',
      'dim': 'JP',
      'optionA': '提前規劃好時間表與備案，按部就班推進比較安心',
      'optionB': '保留彈性空間，看現場狀況和靈感再決定下一步',
    },
    {
      'title': '桌面、行事曆或手機待辦清單的狀態，哪一種更像你？',
      'dim': 'JP',
      'optionA': '分類清楚、有先後順序，完成一項就劃掉一項很有成就感',
      'optionB': '隨性自在，重要事情記在心裡或靈活調整，不被死板清單綁住',
    },
    {
      'title': '當原本排好的計畫突然被打亂（例如下雨、改期或臨時變動）時，你的反應是？',
      'dim': 'JP',
      'optionA': '稍微覺得被打亂節奏，會想盡快重新排定新秩序',
      'optionB': '順水推舟，覺得「正好換個玩法」也滿不錯的',
    },
    {
      'title': '處理事情時，你更喜歡哪一種狀態？',
      'dim': 'JP',
      'optionA': '盡早做決定、把事情拍板定案，心裡踏實',
      'optionB': '保持選項開放，多看看有沒有更好的變化再收尾',
    },
    {
      'title': '在日常作息與做事風格上，你更接近哪一句話？',
      'dim': 'JP',
      'optionA': '「先求穩妥落地，再視情況優化。」',
      'optionB': '「先保持開放彈性，機會來了再順勢應變。」',
    },
  ];

  final Map _mbtiDescriptions = {
    'INTJ': {
      'role': '建築師',
      'tag': '全局戰略家',
      'desc': '思維深邃且目標導向，習慣在混亂中看清底層邏輯，永遠在追求更高效率與突破。',
    },
    'INTP': {
      'role': '邏輯學家',
      'tag': '真理探索者',
      'desc': '對思維體系與底層規律極其著迷，獨立客觀，不隨波逐流，最討厭虛偽與邏輯漏洞。',
    },
    'ENTJ': {
      'role': '指揮官',
      'tag': '天生破局者',
      'desc': '兼具大局觀與鐵腕執行力，善於整合資源與人脈，以結果說話，帶領方向毫不猶豫。',
    },
    'ENTP': {
      'role': '辯論家',
      'tag': '思維冒險家',
      'desc': '機智風趣、點子極多，喜歡挑戰既定規則與權威，在思想碰撞中總能看見未來的可能性。',
    },
    'INFJ': {
      'role': '提倡者',
      'tag': '精神引路人',
      'desc': '洞察敏銳且共情深厚，外表安靜沉穩，內心卻有一套堅定不可動搖的靈魂價值觀。',
    },
    'INFP': {
      'role': '調停者',
      'tag': '理想詩人',
      'desc': '內心世界豐富而純粹，極度珍視真實感與獨立自我，是能深刻同理世間一切脆弱的守護者。',
    },
    'ENFJ': {
      'role': '主人公',
      'tag': '團隊靈魂',
      'desc': '天生具備感染力與凝聚力，善於激發身邊人的潛力，是把眾人連結在一起的核心支柱。',
    },
    'ENFP': {
      'role': '競選者',
      'tag': '熱忱火花',
      'desc': '對生活永遠充滿好奇與渴望，充滿感染力的自由靈魂，總能用熱情點亮周遭的氣氛。',
    },
    'ISTJ': {
      'role': '物流師',
      'tag': '秩序基石',
      'desc': '穩健、守信、講求事實與規矩。把責任看得比什麼都重，是讓人百分之百安心的定海神針。',
    },
    'ISFJ': {
      'role': '守衛者',
      'tag': '溫暖護盾',
      'desc': '細緻體貼，默默付出而不求回報。記憶力極佳，總能在細微處照顧到身邊每一個人的需要。',
    },
    'ESTJ': {
      'role': '總經理',
      'tag': '實務掌舵人',
      'desc': '務實乾脆、原則分明，崇尚秩序與效率，擅長把混亂場面迅速理出清晰的規則與執行步驟。',
    },
    'ESFJ': {
      'role': '執政官',
      'tag': '社交潤滑劑',
      'desc': '極度懂得察言觀色與照顧他人感受，樂於熱心組織聚會，是團體中最溫暖的紐帶。',
    },
    'ISTP': {
      'role': '鑑賞家',
      'tag': '冷靜匠人',
      'desc': '行動派且頭腦清醒，面對突發危機波瀾不驚，擅長用最直接有效的手法拆解並解決物理問題。',
    },
    'ISFP': {
      'role': '探險家',
      'tag': '美學浪人',
      'desc': '忠於當下感受，對色彩、聲音與氣氛有獨特品味，不喜受拘束，低調而自由地活出自我。',
    },
    'ESTP': {
      'role': '企業家',
      'tag': '現場王者',
      'desc': '活在當下、敢賭敢衝，極度擅長捕捉即時機會與社交訊號，在快節奏環境中無比耀眼。',
    },
    'ESFP': {
      'role': '表演者',
      'tag': '聚光燈核心',
      'desc': '天生自帶幽默感與派對氛圍，熱愛把歡樂帶給身邊所有人，生活就是最精彩的舞台。',
    },
  };

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _flashOpacity = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.9), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.9, end: 0.1), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.1, end: 0.95), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.95, end: 0.0), weight: 25),
    ]).animate(CurvedAnimation(parent: _flashController, curve: Curves.easeInOut));
    _bgFlowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();
  }

  @override
  void dispose() {
    _flashController.dispose();
    _bgFlowController.dispose();
    super.dispose();
  }

  Future<void> _chooseOption(String choice) async {
    if (_isAdvancing || _isQuizFinished) return;
    setState(() {
      _isAdvancing = true;
      _flashingChoice = choice;
    });
    await _flashController.forward(from: 0.0);
    if (!mounted) return;
    _selectedAnswers.add(choice);
    setState(() {
      _flashingChoice = '';
      _isAdvancing = false;
      if (_currentIndex < _questions.length - 1) {
        _currentIndex++;
      } else {
        _calculateAndShowResult();
      }
    });
  }

  void _calculateAndShowResult() {
    int eCount = 0;
    int sCount = 0;
    int tCount = 0;
    int jCount = 0;
    for (int i = 0; i < 5; i++) {
      if (_selectedAnswers[i] == 'A') eCount++;
    }
    for (int i = 5; i < 10; i++) {
      if (_selectedAnswers[i] == 'A') sCount++;
    }
    for (int i = 10; i < 15; i++) {
      if (_selectedAnswers[i] == 'A') tCount++;
    }
    for (int i = 15; i < 20; i++) {
      if (_selectedAnswers[i] == 'A') jCount++;
    }
    final String dim1 = eCount >= 3 ? 'E' : 'I';
    final String dim2 = sCount >= 3 ? 'S' : 'N';
    final String dim3 = tCount >= 3 ? 'T' : 'F';
    final String dim4 = jCount >= 3 ? 'J' : 'P';
    final String mbti = '$dim1$dim2$dim3$dim4';
    setState(() {
      _calculatedMbti = mbti;
      _isQuizFinished = true;
    });
    _syncResultToSharedAndSupabase(mbti);
  }

  Future<void> _syncResultToSharedAndSupabase(String mbti) async {
    _shared.updateUserMbti(mbti);
    final String uid = _shared.resolveActiveUserIdentity().trim();
    if (uid.isEmpty) return;
    try {
      await _supabase.from('profiles').update({
        'mbti': mbti,
      }).eq('id', uid);
    } catch (e) {
      debugPrint('❌ MBTI 同步至 Supabase 失敗: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E17),
      body: SafeArea(
        child: _isQuizFinished ? _buildResultView() : _buildQuizView(),
      ),
    );
  }

  Widget _buildBackgroundWith4sFlow() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/MBTI/Question_background2.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) =>
              Container(color: const Color(0xFF0F1423)),
        ),
        AnimatedBuilder(
          animation: _bgFlowController,
          builder: (context, child) {
            final double t = _bgFlowController.value;
            if (t > 0.28) return const SizedBox.shrink();
            final double sweep = (t / 0.28).clamp(0.0, 1.0);
            final double bandCenter = -1.6 + sweep * 3.2;
            final double edgeFade = sweep < 0.2
                ? (sweep / 0.2)
                : (sweep > 0.8 ? ((1.0 - sweep) / 0.2) : 1.0);
            final double peakAlpha = (0.22 * edgeFade).clamp(0.0, 0.25);
            return IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(-0.8, bandCenter - 0.55),
                    end: Alignment(0.8, bandCenter + 0.55),
                    colors: [
                      Colors.transparent,
                      const Color(0xFF00E5FF)
                          .withValues(alpha: peakAlpha * 0.45),
                      const Color(0xFF7AF7FF).withValues(alpha: peakAlpha),
                      const Color(0xFF00E5FF)
                          .withValues(alpha: peakAlpha * 0.45),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildQuizView() {
    final currentQ = _questions[_currentIndex] as Map;
    final String qTitle = (currentQ['title'] ?? '').toString();
    final String optA = (currentQ['optionA'] ?? '').toString();
    final String optB = (currentQ['optionB'] ?? '').toString();
    final double progress = (_currentIndex + 1) / _questions.length;
    return Stack(
      children: [
        Positioned.fill(child: _buildBackgroundWith4sFlow()),
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new,
                        color: Colors.white, size: 18),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: Colors.white24,
                        valueColor:
                            const AlwaysStoppedAnimation(Color(0xFF00E5FF)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${_currentIndex + 1} / 20',
                    style: const TextStyle(
                      color: Color(0xFF00E5FF),
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 58),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 64),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  qTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25.5,
                    height: 1.38,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.left,
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _buildUserAnswerImageButton(
                letter: 'A',
                text: optA,
                isFlashing: _flashingChoice == 'A',
                onTap: () => _chooseOption('A'),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _buildUserAnswerImageButton(
                letter: 'B',
                text: optB,
                isFlashing: _flashingChoice == 'B',
                onTap: () => _chooseOption('B'),
              ),
            ),
            const SizedBox(height: 36),
          ],
        ),
      ],
    );
  }

  Widget _buildUserAnswerImageButton({
    required String letter,
    required String text,
    required bool isFlashing,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: _flashOpacity,
        builder: (context, child) {
          final double flashVal = isFlashing
              ? (_flashOpacity.value as double).clamp(0.0, 1.0)
              : 0.0;
          return SizedBox(
            height: 172,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/MBTI/questions_anwser.png',
                  fit: BoxFit.fill,
                  errorBuilder: (_, __, ___) => Image.asset(
                    'assets/images/MBTI/questions_anwser.jpg',
                    fit: BoxFit.fill,
                  ),
                ),
                if (flashVal > 0.01)
                  IgnorePointer(
                    child: Opacity(
                      opacity: (flashVal * 0.75).clamp(0.0, 1.0),
                      child: ColorFiltered(
                        colorFilter: const ColorFilter.mode(
                          Color(0xFF80F6FF),
                          BlendMode.srcATop,
                        ),
                        child: Image.asset(
                          'assets/images/MBTI/questions_anwser.png',
                          fit: BoxFit.fill,
                          errorBuilder: (_, __, ___) => Image.asset(
                            'assets/images/MBTI/questions_anwser.jpg',
                            fit: BoxFit.fill,
                          ),
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 82, vertical: 24),
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          '$letter.',
                          style: const TextStyle(
                            color: Color(0xFF00E5FF),
                            fontWeight: FontWeight.bold,
                            fontSize: 19.5,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            text,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16.5,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildResultMbtiImage(String mbtiCode, String roleName) {
    final String clean = mbtiCode.trim().toUpperCase();
    return Container(
      color: const Color(0xFF0A0F1D),
      alignment: Alignment.center,
      child: Image.asset(
        'assets/images/MBTI/$clean.jpg',
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Image.asset(
          'assets/images/MBTI/$clean.png',
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  clean,
                  style: const TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  roleName,
                  style: const TextStyle(color: Colors.white70, fontSize: 16),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultView() {
    final Map info = (_mbtiDescriptions[_calculatedMbti] as Map?) ??
        {
          'role': '探索者',
          'tag': '獨特靈魂',
          'desc': '充滿無限可能性，具備敏銳直覺與獨立視野。',
        };
    final String roleName = (info['role'] ?? '').toString();
    final String tagName = (info['tag'] ?? '').toString();
    final String descText = (info['desc'] ?? '').toString();
    return Stack(
      children: [
        Positioned.fill(child: _buildBackgroundWith4sFlow()),
        Column(
          children: [
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    '⚡ 結果來了！！ ⚡',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFF00E5FF),
                      fontSize: 23.5,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$_calculatedMbti · $roleName ($tagName)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19.0,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: SizedBox(
                height: 176,
                width: double.infinity,
                child: _buildResultMbtiImage(_calculatedMbti, roleName),
              ),
            ),
            const SizedBox(height: 40),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                height: 184,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/MBTI/questions_anwser.png',
                      fit: BoxFit.fill,
                      errorBuilder: (_, __, ___) => Image.asset(
                        'assets/images/MBTI/questions_anwser.jpg',
                        fit: BoxFit.fill,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(78, 36, 78, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.auto_awesome,
                                  color: Color(0xFF00E5FF), size: 18),
                              const SizedBox(width: 6),
                              Text(
                                '【$_calculatedMbti 人格核心特質】',
                                style: const TextStyle(
                                  color: Color(0xFF00E5FF),
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: SingleChildScrollView(
                              child: Text(
                                descText,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16.5,
                                  height: 1.4,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    side: const BorderSide(color: Colors.white, width: 1.4),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    Navigator.pop(context, _calculatedMbti);
                  },
                  child: const Text(
                    '同步並返回個人主頁',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}