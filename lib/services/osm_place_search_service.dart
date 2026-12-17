import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Gợi ý địa điểm trả về từ OpenStreetMap (Photon / Overpass / Nominatim).
class PlaceSuggestion {
  const PlaceSuggestion({
    required this.name,
    required this.address,
    required this.location,
    this.category,
    this.distanceMeters,
  });

  final String name;
  final String address;
  final LatLng location;
  final String? category;
  final double? distanceMeters;

  String get displayLabel => address.isNotEmpty ? '$name - $address' : name;

  String? get formattedDistance {
    final meters = distanceMeters;
    if (meters == null) return null;
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }
}

/// Dịch vụ tìm kiếm địa điểm gần giống Google Maps dựa trên dữ liệu OpenStreetMap miễn phí:
/// - Photon (autocomplete + tìm theo tên/thương hiệu có ưu tiên gần vị trí hiện tại)
/// - Overpass API (tìm quán ăn, cafe, cây xăng, bệnh viện... xung quanh vị trí hiện tại)
/// - Nominatim (fallback cho địa chỉ số nhà cụ thể)
class OsmPlaceSearchService {
  static const Map<String, String> _headers = {
    'User-Agent': 'Nhom10StudentApp/1.0',
    'Accept': 'application/json',
    'Accept-Language': 'vi,en;q=0.8',
  };

  static const Distance _distance = Distance();

  static const Map<String, _CategoryFilter> _categoryKeywords = {
    'quan an': _CategoryFilter(
      key: 'amenity',
      regex: 'restaurant|fast_food|food_court|street_vendor|cafe',
      label: 'Quán ăn',
    ),
    'nha hang': _CategoryFilter(
      key: 'amenity',
      regex: 'restaurant|food_court',
      label: 'Nhà hàng',
    ),
    'do an': _CategoryFilter(
      key: 'amenity',
      regex: 'restaurant|fast_food|food_court',
      label: 'Đồ ăn',
    ),
    'an uong': _CategoryFilter(
      key: 'amenity',
      regex: 'restaurant|fast_food|cafe|food_court',
      label: 'Ăn uống',
    ),
    'com': _CategoryFilter(
      key: 'amenity',
      regex: 'restaurant|fast_food',
      label: 'Quán ăn',
    ),
    'pho': _CategoryFilter(
      key: 'amenity',
      regex: 'restaurant|fast_food',
      label: 'Quán ăn',
    ),
    'bun': _CategoryFilter(
      key: 'amenity',
      regex: 'restaurant|fast_food',
      label: 'Quán ăn',
    ),
    'tra sua': _CategoryFilter(
      key: 'amenity',
      regex: 'cafe|fast_food|ice_cream',
      label: 'Trà sữa / Cafe',
    ),
    'ca phe': _CategoryFilter(
      key: 'amenity',
      regex: 'cafe',
      label: 'Cà phê',
    ),
    'cafe': _CategoryFilter(
      key: 'amenity',
      regex: 'cafe',
      label: 'Cà phê',
    ),
    'cay xang': _CategoryFilter(
      key: 'amenity',
      regex: 'fuel',
      label: 'Cây xăng',
    ),
    'tram xang': _CategoryFilter(
      key: 'amenity',
      regex: 'fuel',
      label: 'Cây xăng',
    ),
    'benh vien': _CategoryFilter(
      key: 'amenity',
      regex: 'hospital|clinic',
      label: 'Bệnh viện / Phòng khám',
    ),
    'nha thuoc': _CategoryFilter(
      key: 'amenity',
      regex: 'pharmacy',
      label: 'Nhà thuốc',
    ),
    'hieu thuoc': _CategoryFilter(
      key: 'amenity',
      regex: 'pharmacy',
      label: 'Nhà thuốc',
    ),
    'sieu thi': _CategoryFilter(
      key: 'shop',
      regex: 'supermarket|convenience|mall|department_store',
      label: 'Siêu thị / Cửa hàng',
    ),
    'cua hang tien loi': _CategoryFilter(
      key: 'shop',
      regex: 'convenience|supermarket',
      label: 'Cửa hàng tiện lợi',
    ),
    'atm': _CategoryFilter(
      key: 'amenity',
      regex: 'atm|bank',
      label: 'ATM / Ngân hàng',
    ),
    'ngan hang': _CategoryFilter(
      key: 'amenity',
      regex: 'bank|atm',
      label: 'Ngân hàng',
    ),
    'khach san': _CategoryFilter(
      key: 'tourism',
      regex: 'hotel|guest_house|hostel|motel',
      label: 'Khách sạn',
    ),
    'truong': _CategoryFilter(
      key: 'amenity',
      regex: 'school|university|college',
      label: 'Trường học',
    ),
  };

  /// Tìm kiếm gợi ý địa điểm kết hợp tên gần đúng và các địa điểm lân cận.
  static Future<List<PlaceSuggestion>> searchSuggestions(
    String rawQuery, {
    LatLng? near,
    int limit = 8,
  }) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return const [];

