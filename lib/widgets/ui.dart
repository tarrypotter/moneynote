import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/category_model.dart';
import '../providers/book_provider.dart';
import '../providers/expense_provider.dart';

/// 이 너비부터 왼쪽에 메뉴를 둔다. 낮은 화면(가로로 든 폰)은 더 일찍.
const double kRailWidth = 840;

/// 이 너비부터 PC 화면으로 보고 메뉴 이름까지 펼친다.
const double kWideWidth = 1100;

/// 내용을 두 칸으로 나누는 너비.
const double kTwoCols = 640;

bool useRail(BuildContext c) {
  final z = MediaQuery.sizeOf(c);
  return z.width >= kRailWidth || (z.width >= 560 && z.height < 480);
}

/// 넓은 화면에서 내용이 끝까지 늘어나지 않게 양옆에 두는 여백.
EdgeInsets sideGap(double width, {double max = 1040}) =>
    EdgeInsets.symmetric(horizontal: sideSpace(width, max: max));

double sideSpace(double width, {double max = 1040}) =>
    width > max ? (width - max) / 2 : 0;

/// 목록 맨 아래 여백. 떠 있는 메뉴와 '적기' 단추에 마지막 줄이 가리지 않게 한다.
double endSpace(BuildContext c) => 100 + MediaQuery.paddingOf(c).bottom;

/// 넓은 화면에서 가운데로 모은다. 좁은 화면에서는 그대로다.
class CenterBox extends StatelessWidget {
  final Widget child;
  final double max;
  const CenterBox({super.key, required this.child, this.max = 760});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Padding(
      padding: sideGap(box.maxWidth, max: max),
      child: child,
    ),
  );
}

final _comma = NumberFormat('#,###', 'ko_KR');

String comma(num n) => _comma.format(n.round());

/// '1.2만'처럼 짧게.
String shortWon(num n) {
  final v = n.round();
  if (v < 1000) return '$v';
  if (v < 10000) return '${_trim(v / 1000)}천';
  final m = v / 10000;
  return m >= 100 ? '${comma(m)}만' : '${_trim(m)}만';
}

String _trim(double v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// 금액 가리기가 켜져 있으면 숫자 대신 점.
String won(BuildContext c, num n, {String sign = ''}) =>
    c.watch<BookProvider>().hide ? '•••' : '$sign${comma(n)}원';
String wonShort(BuildContext c, num n) =>
    c.watch<BookProvider>().hide ? '•' : shortWon(n);

/// 수입 금액 글자색. 밝은 화면에서도 또렷하게 보인다.
Color incomeColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF7CCFA6)
    : const Color(0xFF1B7350);

/// 어두운 화면에서는 분류 색을 조금 밝힌다.
Color catColor(BuildContext c, ExpenseCategory k) =>
    Theme.of(c).brightness == Brightness.dark
    ? Color.lerp(k.color, Colors.white, .22)!
    : k.color;

class CategoryIcon extends StatelessWidget {
  final ExpenseCategory category;
  final double size;
  final bool filled;
  const CategoryIcon(
    this.category, {
    super.key,
    this.size = 40,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = catColor(context, category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: filled ? category.color : c.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(size * .34),
      ),
      child: Icon(
        category.icon,
        size: size * .5,
        color: filled ? Colors.white : c,
      ),
    );
  }
}

/// 내용을 담는 흰 판.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Material(
      color: color ?? s.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: s.outlineVariant.withValues(alpha: .7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final String? note;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(
    this.text, {
    super.key,
    this.note,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 0, 2),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.3,
                ),
              ),
            ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  note!,
                  style: TextStyle(fontSize: 13, color: s.onSurfaceVariant),
                ),
              ),
            if (action != null)
              TextButton(onPressed: onAction, child: Text(action!)),
          ],
        ),
      ),
    );
  }
}

class EmptyBox extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? sub;
  final String? action;
  final VoidCallback? onAction;
  const EmptyBox({
    super.key,
    required this.icon,
    required this.text,
    this.sub,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: s.primaryContainer,
              borderRadius: BorderRadius.circular(19),
            ),
            child: Icon(icon, color: s.primary, size: 27),
          ),
          const SizedBox(height: 14),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(
              sub!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: s.onSurfaceVariant),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}

