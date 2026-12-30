import 'dart:async';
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
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const _curve = Cubic(.32, .72, 0, 1);
  static const _height = 62.0;

  // 누르는 동안 크기를 다시 재거나 메뉴를 다시 만들지 않는다. 표시와 크기는 그림만 바꿔 움직인다.
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    value: 1,
  );
  // 0은 펼친 모양, 1은 작아진 모양
  late final _size = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: widget.shrink.small ? 1 : 0,
  );
  late final _small = CurvedAnimation(
    parent: _size,
    curve: _curve,
    reverseCurve: _curve.flipped,
  );
  late final _labels = _small.drive(
    Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: const Interval(0, .6))),
  );
  // 고른 칸 표시의 왼쪽 끝과 오른쪽 끝(칸 단위). 앞쪽 끝이 먼저 가서 물방울처럼 늘어난다.
  late (double, double) _from = _at(widget.index);
  late (double, double) _to = _from;
  final _drag = ValueNotifier<double?>(null);
  late final _pillMoves = Listenable.merge([_move, _drag]);
  Timer? _back;
  double _home = _homeBar();

  static (double, double) _at(num i) => (i.toDouble(), i + 1.0);

  (double, double) get _now {
    final drag = _drag.value;
    if (drag != null) return _at(drag);
    final right = _to.$1 >= _from.$1;
    final slow = _curve.transform(_move.value);
    final fast = _curve.transform(math.min(1, _move.value * 1.6));
    return (
      lerpDouble(_from.$1, _to.$1, right ? slow : fast)!,
      lerpDouble(_from.$2, _to.$2, right ? fast : slow)!,
    );
  }

  void _slideTo(int i, [(double, double)? from]) {
    if (from == null && _to == _at(i)) return;
    _from = from ?? _now;
    _to = _at(i);
    if (MediaQuery.disableAnimationsOf(context)) {
      _move.value = 1;
    } else {
      _move.forward(from: 0);
    }
  }

  void _resize() {
    final to = widget.shrink.small ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _size.value = to;
    } else {
      to == 1 ? _size.forward() : _size.reverse();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.shrink.addListener(_resize);
  }

  @override
  void didUpdateWidget(FloatingTabBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _back?.cancel();
      _slideTo(widget.index);
    }
  }

  @override
  void didChangeMetrics() {
    final v = _homeBar();
    if (v != _home) setState(() => _home = v);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.shrink.removeListener(_resize);
    _back?.cancel();
    _small.dispose();
    _move.dispose();
    _size.dispose();
    _drag.dispose();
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

  /// 손가락이 닿는 순간 표시가 먼저 간다. 누르지 않고 떼면 제자리로 돌아온다.
  void _press(int i) {
    _back?.cancel();
    _slideTo(i);
  }

  void _release(int ms) {
    _back?.cancel();
    _back = Timer(Duration(milliseconds: ms), () {
      if (mounted && _drag.value == null) _slideTo(widget.index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final s = Theme.of(context).colorScheme;
    final dark = s.brightness == Brightness.dark;
    final n = widget.tabs.length;
    final gap = math.max(12.0, math.max(_home, media.viewPadding.bottom) - 8);
    final keyboard = _keyboardUp(media);
    final time = media.disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 380);
    final width = math.min(media.size.width - 28, n * 88.0 + 10);

    return SizedBox(
      height: _height + gap,
      child: IgnorePointer(
        ignoring: keyboard,
        child: AnimatedSlide(
          offset: Offset(0, keyboard ? 1.3 : 0),
          duration: time,
          curve: _curve,
          child: Align(
            alignment: Alignment.bottomCenter,
            // 알약 바로 옆을 눌러도 뒤의 내용이 눌리지 않게 한다
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: () {},
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, gap),
                child: MatrixTransition(
                  animation: _small,
                  alignment: Alignment.bottomCenter,
                  onTransform: (t) =>
                      Matrix4.diagonal3Values(1 - .18 * t, 1 - .18 * t, 1),
                  child: ValueListenableBuilder(
                    valueListenable: _drag,
                    builder: (context, drag, child) => AnimatedScale(
                      scale: drag == null ? 1 : 1.025,
                      duration: time,
                      curve: _curve,
                      child: child,
                    ),
                    child: SizedBox(
                      width: width,
                      height: _height,
                      child: CustomPaint(
                        painter: _Shadow(dark),
                        child: _glass(
                          context,
                          s,
                          dark,
                          media.highContrast,
                          (width - 8) / n,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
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
    double cell,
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
            child: _items(context, s, cell),
          ),
        ),
      ),
    ),
  );

  Widget _items(BuildContext context, ColorScheme s, double cell) {
    final n = widget.tabs.length;
    double at(Offset p) => (p.dx / cell - .5).clamp(0, n - 1).toDouble();
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);
    // 그림과 글자를 합친 높이의 가운데를 맞춘다. 작아지면 그림만 가운데로 내려온다.
    final line = scaler.scale(11.5) * 1.2;
    final up = (3 + line) / 2, down = (23 + 3) / 2;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onHorizontalDragStart: (d) => _drag.value = at(d.localPosition),
      onHorizontalDragUpdate: (d) => _drag.value = at(d.localPosition),
      onHorizontalDragCancel: () => _drop(widget.index),
      onHorizontalDragEnd: (_) => _drop((_drag.value ?? widget.index).round()),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: _Pill(
                _pillMoves,
                () => _now,
                cell,
                s.primary.withValues(alpha: .15),
              ),
            ),
          ),
          for (final icons in const [true, false])
            RepaintBoundary(
              child: ExcludeSemantics(
                child: icons
                    ? MatrixTransition(
                        animation: _small,
                        onTransform: (t) =>
                            Matrix4.translationValues(0, -up * (1 - t), 0),
                        child: _row(s, scaler, true),
                      )
                    : FadeTransition(
                        opacity: _labels,
                        child: Transform.translate(
                          offset: Offset(0, down),
                          child: _row(s, scaler, false),
                        ),
                      ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < n; i++) Expanded(child: _button(s, i)),
            ],
          ),
        ],
      ),
    );
  }

  void _drop(int i) {
    final drag = _drag.value;
    if (drag == null) return;
    _back?.cancel();
    _drag.value = null;
    _slideTo(i, _at(drag));
    if (i != widget.index) _pick(i);
  }

  /// 그림만 또는 글자만 있는 한 줄.
  Widget _row(ColorScheme s, TextScaler scaler, bool icons) => Row(
    children: [
      for (final (i, (icon, iconOn, label)) in widget.tabs.indexed)
        Expanded(
          child: Center(
            child: icons
                ? MatrixTransition(
                    animation: _small,
                    onTransform: (t) =>
                        Matrix4.diagonal3Values(1 + .18 * t, 1 + .18 * t, 1),
                    child: Icon(
                      i == widget.index ? iconOn : icon,
                      size: 23,
                      color: i == widget.index ? s.primary : s.onSurfaceVariant,
                    ),
                  )
                : Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    softWrap: false,
                    textScaler: scaler,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.2,
                      letterSpacing: -.2,
                      fontWeight: i == widget.index
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: i == widget.index ? s.primary : s.onSurfaceVariant,
                    ),
                  ),
          ),
        ),
    ],
  );

  Widget _button(ColorScheme s, int i) => Semantics(
    button: true,
    selected: i == widget.index,
    label: widget.tabs[i].$3,
    onTap: () => _pick(i),
    child: ExcludeSemantics(
      child: Listener(
        onPointerDown: (e) {
          if (e.kind == PointerDeviceKind.touch) _press(i);
        },
        onPointerUp: (_) => _release(300),
        onPointerCancel: (_) => _release(0),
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
          ),
        ),
      ),
    ),
  );
}

/// 고른 칸 표시. 움직일 때 이 그림만 다시 그린다.
class _Pill extends CustomPainter {
  final (double, double) Function() at;
  final double cell;
  final Color color;
  _Pill(Listenable moves, this.at, this.cell, this.color)
    : super(repaint: moves);

  @override
  void paint(Canvas canvas, Size size) {
    final (l, r) = at();
    canvas.drawRRect(
      RRect.fromLTRBR(
        l * cell,
        0,
        math.max(l, r) * cell,
        size.height,
        Radius.circular(size.height / 2),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Pill old) => old.cell != cell || old.color != color;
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
