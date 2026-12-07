import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/tuition_message.dart';
import '../services/chat_source.dart';
import '../services/staff_api_service.dart';
import '../services/net/api_error.dart';
import '../utils/phone_mask.dart';

/// State for the staff side: auth session + dashboard stats, leads,
/// assignments, tuitions and teachers. Mirrors the GuardianProvider so
/// behaviour is predictable, but is fully independent of it.
class StaffProvider with ChangeNotifier implements ChatSource {
  final StaffApiService _api = StaffApiService();

  Map<String, dynamic>? _staff;
  Map<String, dynamic> _dashboard = {};
  List<dynamic> _leads = [];
  List<dynamic> _callLeads = [];
  List<dynamic> _assignments = [];
  List<dynamic> _tuitions = [];
  List<dynamic> _teachers = [];
  List<dynamic> _callLogs = [];
  List<dynamic> _demos = [];
  List<dynamic> _checkIns = [];
  List<dynamic> _guardianRequests = [];
  // ---- My Tuition (call panel) ----
  List<dynamic> _myTuitions = [];
  List<dynamic> _myTuitionFolders = [];
  bool _myTuitionsLoading = false;
  bool? _myTuitionLinked; // null until the first list response arrives
  String _myTuitionSearch = '';
  String _myTuitionStatus = '';
  String _myTuitionFolder = 'all';
  int _myTuitionPage = 1;
  int _myTuitionTotalPages = 1;
  int _myTuitionTotal = 0;
  int _myTuitionTotalAll = 0;
  int _myTuitionNoFolder = 0;
  bool _isLoading = false;
  bool _dashboardLoading = false;
  bool _leadsLoading = false;
  bool _callLeadsLoading = false;
  bool _assignmentsLoading = false;
  bool _tuitionsLoading = false;
  bool _teachersLoading = false;
  bool _callLogsLoading = false;
  bool _demosLoading = false;
  bool _checkInsLoading = false;
  bool _guardianRequestsLoading = false;
  String? _error;
  bool _isInitialized = false;

  Map<String, dynamic>? get staff => _staff;
  Map<String, dynamic> get dashboard => _dashboard;
  List<dynamic> get leads => _leads;
  List<dynamic> get callLeads => _callLeads;
  List<dynamic> get assignments => _assignments;
  List<dynamic> get tuitions => _tuitions;
  List<dynamic> get teachers => _teachers;
  List<dynamic> get callLogs => _callLogs;
  List<dynamic> get demos => _demos;
  List<dynamic> get checkIns => _checkIns;
  List<dynamic> get guardianRequests => _guardianRequests;
  List<dynamic> get myTuitions => _myTuitions;
  List<dynamic> get myTuitionFolders => _myTuitionFolders;
  bool get myTuitionsLoading => _myTuitionsLoading;
  bool? get myTuitionLinked => _myTuitionLinked;
  String get myTuitionSearch => _myTuitionSearch;
  String get myTuitionStatus => _myTuitionStatus;
  String get myTuitionFolder => _myTuitionFolder;
  int get myTuitionPage => _myTuitionPage;
  int get myTuitionTotalPages => _myTuitionTotalPages;
  int get myTuitionTotal => _myTuitionTotal;
  int get myTuitionTotalAll => _myTuitionTotalAll;
  int get myTuitionNoFolder => _myTuitionNoFolder;
  bool get isLoading => _isLoading;
  bool get dashboardLoading => _dashboardLoading;
  bool get leadsLoading => _leadsLoading;
  bool get callLeadsLoading => _callLeadsLoading;

  /// True only for a Manage admin login (source == manage_admin).
  /// Cancellation approve/reject is admin-only — the app shows those
  /// buttons only when this is true, and the backend enforces it too.
  bool get isAdmin => _staff?['source']?.toString() == 'manage_admin';

  /// Display name: the admin table has no name column, so the backend
  /// returns the admin's username as `name`; fall back to username
  /// here too instead of the generic 'Staff'.
  String get displayName {
    final s = _staff;
    if (s == null) return 'Staff';
    final name = (s['name'] ?? '').toString().trim();
    if (name.isNotEmpty) return name;
    final username = (s['username'] ?? '').toString().trim();
    if (username.isNotEmpty) return username;
    return 'Staff';
  }
  bool get assignmentsLoading => _assignmentsLoading;
  bool get tuitionsLoading => _tuitionsLoading;
  bool get teachersLoading => _teachersLoading;
  bool get callLogsLoading => _callLogsLoading;
  bool get demosLoading => _demosLoading;
  bool get checkInsLoading => _checkInsLoading;
  bool get guardianRequestsLoading => _guardianRequestsLoading;
  String? get error => _error;
  bool get isLoggedIn => _api.isLoggedIn && _staff != null;
  bool get isInitialized => _isInitialized;

