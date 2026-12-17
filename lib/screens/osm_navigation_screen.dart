import 'dart:async';
import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../services/osm_place_search_service.dart';

class OsmNavigationScreen extends StatefulWidget {
  final String destinationAddress;
  const OsmNavigationScreen({super.key, required this.destinationAddress});

  @override
  State<OsmNavigationScreen> createState() => _OsmNavigationScreenState();
}

class _OsmNavigationScreenState extends State<OsmNavigationScreen> {
  static const List<({String label, String query, IconData icon})>
  _quickCategories = [
    (label: 'Quán ăn', query: 'quán ăn', icon: Icons.restaurant_rounded),
    (label: 'Cà phê', query: 'cà phê', icon: Icons.local_cafe_rounded),
    (label: 'Trà sữa', query: 'trà sữa', icon: Icons.local_drink_rounded),
    (label: 'Cây xăng', query: 'cây xăng', icon: Icons.local_gas_station_rounded),
    (label: 'Bệnh viện', query: 'bệnh viện', icon: Icons.local_hospital_rounded),
    (label: 'Siêu thị', query: 'siêu thị', icon: Icons.shopping_cart_rounded),
  ];

  final MapController _mapController = MapController();
  late final TextEditingController _destCtrl;
  final FocusNode _searchFocus = FocusNode();

  Timer? _debounce;
  int _searchRequestId = 0;

  LatLng? _currentPos;
  LatLng? _destPos;
  String? _destTitle;
  String? _destSubtitle;
  List<LatLng> _routePoints = [];
  List<PlaceSuggestion> _suggestions = [];
  List<PlaceSuggestion> _nearbyMarkers = [];

