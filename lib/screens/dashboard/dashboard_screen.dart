import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../config/api_config.dart';
import '../../providers/teacher_provider.dart';
import '../tuitions/tuition_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  /// Optional callback so tapping a stat card can switch the bottom-nav tab
  /// owned by HomeScreen. Left null when the screen is used standalone.
  final void Function(int tabIndex)? onNavigateTab;

  const DashboardScreen({super.key, this.onNavigateTab});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<TeacherProvider>(context, listen: false).loadDashboard();
    });
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TeacherProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading && provider.dashboardData == null) {
          return const Center(
            child: CircularProgressIndicator(strokeWidth: 2.4),
          );
        }

        final data = provider.dashboardData;
        if (data == null) {
          return _ErrorState(onRetry: () => provider.loadDashboard());
        }

        final apps = (data['recent_applications'] as List?) ?? const [];

        return RefreshIndicator(
          onRefresh: () => provider.loadDashboard(),
          color: AppTheme.forest,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Signature: teacher credential card ──────────────────
                _CredentialCard(data: data, greeting: _greeting),
                const SizedBox(height: 26),

                // ── Quick actions ───────────────────────────────────────
                const _SectionHeader(
                    eyebrow: 'QUICK ACTIONS', title: 'What do you need?'),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _QuickActionTile(
                      icon: Icons.menu_book_rounded,
                      label: 'Tuitions',
                      color: AppTheme.forest,
                      onTap: () => widget.onNavigateTab?.call(1),
                    ),
                    const SizedBox(width: 12),
                    _QuickActionTile(
                      icon: Icons.verified_rounded,
                      label: 'Demo',
                      color: AppTheme.sage,
                      onTap: () => widget.onNavigateTab?.call(2),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _QuickActionTile(
                      icon: Icons.groups_rounded,
                      label: 'Guardians',
                      color: AppTheme.successColor,
                      onTap: () => widget.onNavigateTab?.call(3),
                    ),
                    const SizedBox(width: 12),
                    _QuickActionTile(
                      icon: Icons.account_balance_wallet_rounded,
                      label: 'Payments',
                      color: AppTheme.goldDeep,
                      onTap: () => widget.onNavigateTab?.call(4),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                // ── Recent applications ─────────────────────────────────
                _SectionHeader(
                  eyebrow: 'ACTIVITY',
                  title: 'Recent applications',
                  trailing: apps.isNotEmpty
                      ? Text('${apps.length}',
                          style: const TextStyle(
                              color: AppTheme.slate,
                              fontWeight: FontWeight.w700,
                              fontSize: 15))
                      : null,
                ),
                const SizedBox(height: 14),
                if (apps.isNotEmpty)
                  ...List.generate(apps.length, (i) {
                    final app = apps[i] as Map<String, dynamic>;
                    final tuitionId = app['tuition_id'] ??
                        app['id'] ??
                        app['tuition']?['id'];
                    return Padding(
                      padding: EdgeInsets.only(bottom: i == apps.length - 1 ? 0 : 10),
                      child: _ApplicationRow(
                        app: app,
                        onTap: tuitionId != null
                            ? () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => TuitionDetailScreen(
                                      tuitionId: tuitionId is int
                                          ? tuitionId
                                          : int.tryParse('$tuitionId') ?? 0,
                                    ),
                                  ),
                                )
                            : null,
                      ),
                    );
                  })
                else
                  _EmptyApplications(
                    onBrowse: () => widget.onNavigateTab?.call(1),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Credential card — the signature element. Each teacher's code is presented
// like a prestigious membership credential.
// ─────────────────────────────────────────────────────────────────────────
class _CredentialCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String greeting;
  const _CredentialCard({required this.data, required this.greeting});

  @override
  Widget build(BuildContext context) {
    final photoUrl = ApiConfig.resolveImageUrl(data['personal_photo'] ??
        data['photo'] ??
        data['image'] ??
        data['avatar']);
    final name = (data['teacher_name'] ?? 'Teacher').toString();
    final code = (data['teacher_code'] ?? '').toString();
    final status = (data['status'] ?? '').toString();

    return Container(
      decoration: BoxDecoration(
        gradient: AppTheme.heroGradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.gold.withOpacity(0.45), width: 1),
        boxShadow: [
          BoxShadow(
            color: AppTheme.forest.withOpacity(0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            // Subtle watermark for depth.
            Positioned(
              right: -18,
              top: -22,
              child: Icon(
                Icons.workspace_premium_rounded,
                size: 140,
                color: Colors.white.withOpacity(0.05),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Avatar with a gold ring.
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: AppTheme.gold.withOpacity(0.9), width: 2),
                        ),
                        child: CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.white24,
                          backgroundImage:
                              photoUrl != null ? NetworkImage(photoUrl) : null,
                          child: photoUrl == null
                              ? const Icon(Icons.person_rounded,
                                  size: 32, color: Colors.white)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              greeting,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.72),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Credential + status row.
                  Row(
                    children: [
                      Expanded(child: _codeChip(context, code)),
                      if (status.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        _statusPill(status),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _codeChip(BuildContext context, String code) {
    if (code.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.badge_outlined,
              size: 15, color: Colors.white.withOpacity(0.7)),
          const SizedBox(width: 8),
          Text(
            'ID',
            style: TextStyle(
              color: Colors.white.withOpacity(0.55),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              code,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: code));
              HapticFeedback.selectionClick();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Teacher code copied')),
              );
            },
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(Icons.copy_rounded,
                  size: 15, color: Colors.white.withOpacity(0.65)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusPill(String status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.gold,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified_rounded, size: 15, color: AppTheme.pine),
          const SizedBox(width: 6),
          Text(
            status,
            style: const TextStyle(
              color: AppTheme.pine,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Section header with an eyebrow label.
// ─────────────────────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final Widget? trailing;
  const _SectionHeader(
      {required this.eyebrow, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(eyebrow, style: AppTheme.eyebrow),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: AppTheme.ink)),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Quick action tile.
// ─────────────────────────────────────────────────────────────────────────
class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, color: color, size: 24),
                    ),
                    const Spacer(),
                    const Icon(Icons.arrow_outward_rounded,
                        size: 18, color: AppTheme.muted),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: AppTheme.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Recent application row.
// ─────────────────────────────────────────────────────────────────────────
class _ApplicationRow extends StatelessWidget {
  final Map<String, dynamic> app;
  final VoidCallback? onTap;
  const _ApplicationRow({required this.app, this.onTap});

  String _money(dynamic v) {
    final s = (v ?? '').toString();
    final n = int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), ''));
    if (n == null) return s;
    final str = n.toString();
    final buf = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buf.write(',');
      buf.write(str[i]);
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isPending = app['status'] == 'Pending';
    final statusColor = isPending ? AppTheme.warningColor : AppTheme.successColor;
    final code = (app['tuition_code'] ?? '').toString();
    final area = (app['area'] ?? '').toString();
    final city = (app['city'] ?? '').toString();
    final location = [area, city].where((s) => s.isNotEmpty).join(', ');
    final salary = _money(app['salary']);
    final status = (app['status'] ?? '').toString();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.line),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    isPending
                        ? Icons.hourglass_bottom_rounded
                        : Icons.check_circle_rounded,
                    color: statusColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        code.isEmpty ? 'Tuition' : code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                          color: AppTheme.ink,
                        ),
                      ),
                      if (location.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5, color: AppTheme.slate),
                        ),
                      ],
                      if (salary.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          '৳$salary /mo',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.forest,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (status.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Icon(Icons.chevron_right_rounded,
                        color: AppTheme.muted, size: 20),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Empty state for recent applications.
// ─────────────────────────────────────────────────────────────────────────
class _EmptyApplications extends StatelessWidget {
  final VoidCallback? onBrowse;
  const _EmptyApplications({this.onBrowse});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: AppTheme.sageSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.description_outlined,
                size: 30, color: AppTheme.forest),
          ),
          const SizedBox(height: 16),
          const Text(
            'No applications yet',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink),
          ),
          const SizedBox(height: 6),
          const Text(
            'Browse available tuitions and apply — the ones you apply to will show up here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppTheme.slate, height: 1.45),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onBrowse,
              icon: const Icon(Icons.search_rounded, size: 20),
              label: const Text('Browse tuitions'),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Error state.
// ─────────────────────────────────────────────────────────────────────────
class _ErrorState extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.errorColor.withOpacity(0.10),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.cloud_off_rounded,
                  size: 34, color: AppTheme.errorColor),
            ),
            const SizedBox(height: 18),
            const Text('Couldn\'t load your dashboard',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink)),
            const SizedBox(height: 6),
            const Text(
              'Check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.slate),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
