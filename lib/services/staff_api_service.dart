import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import 'net/dio_interceptors.dart';

/// Network layer for the staff side.
///
/// Mirrors [GuardianApiService] exactly so behaviour is predictable: the
/// staff token lives under its own SharedPreferences key
/// ('staff_auth_token') and never clashes with a teacher or guardian
/// session on the same phone. Talks to the same host
/// (panel.bdtuition.com) where the staff endpoints live (see
/// staff_backend/).
///
/// IMPORTANT: the staff backend is NOT deployed yet — POST /staff/login
/// currently returns 404. Until it is deployed every call fails with a
/// friendly API error; the app never fakes a staff login or fake leads.
class StaffApiService {
  static final StaffApiService _instance = StaffApiService._internal();
  factory StaffApiService() => _instance;
  StaffApiService._internal();

  static const _tokenKey = 'staff_auth_token';

  /// Optional app-wide hook fired on a 401 from the staff API (session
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
    await prefs.remove('staff_data');
  }

  bool get isLoggedIn => _token != null;
  String? get token => _token;

  // ==================== AUTH ====================

  Future<Response> login(String login, String password) {
    return _dio.post(ApiConfig.staffLogin, data: {
      'login': login,
      'password': password,
    });
  }

  Future<Response> logout() => _dio.post(ApiConfig.staffLogout);

  Future<Response> getProfile() => _dio.get(ApiConfig.staffProfile);

  // ==================== DATA ====================

  Future<Response> getDashboard() => _dio.get(ApiConfig.staffDashboard);

  Future<Response> getLeads({String? status, String? search}) {
    return _dio.get(ApiConfig.staffLeads, queryParameters: {
      if (status != null && status.isNotEmpty) 'status': status,
      if (search != null && search.isNotEmpty) 'search': search,
    });
  }

  Future<Response> getLeadDetail(int id) =>
      _dio.get(ApiConfig.staffLeadDetail(id));

  /// Change a lead's status. Only via this API call — the app never edits
  /// status locally. NOTE: the backend refuses `booked` / `cancelled`
  /// here on purpose: Booked is set automatically when a teacher is
  /// assigned, Cancelled only on admin cancel approval.
  Future<Response> updateLeadStatus(int id, String status) {
    return _dio.post(ApiConfig.staffLeadStatus(id), data: {
      'status': status,
    });
  }

  /// Save a call note against a lead (what the guardian said, callback time).
  Future<Response> saveCallNote(int id, String note) {
    return _dio.post(ApiConfig.staffLeadCallNote(id), data: {
      'note': note,
    });
  }

  /// Masked click-to-call: the backend rings the staff member's own phone
  /// first and bridges to the guardian (Issabel bridge, same as the teacher
  /// call). The guardian number is never sent to the app.
  Future<Response> callLead(int id) {
    return _dio.post(ApiConfig.staffLeadCall(id));
  }

  /// Approve the tuition from the lead's View Details. The server sets the
  /// lead status to Available.
  Future<Response> approveLead(int id) {
    return _dio.post(ApiConfig.staffLeadApprove(id));
  }

  /// Assign a teacher to a tuition. The server creates the assignment AND
  /// sets the lead status to Booked automatically — staff never set Booked
  /// by hand.
  Future<Response> createAssignment({
    required int tuitionId,
    required int teacherId,
  }) {
    return _dio.post(ApiConfig.staffAssignments, data: {
      'tuition_id': tuitionId,
      'teacher_id': teacherId,
    });
  }

  Future<Response> getAssignmentDetail(int id) =>
      _dio.get(ApiConfig.staffAssignmentDetail(id));

  Future<Response> getAssignments() => _dio.get(ApiConfig.staffAssignments);

  Future<Response> getTuitions() => _dio.get(ApiConfig.staffTuitions);

  Future<Response> getTeachers() => _dio.get(ApiConfig.staffTeachers);

  /// Staff's own call history (with a recording URL when one exists).
  Future<Response> getCallLogs() => _dio.get(ApiConfig.staffCallLogs);

  /// Scheduled demo/visit verifications for the staff member's leads.
  Future<Response> getDemos() => _dio.get(ApiConfig.staffDemos);

  /// Teacher check-ins synced from the app, with the server-computed
  /// genuine-visit flag per row. Optional filters: demo_id / tuition_id.
  Future<Response> getCheckIns({int? demoId, int? tuitionId}) =>
      _dio.get(ApiConfig.staffCheckIns, queryParameters: {
        'demo_id': ?demoId,
        'tuition_id': ?tuitionId,
      });

  /// Guardian tutor requests waiting for a staff member to act on.
  Future<Response> getGuardianRequests() =>
      _dio.get(ApiConfig.staffGuardianRequests);

  /// Approve a pending guardian request (pending -> processing).
  Future<Response> approveGuardianRequest(int id) =>
      _dio.post(ApiConfig.staffGuardianRequestApprove(id));

  /// Reject a pending guardian request (pending -> rejected).
  Future<Response> rejectGuardianRequest(int id) =>
      _dio.post(ApiConfig.staffGuardianRequestReject(id));

  /// Assign a teacher to a guardian request. The server copies the
  /// request into a real tuition, creates the assignment (lead becomes
  /// Booked automatically) and marks the request done.
  Future<Response> assignTeacherToRequest({
    required int requestId,
    required int teacherId,
  }) {
    return _dio.post(
        ApiConfig.staffGuardianRequestAssignTeacher(requestId),
        data: {'teacher_id': teacherId});
  }

  /// Real Call-DB leads (mohaqtzn_call.leads) — NOT the Manage tuitions
  /// in getLeads(). Statuses: New / Called / Interested / Follow Up.
  Future<Response> getCallLeads({String? status, String? search}) {
    return _dio.get(ApiConfig.staffCallLeads, queryParameters: {
      if (status != null && status.isNotEmpty) 'status': status,
      if (search != null && search.isNotEmpty) 'search': search,
    });
  }

  /// Masked click-to-call for a Call-DB lead (same PBX bridge as
  /// callLead, guardian number read server-side from the call DB).
  Future<Response> callCallLead(int id) {
    return _dio.post(ApiConfig.staffCallLeadCall(id));
  }

  /// Create a tuition (staff-entered lead). The server always creates
  /// it as New; status can never be set through here.
  Future<Response> createTuition(Map<String, dynamic> data) {
    return _dio.post(ApiConfig.staffTuitions, data: data);
  }

  /// Edit a tuition. Status and tuition code are never writable here.
  Future<Response> updateTuition(int id, Map<String, dynamic> data) {
    return _dio.put(ApiConfig.staffTuitionDetail(id), data: data);
  }

  /// Admin-only cancellation decisions (backend returns 403 otherwise).
  Future<Response> approveCancellation(int assignmentId) => _dio.post(
      ApiConfig.staffAssignmentCancellationApprove(assignmentId));

  Future<Response> rejectCancellation(int assignmentId) => _dio.post(
      ApiConfig.staffAssignmentCancellationReject(assignmentId));

  /// Schedule a demo for a teacher + tuition (same demo_schedules table
  /// as the teacher POST /demo/schedule flow).
  Future<Response> scheduleDemo({
    required int teacherId,
    int? tuitionId,
    int? assignmentId,
    required DateTime scheduledAt,
    String? notes,
  }) {
    return _dio.post(ApiConfig.staffDemos, data: {
      'teacher_id': teacherId,
      if (tuitionId != null) 'tuition_id': tuitionId,
      if (assignmentId != null) 'assignment_id': assignmentId,
      'scheduled_at': scheduledAt.toIso8601String(),
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
  }

  /// Change the staff member's own password. For Manage agents the
  /// server writes the new password back as plaintext (the Manage
  /// website compares it plainly) — never hashed.
  Future<Response> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) {
    return _dio.post(ApiConfig.staffChangePassword, data: {
      'current_password': currentPassword,
      'new_password': newPassword,
      'new_password_confirmation': newPasswordConfirmation,
    });
  }

  /// Per-tuition chat (messaging_backend/): same endpoints as teacher/
  /// guardian. The server derives sender_type=staff from this token.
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
