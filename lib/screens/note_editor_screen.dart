import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/note_model.dart';
import '../providers/note_provider.dart';
import '../services/local_store.dart';
import '../services/note_math.dart';
import '../widgets/ui.dart';
import 'add_expense_screen.dart';
import 'note_list_screen.dart';

/// 줄을 바꾸면 할 일 표시(☐)를 이어 준다.
class _CheckFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue v) {
    if (v.composing.isValid && !v.composing.isCollapsed) return v;
    final at = v.selection.end;
    if (v.text.length != old.text.length + 1 ||
        at < 1 ||
        v.text[at - 1] != '\n') {
      return v;
    }
    final before = v.text.substring(0, at - 1);
    final line = before.substring(before.lastIndexOf('\n') + 1);
    if (line == kBoxOff.trim() || line == kBoxOff) {
      // 빈 할 일에서 줄을 바꾸면 끝낸다
      final start = at - 1 - line.length;
      return TextEditingValue(
        text: v.text.replaceRange(start, at, ''),
        selection: TextSelection.collapsed(offset: start),
      );
    }
    if (!line.startsWith('☐') && !line.startsWith('☑')) return v;
    return TextEditingValue(
      text: v.text.replaceRange(at, at, kBoxOff),
      selection: TextSelection.collapsed(offset: at + kBoxOff.length),
    );
  }
}

class NoteEditorScreen extends StatefulWidget {
  final NoteModel? note;

  const NoteEditorScreen({super.key, this.note});

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late final _title = TextEditingController(text: widget.note?.title ?? '');
  late final _body = TextEditingController(text: widget.note?.content ?? '');
  final _bodyFocus = FocusNode();
  late bool _pinned = widget.note?.pinned ?? false;
  late int _color = widget.note?.color ?? 0;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _body.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  bool get _changed {
    final n = widget.note;
    return _title.text.trim() != (n?.title ?? '').trim() ||
        _body.text.trimRight() != (n?.content ?? '').trimRight() ||
        _pinned != (n?.pinned ?? false) ||
        _color != (n?.color ?? 0);
  }

  /// 나갈 때 저절로 저장한다.
  Future<void> _leave() async {
    if (_leaving) return;
    final p = context.read<NoteProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final old = widget.note;
    final title = _title.text.trim(), body = _body.text.trimRight();
    final empty = title.isEmpty && body.trim().isEmpty;
    try {
      if (_changed) {
        final now = DateTime.now();
        final text = old?.title != title || old?.content != body;
        if (old == null) {
          if (!empty) {
            await p.addNote(
              NoteModel(
                id: '',
                userId: kLocalUserId,
                title: title,
                content: body,
                createdAt: now,
                updatedAt: now,
                pinned: _pinned,
                color: _color,
              ),
            );
          }
        } else if (empty) {
          await p.deleteNote(old);
          toastOn(messenger, '빈 노트를 지웠어요', undo: () => p.addNote(old));
        } else {
          await p.updateNote(
            old.copyWith(
              title: title,
              content: body,
              updatedAt: text ? now : old.updatedAt,
              pinned: _pinned,
              color: _color,
            ),
          );
        }
      }
    } catch (e) {
      toastOn(messenger, '저장하지 못했어요: $e', error: true);
      return;
    }
    _pop();
  }

