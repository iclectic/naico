import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/photo_store.dart';
import '../../logging.dart';
import '../../widgets/form_text_field.dart';
import '../../widgets/memory_photo.dart';
import 'photos_of_the_day_screen.dart';
import '../settings/settings_scope.dart';
import '../../clock.dart';

/// Photo of the day: one photo of something the person notices today, and
/// a short sentence about it. A few days later it comes back as a recall
/// card. Nothing is uploaded and no caption is written for them.
class DailyPhotoScreen extends StatefulWidget {
  const DailyPhotoScreen({super.key, this.photos, this.clock});

  /// Where photos are kept. Defaults to [PhotoStore.shared].
  final PhotoStore? photos;

  /// The current time. Defaults to [AppClock.now]; tests pass a fixed day.
  final DateTime Function()? clock;

  @override
  State<DailyPhotoScreen> createState() => _DailyPhotoScreenState();
}

class _DailyPhotoScreenState extends State<DailyPhotoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _note = TextEditingController();
  late final _photos = widget.photos ?? PhotoStore.shared;
  String? _imagePath;
  bool _picking = false;
  bool _saved = false;
  bool _missingPhoto = false;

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
      final replaced = _imagePath;
      setState(() {
        _imagePath = path;
        _missingPhoto = false;
      });
      if (replaced != null) await _photos.delete(replaced);
    } on Object catch (error) {
      if (!mounted) return;
      logProblem('Could not add photo of the day', error);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sorry, that photo could not be added. Please try again, or '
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
    if (!_saved && _imagePath != null) _photos.delete(_imagePath);
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final path = _imagePath;
    setState(() => _missingPhoto = path == null);
    final noteOk = _formKey.currentState!.validate();
    if (path == null || !noteOk) return;
    final added = AppScope.of(context).dailyPhotos.addToday(
      imagePath: path,
      note: _note.text,
      now: (widget.clock ?? AppClock.now)(),
    );
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (added) {
      _saved = true;
      messenger?.showSnackBar(
        const SnackBar(
          content: Text(
            'Saved. In a few days, Kinfold will ask what you photographed.',
          ),
        ),
      );
    } else {
      // Another photo was saved today in the meantime; keep that one.
      messenger?.showSnackBar(
        const SnackBar(content: Text('You have already taken today\'s photo.')),
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const big = Size(48, 56);
    return Scaffold(
      appBar: AppBar(title: const Text('Photo of the day')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          // A Column, not a lazy list, so the note keeps its error message
          // when the photo or a hint is shown above it.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Take a photo of something you notice today. In a few days, '
                  'Kinfold will ask what it was.',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Kinfold does not upload your photo.',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 16),
                if (_imagePath != null) ...[
                  MemoryPhoto.daily(
                    imagePath: _imagePath,
                    height: 220,
                    label:
                        'Your photo of the day from '
                        '${dayLabel((widget.clock ?? AppClock.now)())}',
                  ),

                  const SizedBox(height: 12),
                ],
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: big),
                  onPressed: _picking
                      ? null
                      : () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_rounded),
                  label: Text(
                    _imagePath == null ? 'Take photo' : 'Take another',
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: big),
                  onPressed: _picking
                      ? null
                      : () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded),
                  label: const Text('Choose photo'),
                ),
                if (_missingPhoto) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Please take or choose a photo first.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                FormTextField(
                  label: 'What is it, and where?',
                  controller: _note,
                  decoration: const InputDecoration(
                    hintText:
                        'For example: a robin on the fence in the back garden',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please write a few words'
                      : null,
                  maxLines: 2,
                  inputFormatters: [LengthLimitingTextInputFormatter(140)],
                ),
                const SizedBox(height: 24),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: big),
                  onPressed: _picking ? null : _save,
                  child: const Text('Save photo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The Today card for photo of the day.
class DailyPhotoCard extends StatelessWidget {
  const DailyPhotoCard({super.key, this.clock});

  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final daily = AppScope.of(context).dailyPhotos;
    return ListenableBuilder(
      listenable: daily,
      builder: (context, _) {
        final taken = daily.takenToday(now: (clock ?? AppClock.now)());
        return Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            minTileHeight: 72,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: Icon(
              taken ? Icons.check_circle_rounded : Icons.photo_camera_rounded,
              size: scaledIconSize(context, 36),
            ),
            title: Text(
              taken ? 'Photo of the day taken' : 'Photo of the day',
              style: theme.textTheme.titleLarge,
            ),
            subtitle: Text(
              taken
                  ? 'In a few days, see if you remember what it was. Tap to '
                        'see your photos.'
                  : 'Take a photo of something you notice today.',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                // Once today's photo is taken, the card opens the photos
                // taken so far.
                // Checked again on tap, in case the day changed while the
                // app was open.
                builder: (_) => daily.takenToday(now: (clock ?? AppClock.now)())
                    ? PhotosOfTheDayScreen(clock: clock)
                    : DailyPhotoScreen(clock: clock),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "Wednesday 10 June": the day a photo of the day was taken. With [now]
/// in a different year, the year is added: "Wednesday 10 June 2026".
String dayLabel(DateTime d, {DateTime? now}) =>
    '${_weekdays[d.weekday - 1]} ${d.day} '
    '${_months[d.month - 1]}'
    '${now != null && now.year != d.year ? ' ${d.year}' : ''}';

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
