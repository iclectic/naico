import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/story.dart';

/// "Tell today's story": a short memory with who and where.
///
/// Next step: record the story as a voice note and transcribe it on-device,
/// since typing is hard for many older adults.
class TellStoryScreen extends StatefulWidget {
  const TellStoryScreen({super.key});

  @override
  State<TellStoryScreen> createState() => _TellStoryScreenState();
}

class _TellStoryScreenState extends State<TellStoryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _text = TextEditingController();
  final _who = TextEditingController();
  final _where = TextEditingController();

  static const _prompts = [
    'Something that made you smile today',
    'A meal you remember well',
    'Your first job',
    'A favourite place from childhood',
    'Someone who helped you once',
    'A song that takes you back',
    'A journey you made',
  ];

  @override
  void dispose() {
    for (final c in [_title, _text, _who, _where]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Please fill this in' : null;

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final now = DateTime.now();
    AppScope.of(context).stories.add(
      Story(
        id: now.microsecondsSinceEpoch.toString(),
        toldAt: now,
        title: _title.text.trim(),
        text: _text.text.trim(),
        who: _who.text.trim(),
        where: _where.text.trim(),
      ),
    );
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Saved. Tomorrow, see how much you remember!'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prompt = _prompts[DateTime.now().day % _prompts.length];

    Widget field(
      TextEditingController c,
      String label, {
      String? hint,
      int maxLines = 1,
      int maxLength = 80,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: c,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
        validator: _required,
        maxLines: maxLines,
        // Keeps saved data and quiz options a sensible size.
        inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
        textCapitalization: TextCapitalization.sentences,
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Tell today\'s story')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: theme.colorScheme.tertiaryContainer,
              child: ListTile(
                leading: const Icon(Icons.lightbulb_rounded),
                title: const Text('Need an idea?'),
                subtitle: Text(prompt, style: theme.textTheme.titleMedium),
              ),
            ),
            const SizedBox(height: 16),
            field(_title, 'Give it a short title', hint: 'Lunch with Grace'),
            field(
              _text,
              'What happened?',
              hint: 'Tell it in a few sentences',
              maxLines: 5,
              maxLength: 2000,
            ),
            field(_who, 'Who was there?', hint: 'Grace'),
            field(_where, 'Where was it?', hint: 'The café on the high street'),
            FilledButton(onPressed: _save, child: const Text('Save my story')),
          ],
        ),
      ),
    );
  }
}
