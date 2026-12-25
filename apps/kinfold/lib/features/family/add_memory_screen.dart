import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../clock.dart';
import '../../data/family_memory.dart';
import '../../data/photo_store.dart';
import '../../logging.dart';
import '../../widgets/form_text_field.dart';
import '../../widgets/memory_photo.dart';

/// Form a family member fills in to share a memory, or to correct one
/// already shared.
///
/// Next step: record the caption as a voice note.
class AddMemoryScreen extends StatefulWidget {
  const AddMemoryScreen({super.key, this.photos, this.editing});

  /// Where photos are kept. Defaults to [PhotoStore.shared].
  final PhotoStore? photos;

  /// The memory being corrected. Null when adding a new one.
  ///
  /// When editing, the form starts filled in, and saving keeps the memory's
  /// id, so its recall cards keep their schedule.
  final FamilyMemory? editing;

  /// Shown at the top of the form.
  static const whichBoxesNeeded =
      'Only "Who is in the photo?" is needed. The other boxes are optional.';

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
  late final _photos = widget.photos ?? PhotoStore.shared;
  String? _imagePath;
  bool _picking = false;
  bool _saved = false;

  /// The photo the memory had before editing. It is the family's saved
  /// photo, so it is only deleted once a replacement is saved.
  String? get _originalPath => widget.editing?.imagePath;

  bool get _editing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final m = widget.editing;
    if (m == null) return;
    _person.text = m.personName;
    _relationship.text = m.relationship;
    _place.text = m.place;
    _year.text = m.year > 0 ? '${m.year}' : '';
    _caption.text = m.caption;
    _addedBy.text = m.addedBy;
    _scene = m.scene;
    _imagePath = m.imagePath;
  }

  var _filledName = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A new photo is most often added by the person using Kinfold, so
    // their name is filled in; anyone else can change it.
    if (_filledName || _editing) return;
    _filledName = true;
    _addedBy.text = AppScope.of(context).profile.name?.trim() ?? '';
  }

  /// Deletes a copy this screen picked, never the memory's saved photo.
  Future<void> _deletePicked(String? path) async {
    if (path == null || path == _originalPath) return;
    await _photos.delete(path);
  }

  Future<void> _pickPhoto(ImageSource source) async {
    setState(() => _picking = true);
    try {
      final path = await _photos.pick(source);
      if (path == null) return;
      if (!mounted) {
        // The screen was closed while picking: nothing will use the copy.
        await _photos.delete(path);
        return;
      }
      // A photo picked earlier on this screen was never saved with a
      // memory. The memory's saved photo is kept until Save.
      final replaced = _imagePath;
      setState(() => _imagePath = path);
      await _deletePicked(replaced);
    } on Object catch (error) {
      if (!mounted) return;
      logProblem('Could not add photo', error);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sorry, that photo could not be added. Please try another, or '
            'check that Kinfold may use your photos or camera.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  void dispose() {
    // Leaving without saving: remove the copy made of the picked photo.
    if (!_saved) _deletePicked(_imagePath);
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

  static String? _optional(String? _) => null;

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Please fill this in' : null;

  /// The year is optional, but when given it must be a real one.
  String? _validYear(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    final year = int.tryParse(v.trim());
    if (year == null || year < 1900 || year > AppClock.now().year) {
      return 'Enter a year between 1900 and ${AppClock.now().year}';
    }
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      showFirstError(_formKey);
      return;
    }
    final scope = AppScope.of(context);
    // Read the saved memory now, not when this page opened: it may have
    // been rested, or removed, in the meantime.
    final editing = widget.editing == null
        ? null
        : scope.memories.memories
              .where((m) => m.id == widget.editing!.id)
              .firstOrNull;
    if (widget.editing != null && editing == null) {
      // Removed meanwhile. Not saved, so a newly picked photo is cleaned up
      // when this page closes.
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'This family photo was removed, so nothing was changed.',
          ),
        ),
      );
      return;
    }
    _saved = true;
    final memory = FamilyMemory(
      id: editing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      personName: _person.text.trim(),
      relationship: _relationship.text.trim(),
      place: _place.text.trim(),
      year: int.tryParse(_year.text.trim()) ?? 0,
      caption: _caption.text.trim(),
      addedBy: _addedBy.text.trim(),
      scene: _scene,
      imagePath: _imagePath,
      resting: editing?.resting ?? false,
    );
    if (editing == null) {
      scope.memories.add(memory);
    } else {
      scope.memories.replace(memory);
      // Same id, so the cards keep their schedule; this only adds or
      // removes cards whose details were filled in or cleared.
      scope.recall.sync(
        scope.memories.memories,
        scope.stories.stories,
        dailyPhotos: scope.dailyPhotos.photos,
      );
      // The old photo was replaced: free its space, unless another memory
      // still shares it.
      final old = _originalPath;
      if (old != null &&
          old != _imagePath &&
          !scope.memories.memories.any((m) => m.imagePath == old)) {
        _photos.delete(old);
      }
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    Widget field(
      TextEditingController c,
      String label, {
      String? hint,
      String? Function(String?)? validator = _optional,
      TextInputType? keyboard,
      int maxLines = 1,
      int maxLength = 80,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: FormTextField(
        label: label,
        controller: c,
        decoration: InputDecoration(
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
        validator: validator,
        keyboardType: keyboard,
        maxLines: maxLines,
        // Keeps saved data and quiz options a sensible size.
        inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit this family photo' : 'Add a family photo'),
      ),
      body: Form(
        key: _formKey,
        // A Column, not a lazy list: a form only checks the boxes that are
        // built, and a lazy list drops those scrolled far out of view, so
        // at large text an empty name could otherwise be saved.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MemoryPhoto(
                height: 180,
                label: _imagePath == null
                    ? 'No photo chosen yet'
                    : 'The photo you chose',

                memory: FamilyMemory(
                  id: 'preview',
                  personName: '',
                  relationship: '',
                  place: '',
                  year: 0,
                  caption: '',
                  addedBy: '',
                  scene: _scene,
                  imagePath: _imagePath,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _picking
                          ? null
                          : () => _pickPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_rounded),
                      label: const Text('Choose photo'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _picking
                          ? null
                          : () => _pickPhoto(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_rounded),
                      label: const Text('Take photo'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                AddMemoryScreen.whichBoxesNeeded,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              field(
                _person,
                'Who is in the photo?',
                hint: 'For example: Amara',
                validator: _required,
              ),
              field(
                _relationship,
                'How are they related? (optional)',
                hint: 'For example: your granddaughter',
              ),
              field(
                _place,
                'Where was it? (optional)',
                hint: 'For example: Brighton beach',
              ),
              field(
                _year,
                'What year? (optional)',
                validator: _validYear,
                keyboard: TextInputType.number,
                maxLength: 4,
              ),
              field(
                _caption,
                'What\'s the story? (optional)',
                hint: 'What happened that day?',
                maxLines: 3,
                maxLength: 1000,
              ),
              field(_addedBy, 'Who is adding this photo? (optional)'),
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
                      // "Beach", not "beach": a label, like the others.
                      label: Text(
                        '${scene.name[0].toUpperCase()}${scene.name.substring(1)}',
                      ),
                      selected: _scene == scene,
                      onSelected: (_) => setState(() => _scene = scene),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _save,
                child: Text(_editing ? 'Save changes' : 'Save family photo'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
