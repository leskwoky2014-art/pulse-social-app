import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../app_shared_state.dart';

class PickedLocation {
  final String title;
  final String address;
  final double? latitude;
  final double? longitude;

  const PickedLocation({
    required this.title,
    required this.address,
    this.latitude,
    this.longitude,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  String get formattedCoordinates => hasCoordinates
      ? '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}'
      : '';

  Map<String, dynamic> toJson() => {
        'title': title,
        'address': address,
        if (latitude != null) 'lat': latitude,
        if (longitude != null) 'lng': longitude,
      };

  String encodePayload() => jsonEncode(toJson());

  static PickedLocation? tryParsePayload(String raw) {
    final String clean = raw.trim();
    if (!clean.startsWith('{') || !clean.endsWith('}')) return null;
    try {
      final decoded = jsonDecode(clean);
      if (decoded is Map) {
        final bool looksLikeLocation = decoded.containsKey('address') ||
            decoded.containsKey('lat') ||
            decoded.containsKey('latitude') ||
            decoded.containsKey('lng') ||
            decoded.containsKey('longitude');
        if (!looksLikeLocation) return null;
        final String title =
            (decoded['title'] ?? decoded['name'] ?? '').toString().trim();
        final String address =
            (decoded['address'] ?? '').toString().trim();
        final double? lat = _toDouble(decoded['lat'] ?? decoded['latitude']);
        final double? lng = _toDouble(decoded['lng'] ?? decoded['longitude']);
        if (title.isNotEmpty || address.isNotEmpty || (lat != null && lng != null)) {
          return PickedLocation(
            title: title.isNotEmpty ? title : '分享位置',
            address: address.isNotEmpty
                ? address
                : (lat != null && lng != null
                    ? '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}'
                    : (title.isNotEmpty ? title : '分享位置')),
            latitude: lat,
            longitude: lng,
          );
        }
      }
    } catch (_) {}
    return null;
  }

  static String formatPreviewText(String rawText, {String? msgType}) {
    final String type = (msgType ?? '').trim();
    if (type == 'location' || rawText.trimLeft().startsWith('{')) {
      final PickedLocation? loc = tryParsePayload(rawText);
      if (loc != null) {
        return '[位置] ${loc.title}';
      }
      if (type == 'location') {
        final String clean = rawText.trim();
        if (clean.isEmpty || clean.startsWith('{')) {
          return '[位置分享]';
        }
        return '[位置] $clean';
      }
    }
    return rawText;
  }

  static String formatReadableCopyText(String rawText) {
    final PickedLocation? loc = tryParsePayload(rawText);
    if (loc == null) return rawText;
    if (loc.address.isEmpty || loc.address == loc.title) {
      return '[位置] ${loc.title}';
    }
    return '[位置] ${loc.title}（${loc.address}）';
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value.isFinite ? value : null;
    if (value is num) return value.toDouble();
    final parsed = double.tryParse(value.toString().trim());
    return (parsed != null && parsed.isFinite) ? parsed : null;
  }
}

class LocationFetchResult {
  final PickedLocation? location;
  final String? errorMessage;

  const LocationFetchResult({this.location, this.errorMessage});
  bool get isSuccess => location != null;
}

class LocationService {
  LocationService._();

  static const Color _bgSheet = Color(0xFF101521);
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _brightCyan = Color(0xFF80F6FF);
  static const Color _neonYellow = Color(0xFFFFF01F);
  static const FontWeight _thinWeight = FontWeight.w300;

  static Map<String, String> get _nominatimHeaders => kIsWeb
      ? const {'Accept': 'application/json'}
      : const {
          'Accept': 'application/json',
          'User-Agent': 'MySocialAppFlutter/1.0 (contact@mysocialapp.local)',
        };

  static double? parseCoordinate(dynamic raw) => PickedLocation._toDouble(raw);

  /// Fetches real device GPS coordinates (WhenInUse only) and attempts reverse geocoding.
  static Future<LocationFetchResult> fetchCurrentLocation() async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationFetchResult(
          errorMessage: '請先在手機設定開啟定位服務，或直接手動搜尋地點',
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationFetchResult(
            errorMessage: '未授予位置權限，可改用上方搜尋欄手動選擇地點',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationFetchResult(
          errorMessage: '定位權限已被永久關閉，請至系統設定開啟或手動搜尋地點',
        );
      }

      final Position pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );

      final PickedLocation? resolved = await reverseGeocode(
        pos.latitude,
        pos.longitude,
      );

      if (resolved != null) {
        return LocationFetchResult(location: resolved);
      }

      final String coordText =
          '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
      return LocationFetchResult(
        location: PickedLocation(
          title: '目前位置',
          address: 'GPS 座標 ($coordText)',
          latitude: pos.latitude,
          longitude: pos.longitude,
        ),
      );
    } on TimeoutException {
      return const LocationFetchResult(
        errorMessage: 'GPS 定位逾時，請稍後重試或直接搜尋地標',
      );
    } catch (e) {
      debugPrint('ℹ️ [LocationService] GPS 取得失敗: $e');
      return const LocationFetchResult(
        errorMessage: '目前無法讀取裝置定位，請改用搜尋欄輸入地點',
      );
    }
  }