    final normalized = _normalizeVietnamese(query);
    final categoryFilter = _matchCategory(normalized);

    final futures = <Future<List<PlaceSuggestion>>>[
      _searchPhoton(query, near: near, limit: limit),
    ];

    if (near != null && categoryFilter != null) {
      futures.add(
        _searchOverpassNearby(
          categoryFilter,
          near: near,
          radiusMeters: 3500,
          limit: limit,
        ),
      );
    }

    final results = await Future.wait(futures);
    final merged = <PlaceSuggestion>[];
    for (final list in results) {
      merged.addAll(list);
    }

    // Nếu Photon & Overpass chưa tìm thấy kết quả (VD: địa chỉ số nhà), thử Nominatim
    if (merged.isEmpty) {
      merged.addAll(await _searchNominatim(query, near: near, limit: limit));
    }

    return _dedupeAndSort(merged, near: near, limit: limit);
  }

  /// Tìm kiếm danh sách địa điểm xung quanh theo danh mục (Quán ăn, Cà phê, Cây xăng...).
  static Future<List<PlaceSuggestion>> searchCategoryNearby(
    String categoryQuery, {
    required LatLng near,
    int limit = 12,
  }) async {
    final normalized = _normalizeVietnamese(categoryQuery);
    final filter = _matchCategory(normalized);
    if (filter == null) {
      return searchSuggestions(categoryQuery, near: near, limit: limit);
    }

    final nearby = await _searchOverpassNearby(
      filter,
      near: near,
      radiusMeters: 4000,
      limit: limit,
    );
    if (nearby.isNotEmpty) {
      return _dedupeAndSort(nearby, near: near, limit: limit);
    }
    return searchSuggestions(categoryQuery, near: near, limit: limit);
  }

  static Future<List<PlaceSuggestion>> _searchPhoton(
    String query, {
    LatLng? near,
    int limit = 8,
  }) async {
    try {
      final params = <String, String>{
        'q': query,
        'limit': '$limit',
        if (near != null) 'lat': '${near.latitude}',
        if (near != null) 'lon': '${near.longitude}',
      };
      final uri = Uri.https('photon.komoot.io', '/api/', params);
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return const [];

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final features = (decoded['features'] as List?) ?? const [];

      final items = <PlaceSuggestion>[];
      for (final raw in features) {
        if (raw is! Map<String, dynamic>) continue;
        final geometry = raw['geometry'] as Map<String, dynamic>?;
        final coords = geometry?['coordinates'] as List?;
        if (coords == null || coords.length < 2) continue;

        final lon = (coords[0] as num).toDouble();
        final lat = (coords[1] as num).toDouble();
        final props = (raw['properties'] as Map<String, dynamic>?) ?? const {};

        final name = (props['name'] ?? props['street'] ?? '').toString().trim();
        final addressParts = <String>[
          if ((props['housenumber'] ?? '').toString().isNotEmpty &&
              (props['street'] ?? '').toString().isNotEmpty)
            '${props['housenumber']} ${props['street']}'
          else if ((props['street'] ?? '').toString().isNotEmpty &&
              props['street'].toString().trim() != name)
            props['street'].toString().trim(),
          if ((props['district'] ?? '').toString().isNotEmpty)
            props['district'].toString().trim(),
          if ((props['city'] ?? '').toString().isNotEmpty)
            props['city'].toString().trim(),
          if ((props['state'] ?? '').toString().isNotEmpty &&
              props['state'] != props['city'])
            props['state'].toString().trim(),
          if ((props['country'] ?? '').toString().isNotEmpty)
            props['country'].toString().trim(),
        ];

        final address = addressParts.join(', ');
        final title = name.isNotEmpty
            ? name
            : (address.isNotEmpty ? address : query);
        final point = LatLng(lat, lon);

        items.add(
          PlaceSuggestion(
            name: title,
            address: address,
            location: point,
            category: props['osm_value']?.toString(),
            distanceMeters: near != null ? _distance(near, point) : null,
          ),
        );
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  static Future<List<PlaceSuggestion>> _searchOverpassNearby(
    _CategoryFilter filter, {
    required LatLng near,
    int radiusMeters = 3500,
    int limit = 10,
  }) async {
    try {
      final overpassQuery =
          '[out:json][timeout:8];'
          '('
          'node["${filter.key}"~"${filter.regex}"](around:$radiusMeters,${near.latitude},${near.longitude})["name"];'
          'way["${filter.key}"~"${filter.regex}"](around:$radiusMeters,${near.latitude},${near.longitude})["name"];'
          ');'
          'out center $limit;';

      final res = await http
          .post(
            Uri.parse('https://overpass-api.de/api/interpreter'),
            headers: _headers,
            body: {'data': overpassQuery},
          )
          .timeout(const Duration(seconds: 7));
      if (res.statusCode != 200) return const [];

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final elements = (decoded['elements'] as List?) ?? const [];

      final items = <PlaceSuggestion>[];
      for (final raw in elements) {
        if (raw is! Map<String, dynamic>) continue;
        final tags = (raw['tags'] as Map<String, dynamic>?) ?? const {};
        final name = (tags['name'] ?? '').toString().trim();
        if (name.isEmpty) continue;

        double? lat = (raw['lat'] as num?)?.toDouble();
        double? lon = (raw['lon'] as num?)?.toDouble();
        if (lat == null || lon == null) {
          final center = raw['center'] as Map<String, dynamic>?;
          lat = (center?['lat'] as num?)?.toDouble();
          lon = (center?['lon'] as num?)?.toDouble();
        }
        if (lat == null || lon == null) continue;

        final street = (tags['addr:street'] ?? '').toString().trim();
        final house = (tags['addr:housenumber'] ?? '').toString().trim();
        final district =
            (tags['addr:suburb'] ?? tags['addr:district'] ?? '')
                .toString()
                .trim();

        final addrParts = <String>[
          if (house.isNotEmpty && street.isNotEmpty)
            '$house $street'
          else if (street.isNotEmpty)
            street,
          if (district.isNotEmpty) district,
        ];
        final address = addrParts.isNotEmpty ? addrParts.join(', ') : filter.label;
        final point = LatLng(lat, lon);

        items.add(
          PlaceSuggestion(
            name: name,
            address: address,
            location: point,
            category: filter.label,
            distanceMeters: _distance(near, point),
          ),
        );
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  static Future<List<PlaceSuggestion>> _searchNominatim(
    String query, {
    LatLng? near,
    int limit = 6,
  }) async {
    try {
      final params = <String, String>{
        'q': query,
        'format': 'json',
        'addressdetails': '1',
        'limit': '$limit',
      };
      if (near != null) {
        // Ưu tiên vùng bán kính ~25km quanh người dùng
        const delta = 0.25;
        params['viewbox'] =
            '${near.longitude - delta},${near.latitude + delta},${near.longitude + delta},${near.latitude - delta}';
        params['bounded'] = '0';
      }
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', params);
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return const [];

      final list = jsonDecode(res.body) as List;
      final items = <PlaceSuggestion>[];
      for (final raw in list) {
        if (raw is! Map<String, dynamic>) continue;
        final lat = double.tryParse(raw['lat']?.toString() ?? '');
        final lon = double.tryParse(raw['lon']?.toString() ?? '');
        if (lat == null || lon == null) continue;

        final displayName = (raw['display_name'] ?? '').toString().trim();
        final parts = displayName.split(',').map((e) => e.trim()).toList();
        final title = parts.isNotEmpty ? parts.first : query;
        final address = parts.length > 1 ? parts.skip(1).join(', ') : '';
        final point = LatLng(lat, lon);

        items.add(
          PlaceSuggestion(
            name: title,
            address: address,
            location: point,
            category: raw['type']?.toString(),
            distanceMeters: near != null ? _distance(near, point) : null,
          ),
        );
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  static List<PlaceSuggestion> _dedupeAndSort(
    List<PlaceSuggestion> items, {
    LatLng? near,
    required int limit,
  }) {
    final deduped = <PlaceSuggestion>[];
    for (final item in items) {
      final isDup = deduped.any((existing) {
        final sameName =
            existing.name.toLowerCase() == item.name.toLowerCase();
        final closeEnough =
            _distance(existing.location, item.location) < 60;
        return sameName && closeEnough;
      });
      if (!isDup) {
        deduped.add(item);
      }
    }

    if (near != null) {
      deduped.sort((a, b) {
        final da = a.distanceMeters ?? double.infinity;
        final db = b.distanceMeters ?? double.infinity;
        return da.compareTo(db);
      });
    }

    if (deduped.length > limit) {
      return deduped.sublist(0, limit);
    }
    return deduped;
  }

  static _CategoryFilter? _matchCategory(String normalizedQuery) {
    for (final entry in _categoryKeywords.entries) {
      if (normalizedQuery == entry.key ||
          normalizedQuery.contains(entry.key)) {
        return entry.value;
      }
    }
    return null;
  }

  static String _normalizeVietnamese(String input) {
    const withDiacritics =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
    const withoutDiacritics =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

    final lower = input.toLowerCase().trim();
    final buffer = StringBuffer();
    for (final code in lower.runes) {
      final ch = String.fromCharCode(code);
      final idx = withDiacritics.indexOf(ch);
      buffer.write(idx >= 0 ? withoutDiacritics[idx] : ch);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ');
  }
}

class _CategoryFilter {
  const _CategoryFilter({
    required this.key,
    required this.regex,
    required this.label,
  });

  final String key;
  final String regex;
  final String label;
}
