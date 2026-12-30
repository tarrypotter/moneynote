import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/note_model.dart';
import '../providers/note_provider.dart';
import '../services/note_math.dart';
import '../widgets/ui.dart';
import 'note_editor_screen.dart';

/// 노트 색. 0은 색 없음.
const kNoteColors = [
  Color(0x00000000),
  Color(0xFFE0A93B),
  Color(0xFF4FA36B),
  Color(0xFF4B8FD6),
  Color(0xFFD16D96),
  Color(0xFF8E72D6),
];

Color noteColor(BuildContext c, int i) {
  final base = Theme.of(c).colorScheme.surfaceContainerLowest;
  if (i <= 0 || i >= kNoteColors.length) return base;
  return Color.alphaBlend(
    kNoteColors[i].withValues(
      alpha: Theme.of(c).brightness == Brightness.dark ? .2 : .14,
    ),
    base,
  );
}

class NoteListScreen extends StatefulWidget {
  const NoteListScreen({super.key});

  @override
  State<NoteListScreen> createState() => _NoteListScreenState();
}

class _NoteListScreenState extends State<NoteListScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<NoteProvider>();
    final q = _query.text.trim().toLowerCase();
    final rows = p.notes
        .where((n) => '${n.title}\n${n.content}'.toLowerCase().contains(q))
        .toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(titleSpacing: 20, title: const Text('노트')),
      body: LayoutBuilder(
        builder: (context, box) {
          final side = sideSpace(box.maxWidth) + 16;
          if (p.isLoading && p.notes.isEmpty) return const SizedBox();
          if (p.notes.isEmpty) {
            return Center(
              child: SingleChildScrollView(
                child: EmptyBox(
                  icon: Icons.sticky_note_2_rounded,
                  text: '아직 노트가 없어요',
                  sub: '장보기 목록에 가격을 적으면 합계가 나와요',
                  action: '새 노트',
                  onAction: () => pushPage(context, const NoteEditorScreen()),
                ),
              ),
            );
          }
          final cols = ((box.maxWidth - side * 2) / 210).floor().clamp(1, 4);
          // 짧은 칸부터 채워 높이를 맞춘다
          final lists = List.generate(cols, (_) => <NoteModel>[]);
          final heights = List<double>.filled(cols, 0);
          for (final n in rows) {
            var k = 0;
            for (var i = 1; i < cols; i++) {
              if (heights[i] < heights[k] - 1) k = i;
            }
            lists[k].add(n);
            heights[k] +=
                90 +
                (n.content.split('\n').length.clamp(0, 7) +
                            n.content.length / 60)
                        .clamp(0, 7) *
                    20;
          }
          return ListView(
            padding: EdgeInsets.fromLTRB(side, 4, side, endSpace(context)),
            children: [
              if (p.notes.length > 5)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: _query,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: '노트 찾기',
                      isDense: true,
                      prefixIcon: const Icon(Icons.search_rounded, size: 21),
                      suffixIcon: q.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 19),
                              tooltip: '지우기',
                              onPressed: () => setState(_query.clear),
                            ),
                    ),
                  ),
                ),
              if (rows.isEmpty)
                const EmptyBox(
                  icon: Icons.search_off_rounded,
                  text: '찾는 노트가 없어요',
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, l) in lists.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        children: [
                          for (final n in l)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _NoteCard(n),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final NoteModel n;
  const _NoteCard(this.n);

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final sum = sumNote(n.content);
    final d = n.updatedAt;
    final now = DateTime.now();
    final when = DateUtils.isSameDay(d, now)
        ? DateFormat('HH:mm').format(d)
        : DateFormat(d.year == now.year ? 'M월 d일' : 'yyyy.M.d').format(d);
    return Panel(
      color: noteColor(context, n.color),
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
      onTap: () => pushPage(context, NoteEditorScreen(note: n)),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (n.title.isNotEmpty)
              Text(
                n.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.3,
                ),
              ),
            if (n.content.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: n.title.isEmpty ? 0 : 4),
                child: Text(
                  n.content,
                  maxLines: 7,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: s.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (n.pinned)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Icon(
                      Icons.push_pin_rounded,
                      size: 14,
                      color: s.primary,
                    ),
                  ),
                Expanded(
                  child: Text(
                    when,
                    style: TextStyle(fontSize: 12, color: s.outline),
                  ),
                ),
                if (sum.count > 1)
                  Text(
                    won(context, sum.total),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
