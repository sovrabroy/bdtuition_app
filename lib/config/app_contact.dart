/// Public BDTuition contact details and legal links.
///
/// Kept in one place because Google Play requires a reachable privacy policy
/// and an in-app support contact, and both appear in more than one screen.
class AppContact {
  static const String privacyPolicyUrl =
      'https://bdtuition.com/privacy-policy/';
  static const String websiteUrl = 'https://bdtuition.com';

  static const String supportEmail = 'support@bdtuition.com';

  /// Display form of the hotline.
  static const String hotline = '09617-262626';

  /// Dialable form (no separators — some dialers choke on the dash).
  static const String hotlineDial = '09617262626';

  static const String officeHours = '9 AM – 9 PM (everyday)';

  static const String dhakaOffice =
      'Sumona Mansion, 2nd floor, beside Al Helal Hospital, Mirpur-10, Dhaka';
  static const String chittagongOffice =
      '2 No. Gate, Wahed Market, 2nd floor, Chittagong';

  /// Shown at the bottom of the profile screen so support staff can ask
  /// "which version are you on?". Keep in step with `version:` in pubspec.yaml.
  static const String appVersion = '1.0.0';
}