  String _distanceInfo = 'Đang lấy vị trí GPS hiện tại...';
  bool _isLoading = true;
  bool _isSearchingSuggestions = false;
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    final initialAddress = widget.destinationAddress.trim();
    _destCtrl = TextEditingController(text: initialAddress);
    _initLocationAndRoute(initialAddress);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _destCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<bool> _ensureCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        setState(() {
          _distanceInfo =
              'GPS đang tắt. Vui lòng bật Dịch vụ vị trí trên thiết bị.';
          _isLoading = false;
        });
      }
      return false;
    }

    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      if (mounted) {
        setState(() {
          _distanceInfo =
              'Chưa có quyền truy cập vị trí. Vui lòng cấp quyền Vị trí trong Cài đặt.';
          _isLoading = false;
        });
      }
      return false;
    }

    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    _currentPos = LatLng(pos.latitude, pos.longitude);
    return true;
  }

  Future<void> _initLocationAndRoute(String initialAddress) async {
    setState(() {
      _isLoading = true;
      _distanceInfo = initialAddress.isEmpty
          ? 'Đang lấy vị trí GPS hiện tại...'
          : 'Đang tính toán lộ trình ngắn nhất...';
    });

    try {
      final hasLocation = await _ensureCurrentLocation();
      if (!hasLocation || !mounted) return;

      if (initialAddress.isEmpty) {
        setState(() {
          _destPos = null;
          _routePoints = [];
          _distanceInfo = 'Gõ tên địa điểm, quán ăn... để xem gợi ý chỉ đường.';
          _isLoading = false;
        });
        return;
      }

      await _searchAndRouteFirstMatch(initialAddress);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _distanceInfo = 'Lỗi tải bản đồ: $e';
        _isLoading = false;
      });
    }
  }

  void _onSearchTextChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _suggestions = [];
        _showSuggestions = false;
        _isSearchingSuggestions = false;
      });
      return;
    }

    if (trimmed.length < 2) return;

    setState(() {
      _isSearchingSuggestions = true;
      _showSuggestions = true;
    });

    _debounce = Timer(const Duration(milliseconds: 350), () {
      _fetchSuggestions(trimmed);
    });
  }

  Future<void> _fetchSuggestions(String query) async {
    final requestId = ++_searchRequestId;
    final results = await OsmPlaceSearchService.searchSuggestions(
      query,
      near: _currentPos,
      limit: 8,
    );
    if (!mounted || requestId != _searchRequestId) return;
    setState(() {
      _suggestions = results;
      _isSearchingSuggestions = false;
      _showSuggestions = true;
    });
  }

  Future<void> _searchCategory(String query, String label) async {
    FocusScope.of(context).unfocus();
    _destCtrl.text = label;
    if (_currentPos == null) {
      final ok = await _ensureCurrentLocation();
      if (!ok || !mounted) return;
    }

    final requestId = ++_searchRequestId;
    setState(() {
      _isSearchingSuggestions = true;
      _showSuggestions = true;
      _distanceInfo = 'Đang tìm $label gần bạn...';
    });

    final results = await OsmPlaceSearchService.searchCategoryNearby(
      query,
      near: _currentPos!,
      limit: 10,
    );
    if (!mounted || requestId != _searchRequestId) return;

    setState(() {
      _suggestions = results;
      _nearbyMarkers = results;
      _isSearchingSuggestions = false;
      _showSuggestions = true;
      _distanceInfo = results.isEmpty
          ? 'Không tìm thấy $label nào gần vị trí hiện tại.'
          : 'Tìm thấy ${results.length} địa điểm gần bạn. Chọn 1 điểm để chỉ đường.';
    });
  }

  Future<void> _searchAndRouteFirstMatch(String address) async {
    final results = await OsmPlaceSearchService.searchSuggestions(
      address,
      near: _currentPos,
      limit: 6,
    );
    if (!mounted) return;

    if (results.isEmpty) {
      setState(() {
        _destPos = null;
        _routePoints = [];
        _nearbyMarkers = [];
        _distanceInfo = 'Không tìm thấy địa điểm: $address';
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _nearbyMarkers = results;
    });
    await _selectSuggestion(results.first, updateText: false);
  }

  Future<void> _selectSuggestion(
    PlaceSuggestion suggestion, {
    bool updateText = true,
  }) async {
    FocusScope.of(context).unfocus();
    if (updateText) {
      _destCtrl.text = suggestion.name;
    }
    setState(() {
      _showSuggestions = false;
      _isLoading = true;
      _destTitle = suggestion.name;
      _destSubtitle = suggestion.address;
      _destPos = suggestion.location;
      _distanceInfo = 'Đang tính toán lộ trình tới ${suggestion.name}...';
    });

    await _calculateRouteToCoordinates(suggestion.location);
  }

  Future<void> _calculateRouteToCoordinates(LatLng target) async {
    if (_currentPos == null) {
      final hasLocation = await _ensureCurrentLocation();
      if (!hasLocation || !mounted) return;
    }

    try {
      final osrmUrl = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${_currentPos!.longitude},${_currentPos!.latitude};'
        '${target.longitude},${target.latitude}?overview=full&geometries=geojson',
      );
      final routeRes = await http
          .get(osrmUrl)
          .timeout(const Duration(seconds: 10));
      if (routeRes.statusCode != 200) {
        if (!mounted) return;
        setState(() {
          _distanceInfo =
              'Không thể tính toán lộ trình (HTTP ${routeRes.statusCode}).';
          _isLoading = false;
        });
        return;
      }

      final routeData = jsonDecode(routeRes.body) as Map<String, dynamic>;
      final routes = routeData['routes'] as List?;
      if (routes == null || routes.isEmpty) {
        if (!mounted) return;
        setState(() {
          _routePoints = [];
          _distanceInfo = 'Không tìm thấy tuyến đường lái xe tới địa điểm này.';
          _isLoading = false;
        });
        return;
      }

      final route = routes.first as Map<String, dynamic>;
      final coords = route['geometry']['coordinates'] as List;
      final distKm = ((route['distance'] as num) / 1000).toStringAsFixed(1);
      final durationMin = ((route['duration'] as num) / 60).round();

      if (!mounted) return;
      setState(() {
        _destPos = target;
        _routePoints = coords
            .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
            .toList();
        _distanceInfo = 'Khoảng cách: $distKm km • Dự kiến: $durationMin phút';
        _isLoading = false;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _currentPos == null) return;
        _mapController.fitCamera(
          CameraFit.coordinates(
            coordinates: [_currentPos!, target],
            padding: const EdgeInsets.fromLTRB(48, 120, 48, 120),
            maxZoom: 16.5,
          ),
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _distanceInfo = 'Lỗi tính toán đường đi: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _submitSearch() async {
    final target = _destCtrl.text.trim();
    if (target.isEmpty) {
      setState(() {
        _distanceInfo = 'Vui lòng nhập địa chỉ hoặc tên địa điểm.';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _showSuggestions = false;
      _isLoading = true;
      _distanceInfo = 'Đang tìm "$target"...';
    });
    try {
      await _searchAndRouteFirstMatch(target);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _distanceInfo = 'Lỗi tìm kiếm địa điểm: $e';
        _isLoading = false;
      });
    }
  }

  void _recenterOnMe() {
    if (_currentPos == null) return;
    _mapController.move(_currentPos!, 16.0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bản đồ chỉ đường (OpenStreetMap)')),
      body: Stack(
        children: [
          Positioned.fill(
            child: _currentPos == null
                ? Center(
                    child: _isLoading
                        ? const CircularProgressIndicator()
                        : Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_distanceInfo, textAlign: TextAlign.center),
                                const SizedBox(height: 12),
                                FilledButton(
                                  onPressed: () =>
                                      _initLocationAndRoute(_destCtrl.text.trim()),
                                  child: const Text('Thử lại'),
                                ),
                              ],
                            ),
                          ),
                  )
                : FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _currentPos!,
                      initialZoom: 15.0,
                      onTap: (_, _) {
                        if (_showSuggestions) {
                          setState(() => _showSuggestions = false);
                        }
                        FocusScope.of(context).unfocus();
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.nhom10.smartapp',
                      ),
                      if (_routePoints.isNotEmpty)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: _routePoints,
                              strokeWidth: 5.0,
                              color: Colors.blueAccent,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          ..._nearbyMarkers.map(
                            (place) => Marker(
                              point: place.location,
                              width: 36,
                              height: 36,
                              child: GestureDetector(
                                onTap: () => _selectSuggestion(place),
                                child: const Icon(
                                  Icons.place_rounded,
                                  color: Colors.deepOrange,
                                  size: 30,
                                ),
                              ),
                            ),
                          ),
                          Marker(
                            point: _currentPos!,
                            width: 40,
                            height: 40,
                            child: const Icon(
                              Icons.my_location,
                              color: Colors.blue,
                              size: 32,
                            ),
                          ),
                          if (_destPos != null)
                            Marker(
                              point: _destPos!,
                              width: 44,
                              height: 44,
                              child: const Icon(
                                Icons.location_on_rounded,
                                color: Colors.red,
                                size: 40,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
          ),

          // Thanh tìm kiếm + chip danh mục + danh sách gợi ý
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white,
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      const Icon(Icons.search_rounded, color: Colors.black54),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _destCtrl,
                          focusNode: _searchFocus,
                          textInputAction: TextInputAction.search,
                          onChanged: _onSearchTextChanged,
                          onTap: () {
                            if (_suggestions.isNotEmpty) {
                              setState(() => _showSuggestions = true);
                            }
                          },
                          onSubmitted: (_) => _submitSearch(),
                          decoration: const InputDecoration(
                            hintText: 'Tìm địa chỉ, quán ăn, cà phê...',
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      if (_isSearchingSuggestions)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else if (_destCtrl.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Xóa',
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: () {
                            _destCtrl.clear();
                            setState(() {
                              _suggestions = [];
                              _nearbyMarkers = [];
                              _showSuggestions = false;
                            });
                          },
                        ),
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilledButton(
                          onPressed: _isLoading ? null : _submitSearch,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                          ),
                          child: const Text('Tìm'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _quickCategories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = _quickCategories[index];
                      return ActionChip(
                        avatar: Icon(cat.icon, size: 16),
                        label: Text(cat.label),
                        backgroundColor: Colors.white,
                        elevation: 2,
                        onPressed: () => _searchCategory(cat.query, cat.label),
                      );
                    },
                  ),
                ),
                if (_showSuggestions) ...[
                  const SizedBox(height: 6),
                  Material(
                    elevation: 6,
                    borderRadius: BorderRadius.circular(14),
                    color: Colors.white,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 260),
                      child: _isSearchingSuggestions && _suggestions.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(
                                child: Text('Đang tìm địa điểm gợi ý...'),
                              ),
                            )
                          : _suggestions.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'Không tìm thấy gợi ý phù hợp. Thử thêm tên quận/thành phố.',
                                style: TextStyle(color: Colors.black54),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              padding: EdgeInsets.zero,
                              itemCount: _suggestions.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final item = _suggestions[index];
                                final dist = item.formattedDistance;
                                return ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    Icons.location_on_outlined,
                                    color: Color(0xFF1A73E8),
                                  ),
                                  title: Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: item.address.isNotEmpty
                                      ? Text(
                                          item.address,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12),
                                        )
                                      : null,
                                  trailing: dist != null
                                      ? Text(
                                          dist,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF00897B),
                                          ),
                                        )
                                      : null,
                                  onTap: () => _selectSuggestion(item),
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Nút về vị trí hiện tại
          if (_currentPos != null)
            Positioned(
              right: 14,
              bottom: 96,
              child: FloatingActionButton.small(
                heroTag: 'recenter_gps',
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF1A73E8),
                onPressed: _recenterOnMe,
                child: const Icon(Icons.my_location_rounded),
              ),
            ),

          // Thẻ thông tin lộ trình phía dưới
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: Material(
              elevation: 5,
              borderRadius: BorderRadius.circular(14),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_destTitle != null) ...[
                      Text(
                        _destTitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if ((_destSubtitle ?? '').isNotEmpty)
                        Text(
                          _destSubtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 12,
                          ),
                        ),
                      const SizedBox(height: 4),
                    ],
                    Row(
                      children: [
                        if (_isLoading && _currentPos != null)
                          const Padding(
                            padding: EdgeInsets.only(right: 8),
                            child: SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        Expanded(
                          child: Text(
                            _distanceInfo,
                            style: TextStyle(
                              color: Colors.blue.shade900,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
