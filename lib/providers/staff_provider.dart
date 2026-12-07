import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/staff_api_service.dart';
import '../services/net/api_error.dart';

/// State for the staff side: auth session + dashboard stats, leads,
/// assignments, tuitions and teachers. Mirrors the GuardianProvider so
/// behaviour is predictable, but is fully independent of it.
class StaffProvider with ChangeNotifier {
  final StaffApiService _api = StaffApiService();

  Map<String, dynamic>? _staff;
  Map<String, dynamic> _dashboard = {};
  List<dynamic> _leads = [];
  List<dynamic> _assignments = [];
  List<dynamic> _tuitions = [];
  List<dynamic> _teachers = [];
  List<dynamic> _callLogs = [];
  List<dynamic> _demos = [];
  List<dynamic> _checkIns = [];
  List<dynamic> _guardianRequests = [];
  bool _isLoading = false;
  bool _dashboardLoading = false;
  bool _leadsLoading = false;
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
  List<dynamic> get assignments => _assignments;
  List<dynamic> get tuitions => _tuitions;
  List<dynamic> get teachers => _teachers;
  List<dynamic> get callLogs => _callLogs;
  List<dynamic> get demos => _demos;
  List<dynamic> get checkIns => _checkIns;
  List<dynamic> get guardianRequests => _guardianRequests;
  bool get isLoading => _isLoading;
  bool get dashboardLoading => _dashboardLoading;
  bool get leadsLoading => _leadsLoading;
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
    _assignments = [];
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
        _leads = (data['leads'] as List?) ??
            (data['data'] as List?) ??
            [];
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
      return Map<String, dynamic>.from(res.data as Map);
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
        _callLogs = (data['call_logs'] as List?) ??
            (data['data'] as List?) ??
            [];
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
        _guardianRequests = (data['requests'] as List?) ??
            (data['data'] as List?) ??
            [];
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _guardianRequestsLoading = false;
    notifyListeners();
  }

  Future<void> loadAssignments() async {
    _assignmentsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getAssignments();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _assignments = (data['assignments'] as List?) ??
            (data['data'] as List?) ??
            [];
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
        _tuitions = (data['tuitions'] as List?) ??
            (data['data'] as List?) ??
            [];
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
        _teachers = (data['teachers'] as List?) ??
            (data['data'] as List?) ??
            [];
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
