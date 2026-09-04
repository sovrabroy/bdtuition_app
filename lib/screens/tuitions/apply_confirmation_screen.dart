import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/tuition_provider.dart';
import '../auth/login_screen.dart';

class ApplyConfirmationScreen extends StatefulWidget {
  final int tuitionId;
  const ApplyConfirmationScreen({super.key, required this.tuitionId});

  @override
  State<ApplyConfirmationScreen> createState() =>
      _ApplyConfirmationScreenState();
}

class _ApplyConfirmationScreenState extends State<ApplyConfirmationScreen> {
  String? _q1;
  String? _q2;
  String? _q3;
  String? _q4;
  final _referenceController = TextEditingController();
  bool _submitting = false;

  bool get _canSubmit => _q1 == '\u09b9\u09cd\u09af\u09be\u0981' && _q2 != null && _q3 != null && _q4 == '\u09b9\u09cd\u09af\u09be\u0981';

  @override
  void dispose() {
    _referenceController.dispose();
    super.dispose();
  }

  Widget _yesNoQuestion({
    required String question,
    required List<String> options,
    required String? value,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(question,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: options.map((opt) {
              final selected = value == opt;
              return OutlinedButton(
                onPressed: () => onChanged(opt),
                style: OutlinedButton.styleFrom(
                  backgroundColor: selected ? AppTheme.forest : Colors.white,
                  foregroundColor: selected ? Colors.white : AppTheme.forest,
                  side: const BorderSide(color: AppTheme.forest),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                child: Text(opt),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (!_canSubmit || _submitting) return;
    setState(() => _submitting = true);
    final provider = Provider.of<TuitionProvider>(context, listen: false);
    final result = await provider.applyForTuition(
      widget.tuitionId,
      _referenceController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    final rawMessage = result['message']?.toString() ?? '';
    final isUnauthenticated =
        rawMessage.toLowerCase().contains('unauthenticated');
    if (isUnauthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('\u0986\u09ac\u09c7\u09a6\u09a8 \u0995\u09b0\u09a4\u09c7 \u09b9\u09b2\u09c7 \u0985\u09a8\u09c1\u0997\u09cd\u09b0\u09b9 \u0995\u09b0\u09c7 \u09b2\u0997\u0987\u09a8 \u0995\u09b0\u09c1\u09a8'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => const LoginScreen()));
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          rawMessage.isNotEmpty
              ? rawMessage
              : (result['success'] == true
                  ? 'Applied successfully!'
                  : 'Failed to apply'),
        ),
        backgroundColor: result['success'] == true
            ? AppTheme.successColor
            : AppTheme.errorColor,
      ),
    );
    if (result['success'] == true) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Apply for Tuition')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6DA),
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('\u09b8\u09be\u09b0\u09cd\u09ad\u09bf\u09b8 \u099a\u09be\u09b0\u09cd\u099c:',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Colors.blue,
                          fontSize: 15)),
                  SizedBox(height: 6),
                  Text(
                      '\u09aa\u09cd\u09b0\u09a5\u09ae \u09ae\u09be\u09b8\u09c7\u09b0 \u09ac\u09c7\u09a4\u09a8\u09c7\u09b0 \u09ec\u09e6%\u0964 \u09a6\u09cd\u09ac\u09bf\u09a4\u09c0\u09df \u09ae\u09be\u09b8 \u09a5\u09c7\u0995\u09c7 \u0986\u09b0 \u0995\u09cb\u09a8 \u099a\u09be\u09b0\u09cd\u099c \u09a6\u09bf\u09a4\u09c7 \u09b9\u09ac\u09c7 \u09a8\u09be\u0964'),
                  SizedBox(height: 14),
                  Text('\u09aa\u09c7\u09ae\u09c7\u09a8\u09cd\u099f \u09b8\u09bf\u09b8\u09cd\u099f\u09c7\u09ae:',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Colors.blue,
                          fontSize: 15)),
                  SizedBox(height: 6),
                  Text(
                      '\u09e8 \u099f\u09be \u09a1\u09c7\u09ae\u09cb \u0995\u09cd\u09b2\u09be\u09b8 \u09a8\u09c7\u0993\u09df\u09be\u09b0 \u09aa\u09b0 \u099f\u09bf\u0989\u09b6\u09a8 \u0995\u09a8\u09ab\u09be\u09b0\u09cd\u09ae \u09b9\u09b2\u09c7 \u099c\u09df\u09c7\u09a8 \u0995\u09b0\u09be\u09b0 \u09ed \u09a6\u09bf\u09a8\u09c7\u09b0 \u09ae\u09a7\u09cd\u09af\u09c7 \u09aa\u09cd\u09b0\u09a5\u09ae \u09ae\u09be\u09b8\u09c7\u09b0 \u09ac\u09c7\u09a4\u09a8\u09c7\u09b0 \u09ec\u09e6% \u0993\u09df\u09be\u09a8 \u099f\u09be\u0987\u09ae \u09b8\u09be\u09b0\u09cd\u09ad\u09bf\u09b8 \u099a\u09be\u09b0\u09cd\u099c \u09a6\u09bf\u09a4\u09c7 \u09b9\u09ac\u09c7\u0964'),
                  SizedBox(height: 14),
                  Text('\u09b0\u09bf\u09ab\u09be\u09a8\u09cd\u09a1 \u09aa\u09b2\u09bf\u09b8\u09bf:',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Colors.blue,
                          fontSize: 15)),
                  SizedBox(height: 6),
                  Text(
                      '\u09e7 \u09ae\u09be\u09b8\u09c7\u09b0 \u09ae\u09a7\u09cd\u09af\u09c7 \u099f\u09bf\u0989\u09b6\u09a8 \u09ac\u09be\u09a4\u09bf\u09b2 \u09b9\u09b2\u09c7 \u09b8\u09ae\u09cd\u09aa\u09c2\u09b0\u09cd\u09a3 \u09ae\u09bf\u09a1\u09bf\u09df\u09be \u09ab\u09bf \u09ac\u09be\u09a4\u09bf\u09b2 \u09b9\u0993\u09df\u09be\u09b0 \u09ed \u09a6\u09bf\u09a8\u09c7\u09b0 \u09ae\u09a7\u09cd\u09af\u09c7 \u09ab\u09c7\u09b0\u09a4 \u09a6\u09c7\u0993\u09df\u09be \u09b9\u09ac\u09c7\u0964'),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text('Tuition Confirmation Checklist',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppTheme.forest)),
            const SizedBox(height: 6),
            const Text(
                '\u0986\u09aa\u09a8\u09be\u09b0 \u0986\u0997\u09cd\u09b0\u09b9 \u09a8\u09bf\u09b6\u09cd\u099a\u09bf\u09a4 \u0995\u09b0\u09a4\u09c7 \u09a8\u09bf\u099a\u09c7\u09b0 \u09aa\u09cd\u09b0\u09b6\u09cd\u09a8\u0997\u09c1\u09b2\u09cb\u09b0 \u0989\u09a4\u09cd\u09a4\u09b0 \u09a6\u09bf\u09a8:',
                style: TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 14),
            _yesNoQuestion(
              question:
                  '\u09e7. \u0986\u09aa\u09a8\u09bf \u0995\u09bf \u09b8\u09a4\u09cd\u09af\u0987 \u098f\u0987 \u099f\u09bf\u0989\u09b6\u09a8\u099f\u09bf \u0995\u09b0\u09a4\u09c7 \u0986\u0997\u09cd\u09b0\u09b9\u09c0?',
              options: const ['\u09b9\u09cd\u09af\u09be\u0981', '\u09a8\u09be'],
              value: _q1,
              onChanged: (v) => setState(() => _q1 = v),
            ),
            _yesNoQuestion(
              question:
                  '\u09e8. \u099f\u09bf\u0989\u09b6\u09a8 \u09b2\u09cb\u0995\u09c7\u09b6\u09a8 \u0995\u09bf \u0986\u09aa\u09a8\u09be\u09b0 \u09ac\u09be\u09b8\u09be\u09b0 \u0995\u09be\u099b\u09be\u0995\u09be\u099b\u09bf \u09ac\u09be \u09af\u09be\u09a4\u09be\u09df\u09be\u09a4\u09af\u09cb\u0997\u09cd\u09af?',
              options: const ['\u09b9\u09cd\u09af\u09be\u0981', '\u09a8\u09be'],
              value: _q2,
              onChanged: (v) => setState(() => _q2 = v),
            ),
            _yesNoQuestion(
              question:
                  '\u09e9. \u0989\u09b2\u09cd\u09b2\u09bf\u0996\u09bf\u09a4 \u09b8\u09cd\u09af\u09be\u09b2\u09be\u09b0\u09bf \u09ac\u09be \u09b8\u09ae\u09cd\u09ae\u09be\u09a8\u09c0 \u0995\u09bf \u0986\u09aa\u09a8\u09be\u09b0 \u099c\u09a8\u09cd\u09af \u0989\u09aa\u09af\u09c1\u0995\u09cd\u09a4 \u09ae\u09a8\u09c7 \u09b9\u099a\u09cd\u099b\u09c7?',
              options: const [
                '\u09b9\u09cd\u09af\u09be\u0981, \u0986\u09ae\u09bf \u09b8\u09ae\u09cd\u09ae\u09a4',
                '\u09a8\u09be, \u0986\u09b2\u09cb\u099a\u09a8\u09be \u09b8\u09be\u09aa\u09c7\u0995\u09cd\u09b7'
              ],
              value: _q3,
              onChanged: (v) => setState(() => _q3 = v),
            ),
            _yesNoQuestion(
              question:
                  '\u09ea. \u09aa\u09c7\u09ae\u09c7\u09a8\u09cd\u099f \u098f\u09ac\u0982 \u09b0\u09bf\u09ab\u09be\u09a8\u09cd\u09a1 \u09aa\u09b2\u09bf\u09b8\u09bf\u09a4\u09c7 \u09b0\u09be\u099c\u09bf \u09a5\u09be\u0995\u09b2\u09c7 \u09b9\u09cd\u09af\u09be\u0981 \u099f\u09bf\u0995 \u09ae\u09be\u09b0\u09cd\u0995 \u09a6\u09bf\u09df\u09c7 \u098f\u09aa\u09cd\u09b2\u09be\u0987 \u0995\u09b0\u09c1\u09a8',
              options: const ['\u09b9\u09cd\u09af\u09be\u0981', '\u09a8\u09be'],
              value: _q4,
              onChanged: (v) => setState(() => _q4 = v),
            ),
            const SizedBox(height: 8),
            const Text(
              'Authority reference: (\u0986\u09aa\u09a8\u09bf \u0986\u09ae\u09be\u09a6\u09c7\u09b0 \u099f\u09bf\u09ae\u09c7\u09b0 \u0995\u09be\u09b0 \u09b8\u09be\u09a5\u09c7 \u0995\u09a5\u09be \u09ac\u09b2\u09c7 \u099f\u09bf\u0989\u09b6\u09a8 \u099f\u09be\u09b0 \u099c\u09a8\u09cd\u09af \u098f\u09aa\u09cd\u09b2\u09be\u0987 \u0995\u09b0\u099b\u09c7\u09a8? \u0995\u09be\u09b0\u09cb \u09b8\u09be\u09a5\u09c7 \u0995\u09a5\u09be \u09a8\u09be \u09ac\u09b2\u09b2\u09c7 Not Applicable \u09b2\u09bf\u0996\u09c1\u09a8\u0964):',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _referenceController,
              maxLines: 3,
              minLines: 2,
              decoration: const InputDecoration(
                hintText: 'Enter your authority reference...',
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _canSubmit && !_submitting ? _submit : null,
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: const Text('Confirm & Apply'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  backgroundColor: AppTheme.successColor,
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}