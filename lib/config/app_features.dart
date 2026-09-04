/// Compile-time feature switches.
///
/// Use these to keep a half-configured feature out of a store release without
/// deleting its code. Flip a flag to `true` only after the matching setup is
/// finished and tested.
class AppFeatures {
  /// Google Sign-In.
  ///
  /// Ready: `android/app/google-services.json` carries the Android OAuth
  /// clients and the web client ID used as `serverClientId`.
  ///
  /// NOTE for Play releases: when the app is enrolled in Play App Signing,
  /// Google re-signs the upload with its own key. The SHA-1 shown in
  /// Play Console → Setup → App integrity → "App signing key certificate"
  /// MUST also be added to the Firebase Android app, otherwise Google
  /// Sign-In fails for every user who installs from the Play Store even
  /// though it works in a locally built APK.
  static const bool googleLogin = true;

  /// Facebook Login.
  ///
  /// Disabled because `android/app/src/main/res/values/strings.xml` still holds
  /// the placeholder values `YOUR_FB_APP_ID` / `YOUR_FB_CLIENT_TOKEN`. With
  /// those in place the Facebook SDK cannot initialise, so the button would
  /// fail for every user — a common cause of Play Store review rejection
  /// ("broken functionality").
  ///
  /// To enable: create the app at developers.facebook.com, put the real App ID
  /// and Client Token into strings.xml (and `fb_login_protocol_scheme` =
  /// "fb" + App ID), add the Android platform with the release key hash, then
  /// set this to `true`.
  static const bool facebookLogin = false;
}
