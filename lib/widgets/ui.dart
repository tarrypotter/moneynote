import 'package:flutter/material.dart';

/// 이 너비부터 PC 화면으로 보고 왼쪽 메뉴를 쓴다.
const double kWideWidth = 900;

/// 넓은 화면에서 내용이 끝까지 늘어나지 않게 양옆에 두는 여백.
EdgeInsets sideGap(double width, {double max = 760}) =>
    EdgeInsets.symmetric(horizontal: sideSpace(width, max: max));

/// 머리 줄 제목과 단추를 내용과 같은 줄에 맞춘다.
double sideSpace(double width, {double max = 760}) =>
    width > max ? (width - max) / 2 : 0;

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

/// 수입 금액 글자색. 밝은 화면에서도 또렷하게 보인다.
Color incomeColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF81C784)
    : const Color(0xFF1B7A33);

void showToast(BuildContext context, String text, {bool error = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: error ? TextStyle(color: scheme.onError) : null,
        ),
        backgroundColor: error ? scheme.error : null,
        behavior: SnackBarBehavior.floating,
        // 넓은 화면에서는 끝까지 늘어나지 않게
        width: MediaQuery.sizeOf(context).width >= kWideWidth ? 420 : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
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