/// 막대 하나. [mark]는 오늘 위치.
class Gauge extends StatelessWidget {
  final double value;
  final double? mark;
  final Color color;
  final double height;
  const Gauge({
    super.key,
    required this.value,
    required this.color,
    this.mark,
    this.height = 9,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        height: height + 6,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Container(
              height: height,
              decoration: BoxDecoration(
                color: s.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => Container(
                height: height,
                width: box.maxWidth * v,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
            if (mark != null)
              Positioned(
                left: (box.maxWidth - 2) * mark!.clamp(0, 1),
                top: 0,
                bottom: 0,
                child: Container(
                  width: 2,
                  decoration: BoxDecoration(
                    color: s.onSurface.withValues(alpha: .55),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// ‹ 12월 › 이번 달
class MonthBar extends StatelessWidget {
  final Widget? trailing;
  const MonthBar({super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final x = context.watch<ExpenseProvider>();
    final m = x.selectedMonth;
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded),
            tooltip: '이전 달',
            onPressed: () => x.moveMonth(-1),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              foregroundColor: Theme.of(context).colorScheme.onSurface,
            ),
            onPressed: () async {
              final p = await pickMonth(context, m);
              if (p != null) x.changeMonth(p);
            },
            child: Text(
              m.year == DateTime.now().year
                  ? '${m.month}월'
                  : '${m.year}년 ${m.month}월',
              style: const TextStyle(fontSize: 17, letterSpacing: -.4),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded),
            tooltip: '다음 달',
            onPressed: () => x.moveMonth(1),
          ),
          if (!x.isThisMonth)
            TextButton(
              onPressed: () => x.changeMonth(DateTime.now()),
              child: const Text('이번 달'),
            ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// 옆으로 밀어 달 넘기기.
class MonthSwipe extends StatelessWidget {
  final Widget child;
  final void Function(int by)? onMove;
  const MonthSwipe({super.key, required this.child, this.onMove});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onHorizontalDragEnd: (d) {
      final v = d.primaryVelocity ?? 0;
      if (v.abs() < 350) return;
      final by = v < 0 ? 1 : -1;
      if (onMove != null) {
        onMove!(by);
      } else {
        context.read<ExpenseProvider>().moveMonth(by);
      }
    },
    child: child,
  );
}

void showToast(
  BuildContext context,
  String text, {
  bool error = false,
  VoidCallback? undo,
}) => toastOn(ScaffoldMessenger.of(context), text, error: error, undo: undo);

/// 화면을 닫은 뒤에도 띄울 수 있게 메신저로 띄운다.
void toastOn(
  ScaffoldMessengerState messenger,
  String text, {
  bool error = false,
  VoidCallback? undo,
  String undoLabel = '취소',
}) {
  final scheme = Theme.of(messenger.context).colorScheme;
  final dark = scheme.brightness == Brightness.dark;
  final wide = MediaQuery.sizeOf(messenger.context).width >= 560;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: error ? scheme.onError : Colors.white,
          ),
        ),
        backgroundColor: error
            ? scheme.error
            : dark
            ? const Color(0xFF3A3746)
            : const Color(0xFF2A2735),
        behavior: SnackBarBehavior.floating,
        duration: Duration(milliseconds: undo == null ? 2200 : 5000),
        persist: false,
        width: wide ? 420 : null,
        action: undo == null
            ? null
            : SnackBarAction(
                label: undoLabel,
                textColor: const Color(0xFFCDBFFA),
                onPressed: undo,
              ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
}

Future<T?> pushPage<T>(BuildContext c, Widget page) {
  // 떠 있던 알림이 새 화면의 저장 단추를 가리지 않게 내린다
  ScaffoldMessenger.of(c).hideCurrentSnackBar();
  return Navigator.push<T>(c, MaterialPageRoute(builder: (_) => page));
}

/// 달 고르기. 날짜 달력 대신 1월부터 12월까지 바로 누른다.
Future<DateTime?> pickMonth(BuildContext context, DateTime selected) {
  var year = selected.year;
  return showDialog<DateTime>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(12, 16, 12, 4),
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded),
              tooltip: '이전 해',
              onPressed: year > 2020 ? () => setState(() => year--) : null,
            ),
            Text(
              '$year년',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded),
              tooltip: '다음 해',
              onPressed: () => setState(() => year++),
            ),
          ],
        ),
        content: SizedBox(
          width: 280,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var row = 0; row < 4; row++)
                Row(
                  children: [
                    for (var m = row * 3 + 1; m <= row * 3 + 3; m++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: _MonthButton(
                            month: m,
                            selected:
                                year == selected.year && m == selected.month,
                            onTap: () =>
                                Navigator.pop(context, DateTime(year, m)),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              final now = DateTime.now();
              Navigator.pop(context, DateTime(now.year, now.month));
            },
            child: const Text('이번 달'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
        ],
      ),
    ),
  );
}

class _MonthButton extends StatelessWidget {
  final int month;
  final bool selected;
  final VoidCallback onTap;
  const _MonthButton({
    required this.month,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(46)),
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    final label = Text('$month월');
    return selected
        ? FilledButton(onPressed: onTap, style: style, child: label)
        : TextButton(onPressed: onTap, style: style, child: label);
  }
}
