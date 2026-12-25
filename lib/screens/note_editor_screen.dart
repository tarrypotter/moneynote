import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/note_model.dart';
import '../providers/note_provider.dart';
import '../services/local_store.dart';
import '../widgets/ui.dart';

class NoteEditorScreen extends StatefulWidget {
  final NoteModel? note;

  const NoteEditorScreen({super.key, this.note});

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  bool _isSaving = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.note != null) {
      _titleController.text = widget.note!.title;
      _contentController.text = widget.note!.content;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  bool get _changed =>
      _titleController.text.trim() != (widget.note?.title ?? '').trim() ||
      _contentController.text.trim() != (widget.note?.content ?? '').trim();

  /// 저장하지 않고 나가려 할 때 적던 글을 잃지 않게 묻는다.
  Future<void> _confirmLeave() async {
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('저장할까요?'),
        content: const Text('적던 내용이 아직 저장되지 않았어요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('저장 안 함'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('저장'),
          ),
        ],
      ),
    );
    if (save == null || !mounted) return;
    if (save) {
      await _saveNote();
    } else {
      _leave();
    }
  }

  void _leave() {
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _saveNote() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (title.isEmpty && content.isEmpty) {
      _leave();
      return;
    }

    setState(() => _isSaving = true);

    try {
      final noteProvider = Provider.of<NoteProvider>(context, listen: false);

      if (widget.note == null) {
        final newNote = NoteModel(
          id: '',
          userId: kLocalUserId,
          title: title,
          content: content,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await noteProvider.addNote(newNote);
      } else {
        final updatedNote = widget.note!.copyWith(
          title: title,
          content: content,
          updatedAt: DateTime.now(),
        );
        await noteProvider.updateNote(updatedNote);
      }
      if (mounted) _leave();
    } catch (e) {
      if (mounted) {
        showToast(context, '저장하지 못했어요: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: _leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_changed) {
          _confirmLeave();
        } else {
          _leave();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.note == null ? '새 노트' : '노트 수정'),
          actions: [
            if (_isSaving)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(
                  onPressed: _saveNote,
                  child: const Text('저장'),
                ),
              ),
          ],
        ),
        body: CenterBox(
          child: Column(
            children: [
              TextField(
                autofocus: widget.note == null,
                textInputAction: TextInputAction.next,
                controller: _titleController,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                decoration: const InputDecoration(
                  hintText: '제목',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _contentController,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  style: theme.textTheme.bodyLarge,
                  decoration: const InputDecoration(
                    hintText: '내용',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.fromLTRB(20, 0, 20, 20),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
