import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';

/// My Tuition — the Call panel's per-staff list
/// (call.bdtuition.com/staff "My Tuition", reproduced in the app).
///
/// Admin assigns tuitions to a staff member -> they appear here for
/// THAT staff member only. The flow is enforced in this order:
///
///   1. **Call Now** (Issabel bridge, guardian number masked) — flips
///      `has_called`.
///   2. **Approve** — DISABLED with the hint "Call first" until
///      `has_called` is true.
///   3. **Assign Teacher** — DISABLED with the hint "Approve first"
///      until `approved` is true.
///
/// The backend enforces the same order with 422s; a backend failure
/// message is shown as-is. Staff never set Booked/Cancelled by hand —
/// neither status is offered anywhere here.
///
/// DESIGN — "Midnight Teal & Coral" (Sourav's spec, Dec 2026):
/// a clean, premium, uncluttered screen. The palette lives in [_T]
/// below and is used ONLY by this screen, so the rest of the app keeps
/// its own theme. Teal #0F4C5C is the primary (header, active tab,
/// primary actions); Coral #F26457 is the accent (status highlight,
/// Call button, focus). Background #F3F6F7, cards pure white with a
/// hairline #E2E8EC border and a soft shadow.
class _T {
  static const Color teal = Color(0xFF0F4C5C);
  static const Color tealDark = Color(0xFF09323D);
  static const Color tealSoft = Color(0xFFE4EEF0); // teal tint fill
  static const Color coral = Color(0xFFF26457);
  static const Color coralDeep = Color(0xFFD94E41);
  static const Color coralSoft = Color(0xFFFDF0EE); // coral tint fill
  static const Color bg = Color(0xFFF3F6F7);
  static const Color card = Color(0xFFFFFFFF);
  static const Color line = Color(0xFFE2E8EC);
  static const Color ink = Color(0xFF122026);
  static const Color muted = Color(0xFF5C6F78);

  static List<BoxShadow> get shadow => [
        BoxShadow(
          color: teal.withValues(alpha: 0.06),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ];

  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [teal, tealDark],
  );
}

/// 1,522 — thousands separator for counts.
String _fmt(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// One white premium card in the My Tuition palette.
class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _T.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _T.line),
        boxShadow: _T.shadow,
      ),
      child: child,
    );
  }
}

/// Full-width primary button in the My Tuition palette (teal, or coral
/// when [coral] is true), with a loading spinner state.
class _PrimaryButton extends StatelessWidget {
  final String label;
  final bool loading;
  final bool coral;
  final VoidCallback? onPressed;
  final IconData? icon;

  const _PrimaryButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.coral = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: coral ? _T.coral : _T.teal,
          foregroundColor: Colors.white,
          disabledBackgroundColor:
              (coral ? _T.coral : _T.teal).withValues(alpha: 0.4),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          textStyle:
              const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        child: loading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 19),
                    const SizedBox(width: 8),
                  ],
                  Text(label),
                ],
              ),
      ),
    );
  }
}

class StaffMyTuitionScreen extends StatefulWidget {
  const StaffMyTuitionScreen({super.key});

  @override
  State<StaffMyTuitionScreen> createState() => _StaffMyTuitionScreenState();
}

class _StaffMyTuitionScreenState extends State<StaffMyTuitionScreen> {
  final _searchCtrl = TextEditingController();
  final _folderCtrl = TextEditingController();
  String _status = '';
  String _folder = 'all';
  bool _addingFolder = false;

  static const _statuses = [
    '',
    'New',
    'Called',
    'Interested',
    'Follow Up',
    'Not Interested',
    'Converted',
    'Transferred',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false)
          .loadMyTuitions(folder: 'all');
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _folderCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload({int page = 1}) async {
    await Provider.of<StaffProvider>(context, listen: false).loadMyTuitions(
      search: _searchCtrl.text.trim(),
      status: _status,
      folder: _folder,
      page: page,
    );
  }