  StaffProvider() {
    _api.init();
    StaffApiService.onUnauthorized = _onUnauthorized;
  }

  void _onUnauthorized() {
    if (_staff == null) return;
    _staff = null;
    _leads = [];
    _callLeads = [];
    _myTuitions = [];
    _myTuitionFolders = [];
    _myTuitionLinked = null;
    notifyListeners();
  }

  Future<void> initialize() async {
    await _api.loadToken();
    final prefs = await SharedPreferences.getInstance();
    final sJson = prefs.getString('staff_data');
    if (sJson != null && _api.isLoggedIn) {
      _staff = json.decode(sJson);
    }
    _isInitialized = true;
    notifyListeners();
  }

  Future<bool> login(String loginInput, String password) async {
    _setLoading(true);
    try {
      final res = await _api.login(loginInput, password);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        await _persistSession(Map<String, dynamic>.from(data));
        _setLoading(false);
        return true;
      }
      _error = data is Map
          ? (data['message']?.toString() ?? 'Login failed')
          : 'Login failed';
      _setLoading(false);
      return false;
    } catch (e) {
      _error = _errorMessage(e);
      _setLoading(false);
      return false;
    }
  }

  // ==================== MY TUITION ====================
  // Admin-transferred tuitions for THIS staff member only. Flow:
  // Call -> Approve -> Assign Teacher. The backend enforces the order
  // with 422s; the UI disables Approve until has_called and Assign
  // until approved, and shows the backend message on failure.

  int _asInt(dynamic v, [int fallback = 0]) {
    if (v is num) return v.toInt();
    return int.tryParse('$v') ?? fallback;
  }

  Future<void> loadMyTuitions({
    String? search,
    String? status,
    String? folder,
    int? page,
  }) async {
    _myTuitionsLoading = true;
    _error = null;
    if (search != null) _myTuitionSearch = search;
    if (status != null) _myTuitionStatus = status;
    if (folder != null) _myTuitionFolder = folder;
    _myTuitionPage = page ?? 1;
    notifyListeners();
    try {
      final res = await _api.getMyTuitions(
        search: _myTuitionSearch.isEmpty ? null : _myTuitionSearch,
        status: _myTuitionStatus.isEmpty ? null : _myTuitionStatus,
        folder: _myTuitionFolder,
        page: _myTuitionPage,
      );
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _myTuitions = maskPhoneFieldsInList(
            (data['my_tuitions'] as List?) ?? (data['data'] as List?) ?? []);
        _myTuitionFolders =
            (data['folders'] as List?) ?? _myTuitionFolders;
        _myTuitionTotal = _asInt(data['total'], _myTuitions.length);
        _myTuitionTotalAll = _asInt(data['total_all'], _myTuitionTotal);
        _myTuitionNoFolder = _asInt(data['no_folder']);
        _myTuitionPage = _asInt(data['page'], _myTuitionPage);
        _myTuitionTotalPages = _asInt(data['total_pages'], 1);
        if (_myTuitionTotalPages < 1) _myTuitionTotalPages = 1;
        final linked = data['linked_call_staff'];
        if (linked is bool) _myTuitionLinked = linked;
        _error = null;
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _myTuitionsLoading = false;
    notifyListeners();
  }

  Future<void> loadMyTuitionFolders() async {
    try {
      final res = await _api.getMyTuitionFolders();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _myTuitionFolders = (data['folders'] as List?) ?? [];
        _myTuitionTotalAll = _asInt(data['total_all'], _myTuitionTotalAll);
        _myTuitionNoFolder = _asInt(data['no_folder'], _myTuitionNoFolder);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>> getMyTuitionDetail(int id) async {
    try {
      final res = await _api.getMyTuitionDetail(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      final t = data['tuition'];
      if (t is Map) {
        data['tuition'] =
            maskPhoneFieldsInMap(Map<String, dynamic>.from(t));
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> callMyTuition(int id) async {
    try {
      final res = await _api.callMyTuition(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadMyTuitions(page: _myTuitionPage);
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> updateMyTuitionStatus(int id, String status,
      {String? note}) async {
    try {
      final res = await _api.updateMyTuitionStatus(id, status, note: note);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadMyTuitions(page: _myTuitionPage);
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> approveMyTuition(int id) async {
    try {
      final res = await _api.approveMyTuition(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadMyTuitions(page: _myTuitionPage);
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> assignTeacherToMyTuition({
    required int tuitionId,
    required int teacherId,
  }) async {
    try {
      final res = await _api.assignTeacherToMyTuition(
          tuitionId: tuitionId, teacherId: teacherId);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) {
        await loadMyTuitions(page: _myTuitionPage);
        await loadAssignments();
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> addMyTuitionNote(int id, String note,
      {String? color}) async {
    try {
      final res = await _api.addMyTuitionNote(id, note, color: color);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadMyTuitions(page: _myTuitionPage);
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> cancelRequestMyTuition(
      int id, String reason) async {
    try {
      final res = await _api.cancelRequestMyTuition(id, reason);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadMyTuitions(page: _myTuitionPage);
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> updateMyTuition(
      int id, Map<String, dynamic> data) async {
    try {
      final clean = Map<String, dynamic>.from(data)
        ..removeWhere((k, v) => v == null);
      final res = await _api.updateMyTuition(id, clean);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) {
        await loadMyTuitions(page: _myTuitionPage);
      }
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> addMyTuitionFolder(String name) async {
    try {
      final res = await _api.addMyTuitionFolder(name);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) {
        await loadMyTuitionFolders();
        await loadMyTuitions(page: _myTuitionPage);
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> deleteMyTuitionFolder(int id) async {
    try {
      final res = await _api.deleteMyTuitionFolder(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) {
        if (_myTuitionFolder == '$id') _myTuitionFolder = 'all';
        await loadMyTuitionFolders();
        await loadMyTuitions(page: _myTuitionPage);
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> moveMyTuition(int id, int folderId) async {
    try {
      final res = await _api.moveMyTuition(id, folderId);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadMyTuitions(page: _myTuitionPage);
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<void> loadDashboard() async {
    _dashboardLoading = true;
    notifyListeners();
    try {
      final res = await _api.getDashboard();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        final d = data['dashboard'];
        _dashboard = d is Map ? Map<String, dynamic>.from(d) : {};
        // Some shapes put the counts at the top level.
        for (final k in ['total_leads', 'new_leads', 'total_assignments',
            'total_tuitions', 'total_teachers']) {
          if (!_dashboard.containsKey(k) && data[k] != null) {
            _dashboard[k] = data[k];
          }
        }
        _error = null;
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _dashboardLoading = false;
    notifyListeners();
  }

  Future<void> loadLeads({String? status, String? search}) async {
    _leadsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getLeads(status: status, search: search);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        // Defensive masking: guardian/teacher numbers are masked at
        // the source, so no staff screen can ever display a real one
        // — even a future screen that reads these lists raw.
        _leads = maskPhoneFieldsInList((data['leads'] as List?) ??
            (data['data'] as List?) ??
            []);
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _leadsLoading = false;
    notifyListeners();
  }

  Future<Map<String, dynamic>> getLeadDetail(int id) async {
    try {
      final res = await _api.getLeadDetail(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      final lead = data['lead'] ?? data['data'];
      if (lead is Map) {
        data['lead'] = maskPhoneFieldsInMap(
            Map<String, dynamic>.from(lead));
        data['data'] = data['lead'];
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Real Call-DB leads (mohaqtzn_call.leads), with status filter and
  /// search. Separate list from loadLeads() (Manage tuitions).
  Future<void> loadCallLeads({String? status, String? search}) async {
    _callLeadsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getCallLeads(status: status, search: search);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _callLeads = maskPhoneFieldsInList((data['call_leads'] as List?) ??
            (data['leads'] as List?) ??
            (data['data'] as List?) ??
            []);
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _callLeadsLoading = false;
    notifyListeners();
  }

  /// Masked click-to-call for a Call-DB lead.
  Future<Map<String, dynamic>> callCallLead(int id) async {
    try {
      final res = await _api.callCallLead(id);
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> updateLeadStatus(int id, String status) async {
    try {
      final res = await _api.updateLeadStatus(id, status);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadLeads();
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> saveCallNote(int id, String note) async {
    try {
      final res = await _api.saveCallNote(id, note);
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Masked click-to-call to the lead's guardian. Returns the API result
  /// (success + log_id when the bridge was started).
  Future<Map<String, dynamic>> callLead(int id) async {
    try {
      final res = await _api.callLead(id);
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Approve the tuition from the lead's View Details. The server sets the
  /// lead status to Available.
  Future<Map<String, dynamic>> approveLead(int id) async {
    try {
      final res = await _api.approveLead(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadLeads();
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Assign a teacher to a tuition. The server creates the assignment and
  /// sets the lead status to Booked automatically.
  Future<Map<String, dynamic>> assignTeacher({
    required int tuitionId,
    required int teacherId,
  }) async {
    try {
      final res = await _api.createAssignment(
          tuitionId: tuitionId, teacherId: teacherId);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) {
        await loadLeads();
        await loadAssignments();
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> getAssignmentDetail(int id) async {
    try {
      final res = await _api.getAssignmentDetail(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      final a = data['assignment'] ?? data['data'];
      if (a is Map) {
        data['assignment'] =
            maskPhoneFieldsInMap(Map<String, dynamic>.from(a));
        data['data'] = data['assignment'];
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<void> loadCallLogs() async {
    _callLogsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getCallLogs();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _callLogs = maskPhoneFieldsInList((data['call_logs'] as List?) ??
            (data['data'] as List?) ??
            []);
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _callLogsLoading = false;
    notifyListeners();
  }

  Future<void> loadDemos() async {
    _demosLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getDemos();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _demos =
            (data['demos'] as List?) ?? (data['data'] as List?) ?? [];
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _demosLoading = false;
    notifyListeners();
  }

  /// Teacher check-ins for a demo/tuition (server-computed genuine flag).
  Future<void> loadCheckIns({int? demoId, int? tuitionId}) async {
    _checkInsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getCheckIns(demoId: demoId, tuitionId: tuitionId);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _checkIns =
            (data['check_ins'] as List?) ?? (data['data'] as List?) ?? [];
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _checkInsLoading = false;
    notifyListeners();
  }

  Future<void> loadGuardianRequests() async {
    _guardianRequestsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getGuardianRequests();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _guardianRequests =
            maskPhoneFieldsInList((data['requests'] as List?) ??
                (data['data'] as List?) ??
                []);
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _guardianRequestsLoading = false;
    notifyListeners();
  }

  /// Approve a pending guardian request (pending -> processing).
  Future<Map<String, dynamic>> approveGuardianRequest(int id) async {
    try {
      final res = await _api.approveGuardianRequest(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadGuardianRequests();
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Reject a pending guardian request (pending -> rejected).
  Future<Map<String, dynamic>> rejectGuardianRequest(int id) async {
    try {
      final res = await _api.rejectGuardianRequest(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadGuardianRequests();
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Assign a teacher to a guardian request (server creates the tuition
  /// and the assignment; request becomes done).
  Future<Map<String, dynamic>> assignTeacherToRequest({
    required int requestId,
    required int teacherId,
  }) async {
    try {
      final res = await _api.assignTeacherToRequest(
          requestId: requestId, teacherId: teacherId);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) {
        await loadGuardianRequests();
        await loadTuitions();
        await loadAssignments();
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Create a tuition from the app (always created as New).
  Future<Map<String, dynamic>> createTuition(
      Map<String, dynamic> data) async {
    try {
      final res = await _api.createTuition(data);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadTuitions();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Edit a tuition from the app.
  Future<Map<String, dynamic>> updateTuition(
      int id, Map<String, dynamic> data) async {
    try {
      // Defensive: never send a masked placeholder (or an empty value)
      // as the guardian number on edit — that would overwrite the real
      // stored number with "01XXX-XXXXXX" or blank it. The form already
      // omits the key; this guards any other caller too.
      final clean = Map<String, dynamic>.from(data);
      final phone = clean['gurdian_number'];
      if (phone == null ||
          phone.toString().trim().isEmpty ||
          isMaskedPhone(phone.toString())) {
        clean.remove('gurdian_number');
      }
      final res = await _api.updateTuition(id, clean);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadTuitions();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Admin-only: approve a pending cancellation.
  Future<Map<String, dynamic>> approveCancellation(int assignmentId) async {
    try {
      final res = await _api.approveCancellation(assignmentId);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadAssignments();
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Admin-only: reject a pending cancellation.
  Future<Map<String, dynamic>> rejectCancellation(int assignmentId) async {
    try {
      final res = await _api.rejectCancellation(assignmentId);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadAssignments();
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Schedule a demo for a teacher + tuition.
  Future<Map<String, dynamic>> scheduleDemo({
    required int teacherId,
    int? tuitionId,
    int? assignmentId,
    required DateTime scheduledAt,
    String? notes,
  }) async {
    try {
      final res = await _api.scheduleDemo(
        teacherId: teacherId,
        tuitionId: tuitionId,
        assignmentId: assignmentId,
        scheduledAt: scheduledAt,
        notes: notes,
      );
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadDemos();
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Change the staff member's own password.
  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    try {
      final res = await _api.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        newPasswordConfirmation: newPasswordConfirmation,
      );
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<void> loadAssignments() async {
    _assignmentsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getAssignments();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _assignments = maskPhoneFieldsInList((data['assignments'] as List?) ??
            (data['data'] as List?) ??
            []);
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _assignmentsLoading = false;
    notifyListeners();
  }

  Future<void> loadTuitions() async {
    _tuitionsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getTuitions();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _tuitions = maskPhoneFieldsInList((data['tuitions'] as List?) ??
            (data['data'] as List?) ??
            []);
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _tuitionsLoading = false;
    notifyListeners();
  }

  Future<void> loadTeachers() async {
    _teachersLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getTeachers();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _teachers = maskPhoneFieldsInList((data['teachers'] as List?) ??
            (data['data'] as List?) ??
            []);
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _teachersLoading = false;
    notifyListeners();
  }

  Future<void> loadProfile() async {
    try {
      final res = await _api.getProfile();
      final data = res.data;
      if (data is Map && data['success'] == true && data['staff'] != null) {
        _staff = Map<String, dynamic>.from(data['staff'] as Map);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('staff_data', json.encode(_staff));
        notifyListeners();
      }
    } catch (e) {
      _error = _errorMessage(e);
      notifyListeners();
    }
  }

  Future<void> logout() async {
    try {
      await _api.logout();
    } catch (_) {}
    await _api.clearToken();
    _staff = null;
    _leads = [];
    _callLeads = [];
    _myTuitions = [];
    _myTuitionFolders = [];
    _myTuitionLinked = null;
    _assignments = [];
    _tuitions = [];
    _teachers = [];
    _callLogs = [];
    _demos = [];
    _checkIns = [];
    _guardianRequests = [];
    _dashboard = {};
    notifyListeners();
  }

  // ---- helpers ----

  // ==================== TUITION CHAT ====================

  /// Messages of the currently open thread only (one thread per tuition).
  List<TuitionMessage> _chatMessages = [];
  int? _chatTuitionId;

  List<TuitionMessage> get chatMessages => _chatMessages;
  int? get chatTuitionId => _chatTuitionId;

  Future<bool> loadTuitionMessages(int tuitionId, {int? afterId}) async {
    try {
      final response =
          await _api.getTuitionMessages(tuitionId, afterId: afterId);
      if (response.data['success'] == true) {
        final raw = response.data['data'];
        final list = raw is List
            ? raw
            : (raw is Map ? (raw['messages'] ?? []) : []);
        final incoming = (list as List)
            .whereType<Map>()
            .map((m) =>
                TuitionMessage.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        if (afterId != null && _chatTuitionId == tuitionId) {
          final known = _chatMessages.map((m) => m.id).toSet();
          _chatMessages = [
            ..._chatMessages,
            ...incoming.where((m) => !known.contains(m.id)),
          ];
        } else {
          _chatTuitionId = tuitionId;
          _chatMessages = incoming;
        }
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }

  void clearChat() {
    _chatMessages = [];
    _chatTuitionId = null;
    notifyListeners();
  }

  /// Sends one message as the logged-in staff member. The server sets
  /// sender_type=staff from the token — the app never sends a sender type.
  Future<bool> sendTuitionMessage(int tuitionId, String body) async {
    try {
      final response = await _api.sendTuitionMessage(tuitionId, body);
      if (response.data['success'] == true) {
        await loadTuitionMessages(tuitionId);
        return true;
      }
      _error = response.data['message']?.toString() ?? 'Failed to send.';
    } catch (e) {
      _error = _errorMessage(e);
    }
    notifyListeners();
    return false;
  }

  Future<void> _persistSession(Map<String, dynamic> data) async {
    if (data['token'] != null) {
      await _api.setToken(data['token'].toString());
    }
    if (data['staff'] != null) {
      _staff = Map<String, dynamic>.from(data['staff'] as Map);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('staff_data', json.encode(_staff));
    }
    _error = null;
  }

  void _setLoading(bool v) {
    _isLoading = v;
    notifyListeners();
  }

  String _errorMessage(dynamic e) => ApiErrorHandler.friendly(e);
}
