import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/providers.dart';
import '../../../core/theme/app_colors.dart';

/// Personal notes for a lesson, auto-saved locally as you type.
class LessonNotes extends ConsumerStatefulWidget {
  const LessonNotes({super.key, required this.lessonId});

  final String lessonId;

  @override
  ConsumerState<LessonNotes> createState() => _LessonNotesState();
}

class _LessonNotesState extends ConsumerState<LessonNotes> {
  static const _debounce = Duration(milliseconds: 600);

  late final TextEditingController _controller;
  late final NotesNotifier _notes;
  Timer? _timer;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _notes = ref.read(notesProvider.notifier);
    _controller = TextEditingController(text: ref.read(notesProvider)[widget.lessonId] ?? '');
  }

  void _onChanged(String _) {
    setState(() => _dirty = true);
    _timer?.cancel();
    _timer = Timer(_debounce, _flush);
  }

  void _flush() {
    _timer?.cancel();
    if (!_dirty) return;
    _notes.save(widget.lessonId, _controller.text);
    if (mounted) setState(() => _dirty = false);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_dirty) {
      // Never lose a note; defer so we don't mutate providers mid-unmount.
      final notes = _notes, id = widget.lessonId, text = _controller.text;
      Future.microtask(() => notes.save(id, text));
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final hasText = _controller.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _controller,
          onChanged: _onChanged,
          onTapOutside: (_) {
            FocusScope.of(context).unfocus();
            _flush();
          },
          minLines: 3,
          maxLines: 10,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Key ideas, questions, how you would apply this at work…',
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              _dirty ? Icons.edit_outlined : Icons.cloud_done_outlined,
              size: 14,
              color: _dirty ? AppColors.amber : AppColors.emerald,
            ),
            const SizedBox(width: 6),
            Text(
              _dirty ? 'Saving…' : (hasText ? 'Saved on this device' : 'Notes stay on this device'),
              style: t.labelSmall,
            ),
          ],
        ),
      ],
    );
  }
}
