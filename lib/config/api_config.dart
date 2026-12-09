class ApiConfig {
  static const String baseUrl = 'https://panel.bdtuition.com/api';
  static const String imageBaseUrl = 'https://manage.bdtuition.com/uploads/teachers-documents/';

  // Auth
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String verify = '/auth/verify';
  static const String resendCode = '/auth/resend-code';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';
  static const String logout = '/auth/logout';

  // Social login (Google / Facebook). Backend verifies the provider token and
  // either logs the teacher in or returns new_user:true + prefill for signup.
  static const String googleLogin = '/auth/google';
  static const String facebookLogin = '/auth/facebook';

  // Dashboard
  static const String dashboard = '/dashboard';

  // Profile
  static const String profile = '/profile';

  // Tuitions
  static const String tuitions = '/tuitions';
  static const String cities = '/tuitions/cities';
  static const String areas = '/tuitions/areas';
  static const String tuitionCount = '/tuitions/count';

  // Guardians
  static const String guardians = '/guardians';

  // Staff (panel.bdtuition.com) — backend in staff_backend/; NOT deployed yet
  // (POST /staff/login currently 404). Until it is deployed the app surfaces
  // the API error honestly and never fakes a staff login.
  static const String staffLogin = '/staff/login';
  static const String staffLogout = '/staff/logout';
  static const String staffProfile = '/staff/profile';
  static const String staffDashboard = '/staff/dashboard';
  static String staffLeadDetail(int id) => '/staff/leads/$id';
  static String staffLeadStatus(int id) => '/staff/leads/$id/status';
  static String staffLeadCallNote(int id) => '/staff/leads/$id/call-note';
  // Masked click-to-call for staff: backend bridges the staff member's own
  // phone to the guardian via Issabel (same PBX bridge as the teacher call).
  // Returns a log_id the staff member can attach a note to.
  static String staffLeadCall(int id) => '/staff/leads/$id/call';
  // Tuition approval from the lead's View Details (web task #5): approving
  // sets the lead status to Available on the server.
  static String staffLeadApprove(int id) => '/staff/leads/$id/approve';
  static const String staffAssignments = '/staff/assignments';
  static String staffAssignmentDetail(int id) => '/staff/assignments/$id';
  static String staffAssignmentComments(int id) =>
      '/staff/assignments/$id/comments';
  static String staffAssignmentCommentDetail(int id, int commentId) =>
      '/staff/assignments/$id/comments/$commentId';
  // Cancellation decisions — admin only (backend returns 403 otherwise).
  static String staffAssignmentCancellationApprove(int id) =>
      '/staff/assignments/$id/cancellation/approve';
  static String staffAssignmentCancellationReject(int id) =>
      '/staff/assignments/$id/cancellation/reject';
  // Cancellation requests list (read-only; decisions stay admin-only).
  static const String staffAssignmentCancellations =
      '/staff/assignments/cancellations';
  // Assignment recordings (teacher_call_logs for the assignment's
  // tuition, with signed recording_url per row when the PBX has one)
  // and masked Issabel calls to the assignment's teacher / guardian.
  static String staffAssignmentRecordings(int id) =>
      '/staff/assignments/$id/recordings';
  static String staffAssignmentCallTeacher(int id) =>
      '/staff/assignments/$id/call-teacher';
  static String staffAssignmentCallGuardian(int id) =>
      '/staff/assignments/$id/call-guardian';
  // Tasks 6 + 10 (sheet rows 7 + 11): WhatsApp from the BDTuition
  // official number — CV to the guardian, message to the tutor, and
  // the guardian's replies as a chat. Numbers stay server-side only.
  static String staffAssignmentSendCv(int id) =>
      '/staff/assignments/$id/send-cv';
  static String staffAssignmentGuardianChat(int id) =>
      '/staff/assignments/$id/guardian-chat';
  static const String staffWhatsappTutor = '/staff/whatsapp-tutor';
  static const String staffTuitions = '/staff/tuitions';
  static String staffTuitionDetail(int id) => '/staff/tuitions/$id';
  // Tuition delete / bulk actions / CSV upload / manual SMS /
  // tuition-level pending-cancellation decisions (admin only).
  static const String staffTuitionBulkDelete = '/staff/tuitions/bulk-delete';
  static const String staffTuitionBulkStatus = '/staff/tuitions/bulk-status';
  static const String staffTuitionUpload = '/staff/tuitions/upload';
  static String staffTuitionManualSms(int id) =>
      '/staff/tuitions/$id/manual-sms';
  static String staffTuitionCancellationApprove(int id) =>
      '/staff/tuitions/$id/cancellation/approve';
  static String staffTuitionCancellationReset(int id) =>
      '/staff/tuitions/$id/cancellation/reset';
  // Areas (Manage website Area model) and Notify Teacher.
  static const String staffAreas = '/staff/areas';
  static String staffAreaDetail(int id) => '/staff/areas/$id';
  static String staffNotifyTeacher(int id) => '/staff/teachers/$id/notify';
  // Settings: office WhatsApp numbers (settings.profile / whatsapp).
  static const String staffSettings = '/staff/settings';
  // Real Call-DB leads (mohaqtzn_call.leads) — separate from the Manage
  // tuitions shown in the Tuitions tab. Statuses: New / Called /
  // Interested / Follow Up. ?status=… and ?search=… supported.
  static const String staffCallLeads = '/staff/call-leads';
  static String staffCallLeadCall(int id) => '/staff/call-leads/$id/call';
  static const String staffTeachers = '/staff/teachers';
  static String staffTeacherDetail(int id) => '/staff/teachers/$id';
  static String staffTeacherCv(int id) => '/staff/teachers/$id/cv';
  static const String staffTeachersExport = '/staff/teachers/export';
  // My Calls stats: totals for the staff member's own calls.
  static const String staffMyCallsStats = '/staff/my-calls/stats';
  // Requests queue (teacher requests only). The id is the
  // composite string the backend returns ('tutor:12').
  static const String staffRequests = '/staff/requests';
  static String staffRequestApprove(String id) => '/staff/requests/$id/approve';
  static String staffRequestReject(String id) => '/staff/requests/$id/reject';
  static String staffRequestDelete(String id) => '/staff/requests/$id';
  // Staff notifications inbox (separate from the teacher /notifications).
  static const String staffNotifications = '/staff/notifications';
  static const String staffNotificationsUnreadCount =
      '/staff/notifications/unread-count';
  static String staffNotificationRead(int id) =>
      '/staff/notifications/$id/read';
  // Transactions: all / receipts / office costs.
  static const String staffTransactions = '/staff/transactions';
  static const String staffTransactionReceipts =
      '/staff/transactions/receipts';
  static const String staffTransactionOfficeCosts =
      '/staff/transactions/office-costs';
  // My Tuition (call.bdtuition.com "My Tuition"): tuitions an admin
  // transferred to this staff member ONLY. Flow: Call first -> Approve
  // -> Assign Teacher. Staff never set Booked/Cancelled by hand.
  static const String staffMyTuitions = '/staff/my-tuitions';
  static String staffMyTuitionDetail(int id) => '/staff/my-tuitions/$id';
  static String staffMyTuitionCall(int id) => '/staff/my-tuitions/$id/call';
  static String staffMyTuitionStatus(int id) =>
      '/staff/my-tuitions/$id/status';
  static String staffMyTuitionApprove(int id) =>
      '/staff/my-tuitions/$id/approve';
  static String staffMyTuitionAssignTeacher(int id) =>
      '/staff/my-tuitions/$id/assign-teacher';
  static String staffMyTuitionNote(int id) => '/staff/my-tuitions/$id/note';
  static String staffMyTuitionCancelRequest(int id) =>
      '/staff/my-tuitions/$id/cancel-request';
  static String staffMyTuitionMove(int id) => '/staff/my-tuitions/$id/move';
  static const String staffMyTuitionFolders = '/staff/my-tuitions/folders';
  static String staffMyTuitionFolderDetail(int id) =>
      '/staff/my-tuitions/folders/$id';
  static const String staffCallLogs = '/staff/call-logs';
  static const String staffDemos = '/staff/demos';
  // Staff schedules a demo: POST /staff/demos (same path as the GET list).
  // Change password (current + new + confirmation; agents stay plaintext).
  static const String staffChangePassword = '/staff/change-password';
  // Staff view of teacher check-ins (server-computed genuine-visit flag).
  // Optional query: ?demo_id=… or ?tuition_id=…
  static const String staffCheckIns = '/staff/check-ins';
  // Masked click-to-call: backend originates the call via Issabel (Asterisk).
  // The guardian number never comes to the app — the teacher only triggers a
  // call and their own phone rings, then gets bridged to the guardian.
  // DEPRECATED Dec 2026: the bridge is refused by the PBX (HTTP 410) - it
  // billed a trunk leg to the teacher's own mobile on EVERY dial. Use
  // teacherWebCallUrl() instead (direct browser web call, webrtc-3001..3999).
  static String guardianCall(int assignmentId) =>
      '/guardians/$assignmentId/call';

  // Task 10 (tutor side): send own CV to the guardian from the
  // official number + read the guardian's WhatsApp replies.
  static String guardianSendCv(int assignmentId) =>
      '/guardians/$assignmentId/send-cv';
  static String guardianChat(int assignmentId) =>
      '/guardians/$assignmentId/chat';

  // Teacher web call (direct browser call, like the dealer web call).
  // Opened in the external browser with the teacher's Sanctum token; the
  // page validates the token once, creates a session, and drops the token
  // from the URL. The guardian's real number is NEVER in the app or page.
  static String teacherWebCallUrl(int assignmentId, String token) =>
      'https://panel.bdtuition.com/teacher_webcall.php?assignment=$assignmentId&token=${Uri.encodeComponent(token)}';

  // Staff web call (direct browser call to the guardian of an ACTIVE
  // ASSIGNMENT, same pattern as the teacher web call). Opened in the
  // external browser with the staff member's Sanctum token; the page
  // validates the token once, creates a session, and drops the token
  // from the URL. The guardian's real number is NEVER in the app or page.
  // The old bridge "Call Guardian" button is unchanged - this is an
  // additional option, not a replacement.
  static String staffWebCallUrl(int assignmentId, String token) =>
      'https://panel.bdtuition.com/staff_webcall.php?assignment=$assignmentId&token=${Uri.encodeComponent(token)}';

  // Save the teacher's note about a specific call. The call endpoint returns a
  // `log_id`; the teacher can attach a short note ("guardian confirmed",
  // "busy", "call back later") to that call log. Each call is a separate entry.
  static String callNote(int logId) => '/call-logs/$logId/note';

  // Reports
  static const String reports = '/reports';

  // Payments
  static const String payments = '/payments';

  // Refunds
  static const String refunds = '/refunds';

  // Verification
  static const String verificationPayment = '/verification/payment';

  // FCM
  static const String fcmToken = '/fcm-token';

  // In-app notifications inbox (messaging_backend/). Server stores one row
  // per push in teacher_notifications; the app lists them here instead of
  // relying on the OS tray, which the user may have cleared.
  static const String notifications = '/notifications';
  static const String notificationsUnreadCount =
      '/notifications/unread-count';
  static String notificationRead(int id) => '/notifications/$id/read';

  // In-app chat — one thread per tuition (messaging_backend/).
  // Same routes serve teacher / guardian / staff: the server derives
  // sender_type from the Sanctum token (teacher | guardian | staff).
  static String tuitionMessages(int tuitionId) =>
      '/tuitions/$tuitionId/messages';

  // Demo verification (OTP anti-fraud). Everything is stored server-side so the
  // admin panel can audit; nothing is device-only.
  static const String demos = '/demo'; // GET list, POST /demo/schedule
  static const String demoSchedule = '/demo/schedule';
  // Per-demo actions take the server demo id: /demo/{id}/verify-otp etc.
  static String demoVerifyOtp(int id) => '/demo/$id/verify-otp';
  static String demoResendOtp(int id) => '/demo/$id/resend-otp';
  // Teacher check-in sync: POST live GPS + device flags for one demo.
  // The server stores it in teacher_check_ins and computes genuine-visit
  // (200 m + clean flags) itself, so staff can audit it.
  static String demoCheckIn(int id) => '/demo/$id/check-in';

  // Rolling teacher location log (sent when the app is used, not in background).
  static const String locationLog = '/location/log';

  // App activity audit (admin "Teacher Activity" page). Foreground sessions and
  // discrete events (install) are reported here so the admin can see how long
  // the teacher used the app and when it was first installed.
  static const String appSession = '/activity/session';
  static const String appEvent = '/activity/event';

  /// Resolve a photo/document path returned by the API into a full URL.
  /// Handles: already-absolute URLs, paths that already include "uploads/",
  /// and bare filenames (which get the teacher-documents base prefixed).
  /// Returns null when there is nothing usable to show.
  static String? resolveImageUrl(dynamic path) {
    if (path == null) return null;
    var p = path.toString().trim();
    if (p.isEmpty || p.toLowerCase() == 'null') return null;

    // Already a full URL.
    if (p.startsWith('http://') || p.startsWith('https://')) return p;

    // Normalise leading slashes.
    while (p.startsWith('/')) {
      p = p.substring(1);
    }

    // Path already rooted at the site's uploads folder.
    if (p.startsWith('uploads/')) {
      return 'https://manage.bdtuition.com/$p';
    }

    // Bare filename or teachers-documents relative path.
    return '$imageBaseUrl$p';
  }
}