  void _pop() {
    if (!mounted) return;
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _delete() async {
    final p = context.read<NoteProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final n = widget.note;
    if (n != null) await p.deleteNote(n);
    _pop();
    if (n != null) {
      toastOn(messenger, '노트를 지웠어요', undo: () => p.addNote(n));
    }
  }

  /// 지금 줄에 할 일 표시를 붙이거나, 있으면 체크를 바꾼다.
  void _toggleCheck() {
    final t = _body.text;
    final at = _body.selection.isValid ? _body.selection.end : t.length;
    final start = at == 0 ? 0 : t.lastIndexOf('\n', at - 1) + 1;
    final line = t.substring(start);
    final (from, to) = line.startsWith('☐')
        ? (1, '☑')
        : line.startsWith('☑')
        ? (1, '☐')
        : (0, kBoxOff);
    _body.value = TextEditingValue(
      text: t.replaceRange(start, start + from, to),
      selection: TextSelection.collapsed(offset: at + to.length - from),
    );
    _bodyFocus.requestFocus();
  }

  /// 줄 맨 앞의 네모를 누르면 체크를 바꾼다.
  void _tapBody() {
    final at = _body.selection.end;
    if (at < 0) return;
    final t = _body.text;
    final start = at == 0 ? 0 : t.lastIndexOf('\n', at - 1) + 1;
    if (at - start > 1 || start >= t.length) return;
    final c = t[start];
    if (c != '☐' && c != '☑') return;
    _body.value = TextEditingValue(
      text: t.replaceRange(start, start + 1, c == '☐' ? '☑' : '☐'),
      selection: TextSelection.collapsed(
        offset: start + 2 > t.length ? start + 1 : start + 2,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final sum = sumNote(_body.text);
    const none = InputDecoration(
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    );
    return PopScope(
      canPop: _leaving,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: Scaffold(
        backgroundColor: _color == 0 ? null : noteColor(context, _color),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          actions: [
            IconButton(
              icon: Icon(
                _pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                color: _pinned ? s.primary : null,
              ),
              tooltip: _pinned ? '고정 풀기' : '홈에 고정',
              onPressed: () => setState(() => _pinned = !_pinned),
            ),
            IconButton(
              icon: const Icon(Icons.palette_outlined),
              tooltip: '색',
              onPressed: _pickColor,
            ),
            if (widget.note != null)
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                tooltip: '노트 삭제',
                onPressed: _delete,
              ),
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 12),
              child: TextButton(onPressed: _leave, child: const Text('완료')),
            ),
          ],
        ),
        body: SafeArea(
          child: CenterBox(
            max: 720,
            child: Column(
              children: [
                TextField(
                  autofocus: widget.note == null,
                  textInputAction: TextInputAction.next,
                  controller: _title,
                  onSubmitted: (_) => _bodyFocus.requestFocus(),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.6,
                  ),
                  decoration: none.copyWith(
                    hintText: '제목',
                    contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _body,
                    focusNode: _bodyFocus,
                    maxLines: null,
                    expands: true,
                    keyboardType: TextInputType.multiline,
                    inputFormatters: [_CheckFormatter()],
                    onTap: _tapBody,
                    textAlignVertical: TextAlignVertical.top,
                    style: const TextStyle(fontSize: 16, height: 1.65),
                    decoration: none.copyWith(
                      hintText: '내용',
                      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    ),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  decoration: BoxDecoration(
                    color: s.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: s.outlineVariant),
                  ),
                  padding: const EdgeInsets.fromLTRB(4, 4, 6, 4),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.check_box_outlined),
                        tooltip: '할 일 표시',
                        onPressed: _toggleCheck,
                      ),
                      Expanded(
                        child: sum.count == 0
                            ? Text(
                                '가격을 적으면 합계가 나와요',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: s.outline,
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '합계 ${won(context, sum.total)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -.4,
                                    ),
                                  ),
                                  if (sum.hasChecks && sum.checked > 0)
                                    Text(
                                      '체크한 것 ${won(context, sum.checked)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: s.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                      ),
                      if (sum.count > 0)
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          onPressed: () => _toExpense(sum),
                          child: const Text('지출로 적기'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toExpense(NoteSum sum) async {
    final part = sum.hasChecks && sum.checked > 0;
    await pushPage(
      context,
      AddExpenseScreen(
        name: _title.text.trim(),
        amount: part ? sum.checked : sum.total,
      ),
    );
  }

  Future<void> _pickColor() async {
    final c = await showModalBottomSheet<int>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final (i, k) in kNoteColors.indexed)
                Semantics(
                  button: true,
                  selected: i == _color,
                  label: i == 0 ? '색 없음' : '색 $i',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.pop(c, i),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == 0
                            ? Theme.of(c).colorScheme.surfaceContainerLowest
                            : k,
                        border: Border.all(
                          width: i == _color ? 3 : 1,
                          color: i == _color
                              ? Theme.of(c).colorScheme.onSurface
                              : Theme.of(c).colorScheme.outlineVariant,
                        ),
                      ),
                      child: i == 0
                          ? const Icon(Icons.block_rounded, size: 19)
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (c != null) setState(() => _color = c);
  }
}
