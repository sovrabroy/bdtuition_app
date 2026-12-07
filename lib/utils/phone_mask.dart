/// Phone masking for the staff panel.
///
/// Sourav's rule: in the Staff panel a guardian's (or teacher's) phone
/// number must NEVER be shown. Staff call through the Issabel bridge,
/// which needs no number from the client — the backend rings the staff
/// member's own phone first and bridges to the guardian.
///
/// [maskPhone] reveals at most the first 2 digits of a Bangladeshi
/// number and hides the rest: `01712345678` -> `01XXX-XXXXXX`.
/// It is idempotent: masking an already-masked value returns the same
/// masked value, so provider-level sanitising and screen-level masking
/// can both be applied without double-masking.
///
/// [hiddenPhoneLabel] is the lead-detail form of the same value:
/// `01XXX-XXXXXX — Hidden, call via Issabel`.
///
/// Do NOT use this for the staff member's own phone (their profile
/// screen) or for a guardian/teacher viewing their own number — those
/// panels are out of scope and intentionally show the owner's number.
library;

const _phoneKeys = {
  'gurdian_number',
  'guardian_number',
  'guardian_phone',
  'phone',
  'phone_number',
  'number',
};

/// Returns the masked form of [value], or '' when there is no number.
String maskPhone(dynamic value) {
  final raw = (value ?? '').toString().trim();
  if (raw.isEmpty) return '';
  // Already masked (e.g. re-masked by the provider) — keep as-is.
  if (raw.contains('X')) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 2) return '${digits.substring(0, 2)}XXX-XXXXXX';
    return 'XXX-XXXXXX';
  }
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 'XXX-XXXXXX';
  // +880 1XXXXXXXXX -> 01XXXXXXXXX (drop the country code).
  if (digits.length == 13 && digits.startsWith('880')) {
    digits = '0${digits.substring(3)}';
  } else if (digits.length == 12 && digits.startsWith('88')) {
    digits = '0${digits.substring(2)}';
  }
  if (digits.length < 2) return 'XXX-XXXXXX';
  return '${digits.substring(0, 2)}XXX-XXXXXX';
}

/// Masked value plus the explanation shown on the lead-detail screen.
String hiddenPhoneLabel(dynamic value) {
  final masked = maskPhone(value);
  if (masked.isEmpty) return '—';
  return '$masked — Hidden, call via Issabel';
}

/// True when [value] looks like a masked placeholder rather than a
/// real number the user typed (used by the tuition form: a masked
/// value must never be sent back to the server as the phone number).
bool isMaskedPhone(String value) => value.contains('X');

/// Returns a copy of [map] with every known phone key replaced by its
/// masked value. Nested maps/lists are walked too (e.g. an assignment
/// row carrying a nested `tuition` / `teacher` map). The staff member's
/// own profile map must NOT be passed through here.
Map<String, dynamic> maskPhoneFieldsInMap(Map<String, dynamic> map) {
  final out = <String, dynamic>{};
  for (final entry in map.entries) {
    final key = entry.key;
    final value = entry.value;
    if (_phoneKeys.contains(key) && value != null) {
      out[key] = maskPhone(value);
    } else if (value is Map) {
      out[key] = maskPhoneFieldsInMap(Map<String, dynamic>.from(value));
    } else if (value is List) {
      out[key] = value
          .map((e) => e is Map
              ? maskPhoneFieldsInMap(Map<String, dynamic>.from(e))
              : e)
          .toList();
    } else {
      out[key] = value;
    }
  }
  return out;
}

/// Same as [maskPhoneFieldsInMap] for a list of rows.
List<dynamic> maskPhoneFieldsInList(List<dynamic> list) => list
    .map((e) => e is Map
        ? maskPhoneFieldsInMap(Map<String, dynamic>.from(e))
        : e)
    .toList();
