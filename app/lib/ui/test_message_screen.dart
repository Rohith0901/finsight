import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ingestion/sms_parser.dart';
import '../state/app_state.dart';

Future<void> openSmsSimulator(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => Dialog(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 520),
    child: const TestMessageScreen(),
  )),
);

/// Processes a bank message picked or pasted here exactly as if it had just
/// arrived by SMS: same parser, rules and duplicate check. For demos and for
/// testing without touching the phone's real inbox.
class TestMessageScreen extends StatefulWidget {
  const TestMessageScreen({super.key});

  @override
  State<TestMessageScreen> createState() => _TestMessageScreenState();
}

class _TestMessageScreenState extends State<TestMessageScreen> {
  final _sender = TextEditingController();
  final _body = TextEditingController();
  List<(String, String, String)> _samples = const [];
  String? _result;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _loadSamples(fillFirst: true);
  }

  Future<void> _loadSamples({bool fillFirst = false}) async {
    final samples = await context.read<AppState>().sampleMessages();
    if (!mounted) return;
    setState(() {
      _samples = samples;
      if (fillFirst && samples.isNotEmpty) _use(samples.first);
    });
  }

  void _use((String, String, String) sample) {
    _sender.text = sample.$2;
    _body.text = sample.$3;
    _result = null;
  }

  Future<void> _process() async {
    setState(() => _working = true);
    String result;
    try {
      result = await context.read<AppState>().simulateSms(_sender.text, _body.text);
    } catch (_) {
      result = 'Could not process this message. Try again.';
    }
    if (!mounted) return;
    setState(() {
      _result = result;
      _working = false;
    });
    await _loadSamples(); // fresh references and balance for the next try
  }

  @override
  void dispose() {
    _sender.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final parsed = context.read<AppState>().pipeline.parser.parse(_sender.text, _body.text);
    final transaction = parsed.outcome == Outcome.transaction;
    Widget step(String label, bool done) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Icon(done ? Icons.check_circle_outline : Icons.radio_button_unchecked,
            size: 20, color: done ? Theme.of(context).colorScheme.primary : null),
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
      ]),
    );
    return SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Simulate transaction SMS', style: t.headlineSmall),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final s in _samples)
            ActionChip(label: Text(s.$1), onPressed: _working ? null : () => setState(() => _use(s))),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _sender,
          enabled: !_working,
          onChanged: (_) => setState(() => _result = null),
          decoration: const InputDecoration(labelText: 'Sender', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _body,
          enabled: !_working,
          onChanged: (_) => setState(() => _result = null),
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(labelText: 'Bank message', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        step('Financial message detected', transaction || parsed.outcome == Outcome.balance),
        step('Amount and merchant extracted', transaction && parsed.amountPaise != null &&
            (parsed.merchantRaw?.isNotEmpty ?? false)),
        step('Transaction direction identified', transaction && parsed.direction != null),
        step('Ledger updated', _result?.startsWith('Debited') == true || _result?.startsWith('Credited') == true),
        if (_result != null) ...[
          const SizedBox(height: 8),
          Text(_result!, style: t.bodyLarge),
        ],
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
          TextButton(onPressed: _working ? null : () => Navigator.pop(context), child: const Text('Close')),
          FilledButton(
            onPressed: _working || _sender.text.trim().isEmpty || _body.text.trim().isEmpty ? null : _process,
            child: Text(_working ? 'Processing…' : 'Process transaction'),
          ),
        ]),
      ],
    ));
  }
}