  Future<void> _addFolder() async {
    final name = _folderCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _addingFolder = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.addMyTuitionFolder(name);
    if (!mounted) return;
    setState(() => _addingFolder = false);
    final ok = res['success'] == true;
    if (ok) _folderCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (ok ? 'Folder created' : 'Could not create folder')),
        backgroundColor: ok ? _T.teal : _T.coralDeep,
      ),
    );
  }

  Future<void> _deleteFolder(int id, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete folder?'),
        content: Text(
            'Delete "$name"? Tuitions inside it will go back to "Folder chhara".'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _T.coral, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.deleteMyTuitionFolder(id);
    if (!mounted) return;
    if (_folder == '$id') setState(() => _folder = 'all');
    final success = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (success ? 'Folder deleted' : 'Could not delete folder')),
        backgroundColor: success ? _T.teal : _T.coralDeep,
      ),
    );
  }

  /// Filter sheet: Status + Folder options in one calm sheet.
  void _openFilterSheet() {
    var tempStatus = _status;
    var tempFolder = _folder;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final staff = Provider.of<StaffProvider>(context, listen: false);
          Widget chip(String label, bool selected, VoidCallback onTap) {
            return Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 8),
              child: ChoiceChip(
                label: Text(label),
                selected: selected,
                selectedColor: _T.teal,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : _T.ink,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                backgroundColor: Colors.white,
                side: BorderSide(
                    color: selected ? _T.teal : _T.line, width: 1),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                onSelected: (_) => onTap(),
              ),
            );
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Center(
                  child: SizedBox(
                    width: 40,
                    height: 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _T.line,
                        borderRadius: BorderRadius.all(Radius.circular(2)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Filter',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _T.ink)),
                const SizedBox(height: 16),
                const Text('STATUS',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: _T.muted)),
                const SizedBox(height: 10),
                Wrap(
                  children: [
                    chip('All Status', tempStatus.isEmpty,
                        () => setSheet(() => tempStatus = '')),
                    ..._statuses.where((s) => s.isNotEmpty).map(
                          (s) => chip(s, tempStatus == s,
                              () => setSheet(() => tempStatus = s)),
                        ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('FOLDER',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: _T.muted)),
                const SizedBox(height: 10),
                Wrap(
                  children: [
                    chip('All', tempFolder == 'all',
                        () => setSheet(() => tempFolder = 'all')),
                    chip('Folder chhara', tempFolder == '0',
                        () => setSheet(() => tempFolder = '0')),
                    ...staff.myTuitionFolders.map((f) {
                      final m = f as Map<String, dynamic>? ?? {};
                      final name = (m['name'] ?? 'Folder').toString();
                      return chip(name, tempFolder == '${m['id']}',
                          () => setSheet(() => tempFolder = '${m['id']}'));
                    }),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _status = '';
                            _folder = 'all';
                          });
                          Navigator.pop(ctx);
                          _reload();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _T.teal,
                          side: const BorderSide(color: _T.line),
                          minimumSize: const Size(0, 50),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13)),
                        ),
                        child: const Text('Clear'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _PrimaryButton(
                        label: 'Apply',
                        onPressed: () {
                          setState(() {
                            _status = tempStatus;
                            _folder = tempFolder;
                          });
                          Navigator.pop(ctx);
                          _reload();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// New-folder modal — the create field lives here, not on the screen.
  void _openFolderDialog() {
    _folderCtrl.clear();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Folder'),
        content: TextField(
          controller: _folderCtrl,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            hintText: 'Folder name',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) {
            Navigator.pop(ctx);
            _addFolder();
          },
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: _T.teal, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              _addFolder();
            },
            child: _addingFolder
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Colors.white)))
                : const Text('Create'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (context, staff, _) {
        return Container(
          color: _T.bg,
          child: Column(
            children: [
              // ── Dark teal header: title, count badge, refresh ──
              Container(
                width: double.infinity,
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 14,
                  left: 20,
                  right: 16,
                  bottom: 18,
                ),
                decoration: const BoxDecoration(
                  gradient: _T.headerGradient,
                  borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(22)),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('My Tuition',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3)),
                          SizedBox(height: 3),
                          Text('Tuitions assigned to you',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 13)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _T.coral,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_fmt(staff.myTuitionTotalAll)} Leads',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: () => _reload(page: staff.myTuitionPage),
                      icon: const Icon(Icons.refresh_rounded,
                          color: Colors.white),
                      tooltip: 'Refresh',
                    ),
                  ],
                ),
              ),
              // ── Compact one-line search + Filter + Folder ──
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: TextField(
                          controller: _searchCtrl,
                          decoration: InputDecoration(
                            hintText:
                                'Search by serial, name, class or location...',
                            hintStyle: const TextStyle(
                                color: _T.muted, fontSize: 13.5),
                            prefixIcon: const Icon(Icons.search,
                                color: _T.muted, size: 20),
                            suffixIcon: _searchCtrl.text.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.clear, size: 18),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      _reload();
                                    },
                                  ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 0),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: const BorderSide(color: _T.line),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: const BorderSide(color: _T.line),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: const BorderSide(
                                  color: _T.teal, width: 1.6),
                            ),
                          ),
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _reload(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _SquareAction(
                      icon: Icons.tune_rounded,
                      label: 'Filter',
                      active: _status.isNotEmpty || _folder != 'all',
                      onTap: _openFilterSheet,
                    ),
                    const SizedBox(width: 8),
                    if (staff.hasPermission('app.my_tuition'))
                      _SquareAction(
                        icon: Icons.add_rounded,
                        label: 'Folder',
                        filled: true,
                        onTap: _openFolderDialog,
                      ),
                  ],
                ),
              ),
              // ── Slim scrollable folder/status chips ──
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    _folderChip('all', 'All (${_fmt(staff.myTuitionTotalAll)})'),
                    _folderChip(
                        '0', 'Folder chhara (${_fmt(staff.myTuitionNoFolder)})'),
                    _cancelledChip(),
                    ...staff.myTuitionFolders.map((f) {
                      final m = f as Map<String, dynamic>? ?? {};
                      final id = m['id'];
                      final fid = id is int ? id : int.tryParse('$id') ?? 0;
                      final name = (m['name'] ?? 'Folder').toString();
                      final cnt = m['cnt'] ?? m['count'] ?? 0;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('$name (${_fmt(_asInt(cnt))})'),
                              const SizedBox(width: 2),
                              InkWell(
                                onTap: staff.hasPermission('app.my_tuition')
                                    ? () => _deleteFolder(fid, name)
                                    : null,
                                child: Icon(Icons.close,
                                    size: 15,
                                    color: _folder == '$fid'
                                        ? Colors.white
                                        : _T.muted),
                              ),
                            ],
                          ),
                          selected: _folder == '$fid',
                          selectedColor: _T.teal,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                              color: _folder == '$fid' ? _T.teal : _T.line),
                          labelStyle: TextStyle(
                            color: _folder == '$fid'
                                ? Colors.white
                                : _T.ink,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          onSelected: (_) {
                            setState(() {
                              _folder = '$fid';
                              _status = '';
                            });
                            _reload();
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: _T.teal,
                  onRefresh: () => _reload(page: staff.myTuitionPage),
                  child: staff.myTuitionsLoading && staff.myTuitions.isEmpty
                      ? const Center(
                          child: CircularProgressIndicator(color: _T.teal))
                      : staff.myTuitions.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 48),
                                if (staff.error != null)
                                  ErrorStateView(
                                      message: staff.error!,
                                      onRetry: () => _reload())
                                else if (staff.myTuitionLinked == false)
                                  const EmptyState(
                                    icon: Icons.person_off_outlined,
                                    title: 'No Call staff linked',
                                    message:
                                        'My Tuition is for Call staff — no Call staff account is linked to this login.',
                                  )
                                else
                                  const EmptyState(
                                    icon: Icons.school_outlined,
                                    title: 'Kono tuition nei',
                                    message:
                                        'Kono tuition nei. Admin transfer korle ekhane ashbe.',
                                  ),
                              ],
                            )
                          : ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 4, 16, 12),
                              itemCount: staff.myTuitions.length,
                              itemBuilder: (context, i) => _MyTuitionCard(
                                tuition: staff.myTuitions[i],
                                folders: staff.myTuitionFolders,
                                onChanged: () =>
                                    _reload(page: staff.myTuitionPage),
                              ),
                            ),
                ),
              ),
              if (staff.myTuitions.isNotEmpty) _pagination(staff),
            ],
          ),
        );
      },
    );
  }

  Widget _folderChip(String value, String label) {
    final selected = _folder == value && _status.isEmpty;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: _T.teal,
        backgroundColor: Colors.white,
        side: BorderSide(color: selected ? _T.teal : _T.line),
        labelStyle: TextStyle(
          color: selected ? Colors.white : _T.ink,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onSelected: (_) {
          setState(() {
            _folder = value;
            _status = '';
          });
          _reload();
        },
      ),
    );
  }

  /// The Cancelled chip filters by status instead of by folder.
  Widget _cancelledChip() {
    final selected = _status.toLowerCase() == 'cancelled';
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: const Text('Cancelled'),
        selected: selected,
        selectedColor: _T.teal,
        backgroundColor: Colors.white,
        side: BorderSide(color: selected ? _T.teal : _T.line),
        labelStyle: TextStyle(
          color: selected ? Colors.white : _T.ink,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onSelected: (_) {
          setState(() {
            _status = 'Cancelled';
            _folder = 'all';
          });
          _reload();
        },
      ),
    );
  }

  Widget _pagination(StaffProvider staff) {
    final page = staff.myTuitionPage;
    final totalPages = staff.myTuitionTotalPages;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _T.line)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _PageButton(
            label: '‹ Prev',
            onPressed: page > 1 ? () => _reload(page: page - 1) : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              'Page $page of $totalPages  •  ${_fmt(staff.myTuitionTotal)} tuition',
              style: const TextStyle(color: _T.muted, fontSize: 13),
            ),
          ),
          _PageButton(
            label: 'Next ›',
            onPressed:
                page < totalPages ? () => _reload(page: page + 1) : null,
          ),
        ],
      ),
    );
  }
}

