import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// 화면을 내리면 작아지고 올리면 다시 커지게 정한다.
class TabBarShrink extends ChangeNotifier {
  bool get small => _small;
  bool _small = false;
  double _run = 0;
  DateTime _hold = DateTime(0);

  void _set(bool v) {
    if (v == _small) return;
    _small = v;
    notifyListeners();
  }

  /// 탭을 바꾸거나 누르면 잠깐 펼친 채로 둔다.
  void open() {
    _run = 0;
    _hold = DateTime.now().add(const Duration(milliseconds: 450));
    _set(false);
  }

  bool onScroll(ScrollNotification n) {
    final m = n.metrics;
    if (n is! ScrollUpdateNotification || m.axis != Axis.vertical) return false;
    if (m.pixels < 24 || m.maxScrollExtent < 120) {
      _run = 0;
      _set(false);
      return false;
    }
    if (DateTime.now().isBefore(_hold) || m.pixels > m.maxScrollExtent - 2) {
      return false;
    }
    final d = n.scrollDelta ?? 0;
    _run = d * _run < 0 ? d : _run + d;
    if (_run > 18) {
      _set(true);
    } else if (_run < -12) {
      _set(false);
    }
    return false;
  }
}

/// 화면 아래에 떠 있는 유리 알약 메뉴.
class FloatingTabBar extends StatefulWidget {
  final List<(IconData, IconData, String)> tabs;
  final int index;
  final ValueChanged<int> onChanged;
  final TabBarShrink shrink;
  const FloatingTabBar({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
    required this.shrink,
  });

  @override
  State<FloatingTabBar> createState() => _FloatingTabBarState();
}

