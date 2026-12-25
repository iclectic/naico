import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/story.dart';
import '../../widgets/form_text_field.dart';
import '../../clock.dart';

/// "Tell today's story": a short memory with who and where. Also used to
/// correct a story already told.
///
/// Next step: record the story as a voice note and transcribe it on-device,
/// since typing is hard for many older adults.
class TellStoryScreen extends StatefulWidget {
  const TellStoryScreen({super.key, this.editing});

  /// The story being corrected. Null when telling a new one.
  ///
  /// When editing, the form starts filled in, and saving keeps the story's
  /// id and the day it was told, so its recall card keeps its schedule.
  final Story? editing;

  /// Shown at the top of the form.
  static const whichBoxesNeeded =
      'Please fill in the first two boxes. The other two are optional.';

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
  void initState() {
    super.initState();
    final s = widget.editing;
    if (s == null) return;
    _title.text = s.title;
    _text.text = s.text;
    _who.text = s.who;
    _where.text = s.where;
  }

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
    if (!_formKey.currentState!.validate()) {
      showFirstError(_formKey);
      return;
    }
    final scope = AppScope.of(context);
    // The saved story now, in case it was skipped or deleted meanwhile.
    final editing = widget.editing == null
        ? null
        : scope.stories.stories
              .where((s) => s.id == widget.editing!.id)
              .firstOrNull;
    // Deleted meanwhile: what was typed is saved as a story again rather
    // than lost.
    final restored = widget.editing != null && editing == null;
    final now = AppClock.now();
    final story = Story(
      id: editing?.id ?? now.microsecondsSinceEpoch.toString(),
      toldAt: editing?.toldAt ?? widget.editing?.toldAt ?? now,
      title: _title.text.trim(),
      text: _text.text.trim(),
      who: _who.text.trim(),
      where: _where.text.trim(),
      skipped: editing?.skipped ?? false,
    );
    if (editing == null) {
      scope.stories.add(story);
    } else {
      scope.stories.replace(story);
      // Same id, so the card keeps its schedule.
      scope.recall.sync(
        scope.memories.memories,
        scope.stories.stories,
        dailyPhotos: scope.dailyPhotos.photos,
      );
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          restored
              ? 'This story had been deleted, so it was saved again.'
              : editing == null
              ? 'Saved. Tomorrow, see how much you remember!'
              : 'Your changes are saved.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prompt = _prompts[AppClock.now().day % _prompts.length];

    Widget field(
      TextEditingController c,
      String label, {
      String? hint,
      int maxLines = 1,
      int maxLength = 80,
      bool required = true,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: FormTextField(
        label: label,
        controller: c,
        decoration: InputDecoration(
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
        validator: required ? _required : null,
        maxLines: maxLines,
        // Keeps saved data and quiz options a sensible size.
        inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.editing == null ? 'Tell today\'s story' : 'Edit your story',
        ),
      ),
      body: Form(
        key: _formKey,
        // A Column, not a lazy list: a form only checks the boxes that are
        // built, and a lazy list drops those scrolled far out of view.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Said before Save, so red boxes are not a surprise. Recall
              // cards show the title and what happened; questions about who
              // and where are only asked when they are filled in.
              Text(
                TellStoryScreen.whichBoxesNeeded,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              if (widget.editing == null) ...[
                Card(
                  color: theme.colorScheme.tertiaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.lightbulb_rounded),
                    title: const Text('Need an idea?'),
                    subtitle: Text(prompt, style: theme.textTheme.titleMedium),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              field(
                _title,
                'Give it a short title',
                hint: 'For example: Lunch with Grace',
              ),
              field(
                _text,
                'What happened?',
                hint: 'Tell it in a few sentences',
                maxLines: 5,
                maxLength: 2000,
              ),
              field(
                _who,
                'Who was there? (optional)',
                hint: 'For example: Grace',
                required: false,
              ),
              field(
                _where,
                'Where was it? (optional)',
                hint: 'For example: the café on the high street',
                required: false,
              ),
              FilledButton(
                onPressed: _save,
                child: Text(
                  widget.editing == null ? 'Save my story' : 'Save changes',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
