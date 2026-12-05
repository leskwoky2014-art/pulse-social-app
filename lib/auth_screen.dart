import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_shared_state.dart';
import 'main.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const Color _neonRed = Color(0xFFFF4B2B);
  static const FontWeight _thinWeight = FontWeight.w300;
  static const String _oauthRedirectUrl = 'io.supabase.mysocialapp://login-callback';

  final SupabaseClient _supabase = Supabase.instance.client;
  final AppSharedState _shared = AppSharedState.instance;

  bool _isLogin = true;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _showDebugAccounts = false;
  bool _agreeToPolicy = true;

  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _nicknameController = TextEditingController();
  final TextEditingController _cityController = TextEditingController(text: '香港');

  String _selectedGender = '男';
  DateTime _selectedBirthDate = DateTime(1995, 9, 29);

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _nicknameController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  String _hashPassword(String raw) {
    return sha256.convert(utf8.encode(raw.trim())).toString();
  }

  String _formatBirthDate(DateTime dt) {
    final String mm = dt.month.toString().padLeft(2, '0');
    final String dd = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$mm-$dd';
  }

  String _calcZodiac(DateTime dt) {
    final int m = dt.month;
    final int d = dt.day;
    if ((m == 1 && d >= 20) || (m == 2 && d <= 18)) return '水瓶';
    if ((m == 2 && d >= 19) || (m == 3 && d <= 20)) return '雙魚';
    if ((m == 3 && d >= 21) || (m == 4 && d <= 19)) return '牡羊';
    if ((m == 4 && d >= 20) || (m == 5 && d <= 20)) return '金牛';
    if ((m == 5 && d >= 21) || (m == 6 && d <= 21)) return '雙子';
    if ((m == 6 && d >= 22) || (m == 7 && d <= 22)) return '巨蟹';
    if ((m == 7 && d >= 23) || (m == 8 && d <= 22)) return '獅子';
    if ((m == 8 && d >= 23) || (m == 9 && d <= 22)) return '處女';
    if ((m == 9 && d >= 23) || (m == 10 && d <= 23)) return '天秤';
    if ((m == 10 && d >= 24) || (m == 11 && d <= 22)) return '天蠍';
    if ((m == 11 && d >= 23) || (m == 12 && d <= 21)) return '射手';
    return '摩羯';
  }

  String _calcChineseZodiac(DateTime dt) {
    const animals = [
      '屬猴',
      '屬雞',
      '屬狗',
      '屬豬',
      '屬鼠',
      '屬牛',
      '屬虎',
      '屬兔',
      '屬龍',
      '屬蛇',
      '屬馬',
      '屬羊',
    ];
    final int idx = (dt.year % 12).abs();
    return animals[idx];
  }

  Future<void> _pickBirthDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedBirthDate,
      firstDate: DateTime(1940, 1, 1),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: _neonCyan,
              onPrimary: Colors.black,
              surface: Color(0xFF151C2B),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _selectedBirthDate = picked);
    }
  }

  void _showToast(String message, {bool isError = false}) {
    _shared.showTechBanner(
      message,
      accentColor: isError ? _neonRed : _neonCyan,
    );
  }

  Future<void> _completeSignInAndNavigate(String uid, String displayName) async {
    final String cleanUid = uid.trim();
    final String cleanName =
        displayName.trim().isNotEmpty ? displayName.trim() : cleanUid;
    _shared.switchUserCleanRelationCache(cleanUid, newName: cleanName);
    await _shared.persistLoginSession(
      uid: cleanUid,
      name: cleanName,
      explicitLogout: false,
    );
    await _shared.initOrSyncWithSupabase(cleanUid, newName: cleanName);
    if (!mounted) return;
    _showToast('登入成功，歡迎 $cleanName');
    if (Navigator.canPop(context)) {
      Navigator.pop(context, true);
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
        (route) => false,
      );
    }
  }

  Future<void> _handleAuth({bool bypassPasswordForDebug = false}) async {
    if (!_agreeToPolicy) {
      _showToast('請先勾選同意服務條款與隱私政策', isError: true);
      return;
    }
    final String userIdInput = _usernameController.text.trim();
    final String passwordInput = _passwordController.text;
    if (userIdInput.isEmpty) {
      _showToast('請輸入帳號 / 用戶 ID', isError: true);
      return;
    }
    if (!bypassPasswordForDebug) {
      if (passwordInput.trim().isEmpty) {
        _showToast('請輸入密碼', isError: true);
        return;
      }
      if (!_isLogin && passwordInput.trim().length < 6) {
        _showToast('註冊密碼至少需要 6 個字元', isError: true);
        return;
      }
    }
    setState(() => _isLoading = true);
    try {
      final String hashedPwd = _hashPassword(passwordInput);
      if (_isLogin) {
        final existing = await _supabase
            .from('profiles')
            .select()
            .eq('id', userIdInput)
            .maybeSingle();
        if (existing == null) {
          _showToast('查無此帳號，請切換至註冊建立新用戶', isError: true);
          return;
        }
        final String storedHash =
            (existing['password_hash'] ?? '').toString().trim();
        if (!bypassPasswordForDebug && storedHash.isNotEmpty) {
          if (storedHash != hashedPwd) {
            _showToast('帳號或密碼錯誤', isError: true);
            return;
          }
        }
        final String displayName =
            (existing['nickname'] ?? userIdInput).toString();
        await _completeSignInAndNavigate(userIdInput, displayName);
      } else {
        final existing = await _supabase
            .from('profiles')
            .select('id')
            .eq('id', userIdInput)
            .maybeSingle();
        if (existing != null) {
          _showToast('此用戶 ID 已存在，請直接登入或更換 ID', isError: true);
          return;
        }
        final String nickname = _nicknameController.text.trim().isEmpty
            ? userIdInput
            : _nicknameController.text.trim();
        final String city = _cityController.text.trim().isEmpty
            ? '香港'
            : _cityController.text.trim();
        final String birthStr = _formatBirthDate(_selectedBirthDate);
        final String zodiacStr = _calcZodiac(_selectedBirthDate);
        final String animalStr = _calcChineseZodiac(_selectedBirthDate);
        final Map<String, dynamic> insertPayload = {
          'id': userIdInput,
          'nickname': nickname,
          'gender': _selectedGender,
          'city': city,
          'birth_date': birthStr,
          'zodiac': zodiacStr,
          'chinese_zodiac': animalStr,
          'password_hash': hashedPwd,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        };
        try {
          await _supabase.from('profiles').insert(insertPayload);
        } on PostgrestException catch (e) {
          if (e.code == 'PGRST204' && e.message.contains('password_hash')) {
            insertPayload.remove('password_hash');
            await _supabase.from('profiles').insert(insertPayload);
          } else {
            rethrow;
          }
        }
        await _completeSignInAndNavigate(userIdInput, nickname);
      }
    } catch (e) {
      debugPrint('❌ 帳號驗證流程出錯: $e');
      _showToast('驗證失敗，請稍後再試: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleOAuthLogin(String providerLabel) async {
    if (!_agreeToPolicy) {
      _showToast('請先勾選同意服務條款與隱私政策', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final OAuthProvider provider = providerLabel.toLowerCase() == 'apple'
          ? OAuthProvider.apple
          : OAuthProvider.google;
      final bool launched = await _supabase.auth.signInWithOAuth(
        provider,
        redirectTo: kIsWeb ? null : _oauthRedirectUrl,
      );
      if (!launched) {
        _showToast('無法啟動 $providerLabel 登入流程', isError: true);
        return;
      }
      User? authUser = _supabase.auth.currentUser;
      if (authUser == null) {
        try {
          final authState = await _supabase.auth.onAuthStateChange
              .firstWhere((ev) => ev.session?.user != null)
              .timeout(const Duration(seconds: 25));
          authUser = authState.session?.user;
        } catch (_) {
          authUser = _supabase.auth.currentUser;
        }
      }
      if (authUser == null || authUser.id.trim().isEmpty) {
        _showToast('尚未完成 $providerLabel 授權，請稍後重試', isError: true);
        return;
      }
      final String oauthUid = authUser.id.trim();
      final Map<String, dynamic> meta = authUser.userMetadata ?? const {};
      final String metaName = (meta['full_name'] ??
              meta['name'] ??
              meta['nickname'] ??
              authUser.email?.split('@').first ??
              '$providerLabel 用戶')
          .toString()
          .trim();
      final String metaAvatar =
          (meta['avatar_url'] ?? meta['picture'] ?? '').toString().trim();
      final existingProfile = await _supabase
          .from('profiles')
          .select()
          .eq('id', oauthUid)
          .maybeSingle();
      if (existingProfile == null) {
        await _supabase.from('profiles').upsert({
          'id': oauthUid,
          'nickname': metaName.isNotEmpty ? metaName : '$providerLabel 用戶',
          'gender': '男',
          'city': '香港',
          'birth_date': '1998-09-29',
          'zodiac': '天秤',
          'chinese_zodiac': '屬虎',
          if (metaAvatar.isNotEmpty) 'avatar_url': metaAvatar,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
      final String resolvedName =
          ((existingProfile?['nickname'] ?? metaName) as String).trim();
      await _completeSignInAndNavigate(
        oauthUid,
        resolvedName.isNotEmpty ? resolvedName : '$providerLabel 用戶',
      );
    } on AuthException catch (e) {
      debugPrint('❌ $providerLabel OAuth 驗證失敗: ${e.message}');
      _showToast('$providerLabel 登入失敗: ${e.message}', isError: true);
    } catch (e) {
      debugPrint('❌ $providerLabel 登入連線錯誤: $e');
      _showToast('$providerLabel 登入連線失敗，請檢查 Supabase 設定', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _quickSwitch(String testId, String testName, String gender) {
    _usernameController.text = testId;
    _nicknameController.text = testName;
    _selectedGender = gender;
    _isLogin = true;
    _handleAuth(bypassPasswordForDebug: true);
  }

  void _showPolicyDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF151C2B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _neonCyan, width: 1.0),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: _neonCyan,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Text(
            content,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12.5,
              height: 1.55,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              '我知道了',
              style: TextStyle(color: _neonCyan, fontWeight: _thinWeight),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _authInputDecoration({
    required String labelText,
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      labelStyle: const TextStyle(color: Colors.white60, fontSize: 12.5),
      hintText: hintText,
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
      prefixIcon: Icon(prefixIcon, color: _neonCyan, size: 20),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFF151C2B),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _neonCyan.withValues(alpha: 0.25)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _neonCyan),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String birthText = _formatBirthDate(_selectedBirthDate);
    final String zodiacText = _calcZodiac(_selectedBirthDate);
    final String animalText = _calcChineseZodiac(_selectedBirthDate);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white70,
                  size: 22,
                ),
                onPressed: () => Navigator.pop(context, false),
              )
            : null,
        actions: [
          TextButton(
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context, false);
              } else {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (context) => const MainNavigationScreen(),
                  ),
                  (route) => false,
                );
              }
            },
            child: const Text(
              '暫不登入 (遊客體驗)',
              style: TextStyle(
                color: _neonCyan,
                fontSize: 12.5,
                fontWeight: _thinWeight,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.all_inclusive_rounded,
                  color: _neonCyan,
                  size: 50,
                ),
                const SizedBox(height: 10),
                Text(
                  _isLogin ? '歡迎回來' : '建立帳號',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _isLogin
                      ? '登入帳號暢享組局、私聊與動態互動'
                      : '簡單填寫資料，即可開啟完整社交體驗',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _isLoading
                            ? null
                            : () => _handleOAuthLogin('Apple'),
                        icon: const FaIcon(FontAwesomeIcons.apple, size: 18),
                        label: const Text(
                          'Apple 登入',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E2838),
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _isLoading
                            ? null
                            : () => _handleOAuthLogin('Google'),
                        icon: const FaIcon(
                          FontAwesomeIcons.google,
                          size: 16,
                          color: _neonCyan,
                        ),
                        label: const Text(
                          'Google 登入',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Divider(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        _isLogin ? '或使用帳號登入' : '或使用新 ID 註冊',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Divider(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _usernameController,
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  decoration: _authInputDecoration(
                    labelText: '帳號 / 用戶 ID',
                    hintText: '例如：test_user / chahua',
                    prefixIcon: Icons.account_circle_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  decoration: _authInputDecoration(
                    labelText: _isLogin ? '密碼' : '設定密碼（至少 6 位）',
                    hintText: '請輸入密碼',
                    prefixIcon: Icons.lock_outline_rounded,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        color: Colors.white54,
                        size: 19,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                if (!_isLogin) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nicknameController,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: _authInputDecoration(
                      labelText: '顯示暱稱',
                      hintText: '例如：小芬 / 阿傑',
                      prefixIcon: Icons.badge_outlined,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedGender = '男'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _selectedGender == '男'
                                  ? const Color(0xFF2A85FF)
                                      .withValues(alpha: 0.25)
                                  : const Color(0xFF151C2B),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _selectedGender == '男'
                                    ? const Color(0xFF2A85FF)
                                    : Colors.white10,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              '男 ♂',
                              style:
                                  TextStyle(color: Colors.white, fontSize: 13),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedGender = '女'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _selectedGender == '女'
                                  ? const Color(0xFFFF69B4)
                                      .withValues(alpha: 0.25)
                                  : const Color(0xFF151C2B),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _selectedGender == '女'
                                    ? const Color(0xFFFF69B4)
                                    : Colors.white10,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              '女 ♀',
                              style:
                                  TextStyle(color: Colors.white, fontSize: 13),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: _pickBirthDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF151C2B),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _neonCyan.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.cake_outlined,
                            color: _neonYellow,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            '出生日期',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                          const Spacer(),
                          Text(
                            birthText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.arrow_drop_down,
                            color: Colors.white54,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0E131E),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Text(
                          '星座：$zodiacText',
                          style: const TextStyle(
                            color: _neonYellow,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '生肖：$animalText',
                          style: const TextStyle(
                            color: _neonYellow,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Checkbox(
                      value: _agreeToPolicy,
                      activeColor: _neonCyan,
                      checkColor: Colors.black,
                      onChanged: (val) =>
                          setState(() => _agreeToPolicy = val ?? false),
                    ),
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            '我已閱讀並同意 ',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11.5,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => _showPolicyDialog(
                              '服務協議與社群安全準則',
                              '1. 用戶須年滿 18 歲或符合當地法定成年年齡方可使用完整社交與活動組局功能。\n'
                                  '2. 本平台對色情低俗、暴力威脅、仇恨言論、詐騙與惡意騷擾採取零容忍政策。\n'
                                  '3. 用戶可隨時透過「舉報」、「封鎖」與「拉黑」工具處理違規內容或用戶；平台將於核實後儘速下架違規內容或停權。\n'
                                  '4. 參加線下組局時請注意人身與財物安全，費用與安全責任由參與各方自行留意。',
                            ),
                            child: const Text(
                              '《服務協議》',
                              style: TextStyle(
                                color: _neonCyan,
                                fontSize: 11.5,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                          const Text(
                            ' 與 ',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11.5,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => _showPolicyDialog(
                              '隱私政策',
                              '1. 收集項目：我們會收集您提供的帳號／ID、暱稱、性別、出生日期（用於推算星座與生肖及年齡限制比對）、所在城市，以及您在組局、聊天與動態中的互動紀錄。\n'
                                  '2. 使用目的：僅用於帳號登入、活動組局配對、好友／群聊互動、安全風控與主頁展示。\n'
                                  '3. 隱私控制：您可在主頁隱私設定中調整出生日期／星座／生肖與動態可見範圍，並可隨時申請刪除帳號與個人資料。\n'
                                  '4. 公開政策網頁：正式上架時請同步提供公開可訪問的隱私政策與服務條款網址。',
                            ),
                            child: const Text(
                              '《隱私政策》',
                              style: TextStyle(
                                color: _neonCyan,
                                fontSize: 11.5,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: _isLoading ? null : () => _handleAuth(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF102433),
                    foregroundColor: _neonCyan,
                    side: const BorderSide(color: _neonCyan, width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 3,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: _neonCyan,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          _isLogin ? '確認登入' : '確認註冊',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => setState(() => _isLogin = !_isLogin),
                  child: Text(
                    _isLogin ? '還沒有帳號？點此切換為註冊' : '已有帳號？點此切換為登入',
                    style: const TextStyle(color: _neonYellow, fontSize: 12.5),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: GestureDetector(
                    onTap: () => setState(
                      () => _showDebugAccounts = !_showDebugAccounts,
                    ),
                    child: Text(
                      _showDebugAccounts
                          ? '收起開發者示範帳號 ▲'
                          : '點此展開測試示範帳號 ▼',
                      style:
                          const TextStyle(color: Colors.white24, fontSize: 10),
                    ),
                  ),
                ),
                if (_showDebugAccounts) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      ActionChip(
                        backgroundColor: const Color(0xFF151C2B),
                        side: const BorderSide(color: Colors.white24),
                        label: const Text(
                          '茶花 (群主)',
                          style: TextStyle(color: _neonYellow, fontSize: 11),
                        ),
                        onPressed: () =>
                            _quickSwitch('user_001', '茶花 🤍', '男'),
                      ),
                      ActionChip(
                        backgroundColor: const Color(0xFF151C2B),
                        side: const BorderSide(color: Colors.white24),
                        label: const Text(
                          '測試群友 A (阿杰)',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        onPressed: () => _quickSwitch('user_002', '阿杰', '男'),
                      ),
                      ActionChip(
                        backgroundColor: const Color(0xFF151C2B),
                        side: const BorderSide(color: Colors.white24),
                        label: const Text(
                          '測試群友 B (Suki)',
                          style: TextStyle(
                              color: Color(0xFFFF69B4), fontSize: 11),
                        ),
                        onPressed: () => _quickSwitch('user_003', 'Suki', '女'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}