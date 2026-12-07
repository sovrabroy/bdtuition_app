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

  Future<Response> getAssignments({String? view}) {
    return _dio.get(ApiConfig.staffAssignments, queryParameters: {
      if (view != null && view.isNotEmpty) 'view': view,
    });
  }

  /// Edit an assignment (teacher / date / comment). Staff never set
  /// Booked/Cancelled here — the backend refuses those statuses.
  Future<Response> updateAssignment(int id,
      {int? teacherId, String? date, String? comment}) {
    return _dio.put(ApiConfig.staffAssignmentDetail(id), data: {
      if (teacherId != null) 'teacher_id': teacherId,
      if (date != null && date.isNotEmpty) 'date': date,
      if (comment != null) 'comment': comment,
    });
  }

  Future<Response> deleteAssignment(int id) =>
      _dio.delete(ApiConfig.staffAssignmentDetail(id));

  /// Assignment comments (detail returns them under 'comments').
  Future<Response> addAssignmentComment(int id, String comment) {
    return _dio.post(ApiConfig.staffAssignmentComments(id), data: {
      'comment': comment,
    });
  }

  Future<Response> deleteAssignmentComment(int id, int commentId) =>
      _dio.delete(ApiConfig.staffAssignmentCommentDetail(id, commentId));

  /// My Calls stats: {success, stats:{total, today, today_ok,
  /// today_failed, people, people_today}} (+ ok/failed all-time).
  Future<Response> getMyCallsStats() =>
      _dio.get(ApiConfig.staffMyCallsStats);

  // ==================== TEACHERS ====================

  Future<Response> getTeacherDetail(int id) =>
      _dio.get(ApiConfig.staffTeacherDetail(id));

  Future<Response> createTeacher(Map<String, dynamic> data) {
    return _dio.post(ApiConfig.staffTeachers, data: data);
  }

  Future<Response> updateTeacher(int id, Map<String, dynamic> data) {
    return _dio.put(ApiConfig.staffTeacherDetail(id), data: data);
  }

  Future<Response> deleteTeacher(int id) =>
      _dio.delete(ApiConfig.staffTeacherDetail(id));

  /// Teacher CV link: {success, cv_url} or 404 'No CV on file'.
  Future<Response> getTeacherCv(int id) =>
      _dio.get(ApiConfig.staffTeacherCv(id));

  /// Teacher export as CSV. Plain text (not JSON) — fetched with
  /// ResponseType.plain and shown in a dialog with a copy button; the
  /// app has no file-download flow, and opening the URL in a browser
  /// would lose the Bearer token, so no download is attempted.
  Future<Response> exportTeachers() => _dio.get(
        ApiConfig.staffTeachersExport,
        options: Options(responseType: ResponseType.plain),
      );

  // ==================== REQUESTS ====================

  /// Requests queue: ?kind=tutor|guardian_number&status=…
  /// Returns requests + guardian_number_requests_available.
  Future<Response> getRequests({String? kind, String? status}) {
    return _dio.get(ApiConfig.staffRequests, queryParameters: {
      if (kind != null && kind.isNotEmpty) 'kind': kind,
      if (status != null && status.isNotEmpty) 'status': status,
    });
  }

  Future<Response> approveRequest(String id) =>
      _dio.post(ApiConfig.staffRequestApprove(id));

  Future<Response> rejectRequest(String id) =>
      _dio.post(ApiConfig.staffRequestReject(id));

  /// Delete a pending/rejected request (tutor or guardian-number).
  Future<Response> deleteRequest(String id) =>
      _dio.delete(ApiConfig.staffRequestDelete(id));

  // ==================== STAFF NOTIFICATIONS ====================

  Future<Response> getStaffNotifications({bool unreadOnly = false}) {
    return _dio.get(ApiConfig.staffNotifications, queryParameters: {
      if (unreadOnly) 'unread_only': 1,
    });
  }

  Future<Response> markStaffNotificationRead(int id) =>
      _dio.post(ApiConfig.staffNotificationRead(id));

  Future<Response> getStaffNotificationsUnreadCount() =>
      _dio.get(ApiConfig.staffNotificationsUnreadCount);

  // ==================== TRANSACTIONS ====================

  Future<Response> getTransactions() =>
      _dio.get(ApiConfig.staffTransactions);

  Future<Response> getTransactionReceipts() =>
      _dio.get(ApiConfig.staffTransactionReceipts);

  Future<Response> getTransactionOfficeCosts() =>
      _dio.get(ApiConfig.staffTransactionOfficeCosts);

  Future<Response> getTuitions() => _dio.get(ApiConfig.staffTuitions);

  Future<Response> getTeachers() => _dio.get(ApiConfig.staffTeachers);

  /// My Tuition (call.bdtuition.com "My Tuition"): tuitions transferred
  /// to this staff member only. ?search= (serial/name/class/area),
  /// ?status=, ?folder= (all | 0 = no folder | folder id), ?page=.
  Future<Response> getMyTuitions({
    String? search,
    String? status,
    String? folder,
    int? page,
  }) {
    return _dio.get(ApiConfig.staffMyTuitions, queryParameters: {
      if (search != null && search.isNotEmpty) 'search': search,
      if (status != null && status.isNotEmpty) 'status': status,
      if (folder != null && folder.isNotEmpty) 'folder': folder,
      if (page != null && page > 1) 'page': page,
    });
  }

  Future<Response> getMyTuitionDetail(int id) =>
      _dio.get(ApiConfig.staffMyTuitionDetail(id));

  /// Masked click-to-call for a My Tuition row (Issabel bridge — the
  /// guardian number is never sent to the app). Flips has_called.
  Future<Response> callMyTuition(int id) {
    return _dio.post(ApiConfig.staffMyTuitionCall(id));
  }

  /// My Tuition status. Only the 7 website statuses are offered in the
  /// UI; Booked/Cancelled are refused by the backend (422).
  Future<Response> updateMyTuitionStatus(int id, String status,
      {String? note}) {
    return _dio.post(ApiConfig.staffMyTuitionStatus(id), data: {
      'status': status,
      if (note != null && note.isNotEmpty) 'note': note,
    });
  }

  /// Approve a My Tuition row. Backend returns 422 when no call has
  /// been logged yet — the UI also disables Approve until has_called.
  Future<Response> approveMyTuition(int id) {
    return _dio.post(ApiConfig.staffMyTuitionApprove(id));
  }

  /// Assign a teacher to an approved My Tuition row. Backend returns
  /// 422 when not approved — the UI also disables Assign until approved.
  Future<Response> assignTeacherToMyTuition({
    required int tuitionId,
    required int teacherId,
  }) {
    return _dio.post(
        ApiConfig.staffMyTuitionAssignTeacher(tuitionId),
        data: {'teacher_id': teacherId});
  }

  /// Add a coloured note to a My Tuition row (old notes are kept).
  Future<Response> addMyTuitionNote(int id, String note,
      {String? color}) {
    return _dio.post(ApiConfig.staffMyTuitionNote(id), data: {
      'note': note,
      if (color != null && color.isNotEmpty) 'color': color,
    });
  }

  /// Ask the admin to cancel a tuition (reason required). The row shows
  /// "Cancel Pending" until the admin decides.
  Future<Response> cancelRequestMyTuition(int id, String reason) {
    return _dio.post(ApiConfig.staffMyTuitionCancelRequest(id),
        data: {'reason': reason});
  }

  /// Edit a My Tuition row (class/medium/subject/days/time/duration/
  /// gender/requirement/salary/area only — never status or phone).
  Future<Response> updateMyTuition(int id, Map<String, dynamic> data) {
    return _dio.put(ApiConfig.staffMyTuitionDetail(id), data: data);
  }

  Future<Response> getMyTuitionFolders() =>
      _dio.get(ApiConfig.staffMyTuitionFolders);

  Future<Response> addMyTuitionFolder(String name) {
    return _dio.post(ApiConfig.staffMyTuitionFolders, data: {'name': name});
  }

  Future<Response> deleteMyTuitionFolder(int id) {
    return _dio.delete(ApiConfig.staffMyTuitionFolderDetail(id));
  }

  /// Move a My Tuition row into a folder (0 = Folder chhara / no folder).
  Future<Response> moveMyTuition(int id, int folderId) {
    return _dio.post(ApiConfig.staffMyTuitionMove(id),
        data: {'folder_id': folderId});
  }

  /// Staff's own call history (with a recording URL when one exists).
  /// Optional filters: free-text search, a date (YYYY-MM-DD) and a
  /// status (Initiated / Failed, the website's two values), plus
  /// pagination — 30/page, like the website. Response carries a
  /// `pagination` map {page, per_page, total, total_pages}.
  /// No phone search — guardian numbers are never searchable
  /// or displayed unmasked.
  Future<Response> getCallLogs(
      {String? search, String? date, String? status, int page = 1}) {
    return _dio.get(ApiConfig.staffCallLogs, queryParameters: {
      if (search != null && search.isNotEmpty) 'search': search,
      if (date != null && date.isNotEmpty) 'date': date,
      if (status != null && status.isNotEmpty) 'status': status,
      'page': page,
    });
  }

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

  /// Delete one tuition. The backend refuses it when a live
  /// assignment exists (422) — delete the assignment first.
  Future<Response> deleteTuition(int id) =>
      _dio.delete(ApiConfig.staffTuitionDetail(id));

  /// Delete several tuitions at once (website bulkDelete parity).
  Future<Response> bulkDeleteTuitions(List<int> ids) {
    return _dio.post(ApiConfig.staffTuitionBulkDelete, data: {'ids': ids});
  }

  /// Set the status of several tuitions at once. Only Available /
  /// Pending / Processing are accepted — Booked and Cancelled are
  /// refused by the backend (Booked is auto on assignment, Cancelled
  /// only on admin cancel approval).
  Future<Response> bulkUpdateTuitionStatus(List<int> ids, String status) {
    return _dio.post(ApiConfig.staffTuitionBulkStatus,
        data: {'ids': ids, 'status': status});
  }

  /// Upload tuitions from a CSV file (website upload() parity: same
  /// column order, header row skipped, status always Available).
  /// Multipart — the file is sent as `csv_file_input`.
  Future<Response> uploadTuitionsCsv(String filePath, String fileName) async {
    final form = FormData.fromMap({
      'csv_file_input': await MultipartFile.fromFile(filePath,
          filename: fileName),
    });
    return _dio.post(ApiConfig.staffTuitionUpload, data: form);
  }

  /// Manual SMS to a tuition's guardian. The number is resolved
  /// server-side and never comes to the app; the backend answers 503
  /// until an SMS gateway is configured on the server.
  Future<Response> sendManualSms(int id, String message) {
    return _dio.post(ApiConfig.staffTuitionManualSms(id), data: {
      'message': message,
    });
  }

  /// Admin-only: approve a tuition-level pending cancellation
  /// (tuition becomes Cancelled). Backend returns 403 otherwise.
  Future<Response> approveTuitionCancellation(int id) => _dio.post(
      ApiConfig.staffTuitionCancellationApprove(id));

  /// Admin-only: reset a tuition with a pending cancellation back
  /// to Available. Backend returns 403 otherwise.
  Future<Response> resetTuitionToAvailable(int id) =>
      _dio.post(ApiConfig.staffTuitionCancellationReset(id));

  /// Record a transaction / receipt / office cost. kind: receipt |
  /// office_cost | transaction. The backend picks the real table
  /// that exists and answers 503 when none does.
  Future<Response> createTransaction({
    required String kind,
    required double amount,
    String? title,
    String? status,
    String? date,
    String? note,
  }) {
    return _dio.post(ApiConfig.staffTransactions, data: {
      'kind': kind,
      'amount': amount,
      if (title != null && title.isNotEmpty) 'title': title,
      if (status != null && status.isNotEmpty) 'status': status,
      if (date != null && date.isNotEmpty) 'date': date,
      if (note != null && note.isNotEmpty) 'note': note,
    });
  }

  /// Areas (Manage website Area model). Optional city filter.
  Future<Response> getAreas({String? city}) =>
      _dio.get(ApiConfig.staffAreas, queryParameters: {
        if (city != null && city.isNotEmpty) 'city': city,
      });

  Future<Response> createArea(String area, {String? city}) {
    return _dio.post(ApiConfig.staffAreas, data: {
      'area': area,
      if (city != null && city.isNotEmpty) 'city': city,
    });
  }

  Future<Response> deleteArea(int id) =>
      _dio.delete(ApiConfig.staffAreaDetail(id));

  /// Notify one teacher: writes a row to their teacher_notifications
  /// inbox (same table the teacher panel reads). No SMS — there is
  /// no SMS gateway; the tray push comes from the existing FCM flow.
  Future<Response> notifyTeacher(int id,
      {required String title,
      required String body,
      int? tuitionId,
      String? type}) {
    return _dio.post(ApiConfig.staffNotifyTeacher(id), data: {
      'title': title,
      'body': body,
      if (tuitionId != null) 'tuition_id': tuitionId,
      if (type != null && type.isNotEmpty) 'type': type,
    });
  }

  /// Office settings the staff app may see: WhatsApp numbers.
  Future<Response> getSettings() => _dio.get(ApiConfig.staffSettings);

  /// Save one setting (key: phone_number | whatsapp_number).
  Future<Response> updateSetting(String key, String value) {
    return _dio.put(ApiConfig.staffSettings,
        data: {'key': key, 'value': value});
  }

  /// Edit the logged-in staff member's own profile (name / phone /
  /// extension only — never username, password, status or role).
  Future<Response> updateOwnProfile(Map<String, dynamic> data) {
    return _dio.put(ApiConfig.staffProfile, data: data);
  }

  /// Cancellation requests list (read-only; decisions stay admin-only).
  Future<Response> getAssignmentCancellations() =>
      _dio.get(ApiConfig.staffAssignmentCancellations);

  /// Recordings of the calls about one assignment (teacher_call_logs
  /// for its tuition, each with a signed recording_url when the PBX
  /// has one). Audio plays by opening recording_url, same as call logs.
  Future<Response> getAssignmentRecordings(int id) =>
      _dio.get(ApiConfig.staffAssignmentRecordings(id));

  /// Masked click-to-call to the assignment's teacher / guardian
  /// (Issabel bridge — the number is resolved server-side only and
  /// never sent to the app).
  Future<Response> callAssignmentTeacher(int id) =>
      _dio.post(ApiConfig.staffAssignmentCallTeacher(id));

  Future<Response> callAssignmentGuardian(int id) =>
      _dio.post(ApiConfig.staffAssignmentCallGuardian(id));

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