class _FloatingTabBarState extends State<FloatingTabBar>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _curve = Cubic(.32, .72, 0, 1);
  static const _height = 62.0;

  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );
  // 고른 칸 표시의 왼쪽 끝과 오른쪽 끝(칸 단위). 앞쪽 끝이 먼저 가서 물방울처럼 늘어난다.
  late (double, double) _from = _at(widget.index);
  late (double, double) _to = _from;
  double? _drag;
  double _home = _homeBar();

  static (double, double) _at(num i) => (i.toDouble(), i + 1.0);

  (double, double) get _now {
    final drag = _drag;
    if (drag != null) return _at(drag);
    final right = _to.$1 >= _from.$1;
    final slow = _curve.transform(_move.value);
    final fast = _curve.transform(math.min(1, _move.value * 520 / 300));
    return (
      lerpDouble(_from.$1, _to.$1, right ? slow : fast)!,
      lerpDouble(_from.$2, _to.$2, right ? fast : slow)!,
    );
  }

  void _slideTo(int i, (double, double) from) {
    _from = from;
    _to = _at(i);
    if (MediaQuery.disableAnimationsOf(context)) {
      _move.value = 1;
    } else {
      _move.forward(from: 0);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(FloatingTabBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _slideTo(widget.index, _now);
  }

  @override
  void didChangeMetrics() {
    final v = _homeBar();
    if (v != _home) setState(() => _home = v);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _move.dispose();
    super.dispose();
  }

  /// 아이폰 홈 막대 자리. Flutter가 알려 주지 않아 브라우저에 직접 묻는다.
  static double _homeBar() {
    final body = web.document.body;
    if (body == null) return 0;
    final probe = web.document.createElement('div') as web.HTMLElement;
    probe.style.cssText =
        'position:fixed;visibility:hidden;pointer-events:none;'
        'padding-bottom:env(safe-area-inset-bottom,0px)';
    body.append(probe);
    final v = web.window.getComputedStyle(probe).paddingBottom;
    probe.remove();
    return double.tryParse(v.replaceAll('px', '')) ?? 0;
  }

  double _wide = 0, _tall = 0;

  /// 키보드가 떴는지. 브라우저에 따라 여백으로 오기도, 화면이 짧아지기도 한다.
  bool _keyboardUp(MediaQueryData m) {
    if (_wide != m.size.width) {
      _wide = m.size.width;
      _tall = 0;
    }
    _tall = math.max(_tall, m.size.height);
    if (m.viewInsets.bottom > 80) return true;
    final typing =
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorStateOfType<EditableTextState>() !=
        null;
    return typing && _tall - m.size.height > 140;
  }

  void _pick(int i) {
    widget.shrink.open();
    widget.onChanged(i);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final s = Theme.of(context).colorScheme;
    final dark = s.brightness == Brightness.dark;
    final n = widget.tabs.length;
    final gap = math.max(12.0, math.max(_home, media.viewPadding.bottom) - 8);
    final keyboard = _keyboardUp(media);
    final still = media.disableAnimations;
    final time = still ? Duration.zero : const Duration(milliseconds: 380);
    final room = media.size.width - 28;

    return SizedBox(
      height: _height + gap,
      child: IgnorePointer(
        ignoring: keyboard,
        child: AnimatedSlide(
          offset: Offset(0, keyboard ? 1.3 : 0),
          duration: time,
          curve: _curve,
          child: ListenableBuilder(
            listenable: widget.shrink,
            builder: (context, _) {
              final small = widget.shrink.small;
              return Align(
                alignment: Alignment.bottomCenter,
                // 알약 바로 옆을 눌러도 뒤의 내용이 눌리지 않게 한다
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: () {},
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(12, 0, 12, gap),
                    child: AnimatedScale(
                      scale: _drag == null ? 1 : 1.025,
                      duration: time,
                      curve: _curve,
                      child: AnimatedContainer(
                        duration: time,
                        curve: _curve,
                        width: math.min(room, n * (small ? 62 : 88) + 10),
                        height: small ? 50 : _height,
                        child: CustomPaint(
                          painter: _Shadow(dark),
                          child: _glass(
                            context,
                            s,
                            dark,
                            media.highContrast,
                            small,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _glass(
    BuildContext context,
    ColorScheme s,
    bool dark,
    bool solid,
    bool small,
  ) => ClipRRect(
    borderRadius: BorderRadius.circular(_height),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
      enabled: !solid,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: s.surfaceContainerLowest.withValues(alpha: solid ? 1 : .82),
        ),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_height),
            border: Border.all(
              color: dark
                  ? Colors.white.withValues(alpha: .13)
                  : const Color(0x1A14181E),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: LayoutBuilder(
              builder: (context, box) => _items(context, s, box, small),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _items(
    BuildContext context,
    ColorScheme s,
    BoxConstraints box,
    bool small,
  ) {
    final n = widget.tabs.length;
    final cell = box.maxWidth / n;
    double at(Offset p) => (p.dx / cell - .5).clamp(0, n - 1).toDouble();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onHorizontalDragStart: (d) => setState(() => _drag = at(d.localPosition)),
      onHorizontalDragUpdate: (d) =>
          setState(() => _drag = at(d.localPosition)),
      onHorizontalDragCancel: () => _drop(widget.index),
      onHorizontalDragEnd: (_) => _drop((_drag ?? widget.index).round()),
      child: Stack(
        children: [
          AnimatedBuilder(
            animation: _move,
            builder: (context, _) {
              final (l, r) = _now;
              return Positioned(
                left: l * cell,
                width: math.max(0, r - l) * cell,
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: s.primary.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(_height),
                  ),
                ),
              );
            },
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < n; i++)
                Expanded(child: _item(context, s, i, small)),
            ],
          ),
        ],
      ),
    );
  }

  void _drop(int i) {
    final drag = _drag;
    if (drag == null) return;
    setState(() => _drag = null);
    _slideTo(i, _at(drag));
    if (i != widget.index) _pick(i);
  }

  Widget _item(BuildContext context, ColorScheme s, int i, bool small) {
    final (icon, iconOn, label) = widget.tabs[i];
    final on = i == widget.index;
    final color = on ? s.primary : s.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      onTap: () => _pick(i),
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            focusColor: s.primary.withValues(alpha: .2),
            hoverColor: s.primary.withValues(alpha: .07),
            onTap: () => _pick(i),
            onFocusChange: (v) {
              if (v) widget.shrink.open();
            },
            // 줄어드는 동안에도 넘치지 않게 글자 높이만 접는다
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(on ? iconOn : icon, size: 23, color: color),
                AnimatedSize(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? const Duration(milliseconds: 1)
                      : const Duration(milliseconds: 260),
                  curve: _curve,
                  child: small
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            softWrap: false,
                            textScaler: MediaQuery.textScalerOf(
                              context,
                            ).clamp(maxScaleFactor: 1.15),
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.2,
                              letterSpacing: -.2,
                              fontWeight: on
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: color,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 알약 바깥에만 그리는 그림자. 비치는 유리 안쪽을 어둡게 하지 않는다.
class _Shadow extends CustomPainter {
  final bool dark;
  const _Shadow(this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final pill = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect((Offset.zero & size).inflate(80))
        ..addRRect(pill),
    );
    canvas.drawRRect(
      pill.deflate(6).shift(const Offset(0, 10)),
      Paint()
        ..color = dark ? const Color(0xB3000000) : const Color(0x3D14181E)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Shadow old) => old.dark != dark;
}
