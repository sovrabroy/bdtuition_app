import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import 'net/dio_interceptors.dart';

/// Network layer for the guardian side.
///
/// Kept separate from the teacher [ApiService] so a guardian session and a
/// teacher session never clash: the guardian token lives under its own
/// SharedPreferences key. Talks to the same host (panel.bdtuition.com) where
/// the new guardian endpoints live.
class GuardianApiService {
  static final GuardianApiService _instance = GuardianApiService._internal();
  factory GuardianApiService() => _instance;
  GuardianApiService._internal();

  static const _tokenKey = 'guardian_auth_token';

  /// Optional app-wide hook fired on a 401 from the guardian API (session
  /// expired). Kept as a plain callback so the service stays UI-agnostic.
  static void Function()? onUnauthorized;

  Dio? _dioInstance;
  bool _initialised = false;
  String? _token;

  /// Lazily-built HTTP client — safe even if [init] was never called first.
  Dio get _dio {
    if (!_initialised) init();
    return _dioInstance!;
  }

  /// Builds the Dio client + interceptors. Idempotent (safe to call twice).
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
          clearToken();
          onUnauthorized?.call();
        }
        return handler.next(error);
      },
    ));

    dio.interceptors.add(RetryInterceptor(dio));
    dio.interceptors.add(AppLogInterceptor());

    _dioInstance = dio;
  }

  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
  }

  Future<void> setToken(String token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  Future<void> clearToken() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove('guardian_data');
  }

  bool get isLoggedIn => _token != null;
  String? get token => _token;

  // ==================== AUTH ====================

  Future<Response> register(Map<String, dynamic> data) {
    return _dio.post('/guardian/register', data: data);
  }

  Future<Response> login(String login, String password) {
    return _dio.post('/guardian/login', data: {
      'login': login,
      'password': password,
    });
  }

  Future<Response> logout() => _dio.post('/guardian/logout');

  Future<Response> getProfile() => _dio.get('/guardian/profile');

  /// Update my profile (PUT /guardian/profile). Editable fields only:
  /// name, email, city, area, address. Phone is NOT sent — it is
  /// read-only (the account is linked to tuitions by phone).
  Future<Response> updateProfile(Map<String, dynamic> data) {
    return _dio.put('/guardian/profile', data: data);
  }

  // ==================== DATA ====================

  Future<Response> getMyTeachers() => _dio.get('/guardian/teachers');

  /// My demo classes / visits (GET /guardian/demos) — only demos for my
  /// own tuitions, with OTP status and check-in history per demo.
  Future<Response> getMyDemos() => _dio.get('/guardian/demos');

  Future<Response> applyForTutor(Map<String, dynamic> data) {
    return _dio.post('/guardian/apply', data: data);
  }

  Future<Response> getMyRequests() => _dio.get('/guardian/requests');

  Future<Response> submitReview(Map<String, dynamic> data) {
    return _dio.post('/guardian/review', data: data);
  }

  Future<Response> getMyReviews() => _dio.get('/guardian/reviews');

  /// Per-tuition chat (messaging_backend/): same endpoints as teacher/staff.
  /// The server derives sender_type=guardian from this token.
  Future<Response> getTuitionMessages(int tuitionId,
      {int? afterId, int limit = 50}) {
    final query = <String, dynamic>{'limit': limit};
    if (afterId != null) query['after_id'] = afterId;
    return _dio.get(ApiConfig.tuitionMessages(tuitionId),
        queryParameters: query);
  }

  Future<Response> sendTuitionMessage(int tuitionId, String body) {
    return _dio.post(ApiConfig.tuitionMessages(tuitionId),
        data: {'body': body});
  }
}