  /// Reverse geocodes (lat, lng) into a readable Chinese/English address via OpenStreetMap Nominatim.
  static Future<PickedLocation?> reverseGeocode(double lat, double lng) async {
    try {
      final Uri uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/reverse',
        {
          'format': 'jsonv2',
          'lat': lat.toStringAsFixed(6),
          'lon': lng.toStringAsFixed(6),
          'zoom': '18',
          'addressdetails': '1',
          'accept-language': 'zh-Hant,zh,en',
        },
      );
      final resp = await http
          .get(uri, headers: _nominatimHeaders)
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(resp.body);
      if (decoded is! Map) return null;
      final String displayName =
          (decoded['display_name'] ?? '').toString().trim();
      final String rawName = (decoded['name'] ?? '').toString().trim();
      final Map addr =
          decoded['address'] is Map ? decoded['address'] as Map : const {};
      final String shortTitle = rawName.isNotEmpty
          ? rawName
          : _firstNonEmpty([
              addr['building'],
              addr['amenity'],
              addr['shop'],
              addr['tourism'],
              addr['road'],
              addr['suburb'],
              addr['neighbourhood'],
            ], fallback: '目前位置');
      final String cleanAddr = displayName.isNotEmpty
          ? _compactDisplayAddress(displayName)
          : '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
      return PickedLocation(
        title: shortTitle,
        address: cleanAddr,
        latitude: lat,
        longitude: lng,
      );
    } catch (e) {
      debugPrint('ℹ️ [LocationService] 反查地址略過: $e');
      return null;
    }
  }

  /// Searches real landmarks/addresses via OpenStreetMap Nominatim (free, zero API key needed).
  static Future<List<PickedLocation>> searchPlaces(
    String query, {
    String cityBias = '',
  }) async {
    final String cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return const [];
    final String bias = cityBias.trim();
    final String fullQuery = (bias.isNotEmpty && !cleanQuery.contains(bias))
        ? '$bias $cleanQuery'
        : cleanQuery;
    try {
      final Uri uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'format': 'jsonv2',
          'addressdetails': '1',
          'limit': '6',
          'accept-language': 'zh-Hant,zh,en',
          'q': fullQuery,
        },
      );
      final resp = await http
          .get(uri, headers: _nominatimHeaders)
          .timeout(const Duration(seconds: 7));
      if (resp.statusCode != 200) return const [];
      final decoded = jsonDecode(resp.body);
      if (decoded is! List) return const [];
      final List<PickedLocation> results = [];
      for (final item in decoded) {
        if (item is! Map) continue;
        final double? lat = parseCoordinate(item['lat']);
        final double? lng = parseCoordinate(item['lon']);
        final String rawName = (item['name'] ?? '').toString().trim();
        final String displayName =
            (item['display_name'] ?? '').toString().trim();
        final String compact = _compactDisplayAddress(displayName);
        final String title = rawName.isNotEmpty
            ? rawName
            : (compact.split(' · ').first.trim().isNotEmpty
                ? compact.split(' · ').first.trim()
                : cleanQuery);
        results.add(PickedLocation(
          title: title,
          address: compact.isNotEmpty ? compact : title,
          latitude: lat,
          longitude: lng,
        ));
      }
      return results;
    } catch (e) {
      debugPrint('ℹ️ [LocationService] 地點搜尋略過: $e');
      return const [];
    }
  }

  static String _firstNonEmpty(List<dynamic> values,
      {required String fallback}) {
    for (final v in values) {
      final s = (v ?? '').toString().trim();
      if (s.isNotEmpty) return s;
    }
    return fallback;
  }

  static String _compactDisplayAddress(String raw) {
    final parts = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length <= 4) return parts.join(' · ');
    return parts.take(4).join(' · ');
  }

  /// Launches Apple Maps directly with coordinates (preferred) or text query fallback.
  static Future<bool> openAppleMaps({
    required String title,
    required String address,
    double? latitude,
    double? longitude,
  }) async {
    final String label = title.trim().isNotEmpty ? title.trim() : address.trim();
    final Uri uri;
    if (latitude != null && longitude != null) {
      uri = Uri.https('maps.apple.com', '/', {
        'll': '${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}',
        'q': label.isNotEmpty ? label : '活動地點',
      });
    } else {
      final String q = [title.trim(), address.trim()]
          .where((s) => s.isNotEmpty)
          .join(' ');
      uri = Uri.https('maps.apple.com', '/', {
        'q': q.isNotEmpty ? q : '香港',
      });
    }
    return _launchExternal(uri);
  }

  /// Launches Google Maps (native app on iOS if installed, else external browser/app universal link).
  static Future<bool> openGoogleMaps({
    required String title,
    required String address,
    double? latitude,
    double? longitude,
  }) async {
    final String textQuery = [title.trim(), address.trim()]
        .where((s) => s.isNotEmpty)
        .join(' ');
    final String coordQuery = (latitude != null && longitude != null)
        ? '${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}'
        : '';

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      final Uri nativeIosUri = Uri.parse(
        coordQuery.isNotEmpty
            ? 'comgooglemaps://?q=$coordQuery&center=$coordQuery&zoom=16'
            : 'comgooglemaps://?q=${Uri.encodeComponent(textQuery.isNotEmpty ? textQuery : '香港')}',
      );
      try {
        if (await canLaunchUrl(nativeIosUri)) {
          final bool opened = await launchUrl(
            nativeIosUri,
            mode: LaunchMode.externalApplication,
          );
          if (opened) return true;
        }
      } catch (_) {}
    }

    final Uri webUri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': coordQuery.isNotEmpty
          ? coordQuery
          : (textQuery.isNotEmpty ? textQuery : '香港'),
    });
    return _launchExternal(webUri);
  }

  static Future<bool> _launchExternal(Uri uri) async {
    try {
      final bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return true;
      return await launchUrl(uri, mode: LaunchMode.platformDefault);
    } catch (e) {
      debugPrint('ℹ️ [LocationService] 開啟外部地圖失敗: $e');
      return false;
    }
  }

  /// Unified dark-neon bottom sheet to pick a real GPS location, search a landmark, or enter manually.
  static Future<PickedLocation?> showLocationPickerSheet({
    required BuildContext context,
    String sheetTitle = '選擇真實地點與定位',
    String confirmLabel = '套用此地點',
    String cityBias = '',
    String initialTitle = '',
    String initialAddress = '',
    double? initialLatitude,
    double? initialLongitude,
  }) {
    return showModalBottomSheet<PickedLocation>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _LocationPickerSheet(
        sheetTitle: sheetTitle,
        confirmLabel: confirmLabel,
        cityBias: cityBias,
        initialTitle: initialTitle,
        initialAddress: initialAddress,
        initialLatitude: initialLatitude,
        initialLongitude: initialLongitude,
      ),
    );
  }

  /// Unified dark-neon dialog for Apple Maps / Google Maps navigation, address copy,
  /// and optional host actions (e.g. edit event location).
  static Future<void> showNavigationDialog({
    required BuildContext context,
    required String title,
    required String address,
    String? subtitle,
    double? latitude,
    double? longitude,
    VoidCallback? onEditLocation,
  }) async {
    final String cleanTitle = title.trim().isNotEmpty ? title.trim() : '地點導航';
    final String cleanAddr = address.trim().isNotEmpty ? address.trim() : cleanTitle;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: _thinWeight),
        child: AlertDialog(
          backgroundColor: _bgSheet,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _neonCyan.withValues(alpha: 0.45)),
          ),
          title: Row(
            children: [
              const FaIcon(
                FontAwesomeIcons.locationDot,
                color: _neonCyan,
                size: 17,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  cleanTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                Text(
                  subtitle.trim(),
                  style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 12,
                    fontWeight: _thinWeight,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                cleanAddr,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.4,
                  fontWeight: _thinWeight,
                ),
              ),
              if (latitude != null && longitude != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A2433),
                    borderRadius: BorderRadius.circular(8),
                    border:
                        Border.all(color: _neonCyan.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    'GPS 座標：${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}',
                    style: const TextStyle(
                      color: _brightCyan,
                      fontSize: 11,
                      fontWeight: _thinWeight,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(dialogContext);
                    final ok = await openAppleMaps(
                      title: cleanTitle,
                      address: cleanAddr,
                      latitude: latitude,
                      longitude: longitude,
                    );
                    if (!ok) {
                      AppSharedState.instance.showTechBanner(
                        '無法開啟 Apple 地圖',
                        accentColor: const Color(0xFFFF4B2B),
                      );
                    }
                  },
                  icon: const Icon(Icons.explore_outlined,
                      size: 17, color: _neonCyan),
                  label: const Text(
                    '使用 Apple 地圖導航',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w400),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF13384C),
                    side: const BorderSide(color: _neonCyan),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(dialogContext);
                    final ok = await openGoogleMaps(
                      title: cleanTitle,
                      address: cleanAddr,
                      latitude: latitude,
                      longitude: longitude,
                    );
                    if (!ok) {
                      AppSharedState.instance.showTechBanner(
                        '無法開啟 Google 地圖',
                        accentColor: const Color(0xFFFF4B2B),
                      );
                    }
                  },
                  icon: const Icon(Icons.map_outlined,
                      size: 17, color: _neonYellow),
                  label: const Text(
                    '使用 Google 地圖導航',
                    style: TextStyle(
                        color: _neonYellow, fontWeight: FontWeight.w400),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                        color: _neonYellow.withValues(alpha: 0.65)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: cleanAddr));
                    Navigator.pop(dialogContext);
                    AppSharedState.instance.showTechBanner(
                      '已複製詳細地址',
                      accentColor: _neonCyan,
                    );
                  },
                  icon: const Icon(Icons.copy_rounded,
                      size: 15, color: Colors.white70),
                  label: const Text(
                    '一鍵複製地址',
                    style: TextStyle(
                        color: Colors.white70, fontWeight: _thinWeight),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.2)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),
              if (onEditLocation != null) ...[
                const SizedBox(height: 9),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      onEditLocation();
                    },
                    icon: const Icon(Icons.edit_location_alt_outlined,
                        size: 16, color: _brightCyan),
                    label: const Text(
                      '修改活動地點與定位',
                      style: TextStyle(
                          color: _brightCyan, fontWeight: FontWeight.w400),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                          color: _neonCyan.withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                '關閉',
                style: TextStyle(color: Colors.white54, fontWeight: _thinWeight),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationPickerSheet extends StatefulWidget {
  final String sheetTitle;
  final String confirmLabel;
  final String cityBias;
  final String initialTitle;
  final String initialAddress;
  final double? initialLatitude;
  final double? initialLongitude;

  const _LocationPickerSheet({
    required this.sheetTitle,
    required this.confirmLabel,
    required this.cityBias,
    required this.initialTitle,
    required this.initialAddress,
    this.initialLatitude,
    this.initialLongitude,
  });

  @override
  State<_LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<_LocationPickerSheet> {
  static const Color _bgSheet = Color(0xFF101521);
  static const Color _cardDark = Color(0xFF171E2E);
  static const Color _neonCyan = Color(0xFF00E5FF);
  static const Color _brightCyan = Color(0xFF80F6FF);
  static const Color _neonYellow = Color(0xFFFFF01F);

  late final TextEditingController _searchCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _addressCtrl;

  double? _lat;
  double? _lng;
  String _coordBoundAddress = '';
  bool _isLocating = false;
  bool _isSearching = false;
  String _statusText = '';
  bool _isErrorStatus = false;
  List<PickedLocation> _searchResults = const [];

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
    _addressCtrl = TextEditingController(text: widget.initialAddress);
    _lat = widget.initialLatitude;
    _lng = widget.initialLongitude;
    if (_lat != null && _lng != null) {
      _coordBoundAddress = widget.initialAddress.trim();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _titleCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _locateCurrentGps() async {
    if (_isLocating) return;
    setState(() {
      _isLocating = true;
      _statusText = '正在取得真實 GPS 定位...';
      _isErrorStatus = false;
    });
    final res = await LocationService.fetchCurrentLocation();
    if (!mounted) return;
    if (res.isSuccess && res.location != null) {
      final loc = res.location!;
      setState(() {
        _isLocating = false;
        _lat = loc.latitude;
        _lng = loc.longitude;
        if (loc.title.isNotEmpty) {
          _titleCtrl.text = loc.title;
        }
        _addressCtrl.text = loc.address;
        _coordBoundAddress = loc.address.trim();
        _statusText = '已鎖定目前真實位置';
        _isErrorStatus = false;
      });
    } else {
      setState(() {
        _isLocating = false;
        _statusText = res.errorMessage ?? '定位失敗，請手動搜尋地點';
        _isErrorStatus = true;
      });
    }
  }

  Future<void> _runSearch() async {
    final String q = _searchCtrl.text.trim();
    if (q.isEmpty || _isSearching) return;
    setState(() {
      _isSearching = true;
      _statusText = '搜尋地標中...';
      _isErrorStatus = false;
    });
    final results = await LocationService.searchPlaces(
      q,
      cityBias: widget.cityBias,
    );
    if (!mounted) return;
    setState(() {
      _isSearching = false;
      _searchResults = results;
      if (results.isEmpty) {
        _statusText = '找不到相符地標，請換關鍵字或直接手動輸入地址';
        _isErrorStatus = true;
      } else {
        _statusText = '找到 ${results.length} 個地點，點擊即可帶入精準座標';
        _isErrorStatus = false;
      }
    });
  }

  void _selectSearchResult(PickedLocation loc) {
    setState(() {
      _lat = loc.latitude;
      _lng = loc.longitude;
      _titleCtrl.text = loc.title;
      _addressCtrl.text = loc.address;
      _coordBoundAddress = loc.address.trim();
      _statusText = '已選取：${loc.title}';
      _isErrorStatus = false;
    });
  }

  void _clearCoordinates() {
    setState(() {
      _lat = null;
      _lng = null;
      _coordBoundAddress = '';
      _statusText = '已清除舊座標，將以文字地址進行地圖導航';
      _isErrorStatus = false;
    });
  }

  void _onManualAddressChanged(String value) {
    if (_lat == null && _lng == null) return;
    final String clean = value.trim();
    final bool stillMatchesBound = _coordBoundAddress.isNotEmpty &&
        clean.isNotEmpty &&
        clean.startsWith(_coordBoundAddress);
    if (!stillMatchesBound) {
      setState(() {
        _lat = null;
        _lng = null;
        _coordBoundAddress = '';
      });
    }
  }

  void _confirmSelection() {
    final String title = _titleCtrl.text.trim();
    final String address = _addressCtrl.text.trim();
    if (title.isEmpty && address.isEmpty && (_lat == null || _lng == null)) {
      setState(() {
        _statusText = '請先定位、搜尋地標，或手動輸入地點名稱／地址';
        _isErrorStatus = true;
      });
      return;
    }
    final String effectiveTitle =
        title.isNotEmpty ? title : (address.isNotEmpty ? address : '目前位置');
    final String effectiveAddress = address.isNotEmpty
        ? address
        : (_lat != null && _lng != null
            ? '${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}'
            : effectiveTitle);
    Navigator.pop(
      context,
      PickedLocation(
        title: effectiveTitle,
        address: effectiveAddress,
        latitude: _lat,
        longitude: _lng,
      ),
    );
  }

  InputDecoration _fieldDecoration(String hint, {Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white38, fontSize: 12.5),
      filled: true,
      fillColor: _cardDark,
      isDense: true,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: BorderSide(color: _neonCyan.withValues(alpha: 0.25)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: BorderSide(color: _neonCyan.withValues(alpha: 0.25)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: _neonCyan, width: 1.2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bool hasCoords = _lat != null && _lng != null;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: _bgSheet,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(
            top: BorderSide(color: _neonCyan.withValues(alpha: 0.55), width: 1.2),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const FaIcon(FontAwesomeIcons.mapLocationDot,
                        color: _neonCyan, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.sheetTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close,
                          color: Colors.white54, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isLocating ? null : _locateCurrentGps,
                    icon: _isLocating
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _neonCyan,
                            ),
                          )
                        : const Icon(Icons.my_location_rounded,
                            color: _neonCyan, size: 17),
                    label: Text(
                      _isLocating ? '正在讀取 GPS 定位...' : '一鍵取得我目前真實定位',
                      style: const TextStyle(
                        color: _brightCyan,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0E293B),
                      side: const BorderSide(color: _neonCyan),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        style:
                            const TextStyle(color: Colors.white, fontSize: 13),
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _runSearch(),
                        decoration: _fieldDecoration(
                          widget.cityBias.isNotEmpty
                              ? '搜尋${widget.cityBias}地標或街道（如：時代廣場）'
                              : '搜尋地標、商場或街道地址',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 42,
                      child: OutlinedButton(
                        onPressed: _isSearching ? null : _runSearch,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                              color: _neonCyan.withValues(alpha: 0.7)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: _isSearching
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _neonCyan,
                                ),
                              )
                            : const Text(
                                '搜尋',
                                style: TextStyle(
                                    color: _neonCyan, fontSize: 12.5),
                              ),
                      ),
                    ),
                  ],
                ),
                if (_statusText.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _statusText,
                    style: TextStyle(
                      color: _isErrorStatus
                          ? const Color(0xFFFF6B81)
                          : _brightCyan,
                      fontSize: 11.5,
                    ),
                  ),
                ],
                if (_searchResults.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 168),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: _neonCyan.withValues(alpha: 0.22)),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _searchResults.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                      itemBuilder: (ctx, idx) {
                        final item = _searchResults[idx];
                        return ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          leading: const Icon(Icons.place_outlined,
                              color: _neonCyan, size: 18),
                          title: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 12.5),
                          ),
                          subtitle: Text(
                            item.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 11),
                          ),
                          onTap: () => _selectSearchResult(item),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const Text(
                  '地點名稱',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _titleCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: _fieldDecoration('例如：銅鑼灣時代廣場 / Commix Bar'),
                ),
                const SizedBox(height: 10),
                const Text(
                  '詳細地址',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _addressCtrl,
                  onChanged: _onManualAddressChanged,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  maxLines: 2,
                  minLines: 1,
                  decoration: _fieldDecoration('可手動微調詳細地址或樓層門牌'),
                ),
                if (hasCoords) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.gps_fixed_rounded,
                          color: _neonCyan, size: 14),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '已鎖定精準座標：${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
                          style: const TextStyle(
                            color: _brightCyan,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _clearCoordinates,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.white24,
                              width: 0.8,
                            ),
                          ),
                          child: const Text(
                            '清除座標',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _confirmSelection,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF152736),
                      side: const BorderSide(color: _neonYellow, width: 1.2),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      widget.confirmLabel,
                      style: const TextStyle(
                        color: _neonYellow,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
