import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';

/// Staff schedules a demo: pick a teacher and a tuition, pick a date
/// and time, and the server writes the demo into demo_schedules — the
/// same table the teacher POST /demo/schedule flow uses, so the
/// guardian OTP is auto-sent 2 hours before the demo by the existing
/// cron and the demo shows up in the staff demos list.
class StaffDemoScheduleScreen extends StatefulWidget {
  const StaffDemoScheduleScreen({super.key});

  @override
  State<StaffDemoScheduleScreen> createState() =>
      _StaffDemoScheduleScreenState();
}

class _StaffDemoScheduleScreenState extends State<StaffDemoScheduleScreen> {
  int? _teacherId;
  int? _tuitionId;
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 16, minute: 0);
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final staff = Provider.of<StaffProvider>(context, listen: false);
      staff.loadTeachers();
      staff.loadTuitions();
    });
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  DateTime get _scheduledAt => DateTime(
      _date.year, _date.month, _date.day, _time.hour, _time.minute);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    if (_teacherId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a teacher first.')),
      );
      return;
    }
    if (_tuitionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a tuition first.')),
      );
      return;
    }
    setState(() => _saving = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.scheduleDemo(
      teacherId: _teacherId!,
      tuitionId: _tuitionId,
      scheduledAt: _scheduledAt,
      notes: _notesCtrl.text.trim().isEmpty
          ? null
          : _notesCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (ok ? 'Demo scheduled' : 'Could not schedule the demo')),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Schedule Demo')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          final teachers = staff.teachers;
          final tuitions = staff.tuitions;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const SectionHeader(
                  eyebrow: 'Demo',
                  title: 'Schedule a Demo',
                  subtitle: 'The guardian OTP is sent automatically 2 hours '
                      'before the demo.'),
              const SizedBox(height: AppTheme.gapMd),
              DropdownButtonFormField<int>(
                initialValue: _teacherId,
                decoration:
                    const InputDecoration(labelText: 'Teacher *'),
                items: teachers.map((t) {
                  final m = t as Map<String, dynamic>? ?? {};
                  final id = m['id'];
                  final name = (m['name'] ??
                          m['full_name'] ??
                          m['teacher_name'] ??
                          'Teacher')
                      .toString();
                  return DropdownMenuItem<int>(
                    value: id is int ? id : int.tryParse('$id') ?? 0,
                    child: Text(name),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _teacherId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _tuitionId,
                decoration:
                    const InputDecoration(labelText: 'Tuition *'),
                items: tuitions.map((t) {
                  final m = t as Map<String, dynamic>? ?? {};
                  final id = m['id'];
                  final code = (m['tuition_code'] ?? m['code'] ?? 'Tuition')
                      .toString();
                  final guardian =
                      (m['gurdian_name'] ?? m['guardian_name'] ?? '')
                          .toString();
                  return DropdownMenuItem<int>(
                    value: id is int ? id : int.tryParse('$id') ?? 0,
                    child: Text(
                        guardian.isEmpty ? code : '$code — $guardian'),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _tuitionId = v),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined,
                          size: 18),
                      label: Text(
                          '${_date.day}/${_date.month}/${_date.year}'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.schedule_outlined, size: 18),
                      label: Text(_time.format(context)),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  hintText: 'e.g. Guardian prefers evening; bring CV',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppTheme.gapXl),
              LoadingButton(
                label: 'Schedule Demo',
                loading: _saving,
                onPressed: _save,
                icon: Icons.school_outlined,
              ),
            ],
          );
        },
      ),
    );
  }
}
