import 'dart:io';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import 'net/dio_interceptors.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  /// Optional app-wide hook fired whenever a request comes back 401 (the token
  /// expired or was revoked). The app can set this once — e.g. AuthProvider
  /// clears the cached teacher so the UI drops back to the logged-out state.
  /// Kept as a plain callback so this service has no dependency on the UI.
  static void Function()? onUnauthorized;

  Dio? _dioInstance;
  bool _initialised = false;
  String? _token;

  /// Lazily-built HTTP client. Safe even if [init] was never called explicitly,
  /// so any of the app's services can use ApiService without a fixed init order.
  Dio get _dio {
    if (!_initialised) init();
    return _dioInstance!;
  }

  /// Builds the Dio client and its interceptor chain. Idempotent: calling it
  /// more than once (several providers do) is a no-op after the first time.
  void init() {
    if (_initialised) return;
    _initialised = true;

    final dio = Dio(BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ));

    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        if (_token != null) {
          options.headers['Authorization'] = 'Bearer $_token';
        }
        return handler.next(options);
      },
      onError: (error, handler) {
        if (error.response?.statusCode == 401) {
          // Token expired / revoked — clear it and let the app react.
          clearToken();
          onUnauthorized?.call();
        }
        return handler.next(error);
      },
    ));

    // Auto-retry transient failures on safe (GET/HEAD) requests only.
    dio.interceptors.add(RetryInterceptor(dio));
    // Debug-only request/response logging (never logs secrets).
    dio.interceptors.add(AppLogInterceptor());

    _dioInstance = dio;
  }

  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
  }

  Future<void> setToken(String token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
  }

  Future<void> clearToken() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('teacher_data');
  }

  bool get isLoggedIn => _token != null;
  String? get token => _token;

  // ==================== AUTH ====================

  Future<Response> login(String login, String password) async {
    return await _dio.post(ApiConfig.login, data: {
      'login': login,
      'password': password,
    });
  }

  Future<Response> register(FormData formData) async {
    return await _dio.post(
      ApiConfig.register,
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
  }

  Future<Response> verifyOTP(String phoneNumber, String code) async {
    return await _dio.post(ApiConfig.verify, data: {
      'phone_number': phoneNumber,
      'verify_code': code,
    });
  }

  Future<Response> resendCode(String phoneNumber) async {
    return await _dio.post(ApiConfig.resendCode, data: {
      'phone_number': phoneNumber,
    });
  }

  /// Requests a password-reset code. Pass the identifier the teacher chose to
  /// use — either their phone number or their email. The backend accepts
  /// whichever key is present and sends the code over that channel.
  Future<Response> forgotPassword({String? phoneNumber, String? email}) async {
    final data = <String, dynamic>{};
    if (phoneNumber != null && phoneNumber.trim().isNotEmpty) {
      data['phone_number'] = phoneNumber.trim();
    }
    if (email != null && email.trim().isNotEmpty) {
      data['email'] = email.trim();
    }
    return await _dio.post(ApiConfig.forgotPassword, data: data);
  }

  /// Confirms the reset. Send back the same identifier used to request the code
  /// (phone OR email) plus the verification code and the new password.
  Future<Response> resetPassword({
    String? phoneNumber,
    String? email,
    required String code,
    required String newPassword,
  }) async {
    final data = <String, dynamic>{
      'verify_code': code,
      'new_password': newPassword,
    };
    if (phoneNumber != null && phoneNumber.trim().isNotEmpty) {
      data['phone_number'] = phoneNumber.trim();
    }
    if (email != null && email.trim().isNotEmpty) {
      data['email'] = email.trim();
    }
    return await _dio.post(ApiConfig.resetPassword, data: data);
  }

  Future<Response> logout() async {
    return await _dio.post(ApiConfig.logout);
  }

  /// Sends the Google ID token to the backend. Backend verifies it with Google
  /// and returns either a login token or new_user:true + prefill for signup.
  Future<Response> googleLogin(String idToken) async {
    return await _dio.post(ApiConfig.googleLogin, data: {'id_token': idToken});
  }

  /// Sends the Facebook access token to the backend for verification + login.
  Future<Response> facebookLogin(String accessToken) async {
    return await _dio.post(ApiConfig.facebookLogin,
        data: {'access_token': accessToken});
  }

  // ==================== DASHBOARD ====================

  Future<Response> getDashboard() async {
    return await _dio.get(ApiConfig.dashboard);
  }

  // ==================== PROFILE ====================

  Future<Response> getProfile() async {
    return await _dio.get(ApiConfig.profile);
  }

  Future<Response> updateProfile(Map<String, dynamic> data) async {
    return await _dio.put(ApiConfig.profile, data: data);
  }

  // ==================== TUITIONS ====================

  /// Fetches the tuition list. [area] is a free-text keyword (area OR address);
  /// the backend matches it with a LIKE %keyword% search — the same way the
  /// admin website's "Tuition Address" field works — so typing "badda" finds
  /// every dirty label variant ("(Badda and Malibag Zone)", "Badda-Malibag
  /// Zone", …) instead of needing an exact match.
  Future<Response> getTuitions({
    int page = 1,
    String? city,
    String? area,
    String? gender,
    String? tuitionCode,
  }) async {
    Map<String, dynamic> params = {'page': page};
    if (city != null) params['city'] = city;
    if (area != null && area.trim().isNotEmpty) params['area'] = area.trim();
    if (gender != null) params['gender'] = gender;
    if (tuitionCode != null) params['tuition_code'] = tuitionCode;
    return await _dio.get(ApiConfig.tuitions, queryParameters: params);
  }

  Future<Response> getTuitionDetails(int id) async {
    return await _dio.get('${ApiConfig.tuitions}/$id');
  }

  /// Public count of currently-available tuitions. Used on the logged-out
  /// welcome screen, so it must NOT require an auth token on the backend.
  Future<Response> getTuitionCount() async {
    return await _dio.get(ApiConfig.tuitionCount);
  }

  Future<Response> applyForTuition(int tuitionId, String authorityReference) async {
    return await _dio.post('${ApiConfig.tuitions}/$tuitionId/apply', data: {
      'authority_reference': authorityReference,
    });
  }

  Future<Response> getCities() async {
    return await _dio.get(ApiConfig.cities);
  }

  Future<Response> getAreas(String city) async {
    return await _dio.get(ApiConfig.areas, queryParameters: {'city': city});
  }

  // ==================== GUARDIANS ====================

  Future<Response> getGuardians() async {
    return await _dio.get(ApiConfig.guardians);
  }

  Future<Response> getGuardianDetails(int assignmentId) async {
    return await _dio.get('${ApiConfig.guardians}/$assignmentId');
  }

  Future<Response> revealGuardian(int assignmentId) async {
    return await _dio.post('${ApiConfig.guardians}/$assignmentId/reveal');
  }

  /// Masked click-to-call. The backend looks up the guardian's number
  /// server-side and asks Issabel (Asterisk) to originate a bridged call:
  /// the teacher's own phone rings first, and on answer it connects to the
  /// guardian. The guardian's number is NEVER returned to the app, so the
  /// teacher can talk to the guardian without ever seeing their number.
  Future<Response> callGuardian(int assignmentId) async {
    return await _dio.post(ApiConfig.guardianCall(assignmentId));
  }

  /// Task 10 (tutor side): send own CV to the guardian from the
  /// official number + read the guardian's WhatsApp replies.
  /// The guardian's number is NEVER returned to the app.
  Future<Response> sendCvToGuardian(int assignmentId) async {
    return await _dio.post(ApiConfig.guardianSendCv(assignmentId));
  }

  Future<Response> guardianChat(int assignmentId) async {
    return await _dio.get(ApiConfig.guardianChat(assignmentId));
  }

  /// Saves the teacher's note against a call log (the `log_id` returned by
  /// [callGuardian]). The note is optional and capped server-side at 1000 chars.
  Future<Response> saveCallNote(int logId, String note) async {
    return await _dio.post(
      ApiConfig.callNote(logId),
      data: {'note': note},
    );
  }

  // ==================== REPORTS ====================

  Future<Response> getReports() async {
    return await _dio.get(ApiConfig.reports);
  }

  Future<Response> submitReport(int assignmentId, String report) async {
    return await _dio.post(ApiConfig.reports, data: {
      'assignment_id': assignmentId,
      'report': report,
    });
  }

  // ==================== PAYMENTS ====================

  Future<Response> getPayments() async {
    return await _dio.get(ApiConfig.payments);
  }

  Future<Response> processPayment(int assignmentId, Map<String, dynamic> data) async {
    return await _dio.post('${ApiConfig.payments}/$assignmentId/process', data: data);
  }

  Future<Response> getPaymentReceipt(int paymentId) async {
    return await _dio.get('${ApiConfig.payments}/receipt/$paymentId');
  }

  Future<Response> createBkashPayment(int assignmentId, double amount) async {
    return await _dio.post('${ApiConfig.payments}/bkash/$assignmentId', data: {
      'amount': amount,
    });
  }

  // ==================== REFUNDS ====================

  Future<Response> getRefunds() async {
    return await _dio.get(ApiConfig.refunds);
  }

  Future<Response> processRefund(int assignmentId, Map<String, dynamic> data) async {
    return await _dio.post('${ApiConfig.refunds}/$assignmentId', data: data);
  }

  // ==================== PUSH NOTIFICATIONS ====================

  /// Registers this device's FCM token with the backend so the server can push
  /// "new tuition near you" notifications while the app is closed. Backend
  /// endpoint (POST /fcm-token) is documented in NOTIFICATIONS_SETUP.md.
  Future<Response> registerFcmToken(String token) async {
    return await _dio.post(ApiConfig.fcmToken, data: {'token': token});
  }

  // ==================== IN-APP NOTIFICATIONS INBOX ====================
  // Server-side inbox (messaging_backend/): the backend stores one
  // teacher_notifications row per push it sends, so the app can list them
  // even after the OS tray notification is cleared. Until the backend is
  // deployed these calls fail honestly (no fake notifications).

  Future<Response> getNotifications({int page = 1}) async {
    return await _dio.get(ApiConfig.notifications,
        queryParameters: {'page': page});
  }

  Future<Response> getNotificationsUnreadCount() async {
    return await _dio.get(ApiConfig.notificationsUnreadCount);
  }

  Future<Response> markNotificationRead(int notificationId) async {
    return await _dio.post(ApiConfig.notificationRead(notificationId));
  }

  // ==================== TUITION CHAT ====================
  // One thread per tuition (messaging_backend/). The server derives
  // sender_type from the Sanctum token, so the same endpoints serve the
  // teacher, guardian and staff apps. [afterId] pages forward for polling.

  Future<Response> getTuitionMessages(int tuitionId,
      {int? afterId, int limit = 50}) async {
    final query = <String, dynamic>{'limit': limit};
    if (afterId != null) query['after_id'] = afterId;
    return await _dio.get(ApiConfig.tuitionMessages(tuitionId),
        queryParameters: query);
  }

  Future<Response> sendTuitionMessage(int tuitionId, String body) async {
    return await _dio.post(ApiConfig.tuitionMessages(tuitionId),
        data: {'body': body});
  }

  // ==================== VERIFICATION PAYMENT ====================
  // Pays the teacher-verification fee. The backend contract is NOT
  // documented anywhere in this repo (no server code for
  // /verification/payment exists here), so this sends the fields the
  // endpoint name implies and returns the raw response map — the UI shows
  // the backend's own message and never claims success it didn't get.
  // If the deployed backend expects different fields, update this method
  // to match; do not invent a success state in the UI.
  Future<Response> submitVerificationPayment({
    int? assignmentId,
    double? amount,
    String? paymentMethod,
    String? transactionId,
  }) async {
    final data = <String, dynamic>{};
    if (assignmentId != null) data['assignment_id'] = assignmentId;
    if (amount != null) data['amount'] = amount;
    if (paymentMethod != null && paymentMethod.trim().isNotEmpty) {
      data['payment_method'] = paymentMethod.trim();
    }
    if (transactionId != null && transactionId.trim().isNotEmpty) {
      data['transaction_id'] = transactionId.trim();
    }
    return await _dio.post(ApiConfig.verificationPayment, data: data);
  }

  // ==================== DEMO VERIFICATION (OTP anti-fraud) ====================

  /// Teacher's own scheduled demos (server-side). Backend GET /demo.
  Future<Response> getDemos() async {
    return await _dio.get(ApiConfig.demos);
  }

  /// Schedule a demo. The backend pulls the guardian's phone + address from the
  /// tuition record itself (so the teacher can't fake them) and later auto-sends
  /// the OTP 2 hours before [scheduledAt] via cron.
  Future<Response> scheduleDemo({
    int? tuitionId,
    int? assignmentId,
    required DateTime scheduledAt,
    double? guardianLat,
    double? guardianLng,
    double? teacherLat,
    double? teacherLng,
  }) async {
    final data = <String, dynamic>{
      'scheduled_at': scheduledAt.toIso8601String(),
    };
    if (tuitionId != null) data['tuition_id'] = tuitionId;
    if (assignmentId != null) data['assignment_id'] = assignmentId;
    if (guardianLat != null) data['guardian_lat'] = guardianLat;
    if (guardianLng != null) data['guardian_lng'] = guardianLng;
    if (teacherLat != null) data['teacher_lat'] = teacherLat;
    if (teacherLng != null) data['teacher_lng'] = teacherLng;
    return await _dio.post(ApiConfig.demoSchedule, data: data);
  }

  /// Updates the free-text notes on a scheduled demo (server demo id required).
  /// Lets the teacher record changes like a rescheduled time or a problem.
  Future<Response> updateDemoNotes(int demoId, String notes) async {
    return await _dio.post('${ApiConfig.demos}/$demoId/notes', data: {
      'notes': notes,
    });
  }

  /// Teacher pastes the OTP the guardian gave them, together with their own live
  /// GPS + device-integrity flags. The server checks the code and records where
  /// the teacher actually was (distance from the guardian address) so a remote
  /// paste / fake location is caught.
  Future<Response> verifyDemoOtp({
    required int demoId,
    required String otp,
    required double lat,
    required double lng,
    bool isMock = false,
    bool isRooted = false,
  }) async {
    return await _dio.post(ApiConfig.demoVerifyOtp(demoId), data: {
      'otp': otp,
      'lat': lat,
      'lng': lng,
      'is_mock': isMock,
      'is_rooted': isRooted,
    });
  }

  /// Ask the backend to send a fresh OTP to the guardian's phone.
  Future<Response> resendDemoOtp(int demoId) async {
    return await _dio.post(ApiConfig.demoResendOtp(demoId));
  }

  /// Sync one teacher check-in to the server (POST /demo/{id}/check-in).
  /// Sends live GPS + accuracy + the client-measured distance + all
  /// anti-fraud flags. The server re-computes distance/genuine itself from
  /// the guardian's pinned coordinates, so a faked client distance is caught.
  /// When [selfiePath] points to a real file it is uploaded as multipart
  /// `selfie`; otherwise a plain JSON body is sent. Returns the raw response
  /// — the caller decides what "synced" means from `success == true`.
  Future<Response> postDemoCheckIn({
    required int demoId,
    required double lat,
    required double lng,
    required double accuracy,
    double? distanceM,
    bool isMock = false,
    bool isRooted = false,
    bool isDeveloperMode = false,
    bool isRealDevice = true,
    String? selfiePath,
  }) async {
    final selfieFile =
        selfiePath != null && selfiePath.isNotEmpty ? File(selfiePath) : null;
    if (selfieFile != null && await selfieFile.exists()) {
      final form = FormData.fromMap({
        'lat': lat,
        'lng': lng,
        'accuracy': accuracy,
        'distance_m': ?distanceM,
        'is_mock': isMock,
        'is_rooted': isRooted,
        'is_developer_mode': isDeveloperMode,
        'is_real_device': isRealDevice,
        'selfie': await MultipartFile.fromFile(
          selfieFile.path,
          filename: selfieFile.path.split('/').last,
        ),
      });
      return await _dio.post(ApiConfig.demoCheckIn(demoId), data: form);
    }
    return await _dio.post(ApiConfig.demoCheckIn(demoId), data: {
      'lat': lat,
      'lng': lng,
      'accuracy': accuracy,
      'distance_m': ?distanceM,
      'is_mock': isMock,
      'is_rooted': isRooted,
      'is_developer_mode': isDeveloperMode,
      'is_real_device': isRealDevice,
    });
  }

  /// Staff view of teacher check-ins (server-computed genuine-visit flag).
  Future<Response> getStaffCheckIns({int? demoId, int? tuitionId}) async {
    final query = <String, dynamic>{
      'demo_id': ?demoId,
      'tuition_id': ?tuitionId,
    };
    return await _dio.get(ApiConfig.staffCheckIns, queryParameters: query);
  }

  /// Report the teacher's current location to the rolling 30-day log. Called
  /// when the app is used (app open / opening the demo screen / OTP verify),
  /// not as continuous background tracking.
  Future<Response> logLocation({
    int? tuitionId,
    required double lat,
    required double lng,
    double? accuracy,
    bool isMock = false,
    bool isRooted = false,
    String context = 'app_open',
  }) async {
    final data = <String, dynamic>{
      'lat': lat,
      'lng': lng,
      'is_mock': isMock,
      'is_rooted': isRooted,
      'context': context,
    };
    if (tuitionId != null) data['tuition_id'] = tuitionId;
    if (accuracy != null) data['accuracy'] = accuracy;
    return await _dio.post(ApiConfig.locationLog, data: data);
  }

  // ==================== APP ACTIVITY (audit) ====================

  /// Report a foreground session boundary. [action] is 'start' or 'end';
  /// [sessionToken] pairs the two so the backend fills the duration in on 'end'.
  /// [durationSeconds] is sent on 'end' so the admin sees how long the app was
  /// actually open.
  Future<Response> logAppSession({
    required String action,
    required String sessionToken,
    int? durationSeconds,
  }) async {
    final data = <String, dynamic>{
      'action': action,
      'session_token': sessionToken,
    };
    if (durationSeconds != null) data['duration_seconds'] = durationSeconds;
    return await _dio.post(ApiConfig.appSession, data: data);
  }

  /// Report a discrete app event (e.g. 'install'). [meta] is optional extra
  /// context stored as JSON alongside the row.
  Future<Response> logAppEvent(String type, {Map<String, dynamic>? meta}) async {
    final data = <String, dynamic>{'type': type};
    if (meta != null) data['meta'] = meta;
    return await _dio.post(ApiConfig.appEvent, data: data);
  }
}
