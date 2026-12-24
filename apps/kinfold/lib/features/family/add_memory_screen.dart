import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/family_memory.dart';

/// Form a family member fills in to share a memory.
///
/// Next steps: photo picker, and recording the caption as a voice note.
class AddMemoryScreen extends StatefulWidget {
  const AddMemoryScreen({super.key});

  @override
  State<AddMemoryScreen> createState() => _AddMemoryScreenState();
}

class _AddMemoryScreenState extends State<AddMemoryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _person = TextEditingController();
  final _relationship = TextEditingController();
  final _place = TextEditingController();
  final _year = TextEditingController();
  final _caption = TextEditingController();
  final _addedBy = TextEditingController();
  MemoryScene _scene = MemoryScene.home;

  @override
  void dispose() {
    for (final c in [
      _person,
      _relationship,
      _place,
      _year,
      _caption,
      _addedBy,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Please fill this in' : null;

  String? _validYear(String? v) {
    final year = int.tryParse(v ?? '');
    if (year == null || year < 1900 || year > DateTime.now().year) {
      return 'Enter a year between 1900 and ${DateTime.now().year}';
    }
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    AppScope.of(context).memories.add(
      FamilyMemory(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        personName: _person.text.trim(),
        relationship: _relationship.text.trim(),
        place: _place.text.trim(),
        year: int.parse(_year.text),
        caption: _caption.text.trim(),
        addedBy: _addedBy.text.trim(),
        scene: _scene,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    Widget field(
      TextEditingController c,
      String label, {
      String? hint,
      String? Function(String?)? validator,
      TextInputType? keyboard,
      int maxLines = 1,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: c,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
        validator: validator ?? _required,
        keyboardType: keyboard,
        maxLines: maxLines,
        textCapitalization: TextCapitalization.sentences,
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Add a memory')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            field(_person, 'Who is in the photo?', hint: 'Amara'),
            field(
              _relationship,
              'How are they related?',
              hint: 'your granddaughter',
            ),
            field(_place, 'Where was it?', hint: 'Brighton beach'),
            field(
              _year,
              'What year?',
              validator: _validYear,
              keyboard: TextInputType.number,
            ),
            field(
              _caption,
              'What\'s the story?',
              hint: 'What happened that day?',
              maxLines: 3,
            ),
            field(_addedBy, 'Your name'),
            Text(
              'Kind of moment',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final scene in MemoryScene.values)
                  ChoiceChip(
                    label: Text(scene.name),
                    selected: _scene == scene,
                    onSelected: (_) => setState(() => _scene = scene),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text('Save memory')),
          ],
        ),
      ),
    );
  }
}
