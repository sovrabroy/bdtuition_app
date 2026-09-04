import 'package:latlong2/latlong.dart';

/// Approximate coordinate lookup for Bangladeshi cities and Dhaka
/// zones/areas.
///
/// Tuition records only carry free-text `city` / `area` / `tuition_address`
/// (no latitude/longitude), so exact pins aren't possible. This resolver
/// matches those free-text fields against a table of known centroids and
/// applies a small deterministic jitter (seeded by the tuition id) so pins
/// that fall on the same centroid fan out instead of stacking.
///
/// For precise pins the backend would need real lat/lng columns on the
/// `tuitions` table — until then these positions are neighborhood-level
/// approximations.
class BdGeo {
  BdGeo._();

  /// Fallback centre (Dhaka) when nothing matches.
  static const LatLng fallback = LatLng(23.8103, 90.4125);

  /// Ordered so that more specific areas are checked before broad cities.
  /// Keys are matched with `contains` on the lowercased text.
  static const Map<String, LatLng> _areas = {
    // Dhaka neighborhoods / zones
    'uttara': LatLng(23.8759, 90.3795),
    'mirpur': LatLng(23.8223, 90.3654),
    'pirerbag': LatLng(23.8010, 90.3660),
    'mohammadpur': LatLng(23.7660, 90.3590),
    'dhanmondi': LatLng(23.7461, 90.3742),
    'gulshan': LatLng(23.7925, 90.4078),
    'banani': LatLng(23.7936, 90.4066),
    'bashundhara': LatLng(23.8103, 90.4300),
    'mohakhali': LatLng(23.7778, 90.4053),
    'cantonment': LatLng(23.8000, 90.3950),
    'badda': LatLng(23.7806, 90.4267),
    'rampura': LatLng(23.7615, 90.4212),
    'malibag': LatLng(23.7500, 90.4150),
    'khilgaon': LatLng(23.7500, 90.4300),
    'motijheel': LatLng(23.7330, 90.4172),
    'jatrabari': LatLng(23.7104, 90.4340),
    'old dhaka': LatLng(23.7104, 90.4074),
    'shiddir': LatLng(23.6800, 90.5200), // Shiddirgonj
    'siddhir': LatLng(23.6800, 90.5200),
    // Cities / districts
    'narayanganj': LatLng(23.6238, 90.4990),
    'gazipur': LatLng(23.9999, 90.4203),
    'savar': LatLng(23.8583, 90.2667),
    'narsingdi': LatLng(23.9322, 90.7151),
    'dhamrai': LatLng(23.9075, 90.2130),
    'chattogram': LatLng(22.3569, 91.7832),
    'chittagong': LatLng(22.3569, 91.7832),
    'khulna': LatLng(22.8456, 89.5403),
    'rajshahi': LatLng(24.3745, 88.6042),
    'sylhet': LatLng(24.8949, 91.8687),
    'barisal': LatLng(22.7010, 90.3535),
    'barishal': LatLng(22.7010, 90.3535),
    'rangpur': LatLng(25.7439, 89.2752),
    'mymensingh': LatLng(24.7471, 90.4203),
    'cumilla': LatLng(23.4607, 91.1809),
    'comilla': LatLng(23.4607, 91.1809),
    'dhaka': LatLng(23.8103, 90.4125),
  };

  /// Resolve a coordinate for a tuition from its free-text location fields.
  /// [seed] (use the tuition id) drives a small, stable jitter so co-located
  /// pins spread out a little instead of overlapping exactly.
  static LatLng resolve({
    String? address,
    String? area,
    String? city,
    int seed = 0,
  }) {
    final haystack = [address, area, city]
        .where((s) => s != null && s.trim().isNotEmpty)
        .map((s) => s!.toLowerCase())
        .join(' | ');

    LatLng base = fallback;
    for (final entry in _areas.entries) {
      if (haystack.contains(entry.key)) {
        base = entry.value;
        break;
      }
    }

    // Deterministic jitter within ~±0.01 deg (~1km) based on the seed.
    final j1 = ((seed * 37) % 100) / 100.0 - 0.5; // -0.5..0.5
    final j2 = ((seed * 71) % 100) / 100.0 - 0.5;
    return LatLng(
      base.latitude + j1 * 0.014,
      base.longitude + j2 * 0.014,
    );
  }
}
