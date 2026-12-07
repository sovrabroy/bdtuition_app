import 'package:flutter/material.dart';
import '../models/demo_class.dart';
import '../models/check_in.dart';
import '../services/demo_storage.dart';
import '../services/api_service.dart';
import '../services/security_service.dart';
import '../services/net/api_error.dart';

/// Holds demo classes + check-ins and persists them via [DemoStorage].
class DemoProvider with ChangeNotifier {
  final DemoStorage _storage = DemoStorage();
  final ApiService _api = ApiService();

  List<DemoClass> _demos = [];
  bool _isLoading = false;

  List<DemoClass> get demos => _demos;
  bool get isLoading => _isLoading;

  /// Demos that are still upcoming or in progress (not completed/cancelled).
  List<DemoClass> get activeDemos => _demos
      .where((d) => d.status == 'pending' || d.status == 'checked_in')
      .toList();

  List<DemoClass> get completedDemos =>
      _demos.where((d) => d.status == 'completed').toList();

  int get totalCheckIns =>
      _demos.fold(0, (sum, d) => sum + d.checkIns.length);

  int get suspiciousCheckIns => _demos.fold(
      0,
      (sum, d) =>
          sum + d.checkIns.where((c) => c.isSuspicious).length);

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    _demos = await _storage.loadDemos();
    _isLoading = false;
    notifyListeners();
    // Best-effort: push any check-ins that were saved while offline.
    await syncPendingCheckIns();
  }

  /// Reloads the local store without triggering another sync pass (used
  /// inside the sync loop itself so it cannot recurse).
  Future<void> _reloadLocal() async {
    _demos = await _storage.loadDemos();
    notifyListeners();
  }

  Future<void> addDemo(DemoClass demo) async {
    await _storage.addDemo(demo);
    await load();
  }

  // ==================== SERVER-BACKED DEMO VERIFICATION ====================
  // Everything below talks to the backend so the admin panel can audit for
  // fraud. Local storage is still used to render the dashboard nicely, but the
  // server is the source of truth for OTP + location proof.

  String? _lastError;
  String? get lastError => _lastError;

  /// Schedules [demo] on the backend and stores the returned server demo id on
  /// the local record (so we can later run OTP verify). Returns true on success.
  Future<bool> scheduleOnServer(DemoClass demo) async {
    _lastError = null;
    try {
      final res = await _api.scheduleDemo(
        tuitionId: demo.tuitionId,
        scheduledAt: demo.scheduledAt,
        guardianLat: demo.guardianLat,
        guardianLng: demo.guardianLng,
        teacherLat: demo.teacherLat,
        teacherLng: demo.teacherLng,
      );
      final data = res.data;
      if (data is Map && data['success'] == true) {
        final sid = (data['demo_id'] as num?)?.toInt();
        if (sid != null) {
          // Only mutate the in-memory object here. The caller (_save) persists
          // the record exactly once via addDemo(); writing it here too would
          // create a duplicate (updateDemo adds it when the id isn't found yet).
          demo.serverId = sid;
          // Backend now sends the OTP to the guardian's phone immediately on
          // schedule (not 2h before via cron), so reflect that state here.
          demo.otpStatus = 'otp_sent';
        }
        return true;
      }
      _lastError = (data is Map ? data['message'] : null)?.toString() ??
          'Could not schedule the demo.';
      return false;
    } catch (e) {
      _lastError = ApiErrorHandler.friendly(e);
      return false;
    }
  }

  /// Verifies the OTP the guardian gave the teacher, sending the teacher's live
  /// GPS + device-integrity flags. On success marks the local demo verified.
  /// Returns a result map: {success, message, distance_m}.
  Future<Map<String, dynamic>> verifyOtp(DemoClass demo, String otp) async {
    _lastError = null;
    if (demo.serverId == null) {
      return {'success': false, 'message': 'This demo is not on the server yet.'};
    }
    try {
      // Live GPS (throws a readable message if GPS is off / denied).
      final pos = await SecurityService.getCurrentPosition();
      final report =
          await SecurityService.checkDevice(positionIsMocked: pos.isMocked);

      final res = await _api.verifyDemoOtp(
        demoId: demo.serverId!,
        otp: otp.trim(),
        lat: pos.latitude,
        lng: pos.longitude,
        isMock: report.isMockLocation,
        isRooted: report.isRooted,
      );
      final data = Map<String, dynamic>.from(res.data as Map);
      if (data['success'] == true) {
        demo.otpStatus = 'verified';
        demo.status = 'checked_in';
        await _storage.updateDemo(demo);
        await load();
      }
      return data;
    } catch (e) {
      // GPS/permission failures are thrown as a ready-to-show String; keep them
      // verbatim. Everything else goes through the shared friendly handler.
      final msg = e is String ? e : ApiErrorHandler.friendly(e);
      return {'success': false, 'message': msg};
    }
  }

  /// Asks the backend to send a fresh OTP to the guardian's phone.
  Future<bool> resendOtp(DemoClass demo) async {
    if (demo.serverId == null) return false;
    try {
      final res = await _api.resendDemoOtp(demo.serverId!);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        demo.otpStatus = 'otp_sent';
        await _storage.updateDemo(demo);
        notifyListeners();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> updateDemo(DemoClass demo) async {
    await _storage.updateDemo(demo);
    await load();
  }

  /// Saves the teacher's edited [notes] both on the server (so admin sees them)
  /// and locally. Returns true on success. If the demo isn't on the server yet
  /// it still saves locally so nothing is lost.
  Future<bool> saveNotes(DemoClass demo, String notes) async {
    demo.notes = notes;
    await _storage.updateDemo(demo);
    if (demo.serverId == null) {
      await load();
      return true;
    }
    try {
      final res = await _api.updateDemoNotes(demo.serverId!, notes);
      final ok = res.data is Map && res.data['success'] == true;
      await load();
      if (!ok) _lastError = 'Notes saved on device but not synced to server.';
      return ok;
    } catch (_) {
      await load();
      _lastError = 'Notes saved on device but not synced (no connection).';
      return false;
    }
  }

  Future<void> deleteDemo(String id) async {
    await _storage.deleteDemo(id);
    await load();
  }

  /// Records a check-in locally AND syncs it to the server (best-effort).
  /// The local copy is always kept as the offline fallback; when the server
  /// accepts the POST the local record is marked synced with the server id.
  /// Returns true when the server stored it, false when it is local-only
  /// (offline, or the demo has no server id yet) — the caller shows that
  /// honestly instead of claiming a sync that did not happen.
  Future<bool> addCheckIn(String demoId, CheckIn checkIn) async {
    await _storage.addCheckIn(demoId, checkIn);
    await _reloadLocal();
    final demo = _demos.where((d) => d.id == demoId).firstOrNull;
    if (demo == null || demo.serverId == null) return false;
    return await _syncOneCheckIn(demo, checkIn);
  }

  /// POSTs one already-saved check-in. On success marks it synced locally.
  Future<bool> _syncOneCheckIn(DemoClass demo, CheckIn checkIn) async {
    try {
      final res = await _api.postDemoCheckIn(
        demoId: demo.serverId!,
        lat: checkIn.latitude,
        lng: checkIn.longitude,
        accuracy: checkIn.accuracy,
        distanceM: checkIn.distanceFromGuardian,
        isMock: checkIn.isMockLocation,
        isRooted: checkIn.isRooted,
        isDeveloperMode: checkIn.isDeveloperMode,
        isRealDevice: checkIn.isRealDevice,
        selfiePath: checkIn.selfiePath,
      );
      final data = res.data;
      if (data is Map && data['success'] == true) {
        final sid = (data['check_in_id'] as num?)?.toInt();
        await _storage.updateCheckIn(
            demo.id, checkIn.copyWith(synced: true, serverId: sid));
        await _reloadLocal();
        return true;
      }
      _lastError =
          (data is Map ? data['message'] : null)?.toString() ??
              'Check-in saved on device but not synced to server.';
      return false;
    } catch (_) {
      _lastError = 'Check-in saved on device but not synced (no connection).';
      return false;
    }
  }

  /// Retries every unsynced check-in of every server-backed demo. Called
  /// from [load] so opening the demo dashboard flushes the offline queue.
  /// Silently skips failures — the local copies stay until a later retry.
  Future<void> syncPendingCheckIns() async {
    for (final demo in List<DemoClass>.from(_demos)) {
      if (demo.serverId == null) continue;
      for (final c in demo.checkIns.where((c) => !c.synced)) {
        await _syncOneCheckIn(demo, c);
      }
    }
  }

  Future<void> completeDemo(String demoId) async {
    final idx = _demos.indexWhere((d) => d.id == demoId);
    if (idx < 0) return;
    _demos[idx].status = 'completed';
    await _storage.updateDemo(_demos[idx]);
    await load();
  }
}