/// Small square action button next to the search field (Filter / Folder).
class _SquareAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool filled;
  final bool active;
  final VoidCallback onTap;

  const _SquareAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = filled ? _T.teal : Colors.white;
    final fg = filled ? Colors.white : _T.teal;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: filled
                    ? _T.teal
                    : (active ? _T.coral : _T.line),
                width: active ? 1.6 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: fg),
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      color: fg,
                      fontSize: 13,
                      fontWeight: FontWeight.w700)),
              if (active && !filled)
                const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: CircleAvatar(
                      radius: 4, backgroundColor: _T.coral),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Clean touch-friendly pagination button.
class _PageButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const _PageButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: _T.teal,
        disabledForegroundColor: _T.muted.withValues(alpha: 0.5),
        side: const BorderSide(color: _T.line),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// One My Tuition card — fields and buttons in the website's order.
// ─────────────────────────────────────────────────────────────────────────

/// The 7 note colours from the website (white first, then the pastels).
const _noteColors = [
  '#ffffff',
  '#fff3a3',
  '#c8f7c5',
  '#cfe8ff',
  '#ffd6e7',
  '#ffe0b2',
  '#e5e7eb',
];

Color _colorFromHex(String hex) {
  var h = hex.replaceAll('#', '').trim();
  if (h.length == 6) h = 'FF$h';
  return Color(int.tryParse(h, radix: 16) ?? 0xFFFFFFFF);
}

bool _asBool(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  final s = '$v'.toLowerCase();
  return s == '1' || s == 'true' || s == 'yes';
}

int _asInt(dynamic v) {
  if (v is int) return v;
  return int.tryParse('$v') ?? 0;
}

String _shortDate(dynamic v) {
  final s = (v ?? '').toString();
  return s.length >= 10 ? s.substring(0, 10) : s;
}

class _MyTuitionCard extends StatefulWidget {
  final dynamic tuition;
  final List<dynamic> folders;
  final VoidCallback onChanged;

  const _MyTuitionCard({
    required this.tuition,
    required this.folders,
    required this.onChanged,
  });

  @override
  State<_MyTuitionCard> createState() => _MyTuitionCardState();
}

