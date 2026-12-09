import 'package:flutter/material.dart';
import '../models/app_notification.dart';
import '../models/tuition_message.dart';
import '../services/api_service.dart';
import '../services/chat_source.dart';
import '../services/net/api_error.dart';

class TeacherProvider with ChangeNotifier implements ChatSource {
  final ApiService _api = ApiService();

  Map<String, dynamic>? _dashboardData;
  Map<String, dynamic>? _profileData;
  List<dynamic> _guardians = [];
  List<dynamic> _reports = [];
  Map<String, dynamic>? _paymentsData;
  Map<String, dynamic>? _refundsData;
  bool _isLoading = false;
  String? _error;

  Map<String, dynamic>? get dashboardData => _dashboardData;
  Map<String, dynamic>? get profileData => _profileData;
  List<dynamic> get guardians => _guardians;
  List<dynamic> get reports => _reports;
  Map<String, dynamic>? get paymentsData => _paymentsData;
  Map<String, dynamic>? get refundsData => _refundsData;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadDashboard() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.getDashboard();
      if (response.data['success'] == true) {
        _dashboardData = response.data['data'];
      }
    } catch (e) {
      _error = ApiErrorHandler.friendly(e);
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadProfile() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.getProfile();
      if (response.data['success'] == true) {
        _profileData = response.data['data'];
      }
    } catch (e) {
      _error = ApiErrorHandler.friendly(e);
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> updateProfile(Map<String, dynamic> data) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.updateProfile(data);
      if (response.data['success'] == true) {
        await loadProfile();
        _isLoading = false;
        notifyListeners();
        return true;
      }
      // Backend responded but success != true — surface its message.
      _error = response.data['message']?.toString() ?? 'Failed to update profile';
    } catch (e) {
      // Any transport / server / validation error → one clean, safe message.
      _error = ApiErrorHandler.friendly(e);
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<void> loadGuardians() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.getGuardians();
      if (response.data['success'] == true) {
        _guardians = List.from(response.data['data']);
      }
    } catch (e) {
      _error = ApiErrorHandler.friendly(e);
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<Map<String, dynamic>?> getGuardianDetails(int assignmentId) async {
    try {
      final response = await _api.getGuardianDetails(assignmentId);
      if (response.data['success'] == true) {
        return response.data['data'];
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> revealGuardian(int assignmentId) async {
    try {
      final response = await _api.revealGuardian(assignmentId);
      return response.data;
    } catch (_) {}
    return null;
  }

  /// Triggers a masked call to the guardian via the backend (Issabel). The
  /// guardian's number never reaches the app. Returns the backend result map
  /// {success, message} — on success the teacher's phone will ring shortly.
  Future<Map<String, dynamic>> callGuardian(int assignmentId) async {
    try {
      final response = await _api.callGuardian(assignmentId);
      final data = response.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return {'success': false, 'message': 'Unexpected response.'};
    } catch (_) {
      return {
        'success': false,
        'message': 'Could not place the call. Please try again.',
      };
    }
  }

  /// Task 10 (tutor side): send MY CV to the guardian of this
  /// assignment from the BDTuition official number. The guardian's
  /// number never reaches the app.
  Future<Map<String, dynamic>> sendCvToGuardian(int assignmentId) async {
    try {
      final response = await _api.sendCvToGuardian(assignmentId);
      final data = response.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return {'success': false, 'message': 'Unexpected response.'};
    } catch (_) {
      return {
        'success': false,
        'message': 'Could not send the CV. Please try again.',
      };
    }
  }

  /// Task 10 (tutor side): the WhatsApp thread with the guardian —
  /// what the guardian replied, like chat details.
  Future<Map<String, dynamic>> guardianChat(int assignmentId) async {
    try {
      final response = await _api.guardianChat(assignmentId);
      final data = response.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return {'success': false, 'message': 'Unexpected response.'};
    } catch (_) {
      return {
        'success': false,
        'message': 'Could not load the chat. Please try again.',
      };
    }
  }

  /// Saves the teacher's post-call note against a call log id. Returns true on
  /// success. Silently returns false on any error — the note is optional, so a
  /// failure here should never block the teacher.
  Future<bool> saveCallNote(int logId, String note) async {
    try {
      final response = await _api.saveCallNote(logId, note);
      return response.data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> loadReports() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.getReports();
      if (response.data['success'] == true) {
        _reports = List.from(response.data['data']);
      }
    } catch (e) {
      _error = ApiErrorHandler.friendly(e);
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> submitReport(int assignmentId, String report) async {
    try {
      final response = await _api.submitReport(assignmentId, report);
      return response.data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> loadPayments() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.getPayments();
      if (response.data['success'] == true) {
        _paymentsData = response.data['data'];
      }
    } catch (e) {
      _error = ApiErrorHandler.friendly(e);
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> processPayment(int assignmentId, Map<String, dynamic> data) async {
    try {
      final response = await _api.processPayment(assignmentId, data);
      return response.data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Starts an automatic bKash gateway payment. Asks the backend to create a
  /// bKash checkout session and returns the hosted `bkash_url` + `payment_id`
  /// so the UI can open it in a WebView. On failure returns a map with
  /// success=false and a message.
  Future<Map<String, dynamic>> createBkashPayment(
      int assignmentId, double amount) async {
    try {
      final response = await _api.createBkashPayment(assignmentId, amount);
      final data = response.data;
      if (data is Map && data['success'] == true) {
        return {
          'success': true,
          'bkash_url': data['bkash_url'],
          'payment_id': data['payment_id'],
        };
      }
      return {
        'success': false,
        'message': (data is Map ? data['message'] : null)?.toString() ??
            'Could not start bKash payment.',
      };
    } catch (e) {
      return {'success': false, 'message': ApiErrorHandler.friendly(e)};
    }
  }

  Future<void> loadRefunds() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.getRefunds();
      if (response.data['success'] == true) {
        _refundsData = response.data['data'];
      }
    } catch (e) {
      _error = ApiErrorHandler.friendly(e);
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Requests a refund for one assignment. Returns the backend's own result
  /// map ({success, message}) — the UI shows that message, never a guess.
  Future<Map<String, dynamic>> processRefund(
      int assignmentId, Map<String, dynamic> data) async {
    try {
      final response = await _api.processRefund(assignmentId, data);
      final body = response.data;
      if (body is Map) return Map<String, dynamic>.from(body);
      return {'success': false, 'message': 'Unexpected response.'};
    } catch (e) {
      return {'success': false, 'message': ApiErrorHandler.friendly(e)};
    }
  }

  // ==================== NOTIFICATIONS INBOX ====================

  List<AppNotification> _notifications = [];
  int _unreadCount = 0;

  List<AppNotification> get notifications => _notifications;
  int get unreadCount => _unreadCount;

  /// Loads the server-side inbox. Accepts both a bare list and
  /// {data: [...]} shapes, like the other loaders in this provider.
  Future<void> loadNotifications() async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await _api.getNotifications();
      if (response.data['success'] == true) {
        final raw = response.data['data'];
        final list = raw is List
            ? raw
            : (raw is Map ? (raw['notifications'] ?? raw['items'] ?? []) : []);
        _notifications = (list as List)
            .whereType<Map>()
            .map((m) => AppNotification.fromJson(
                Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (e) {
      _error = ApiErrorHandler.friendly(e);
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Refreshes only the unread badge count (cheap; safe to call on app open).
  /// Silently leaves the old count on failure — a badge must never crash the
  /// home screen or show an error state.
  Future<void> loadUnreadCount() async {
    try {
      final response = await _api.getNotificationsUnreadCount();
      if (response.data['success'] == true) {
        final data = response.data['data'];
        final count = data is Map
            ? (data['unread_count'] ?? data['count'])
            : data;
        if (count is int) {
          _unreadCount = count;
        } else if (count != null) {
          _unreadCount = int.tryParse('$count') ?? _unreadCount;
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Marks one notification read on the server and updates the local list +
  /// badge. Returns false (silently) when the backend is unreachable — the
  /// deep-link still happens; the row just stays unread until next load.
  Future<bool> markNotificationRead(int notificationId) async {
    try {
      final response = await _api.markNotificationRead(notificationId);
      if (response.data['success'] == true) {
        _notifications = _notifications
            .map((n) => n.id == notificationId
                ? AppNotification(
                    id: n.id,
                    type: n.type,
                    title: n.title,
                    body: n.body,
                    tuitionId: n.tuitionId,
                    demoId: n.demoId,
                    isRead: true,
                    createdAt: n.createdAt,
                  )
                : n)
            .toList();
        if (_unreadCount > 0) _unreadCount--;
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }

  // ==================== TUITION CHAT ====================

  /// Messages of the currently open thread only (one thread per tuition).
  /// The guardian/staff apps keep their own copy via the same endpoints.
  List<TuitionMessage> _chatMessages = [];
  int? _chatTuitionId;

  List<TuitionMessage> get chatMessages => _chatMessages;
  int? get chatTuitionId => _chatTuitionId;

  /// Loads a thread (latest 50 by default on the server). [afterId] fetches
  /// only newer messages — used by the chat screen's polling refresh.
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
          // Polling: append only messages we don't already have.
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

  /// Sends one message as the logged-in teacher. The server sets
  /// sender_type=teacher from the token — the app never sends a sender type.
  /// Returns true only when the server confirms the store.
  Future<bool> sendTuitionMessage(int tuitionId, String body) async {
    try {
      final response = await _api.sendTuitionMessage(tuitionId, body);
      if (response.data['success'] == true) {
        // Refresh the thread so the sent message appears with its server id
        // and timestamp (and any replies that arrived meanwhile).
        await loadTuitionMessages(tuitionId);
        return true;
      }
      _error = response.data['message']?.toString() ?? 'Failed to send.';
    } catch (e) {
      _error = ApiErrorHandler.friendly(e);
    }
    notifyListeners();
    return false;
  }

  // ==================== VERIFICATION PAYMENT ====================

  /// Pays the teacher-verification fee via POST /verification/payment.
  /// Returns the backend's own result map — the UI shows its message.
  /// See ApiService.submitVerificationPayment: the backend contract for
  /// this endpoint is not documented in this repo, so a failure here means
  /// the deployed endpoint needs confirming, not a UI bug.
  Future<Map<String, dynamic>> submitVerificationPayment({
    int? assignmentId,
    double? amount,
    String? paymentMethod,
    String? transactionId,
  }) async {
    try {
      final response = await _api.submitVerificationPayment(
        assignmentId: assignmentId,
        amount: amount,
        paymentMethod: paymentMethod,
        transactionId: transactionId,
      );
      final body = response.data;
      if (body is Map) return Map<String, dynamic>.from(body);
      return {'success': false, 'message': 'Unexpected response.'};
    } catch (e) {
      return {'success': false, 'message': ApiErrorHandler.friendly(e)};
    }
  }
}
