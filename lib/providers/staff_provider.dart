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

  /// App Permissions (app.* abilities) from the staff backend.
  /// null = the backend did not send the field (old backend) — every
  /// permission is treated as granted so nobody is locked out.
  /// An empty set = the backend sent the field but granted nothing.
  Set<String>? _appPermissions;
  Map<String, dynamic> _dashboard = {};
  List<dynamic> _leads = [];
  List<dynamic> _callLeads = [];
  List<dynamic> _assignments = [];
  List<dynamic> _tuitions = [];
  List<dynamic> _teachers = [];
  List<dynamic> _callLogs = [];
  // Pagination of the last call-logs response: {page, per_page,
  // total, total_pages} — 30/page, like the website.
  Map<String, dynamic> _callLogsPagination = {};
  List<dynamic> _demos = [];
  List<dynamic> _checkIns = [];
  List<dynamic> _guardianRequests = [];
  // ---- My Calls ----
  Map<String, dynamic> _myCallsStats = {};
  bool _myCallsStatsLoading = false;
  // ---- Assignments: view tabs + reports ----
  String _assignmentsView = 'all';
  Map<String, dynamic> _assignmentReport = {};
  // ---- Assignment cancellation requests (pending list) ----
  List<dynamic> _assignmentCancellations = [];
  bool _assignmentCancellationsLoading = false;
  // ---- Requests queue (tutor + guardian-number) ----
  List<dynamic> _requests = [];
  bool? _guardianNumberRequestsAvailable;
  bool _requestsLoading = false;
  // ---- Staff notifications ----
  List<dynamic> _staffNotifications = [];
  int _unreadCount = 0;
  bool _notificationsLoading = false;
  // ---- Transactions ----
  List<dynamic> _transactions = [];
  List<dynamic> _transactionSources = [];
  bool _transactionsLoading = false;
  String _transactionsTab = 'all';
  // ---- Areas (M36) + Settings (M38) ----
  List<dynamic> _areas = [];
  bool _areasLoading = false;
  Map<String, dynamic> _settings = {};
  bool _settingsAvailable = false;
  bool _settingsLoading = false;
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
  Map<String, dynamic> get callLogsPagination => _callLogsPagination;
  List<dynamic> get demos => _demos;
  List<dynamic> get checkIns => _checkIns;
  List<dynamic> get guardianRequests => _guardianRequests;
  Map<String, dynamic> get myCallsStats => _myCallsStats;
  bool get myCallsStatsLoading => _myCallsStatsLoading;
  String get assignmentsView => _assignmentsView;
  Map<String, dynamic> get assignmentReport => _assignmentReport;
  List<dynamic> get assignmentCancellations => _assignmentCancellations;
  bool get assignmentCancellationsLoading =>
      _assignmentCancellationsLoading;
  List<dynamic> get requests => _requests;
  bool? get guardianNumberRequestsAvailable =>
      _guardianNumberRequestsAvailable;
  bool get requestsLoading => _requestsLoading;
  List<dynamic> get staffNotifications => _staffNotifications;
  int get unreadCount => _unreadCount;
  bool get notificationsLoading => _notificationsLoading;
  List<dynamic> get transactions => _transactions;
  List<dynamic> get transactionSources => _transactionSources;
  bool get transactionsLoading => _transactionsLoading;
  String get transactionsTab => _transactionsTab;
  List<dynamic> get areas => _areas;
  bool get areasLoading => _areasLoading;
  Map<String, dynamic> get settings => _settings;
  bool get settingsAvailable => _settingsAvailable;
  bool get settingsLoading => _settingsLoading;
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

  /// All app.* abilities the backend can grant (kept in sync with the
  /// Manage panel's App Permissions list).
  static const List<String> allAppPermissions = [
    'app.dashboard',
    'app.my_tuition',
    'app.call_leads',
    'app.call_logs',
    'app.recordings',
    'app.demos',
    'app.call_guardian',
    'app.approve',
    'app.assign_teacher',
    'app.tuitions',
    'app.tuition_create',
    'app.tuition_edit',
    'app.tuition_delete',
    'app.teachers',
    'app.teacher_create',
    'app.teacher_edit',
    'app.teacher_delete',
    'app.teacher_export',
    'app.assignments',
    'app.assignment_create',
    'app.assignment_edit',
    'app.assignment_comment',
    'app.guardian_requests',
    'app.tutor_requests',
    'app.transactions',
    'app.transaction_create',
    'app.cancellation_requests',
    'app.chat',
    'app.notifications',
    'app.areas',
    'app.settings',
    'app.profile_edit',
    'app.change_password',
  ];

  /// Granted app permissions. On an old backend (field absent) this is
  /// the full list — see [_appPermissions] — so `appPermissions`
  /// always answers "what can this staff member do in the app".
  Set<String> get appPermissions => _appPermissions == null
      ? allAppPermissions.toSet()
      : Set<String>.unmodifiable(_appPermissions!);

  /// True when the backend sent an (empty) permission list — i.e. this
  /// staff member has no app access at all.
  bool get hasNoAppAccess =>
      _appPermissions != null && _appPermissions!.isEmpty;

  /// True if [ability] is granted (or the backend never sent a list).
  bool hasPermission(String ability) =>
      _appPermissions == null || _appPermissions!.contains(ability);

  /// True if any of [abilities] is granted. With no argument, true if
  /// the staff member has any app access at all.
  bool hasAnyPermission([Iterable<String>? abilities]) =>
      (abilities ?? allAppPermissions).any(hasPermission);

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
    _appPermissions = null;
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
      _appPermissions = _parseAppPermissions({'staff': _staff});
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

  Future<void> loadCallLogs(
      {String? search, String? date, String? status, int page = 1}) async {
    _callLogsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getCallLogs(
          search: search, date: date, status: status, page: page);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _callLogs = maskPhoneFieldsInList((data['call_logs'] as List?) ??
            (data['data'] as List?) ??
            []);
        final pg = data['pagination'];
        _callLogsPagination =
            pg is Map ? Map<String, dynamic>.from(pg) : {};
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _callLogsLoading = false;
    notifyListeners();
  }

  /// My Calls stats (Total / Today / Today OK / Today Failed /
  /// People / People Today).
  Future<void> loadMyCallsStats() async {
    _myCallsStatsLoading = true;
    notifyListeners();
    try {
      final res = await _api.getMyCallsStats();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        final s = data['stats'];
        _myCallsStats = s is Map ? Map<String, dynamic>.from(s) : {};
        _error = null;
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _myCallsStatsLoading = false;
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

  // ==================== TUITION DELETE / BULK / CSV / SMS /
  // TUITION-LEVEL CANCELLATION (M5, M6, M7, M10, M11) ==============

  /// M5 — Delete one tuition. Backend refuses (422) when a live
  /// assignment exists; the message is surfaced as-is.
  Future<Map<String, dynamic>> deleteTuition(int id) async {
    try {
      final res = await _api.deleteTuition(id);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadTuitions();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// M6 — Delete several tuitions at once.
  Future<Map<String, dynamic>> bulkDeleteTuitions(List<int> ids) async {
    try {
      final res = await _api.bulkDeleteTuitions(ids);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadTuitions();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// M6 — Set several tuitions to Available / Pending / Processing.
  /// Booked / Cancelled are refused by the backend (422).
  Future<Map<String, dynamic>> bulkUpdateTuitionStatus(
      List<int> ids, String status) async {
    try {
      final res = await _api.bulkUpdateTuitionStatus(ids, status);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadTuitions();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// M7 — Upload tuitions from a CSV file. Returns the backend's
  /// {success, imported, skipped, message}.
  Future<Map<String, dynamic>> uploadTuitionsCsv(
      String filePath, String fileName) async {
    try {
      final res = await _api.uploadTuitionsCsv(filePath, fileName);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadTuitions();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// M10 — Manual SMS to a tuition's guardian. The number is
  /// resolved server-side; until an SMS gateway is configured the
  /// backend answers 503 and this returns its message as-is.
  Future<Map<String, dynamic>> sendManualSms(
      int id, String message) async {
    try {
      final res = await _api.sendManualSms(id, message);
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// M11 — Admin-only: approve a tuition-level pending
  /// cancellation (tuition becomes Cancelled).
  Future<Map<String, dynamic>> approveTuitionCancellation(int id) async {
    try {
      final res = await _api.approveTuitionCancellation(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadTuitions();
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// M11 — Admin-only: reset a pending-cancellation tuition back
  /// to Available.
  Future<Map<String, dynamic>> resetTuitionToAvailable(int id) async {
    try {
      final res = await _api.resetTuitionToAvailable(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadTuitions();
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  // ==================== TRANSACTIONS: CREATE (M30) =================

  /// Record a transaction / receipt / office cost, then reload the
  /// list on the tab the new row belongs to.
  Future<Map<String, dynamic>> createTransaction({
    required String kind,
    required double amount,
    String? title,
    String? status,
    String? date,
    String? note,
  }) async {
    try {
      final res = await _api.createTransaction(
        kind: kind,
        amount: amount,
        title: title,
        status: status,
        date: date,
        note: note,
      );
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) {
        await loadTransactions(
            tab: kind == 'receipt'
                ? 'receipts'
                : kind == 'office_cost'
                    ? 'office-costs'
                    : 'all');
      }
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  // ==================== AREAS (M36) ================================

  Future<void> loadAreas({String? city}) async {
    _areasLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getAreas(city: city);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _areas = (data['areas'] as List?) ?? (data['data'] as List?) ?? [];
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _areasLoading = false;
    notifyListeners();
  }

  Future<Map<String, dynamic>> createArea(String area,
      {String? city}) async {
    try {
      final res = await _api.createArea(area, city: city);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadAreas();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> deleteArea(int id) async {
    try {
      final res = await _api.deleteArea(id);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadAreas();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  // ==================== NOTIFY TEACHER (M35) =======================

  /// Notify one teacher (writes their teacher_notifications inbox
  /// row). Returns the backend message as-is.
  Future<Map<String, dynamic>> notifyTeacher(int id,
      {required String title,
      required String body,
      int? tuitionId,
      String? type}) async {
    try {
      final res = await _api.notifyTeacher(id,
          title: title, body: body, tuitionId: tuitionId, type: type);
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  // ==================== SETTINGS (M38) + OWN PROFILE (M37) ========

  Future<void> loadSettings() async {
    _settingsLoading = true;
    notifyListeners();
    try {
      final res = await _api.getSettings();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        final s = data['settings'];
        _settings = s is Map ? Map<String, dynamic>.from(s) : {};
        if (data['settings_available'] is bool) {
          _settingsAvailable = data['settings_available'] as bool;
        } else {
          _settingsAvailable = _settings.isNotEmpty;
        }
      }
    } catch (_) {}
    _settingsLoading = false;
    notifyListeners();
  }

  /// Save one setting (phone_number | whatsapp_number), then reload.
  Future<Map<String, dynamic>> updateSetting(
      String key, String value) async {
    try {
      final res = await _api.updateSetting(key, value);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadSettings();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// M37 — Edit the logged-in staff member's own profile (name /
  /// phone / extension only). Refreshes the session on success.
  Future<Map<String, dynamic>> updateOwnProfile(
      Map<String, dynamic> data) async {
    try {
      final res = await _api.updateOwnProfile(data);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadProfile();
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
      if (data['success'] == true) {
        await loadAssignments();
        await loadAssignmentCancellations();
      }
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
      if (data['success'] == true) {
        await loadAssignments();
        await loadAssignmentCancellations();
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Pending cancellation requests (read-only list). Approve/reject
  /// stay admin-only — the list screen hides those buttons from
  /// non-admins, and the backend returns 403 for them too.
  Future<void> loadAssignmentCancellations() async {
    _assignmentCancellationsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getAssignmentCancellations();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _assignmentCancellations = maskPhoneFieldsInList(
            (data['cancellations'] as List?) ??
                (data['data'] as List?) ??
                []);
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _assignmentCancellationsLoading = false;
    notifyListeners();
  }

  /// Recordings of the calls about one assignment. Returns the raw
  /// response map ({success, recordings:[...]}) — the screen reads
  /// recording_url per row and opens it in an external player.
  Future<Map<String, dynamic>> getAssignmentRecordings(int id) async {
    try {
      final res = await _api.getAssignmentRecordings(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      final rows = data['recordings'];
      if (rows is List) {
        data['recordings'] = maskPhoneFieldsInList(rows);
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Masked Issabel call to the assignment's teacher / guardian. The
  /// number is resolved server-side only — nothing unmasked is
  /// returned, and the app only shows the backend's message.
  Future<Map<String, dynamic>> callAssignmentTeacher(int id) async {
    try {
      final res = await _api.callAssignmentTeacher(id);
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> callAssignmentGuardian(int id) async {
    try {
      final res = await _api.callAssignmentGuardian(id);
      return Map<String, dynamic>.from(res.data as Map);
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

  /// view: null/'all' = list, 'mine' | 'complete' | 'cancelled' =
  /// filtered lists, 'reports' = {success, report:{by_status,
  /// by_month, total}}. The backend sends by_status as a LIST of
  /// {status, total} rows — normalised here to the Map the reports
  /// screen reads, and both 'report' and 'reports' keys are accepted.
  Future<void> loadAssignments({String? view}) async {
    _assignmentsLoading = true;
    _error = null;
    if (view != null) _assignmentsView = view;
    notifyListeners();
    try {
      final res = await _api.getAssignments(
          view: _assignmentsView == 'all' ? null : _assignmentsView);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        final rawReport = data['report'] ?? data['reports'];
        if (rawReport is Map) {
          final report = Map<String, dynamic>.from(rawReport);
          final byStatus = report['by_status'];
          if (byStatus is List) {
            final asMap = <String, dynamic>{};
            for (final row in byStatus) {
              final m = row as Map<String, dynamic>? ?? {};
              final key = (m['status'] ?? '').toString();
              if (key.isNotEmpty) asMap[key] = m['total'] ?? 0;
            }
            report['by_status'] = asMap;
          }
          _assignmentReport = report;
          _assignments = [];
        } else {
          _assignmentReport = {};
          _assignments = maskPhoneFieldsInList(
              (data['assignments'] as List?) ??
                  (data['data'] as List?) ??
                  []);
        }
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _assignmentsLoading = false;
    notifyListeners();
  }

  /// Edit an assignment (teacher / date / comment). Never Booked or
  /// Cancelled — the backend refuses those.
  Future<Map<String, dynamic>> updateAssignment(int id,
      {int? teacherId, String? date, String? comment}) async {
    try {
      final res = await _api.updateAssignment(id,
          teacherId: teacherId, date: date, comment: comment);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadAssignments(view: _assignmentsView);
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Delete an assignment (only non-cancelled / non-completed ones are
  /// offered in the UI; the backend enforces the rule too).
  Future<Map<String, dynamic>> deleteAssignment(int id) async {
    try {
      final res = await _api.deleteAssignment(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) await loadAssignments(view: _assignmentsView);
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> addAssignmentComment(
      int id, String comment) async {
    try {
      final res = await _api.addAssignmentComment(id, comment);
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> deleteAssignmentComment(
      int id, int commentId) async {
    try {
      final res = await _api.deleteAssignmentComment(id, commentId);
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  // ==================== TEACHERS (CRUD + EXPORT + CV) ====================

  Future<Map<String, dynamic>> getTeacherDetail(int id) async {
    try {
      final res = await _api.getTeacherDetail(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      final t = data['teacher'] ?? data['data'];
      if (t is Map) {
        data['teacher'] =
            maskPhoneFieldsInMap(Map<String, dynamic>.from(t));
        data['data'] = data['teacher'];
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> createTeacher(
      Map<String, dynamic> data) async {
    try {
      final res = await _api.createTeacher(data);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadTeachers();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> updateTeacher(
      int id, Map<String, dynamic> data) async {
    try {
      final res = await _api.updateTeacher(id, data);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadTeachers();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Delete a teacher. The backend returns 422 with a message when the
  /// teacher still has active assignments — surfaced as-is.
  Future<Map<String, dynamic>> deleteTeacher(int id) async {
    try {
      final res = await _api.deleteTeacher(id);
      final result = Map<String, dynamic>.from(res.data as Map);
      if (result['success'] == true) await loadTeachers();
      return result;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Returns {'success': true, 'csv': '...'} on success.
  Future<Map<String, dynamic>> exportTeachers() async {
    try {
      final res = await _api.exportTeachers();
      final data = res.data;
      if (data is String) return {'success': true, 'csv': data};
      if (data is Map && data['success'] == true) {
        return {
          'success': true,
          'csv': (data['csv'] ?? data['data'] ?? '').toString()
        };
      }
      return {
        'success': false,
        'message': data is Map
            ? (data['message']?.toString() ?? 'Export failed')
            : 'Export failed'
      };
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Returns {'success': true, 'cv_url': ...} or success:false with the
  /// backend message ('No CV on file' on 404).
  Future<Map<String, dynamic>> getTeacherCv(int id) async {
    try {
      final res = await _api.getTeacherCv(id);
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  // ==================== REQUESTS QUEUE ====================

  Future<void> loadRequests({String? kind, String? status}) async {
    _requestsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getRequests(kind: kind, status: status);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _requests = maskPhoneFieldsInList((data['requests'] as List?) ??
            (data['data'] as List?) ??
            []);
        final avail = data['guardian_number_requests_available'];
        if (avail is bool) _guardianNumberRequestsAvailable = avail;
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _requestsLoading = false;
    notifyListeners();
  }

  Future<Map<String, dynamic>> approveRequest(String id,
      {String? kind, String? status}) async {
    try {
      final res = await _api.approveRequest(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) {
        await loadRequests(kind: kind, status: status);
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> rejectRequest(String id,
      {String? kind, String? status}) async {
    try {
      final res = await _api.rejectRequest(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) {
        await loadRequests(kind: kind, status: status);
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  /// Delete a pending/rejected request. The backend returns 422 for
  /// a processing/approved request — surfaced as-is.
  Future<Map<String, dynamic>> deleteRequest(String id,
      {String? kind, String? status}) async {
    try {
      final res = await _api.deleteRequest(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) {
        await loadRequests(kind: kind, status: status);
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  // ==================== STAFF NOTIFICATIONS ====================

  Future<void> loadStaffNotifications({bool unreadOnly = false}) async {
    _notificationsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getStaffNotifications(unreadOnly: unreadOnly);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        final list = (data['notifications'] as List?) ??
            (data['data'] as List?) ??
            [];
        // Unread first, then newest first.
        final sorted = List<dynamic>.from(list);
        sorted.sort((a, b) {
          final am = a as Map<String, dynamic>? ?? {};
          final bm = b as Map<String, dynamic>? ?? {};
          final aRead = am['is_read'] == true || am['is_read'] == 1;
          final bRead = bm['is_read'] == true || bm['is_read'] == 1;
          if (aRead != bRead) return aRead ? 1 : -1;
          return '${bm['created_at'] ?? ''}'
              .compareTo('${am['created_at'] ?? ''}');
        });
        _staffNotifications = sorted;
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _notificationsLoading = false;
    notifyListeners();
  }

  Future<void> loadUnreadCount() async {
    try {
      final res = await _api.getStaffNotificationsUnreadCount();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _unreadCount = _asInt(data['unread_count']);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>> markStaffNotificationRead(int id) async {
    try {
      final res = await _api.markStaffNotificationRead(id);
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) {
        for (final n in _staffNotifications) {
          if (n is Map && _asInt(n['id']) == id) {
            n['is_read'] = true;
          }
        }
        await loadUnreadCount();
        notifyListeners();
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  // ==================== TRANSACTIONS ====================

  /// tab: 'all' | 'receipts' | 'office-costs'.
  Future<void> loadTransactions({String tab = 'all'}) async {
    _transactionsLoading = true;
    _error = null;
    _transactionsTab = tab;
    notifyListeners();
    try {
      final res = tab == 'receipts'
          ? await _api.getTransactionReceipts()
          : tab == 'office-costs'
              ? await _api.getTransactionOfficeCosts()
              : await _api.getTransactions();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        // Tab endpoints use their own key: 'transactions' (all),
        // 'receipts', 'office_costs' — not 'transactions' everywhere.
        _transactions = (data['transactions'] as List?) ??
            (data['receipts'] as List?) ??
            (data['office_costs'] as List?) ??
            (data['data'] as List?) ??
            [];
        final sources = data['sources_available'];
        if (sources is List) _transactionSources = sources;
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _transactionsLoading = false;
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
        await _applyAppPermissions(Map<String, dynamic>.from(data));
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
    _appPermissions = null;
    _leads = [];
    _callLeads = [];
    _myTuitions = [];
    _myTuitionFolders = [];
    _myTuitionLinked = null;
    _assignments = [];
    _tuitions = [];
    _teachers = [];
    _callLogs = [];
    _callLogsPagination = {};
    _demos = [];
    _checkIns = [];
    _guardianRequests = [];
    _myCallsStats = {};
    _assignmentReport = {};
    _assignmentCancellations = [];
    _assignmentsView = 'all';
    _requests = [];
    _guardianNumberRequestsAvailable = null;
    _staffNotifications = [];
    _unreadCount = 0;
    _transactions = [];
    _transactionSources = [];
    _transactionsTab = 'all';
    _areas = [];
    _settings = {};
    _settingsAvailable = false;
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

  /// Parse `app_permissions` from a login/profile response: top level
  /// next to `staff`, or inside the `staff` map itself. Returns null
  /// when the field is absent (old backend -> all granted).
  Set<String>? _parseAppPermissions(Map<String, dynamic> data) {
    final raw = data['app_permissions'] ??
        (data['staff'] is Map
            ? (data['staff'] as Map)['app_permissions']
            : null);
    if (raw is List) {
      return raw
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toSet();
    }
    return null;
  }

  /// Store the parsed permissions (and persist them with the session
  /// so a cold start restores them).
  Future<void> _applyAppPermissions(Map<String, dynamic> data) async {
    _appPermissions = _parseAppPermissions(data);
    if (_staff != null) {
      if (_appPermissions == null) {
        _staff!.remove('app_permissions');
      } else {
        _staff!['app_permissions'] = _appPermissions!.toList()..sort();
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('staff_data', json.encode(_staff));
    }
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
    await _applyAppPermissions(data);
    _error = null;
  }

  void _setLoading(bool v) {
    _isLoading = v;
    notifyListeners();
  }

  String _errorMessage(dynamic e) => ApiErrorHandler.friendly(e);
}