class _MyTuitionCardState extends State<_MyTuitionCard> {
  final _noteCtrl = TextEditingController();
  final _cancelCtrl = TextEditingController();
  String _noteColor = _noteColors[0];
  String? _moveFolderId;
  bool _calling = false;
  bool _savingNote = false;
  bool _moving = false;
  bool _cancelling = false;
  bool _showCancel = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    _cancelCtrl.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _t =>
      widget.tuition as Map<String, dynamic>? ?? {};

  void _snack(String? message, bool ok, [String fallback = '']) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message ?? fallback),
        backgroundColor: ok ? _T.teal : _T.coralDeep,
      ),
    );
  }

  Future<void> _callNow() async {
    final id = _asInt(_t['id']);
    if (id == 0) return;
    setState(() => _calling = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.callMyTuition(id);
    if (!mounted) return;
    setState(() => _calling = false);
    final ok = res['success'] == true;
    _snack(
        res['message']?.toString(),
        ok,
        ok
            ? 'Connecting… your phone will ring in a few seconds.'
            : 'Could not start the call');
    if (ok) widget.onChanged();
  }

  Future<void> _addNote() async {
    final note = _noteCtrl.text.trim();
    if (note.isEmpty) {
      _snack('Write a note first.', false);
      return;
    }
    final id = _asInt(_t['id']);
    setState(() => _savingNote = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.addMyTuitionNote(id, note, color: _noteColor);
    if (!mounted) return;
    setState(() => _savingNote = false);
    final ok = res['success'] == true;
    if (ok) {
      _noteCtrl.clear();
      widget.onChanged();
    }
    _snack(res['message']?.toString(), ok,
        ok ? 'Note added' : 'Could not add note');
  }

  Future<void> _move() async {
    final id = _asInt(_t['id']);
    final folderId = int.tryParse(_moveFolderId ?? '') ?? 0;
    setState(() => _moving = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.moveMyTuition(id, folderId);
    if (!mounted) return;
    setState(() => _moving = false);
    final ok = res['success'] == true;
    if (ok) widget.onChanged();
    _snack(res['message']?.toString(), ok,
        ok ? 'Moved' : 'Could not move');
  }

  Future<void> _cancelRequest() async {
    final reason = _cancelCtrl.text.trim();
    if (reason.isEmpty) {
      _snack('Write a cancel reason first.', false);
      return;
    }
    final id = _asInt(_t['id']);
    setState(() => _cancelling = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.cancelRequestMyTuition(id, reason);
    if (!mounted) return;
    setState(() => _cancelling = false);
    final ok = res['success'] == true;
    if (ok) {
      _cancelCtrl.clear();
      setState(() => _showCancel = false);
      widget.onChanged();
    }
    _snack(res['message']?.toString(), ok,
        ok ? 'Cancel request sent to admin' : 'Could not send request');
  }

  @override
  Widget build(BuildContext context) {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final canCall = staff.hasPermission('app.call_guardian');
    final canManage = staff.hasPermission('app.my_tuition');
    final t = _t;
    final serial = (t['serial_no'] ?? '').toString();
    final status = (t['status'] ?? '').toString();
    final cancelStatus = (t['cancel_status'] ?? '').toString().toLowerCase();
    final cancelPending = cancelStatus == 'pending';
    final isCancelled = status.toLowerCase() == 'cancelled';
    final hasCalled = _asBool(t['has_called']);
    final approved = _asBool(t['approved']);
    final guardian = (t['guardian_name'] ?? t['name'] ?? '').toString();
    final phone = (t['phone'] ?? '').toString();
    final notes = (t['notes'] as List?) ?? [];
    final folderId = t['folder_id'];
    final folderValue = folderId == null ? '0' : '$folderId';
    final location = (t['area'] ?? t['location'] ?? '').toString();
    final requirement = (t['requirement'] ?? '').toString();
    final salary = t['salary'];
    final gender = (t['gender'] ?? '').toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Card header: serial + date/guardian, status badge ──
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        serial.isEmpty ? 'Tuition' : '#$serial',
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _T.ink,
                            letterSpacing: -0.2),
                      ),
                      const SizedBox(height: 4),
                      if (t['created_at'] != null)
                        Text(_shortDate(t['created_at']),
                            style: const TextStyle(
                                color: _T.muted, fontSize: 12.5)),
                      if (guardian.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('Guardian: $guardian',
                              style: const TextStyle(
                                  color: _T.muted, fontSize: 12.5)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (status.isNotEmpty) _statusChip(status),
                    if (cancelPending) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: _T.coralSoft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text('Cancel Pending',
                            style: TextStyle(
                                color: _T.coralDeep,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            // ── Issabel call action bar (number stays masked) ──
            if (phone.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: _T.coralSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _T.coral.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.phone_outlined,
                        size: 18, color: _T.coralDeep),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(maskPhone(phone),
                              style: const TextStyle(
                                  color: _T.ink,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700)),
                          const Text('Hidden, call via Issabel',
                              style: TextStyle(
                                  color: _T.muted, fontSize: 11.5)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (canCall)
                      SizedBox(
                        height: 38,
                        child: ElevatedButton(
                          onPressed: _calling ? null : _callNow,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _T.coral,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor:
                                _T.coral.withValues(alpha: 0.45),
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11)),
                            textStyle: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                          child: Text(_calling ? 'Calling…' : 'Call'),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            // ── 2-column data grid ──
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _fact('Class', (t['class'] ?? '—').toString()),
                      const SizedBox(height: 10),
                      _fact('Medium', (t['medium'] ?? '—').toString()),
                      const SizedBox(height: 10),
                      _fact('Subject', (t['subject'] ?? '—').toString()),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _fact('Days', (t['days'] ?? '—').toString()),
                      const SizedBox(height: 10),
                      _fact('Time', (t['time'] ?? '—').toString()),
                      const SizedBox(height: 10),
                      _fact('Duration', (t['duration'] ?? '—').toString()),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Salary / gender — one quiet line, not a full row each.
            if (salary != null || gender.isNotEmpty)
              Text(
                [
                  if (salary != null) '৳$salary',
                  if (gender.isNotEmpty) gender,
                ].join('  •  '),
                style: const TextStyle(color: _T.muted, fontSize: 13),
              ),
            if (requirement.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Requirement: $requirement',
                  style: const TextStyle(color: _T.muted, fontSize: 13)),
            ],
            const SizedBox(height: 12),
            // ── Called / Approved state chips ──
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _stateChip(
                  hasCalled ? 'Called ✓' : 'Not called yet',
                  hasCalled ? _T.tealSoft : _T.coralSoft,
                  hasCalled ? _T.teal : _T.coralDeep,
                ),
                _stateChip(
                  approved ? 'Approved ✓' : 'Not approved',
                  approved ? _T.tealSoft : _T.coralSoft,
                  approved ? _T.teal : _T.coralDeep,
                ),
              ],
            ),
            const SizedBox(height: 12),
            // ── Quick actions (website order, Call lives in the bar) ──
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canManage)
                  _ActionButton(
                    icon: Icons.flag_outlined,
                    label: 'Status',
                    onPressed: () => _openStatusSheet(context),
                  ),
                _ActionButton(
                  icon: Icons.visibility_outlined,
                  label: 'View Details',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StaffMyTuitionDetailScreen(
                          tuitionId: _asInt(t['id']),
                          title: serial.isEmpty ? 'Tuition' : '#$serial',
                        ),
                      ),
                    ).then((_) => widget.onChanged());
                  },
                ),
                if (canManage)
                  _ActionButton(
                    icon: Icons.edit_outlined,
                    label: 'Edit',
                    onPressed: () => _openEditSheet(context),
                  ),
                if (canManage && !cancelPending && !isCancelled)
                  _ActionButton(
                    icon: Icons.cancel_outlined,
                    label: 'Cancel Request',
                    coral: true,
                    onPressed: () =>
                        setState(() => _showCancel = !_showCancel),
                  ),
              ],
            ),
            if (canManage && _showCancel) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _cancelCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Cancel reason',
                  hintText: 'Why should the admin cancel this tuition?',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _T.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _T.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: _T.coral, width: 1.6),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _PrimaryButton(
                label: 'Send Cancel Request',
                loading: _cancelling,
                coral: true,
                onPressed: _cancelRequest,
                icon: Icons.send_outlined,
              ),
            ],
            const SizedBox(height: 14),
            // ── Notes ──
            const Text('Notes',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: _T.ink)),
            const SizedBox(height: 8),
            Row(
              children: _noteColors.map((hex) {
                final selected = _noteColor == hex;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => setState(() => _noteColor = hex),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: _colorFromHex(hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? _T.teal : _T.line,
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                      child: selected
                          ? const Icon(Icons.check, size: 15, color: _T.teal)
                          : null,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            if (canManage) ...[
              TextField(
                controller: _noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Add a note…',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _T.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _T.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: _T.teal, width: 1.6),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _PrimaryButton(
                label: 'Add Note',
                loading: _savingNote,
                onPressed: _addNote,
                icon: Icons.note_add_outlined,
              ),
            ],
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...notes.take(5).map((n) {
                final m = n as Map<String, dynamic>? ?? {};
                final text = (m['note'] ?? '').toString();
                final color = _colorFromHex(
                    (m['color'] ?? '#ffffff').toString());
                final when = _shortDate(m['created_at']);
                final by = (m['by_name'] ?? '').toString();
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _T.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(text,
                          style: const TextStyle(
                              fontSize: 13, color: _T.ink)),
                      if (when.isNotEmpty || by.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            [by, when]
                                .where((e) => e.isNotEmpty)
                                .join(' • '),
                            style: const TextStyle(
                                color: _T.muted, fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 12),
            // ── Folder move ──
            if (canManage)
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: folderValue,
                      decoration: InputDecoration(
                        labelText: 'Folder',
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _T.line),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _T.line),
                        ),
                      ),
                      items: [
                        const DropdownMenuItem(
                            value: '0', child: Text('Folder chhara')),
                        ...widget.folders.map((f) {
                          final m = f as Map<String, dynamic>? ?? {};
                          return DropdownMenuItem<String>(
                            value: '${m['id']}',
                            child: Text((m['name'] ?? 'Folder').toString()),
                          );
                        }),
                      ],
                      onChanged: (v) => setState(() => _moveFolderId = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _moving ? null : _move,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _T.teal,
                      side: const BorderSide(color: _T.line),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Move'),
                  ),
                ],
              ),
            // ── Card footer: location, hairline top border ──
            if (location.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.only(top: 12),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: _T.line)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.place_outlined,
                        size: 17, color: _T.teal),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(location,
                          style: const TextStyle(
                              color: _T.ink,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// One labelled fact inside the 2-column grid.
  Widget _fact(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                color: _T.muted)),
        const SizedBox(height: 3),
        Text(value,
            style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: _T.ink,
                height: 1.35)),
      ],
    );
  }

  Widget _stateChip(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(
              color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }

  Widget _statusChip(String status) {
    final s = status.toLowerCase();
    Color bg;
    Color fg;
    if (s.contains('transfer')) {
      bg = _T.coralSoft;
      fg = _T.coralDeep;
    } else if (s == 'new') {
      bg = const Color(0xFFFFF3D6);
      fg = const Color(0xFF8A6D00);
    } else if (s == 'interested' || s == 'converted') {
      bg = _T.tealSoft;
      fg = _T.teal;
    } else if (s.contains('not interested') || s.contains('cancel')) {
      bg = _T.coralSoft;
      fg = _T.coralDeep;
    } else {
      bg = _T.tealSoft;
      fg = _T.teal;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status,
          style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

/// Small outlined quick-action button on a card.
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool coral;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.coral = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = coral ? _T.coralDeep : _T.teal;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 17),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.35)),
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

