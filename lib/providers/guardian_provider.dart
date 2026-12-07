import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/tuition_message.dart';
import '../services/chat_source.dart';
import '../services/guardian_api_service.dart';
import '../services/net/api_error.dart';

/// State for the guardian side: auth session + the guardian's assigned
/// teachers, tutor requests, and reviews. Mirrors the teacher AuthProvider
/// so behaviour is predictable, but is fully independent of it.
class GuardianProvider with ChangeNotifier implements ChatSource {
  final GuardianApiService _api = GuardianApiService();

  Map<String, dynamic>? _guardian;
  List<dynamic> _teachers = [];
  List<dynamic> _requests = [];
  List<dynamic> _reviews = [];
  List<dynamic> _demos = [];
  bool _isLoading = false;
  bool _teachersLoading = false;
  bool _requestsLoading = false;
  bool _reviewsLoading = false;
  bool _demosLoading = false;
  String? _error;
  bool _isInitialized = false;

  Map<String, dynamic>? get guardian => _guardian;
  List<dynamic> get teachers => _teachers;
  List<dynamic> get requests => _requests;
  List<dynamic> get reviews => _reviews;
  List<dynamic> get demos => _demos;
  bool get isLoading => _isLoading;
  bool get teachersLoading => _teachersLoading;
  bool get requestsLoading => _requestsLoading;
  bool get reviewsLoading => _reviewsLoading;
  bool get demosLoading => _demosLoading;
  String? get error => _error;
  bool get isLoggedIn => _api.isLoggedIn && _guardian != null;
  bool get isInitialized => _isInitialized;

  GuardianProvider() {
    _api.init();
    // If the guardian's token expires, drop back to the logged-out state.
    GuardianApiService.onUnauthorized = _onUnauthorized;
  }

  void _onUnauthorized() {
    if (_guardian == null) return;
    _guardian = null;
    _teachers = [];
    _requests = [];
    _reviews = [];
    _demos = [];
    notifyListeners();
  }

  Future<void> initialize() async {
    await _api.loadToken();
    final prefs = await SharedPreferences.getInstance();
    final gJson = prefs.getString('guardian_data');
    if (gJson != null && _api.isLoggedIn) {
      _guardian = json.decode(gJson);
    }
    _isInitialized = true;
    notifyListeners();
  }

  Future<bool> login(String loginInput, String password) async {
    _setLoading(true);
    try {
      final res = await _api.login(loginInput, password);
      final data = res.data;
      if (data['success'] == true) {
        await _persistSession(data);
        _setLoading(false);
        return true;
      }
      _error = data['message'] ?? 'Login failed';
      _setLoading(false);
      return false;
    } catch (e) {
      _error = _errorMessage(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> register(Map<String, dynamic> form) async {
    _setLoading(true);
    try {
      final res = await _api.register(form);
      final data = res.data;
      if (data['success'] == true) {
        await _persistSession(data);
        _setLoading(false);
        return true;
      }
      _error = data['message'] ?? 'Registration failed';
      _setLoading(false);
      return false;
    } catch (e) {
      _error = _errorMessage(e);
      _setLoading(false);
      return false;
    }
  }

  Future<void> loadMyTeachers() async {
    _teachersLoading = true;
    notifyListeners();
    try {
      final res = await _api.getMyTeachers();
      final data = res.data;
      if (data['success'] == true) {
        _teachers = (data['teachers'] as List?) ?? [];
        _error = null;
      } else {
        _error = data['message'];
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _teachersLoading = false;
    notifyListeners();
  }

  /// My tutor requests (GET /guardian/requests). Empty list is a real,
  /// honest state — never filled with mock data.
  Future<void> getMyRequests() async {
    _requestsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getMyRequests();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _requests = (data['requests'] as List?) ?? [];
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _requestsLoading = false;
    notifyListeners();
  }

  /// Reviews I have left (GET /guardian/reviews).
  Future<void> getMyReviews() async {
    _reviewsLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getMyReviews();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _reviews = (data['reviews'] as List?) ?? [];
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _reviewsLoading = false;
    notifyListeners();
  }

  /// Refresh my profile from the server (GET /guardian/profile).
  Future<void> loadProfile() async {
    try {
      final res = await _api.getProfile();
      final data = res.data;
      if (data is Map && data['success'] == true && data['guardian'] != null) {
        _guardian = Map<String, dynamic>.from(data['guardian'] as Map);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('guardian_data', json.encode(_guardian));
        notifyListeners();
      }
    } catch (e) {
      _error = _errorMessage(e);
      notifyListeners();
    }
  }

  /// My demo classes / visits (GET /guardian/demos). Scoped server-side
  /// to my own tuitions only. Empty list is a real, honest state.
  Future<void> loadMyDemos() async {
    _demosLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.getMyDemos();
      final data = res.data;
      if (data is Map && data['success'] == true) {
        _demos = (data['demos'] as List?) ?? [];
      } else if (data is Map) {
        _error = data['message']?.toString();
      }
    } catch (e) {
      _error = _errorMessage(e);
    }
    _demosLoading = false;
    notifyListeners();
  }

  /// Update my profile (PUT /guardian/profile). On success the local
  /// session is refreshed from the returned guardian record. Returns the
  /// server payload so the screen can show the message.
  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> form) async {
    try {
      final res = await _api.updateProfile(form);
      final data = Map<String, dynamic>.from(res.data);
      if (data['success'] == true && data['guardian'] != null) {
        _guardian = Map<String, dynamic>.from(data['guardian'] as Map);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('guardian_data', json.encode(_guardian));
        _error = null;
        notifyListeners();
      }
      return data;
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> applyForTutor(Map<String, dynamic> form) async {
    try {
      final res = await _api.applyForTutor(form);
      return Map<String, dynamic>.from(res.data);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<Map<String, dynamic>> submitReview(Map<String, dynamic> form) async {
    try {
      final res = await _api.submitReview(form);
      return Map<String, dynamic>.from(res.data);
    } catch (e) {
      return {'success': false, 'message': _errorMessage(e)};
    }
  }

  Future<void> logout() async {
    try {
      await _api.logout();
    } catch (_) {}
    await _api.clearToken();
    _guardian = null;
    _teachers = [];
    _requests = [];
    _reviews = [];
    _demos = [];
    notifyListeners();
  }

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

  /// Sends one message as the logged-in guardian. The server sets
  /// sender_type=guardian from the token — the app never sends a sender type.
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

  // ---- helpers ----

  Future<void> _persistSession(Map<String, dynamic> data) async {
    await _api.setToken(data['token']);
    _guardian = data['guardian'];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('guardian_data', json.encode(_guardian));
    _error = null;
  }

  void _setLoading(bool v) {
    _isLoading = v;
    notifyListeners();
  }

  /// Uses the shared [ApiErrorHandler] so guardian-side errors read exactly like
  /// the teacher side (offline / timeout / validation) — no raw dumps leak out.
  String _errorMessage(dynamic e) => ApiErrorHandler.friendly(e);
}