extension on _MyTuitionCardState {
  void _openStatusSheet(BuildContext context) {
    final t = _t;
    var selected = (t['status'] ?? 'New').toString();
    const statuses = [
      'New',
      'Called',
      'Interested',
      'Follow Up',
      'Not Interested',
      'Converted',
      'Transferred',
    ];
    if (!statuses.contains(selected)) selected = 'New';
    final noteCtrl = TextEditingController();
    var saving = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Update Status',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _T.ink)),
              const SizedBox(height: 4),
              const Text(
                'Booked and Cancelled are not offered here — Booked is set when a teacher is assigned, Cancelled only on admin approval.',
                style: TextStyle(color: _T.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              RadioGroup<String>(
                groupValue: selected,
                onChanged: (v) => setSheet(() => selected = v ?? selected),
                child: Column(
                  children: statuses
                      .map((s) => ListTile(
                            title: Text(s,
                                style: const TextStyle(color: _T.ink)),
                            leading: Radio<String>(
                                value: s, activeColor: _T.teal),
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            onTap: () => setSheet(() => selected = s),
                          ))
                      .toList(),
                ),
              ),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Note (optional)',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _T.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: _T.teal, width: 1.6),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _PrimaryButton(
                label: 'Save Status',
                loading: saving,
                onPressed: () async {
                  setSheet(() => saving = true);
                  final staff =
                      Provider.of<StaffProvider>(context, listen: false);
                  final res = await staff.updateMyTuitionStatus(
                    _asInt(t['id']),
                    selected,
                    note: noteCtrl.text.trim().isEmpty
                        ? null
                        : noteCtrl.text.trim(),
                  );
                  if (!context.mounted) return;
                  final ok = res['success'] == true;
                  Navigator.pop(ctx);
                  _snack(res['message']?.toString(), ok,
                      ok ? 'Status updated' : 'Could not update status');
                  if (ok) widget.onChanged();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openEditSheet(BuildContext context) {
    final t = _t;
    final ctrls = <String, TextEditingController>{
      'class': TextEditingController(text: (t['class'] ?? '').toString()),
      'medium': TextEditingController(text: (t['medium'] ?? '').toString()),
      'subject': TextEditingController(text: (t['subject'] ?? '').toString()),
      'days': TextEditingController(text: (t['days'] ?? '').toString()),
      'time': TextEditingController(text: (t['time'] ?? '').toString()),
      'duration':
          TextEditingController(text: (t['duration'] ?? '').toString()),
      'gender': TextEditingController(text: (t['gender'] ?? '').toString()),
      'requirement':
          TextEditingController(text: (t['requirement'] ?? '').toString()),
      'salary': TextEditingController(text: (t['salary'] ?? '').toString()),
      'area': TextEditingController(text: (t['area'] ?? '').toString()),
    };
    const labels = {
      'class': 'Class',
      'medium': 'Medium',
      'subject': 'Subject',
      'days': 'Day',
      'time': 'Time',
      'duration': 'Duration',
      'gender': 'Gender',
      'requirement': 'Requirement',
      'salary': 'Salary',
      'area': 'Location / Area',
    };
    var saving = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Edit Tuition',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _T.ink)),
                const SizedBox(height: 14),
                ...labels.entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                        controller: ctrls[e.key],
                        maxLines: e.key == 'requirement' ? 3 : 1,
                        decoration: InputDecoration(
                          labelText: e.value,
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _T.line),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: _T.teal, width: 1.6),
                          ),
                        ),
                      ),
                    )),
                _PrimaryButton(
                  label: 'Save Changes',
                  loading: saving,
                  onPressed: () async {
                    setSheet(() => saving = true);
                    final staff =
                        Provider.of<StaffProvider>(context, listen: false);
                    final data = <String, dynamic>{
                      for (final e in ctrls.entries)
                        e.key: e.value.text.trim(),
                    };
                    final res =
                        await staff.updateMyTuition(_asInt(t['id']), data);
                    if (!context.mounted) return;
                    final ok = res['success'] == true;
                    Navigator.pop(ctx);
                    _snack(res['message']?.toString(), ok,
                        ok ? 'Tuition updated' : 'Could not update');
                    if (ok) widget.onChanged();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Detail screen: full field table + Approve + Assign Teacher + history.
// ─────────────────────────────────────────────────────────────────────────

class StaffMyTuitionDetailScreen extends StatefulWidget {
  final int tuitionId;
  final String title;

  const StaffMyTuitionDetailScreen({
    super.key,
    required this.tuitionId,
    required this.title,
  });

  @override
  State<StaffMyTuitionDetailScreen> createState() =>
      _StaffMyTuitionDetailScreenState();
}

class _StaffMyTuitionDetailScreenState
    extends State<StaffMyTuitionDetailScreen> {
  Map<String, dynamic>? _tuition;
  List<dynamic> _notes = [];
  List<dynamic> _assignments = [];
  bool _loading = true;
  String? _error;
  bool _approving = false;
  bool _assigning = false;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadTeachers();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.getMyTuitionDetail(widget.tuitionId);
    if (!mounted) return;
    if (res['success'] == true) {
      final t = res['tuition'];
      setState(() {
        _tuition = t is Map ? Map<String, dynamic>.from(t) : {};
        _notes = (res['notes'] as List?) ??
            ((_tuition?['notes']) as List?) ??
            [];
        _assignments = (res['assignments'] as List?) ?? [];
        _loading = false;
      });
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Could not load this tuition.';
        _loading = false;
      });
    }
  }

  void _snack(String? message, bool ok, [String fallback = '']) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message ?? fallback),
        backgroundColor: ok ? _T.teal : _T.coralDeep,
      ),
    );
  }

  Future<void> _approve() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve this tuition?'),
        content: const Text(
            'The tuition will be approved so a teacher can be assigned to it.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _T.teal, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Approve')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _approving = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.approveMyTuition(widget.tuitionId);
    if (!mounted) return;
    setState(() => _approving = false);
    final success = res['success'] == true;
    _snack(res['message']?.toString(), success,
        success ? 'Tuition approved' : 'Could not approve');
    if (success) _load();
  }

  Future<void> _openTeacherPicker() async {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    if (staff.teachers.isEmpty) await staff.loadTeachers();
    if (!mounted) return;
    final queryCtrl = TextEditingController();
    var query = '';
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final teachers = staff.teachers.where((t) {
            final m = t as Map<String, dynamic>? ?? {};
            final hay = [
              m['name'],
              m['full_name'],
              m['teacher_name'],
              m['teacher_code'],
              m['code'],
              m['university'],
              m['department'],
            ].where((e) => e != null).join(' ').toLowerCase();
            return query.isEmpty || hay.contains(query.toLowerCase());
          }).toList();
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Assign a Teacher',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _T.ink)),
                  const SizedBox(height: 14),
                  TextField(
                    controller: queryCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search teachers by name, code or university',
                      prefixIcon:
                          const Icon(Icons.search, color: _T.muted),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: _T.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: _T.teal, width: 1.6),
                      ),
                    ),
                    onChanged: (v) => setSheet(() => query = v.trim()),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: teachers.isEmpty
                        ? const Center(
                            child: Text('No teachers found.',
                                style: TextStyle(color: _T.muted)))
                        : ListView.builder(
                            itemCount: teachers.length,
                            itemBuilder: (ctx, i) {
                              final m = teachers[i]
                                  as Map<String, dynamic>? ?? {};
                              final id = _asInt(m['id']);
                              final name = (m['name'] ??
                                      m['full_name'] ??
                                      m['teacher_name'] ??
                                      'Teacher')
                                  .toString();
                              final code = (m['teacher_code'] ?? m['code'] ?? '')
                                  .toString();
                              return ListTile(
                                leading: const CircleAvatar(
                                  backgroundColor: _T.tealSoft,
                                  child: Icon(Icons.person, color: _T.teal),
                                ),
                                title: Text(name,
                                    style: const TextStyle(color: _T.ink)),
                                subtitle: Text([
                                  if (code.isNotEmpty) 'Code: $code',
                                  if (m['university'] != null)
                                    '${m['university']}',
                                ].join(' • ')),
                                trailing: const Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 14,
                                    color: _T.muted),
                                onTap: () => Navigator.pop(ctx, id),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked == null || picked == 0 || !mounted) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Assign this teacher?'),
        content: const Text(
            'The assignment will be created for this tuition.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _T.coral, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Assign')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _assigning = true);
    final res = await staff.assignTeacherToMyTuition(
        tuitionId: widget.tuitionId, teacherId: picked);
    if (!mounted) return;
    setState(() => _assigning = false);
    final success = res['success'] == true;
    _snack(res['message']?.toString(), success,
        success ? 'Teacher assigned' : 'Could not assign teacher');
    if (success) _load();
  }

  @override
  Widget build(BuildContext context) {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final canApprove = staff.hasPermission('app.approve');
    final canAssign = staff.hasPermission('app.assign_teacher');
    final t = _tuition ?? {};
    final hasCalled = _asBool(t['has_called']);
    final approved = _asBool(t['approved']);
    final phone = (t['phone'] ?? '').toString();
    final status = (t['status'] ?? '').toString();
    final cancelStatus = (t['cancel_status'] ?? '').toString().toLowerCase();

    return Scaffold(
      backgroundColor: _T.bg,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: _T.teal,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _T.teal))
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  color: _T.teal,
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _DetailSection(
                          eyebrow: 'MY TUITION', title: 'Tuition Details'),
                      const SizedBox(height: 12),
                      _Card(
                        child: Column(
                          children: [
                            _row(Icons.confirmation_number_outlined, 'Serial',
                                t['serial_no']),
                            _row(Icons.info_outline, 'Status', status),
                            if (cancelStatus.isNotEmpty)
                              _row(Icons.cancel_outlined, 'Cancel Status',
                                  t['cancel_status']),
                            if ((t['cancel_reason'] ?? '')
                                .toString()
                                .isNotEmpty)
                              _row(Icons.comment_outlined, 'Cancel Reason',
                                  t['cancel_reason']),
                            _row(Icons.schedule_outlined, 'Date',
                                _shortDate(t['created_at'])),
                            _row(Icons.grade_outlined, 'Class', t['class']),
                            _row(Icons.place_outlined, 'Location',
                                t['area'] ?? t['location']),
                            _row(Icons.school_outlined, 'Medium', t['medium']),
                            _row(Icons.menu_book_outlined, 'Subject',
                                t['subject']),
                            _row(Icons.calendar_today_outlined, 'Day',
                                t['days']),
                            _row(Icons.access_time_outlined, 'Time', t['time']),
                            _row(Icons.timelapse_outlined, 'Duration',
                                t['duration']),
                            _row(Icons.person_outline, 'Gender', t['gender']),
                            _row(Icons.list_alt_outlined, 'Requirement',
                                t['requirement']),
                            _row(Icons.payments_outlined, 'Salary',
                                t['salary'] == null
                                    ? null
                                    : '৳${t['salary']}'),
                            _row(Icons.person_outline, 'Guardian',
                                t['guardian_name'] ?? t['name']),
                            // Masked only, no copy button — same rule as
                            // every other staff screen.
                            _row(
                                Icons.phone_outlined,
                                'Guardian Phone',
                                phone.isEmpty
                                    ? null
                                    : hiddenPhoneLabel(phone)),
                            if ((t['manage_status'] ?? '')
                                .toString()
                                .isNotEmpty)
                              _row(Icons.info_outline, 'Manage Status',
                                  t['manage_status']),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (canApprove || canAssign)
                        _DetailSection(
                            eyebrow: 'FLOW', title: 'Call → Approve → Assign'),
                      if (canApprove || canAssign)
                        const SizedBox(height: 12),
                      if (canApprove)
                        _PrimaryButton(
                          label: 'Approve Tuition',
                          loading: _approving,
                          // Disabled until a call is logged — "Call first".
                          onPressed: hasCalled ? _approve : null,
                          icon: Icons.check_circle_outline,
                        ),
                      if (canApprove && !hasCalled) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Call first — approve unlocks after you call the guardian.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _T.muted, fontSize: 12),
                        ),
                      ] else if (canApprove && approved) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Approved ✓ — a teacher can now be assigned.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _T.muted, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (canAssign)
                        _PrimaryButton(
                          label: 'Assign Teacher',
                          loading: _assigning,
                          coral: true,
                          // Disabled until approved — "Approve first".
                          onPressed: approved ? _openTeacherPicker : null,
                          icon: Icons.assignment_turned_in_outlined,
                        ),
                      if (canAssign && !approved) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Approve first — assigning unlocks after approval.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _T.muted, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 24),
                      _DetailSection(
                          eyebrow: 'HISTORY', title: 'Assignments'),
                      const SizedBox(height: 12),
                      if (_assignments.isEmpty)
                        const Text(
                          'No assignments yet for this tuition.',
                          style: TextStyle(color: _T.muted, fontSize: 13),
                        )
                      else
                        ..._assignments.take(5).map((a) {
                          final m = a as Map<String, dynamic>? ?? {};
                          final teacher = (m['teacher_name'] ??
                                  m['teacher'] ??
                                  m['name'] ??
                                  'Teacher')
                              .toString();
                          final when = _shortDate(m['created_at']);
                          final aStatus = (m['status'] ?? '').toString();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _Card(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(teacher,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: _T.ink)),
                                  if (aStatus.isNotEmpty || when.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        [aStatus, when]
                                            .where((e) => e.isNotEmpty)
                                            .join(' • '),
                                        style: const TextStyle(
                                            color: _T.muted, fontSize: 12),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 24),
                      _DetailSection(eyebrow: 'HISTORY', title: 'Notes'),
                      const SizedBox(height: 12),
                      if (_notes.isEmpty)
                        const Text(
                          'No notes yet for this tuition.',
                          style: TextStyle(color: _T.muted, fontSize: 13),
                        )
                      else
                        ..._notes.take(5).map((n) {
                          final m = n as Map<String, dynamic>? ?? {};
                          final text = (m['note'] ?? '').toString();
                          final color = _colorFromHex(
                              (m['color'] ?? '#ffffff').toString());
                          final when = _shortDate(m['created_at']);
                          final by = (m['by_name'] ?? '').toString();
                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _T.line),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(text,
                                    style: const TextStyle(
                                        fontSize: 14, color: _T.ink)),
                                if (when.isNotEmpty || by.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                      [by, when]
                                          .where((e) => e.isNotEmpty)
                                          .join(' • '),
                                      style: const TextStyle(
                                          color: _T.muted, fontSize: 11),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }

  Widget _row(IconData icon, String label, dynamic value) {
    final v = (value == null || value.toString().isEmpty)
        ? '—'
        : value.toString();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: _T.teal),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: Text('$label:',
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _T.muted,
                    fontSize: 13)),
          ),
          Expanded(
            child: Text(v,
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: _T.ink)),
          ),
        ],
      ),
    );
  }
}

/// Small section header in the My Tuition palette (teal eyebrow).
class _DetailSection extends StatelessWidget {
  final String eyebrow;
  final String title;

  const _DetailSection({required this.eyebrow, required this.title});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(eyebrow,
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                color: _T.teal)),
        const SizedBox(height: 4),
        Text(title,
            style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: _T.ink,
                letterSpacing: -0.2)),
      ],
    );
  }
}
