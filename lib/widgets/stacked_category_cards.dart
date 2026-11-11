import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../models/recipe.dart';
import '../theme/app_theme.dart';
import '../theme/doodle_icons.dart';

/// Orbital card arch for home categories, with an optional expanded list.
///
/// Folded: cards travel a looping horizontal cylinder (Rewamp UI
/// OrbitalCardArch geometry). Drag is 1:1; release may coast with weak
/// friction but does not snap. Auto-scrolls slowly while the stage is
/// visible on the current route.
/// Expanded: a vertical list of the same cards so every category is easy
/// to find. 展开/叠起 toggles the two layouts.
class StackedCategoryCards extends StatefulWidget {
  final List<CategoryInfo> categories;
  final Map<String, int> counts;
  final ValueChanged<CategoryInfo> onOpen;
  final bool initiallyExpanded;
  final bool autoFanOnMount;

  /// Kept for API compatibility; orbit mode does not snap-open on settle.
  final bool openOnSwipeSettle;

  /// Show 展开/叠起 control.
  final bool showExpandButton;

  /// Slow leftward auto-scroll while folded and on-screen.
  final bool autoScroll;

  const StackedCategoryCards({
    super.key,
    required this.categories,
    required this.counts,
    required this.onOpen,
    this.initiallyExpanded = false,
    this.autoFanOnMount = false,
    this.openOnSwipeSettle = false,
    this.showExpandButton = true,
    this.autoScroll = true,
  });

  @override
  State<StackedCategoryCards> createState() => _StackedCategoryCardsState();
}

class _StackedCategoryCardsState extends State<StackedCategoryCards>
    with TickerProviderStateMixin {
  static const _listCardH = 104.0;
  static const _listGap = 12.0;
  static const _headerPad = 20.0;
  static const _stageSlack = 16.0;
  static const _perspective = 1200.0;
  static const _autoSpeed = 28.0; // px/s, slower than the 50 px/s demo
  static const _rotZDeg = 7.0;
  static const _minScale = 0.85;
  static const _scaleK = 0.12;
  static const _fadeRange = 80.0;

  late bool _expanded;
  late final AnimationController _fanCtrl;
  late final AnimationController _coastCtrl;
  late final Ticker _autoTicker;

  /// Looping cylinder scroll in px (unbounded; wrapped when posing).
  double _scrollX = 0;
  bool _dragging = false;
  bool _dragMoved = false;
  double _dragStartX = 0;
  double _dragStartScroll = 0;
  Duration? _lastAutoElapsed;

  final _stageKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded && !widget.autoFanOnMount;
    _fanCtrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 680 + widget.categories.length * 32),
      value: _expanded ? 1 : 0,
    );
    _coastCtrl = AnimationController.unbounded(vsync: this)
      ..addListener(_onCoastTick);
    _autoTicker = createTicker(_onAutoTick);
    if (!_expanded && widget.autoScroll) {
      _autoTicker.start();
    }
    if (widget.autoFanOnMount) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 240));
        if (!mounted) return;
        _expand();
      });
    }
  }

  @override
  void dispose() {
    _autoTicker.dispose();
    _coastCtrl.removeListener(_onCoastTick);
    _fanCtrl.dispose();
    _coastCtrl.dispose();
    super.dispose();
  }

  void _onCoastTick() {
    if (!mounted || _dragging) return;
    setState(() => _scrollX = _coastCtrl.value);
  }

  void _onAutoTick(Duration elapsed) {
    if (!mounted || !widget.autoScroll) return;
    if (_dragging ||
        _expanded ||
        _coastCtrl.isAnimating ||
        _fanCtrl.isAnimating) {
      _lastAutoElapsed = elapsed;
      return;
    }
    if (!TickerMode.of(context)) {
      _lastAutoElapsed = elapsed;
      return;
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      _lastAutoElapsed = elapsed;
      return;
    }
    if (!_isStageOnScreen()) {
      _lastAutoElapsed = elapsed;
      return;
    }
    if (_lastAutoElapsed == null) {
      _lastAutoElapsed = elapsed;
      return;
    }
    final dt = (elapsed - _lastAutoElapsed!).inMicroseconds / 1e6;
    _lastAutoElapsed = elapsed;
    if (dt <= 0 || dt > 0.1) return;
    setState(() => _scrollX -= _autoSpeed * dt);
  }

  bool _isStageOnScreen() {
    final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return true;
    final origin = box.localToGlobal(Offset.zero);
    final rect = origin & box.size;
    final view = Offset.zero & MediaQuery.sizeOf(context);
    return rect.overlaps(view);
  }

  Duration get _expandDur =>
      Duration(milliseconds: 680 + widget.categories.length * 32);

  Duration get _collapseDur =>
      Duration(milliseconds: 780 + widget.categories.length * 36);

  void _expand() {
    if (_expanded || _fanCtrl.isAnimating) return;
    _coastCtrl.stop();
    _autoTicker.stop();
    _lastAutoElapsed = null;
    HapticFeedback.mediumImpact();
    setState(() => _expanded = true);
    _fanCtrl.animateTo(1, duration: _expandDur, curve: Curves.linear);
  }

  void _collapse() {
    if (!_expanded || _fanCtrl.isAnimating) return;
    HapticFeedback.selectionClick();
    _fanCtrl
        .animateBack(0, duration: _collapseDur, curve: Curves.linear)
        .whenComplete(() {
          if (!mounted) return;
          if (_fanCtrl.value <= 0.001) {
            setState(() => _expanded = false);
            if (widget.autoScroll && !_autoTicker.isActive) {
              _lastAutoElapsed = null;
              _autoTicker.start();
            }
          }
        });
  }

  void _toggle() => _expanded ? _collapse() : _expand();

  int get _n => widget.categories.length;

  int _paletteIndex(CategoryInfo cat) {
    final i = widget.categories.indexWhere((c) => c.id == cat.id);
    return i < 0 ? 0 : i;
  }

  void _onDragStart(DragStartDetails d) {
    if (_expanded) return;
    _dragging = true;
    _dragMoved = false;
    _coastCtrl.stop();
    _dragStartX = d.globalPosition.dx;
    _dragStartScroll = _scrollX;
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (_expanded || !_dragging) return;
    final dx = d.globalPosition.dx - _dragStartX;
    if (dx.abs() > kTouchSlop) _dragMoved = true;
    setState(() => _scrollX = _dragStartScroll + dx);
  }

  void _onDragEnd(DragEndDetails d) {
    if (_expanded) return;
    _dragging = false;
    final vx = d.velocity.pixelsPerSecond.dx;
    if (vx.abs() < 80) return;
    // Weak friction coast — no snap to a slot.
    _coastCtrl.animateWith(FrictionSimulation(0.18, _scrollX, vx));
  }

  void _onDragCancel() {
    if (!_dragging) return;
    _dragging = false;
  }

  void _onCardTap(CategoryInfo cat) {
    if (_dragMoved || _dragging) return;
    HapticFeedback.lightImpact();
    widget.onOpen(cat);
  }

  /// Tune the arch for the actual stage width. Cards stay in the
  /// 150–180 × 160–200 band; we do not apply the demo's 900-wide geomScale
  /// (that would shrink cards to ~88px).
  _OrbitGeom _geomFor(double stageW) {
    final t = ((stageW - 320) / 80).clamp(0.0, 1.0);
    final cardW = 152.0 + 16.0 * t;
    final cardH = 164.0 + 16.0 * t;
    final step = cardW + 12.0 + 8.0 * t;
    final normDivider = 170.0 + 40.0 * t;
    final posYFactor = 16.0 + 4.0 * t;
    final rotYDeg = 18.0 + 2.0 * t;
    final fadeThreshold = math.max(200.0, stageW * 0.5 + cardW * 0.12);
    final stageH = 268.0 + 28.0 * t;
    return _OrbitGeom(
      cardW: cardW,
      cardH: cardH,
      step: step,
      normDivider: normDivider,
      posYFactor: posYFactor,
      rotYDeg: rotYDeg,
      fadeThreshold: fadeThreshold,
      stageH: stageH,
    );
  }

  _CardPose _poseFor(int index, _OrbitGeom geom) {
    final n = _n;
    if (n <= 0) return _CardPose.identity;
    final total = n * geom.step;
    final basePos = index * geom.step;
    var wrapped = _scrollX % total;
    if (wrapped < 0) wrapped += total;
    var currentX = (basePos + wrapped) % total;
    if (currentX > total / 2) currentX -= total;

    final normalizedX = currentX / geom.normDivider;
    final posY = normalizedX * normalizedX * geom.posYFactor;
    final rotY = -normalizedX * geom.rotYDeg;
    final rotZ = normalizedX * _rotZDeg;
    final scale = math.max(_minScale, 1 - normalizedX.abs() * _scaleK);
    final zIndex = 50 - normalizedX.abs() * 20;
    var opacity = 1.0;
    final ax = currentX.abs();
    if (ax > geom.fadeThreshold) {
      opacity = (1 - (ax - geom.fadeThreshold) / _fadeRange).clamp(0.0, 1.0);
    }
    return _CardPose(
      posX: currentX,
      posY: posY,
      rotYDeg: rotY,
      rotZDeg: rotZ,
      scale: scale,
      zIndex: zIndex,
      opacity: opacity,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cats = widget.categories;
    final n = cats.length;
    if (n == 0) return const SizedBox.shrink();

    final expandedH = n * (_listCardH + _listGap) - _listGap;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _headerPad),
          child: Row(
            children: [
              const Text(
                '分类浏览',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const Spacer(),
              Text(
                '${cats.length} 类 · ${widget.counts.values.fold<int>(0, (a, b) => a + b)} 道',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.muted,
                ),
              ),
              if (widget.showExpandButton) ...[
                const SizedBox(width: 8),
                Material(
                  color: Colors.white,
                  elevation: 0,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: AppTheme.coral.withValues(alpha: 0.45),
                    ),
                  ),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: _toggle,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _expanded
                                ? Icons.unfold_less_rounded
                                : Icons.unfold_more_rounded,
                            size: 18,
                            color: AppTheme.coral,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _expanded ? '叠起' : '展开',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppTheme.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        AnimatedBuilder(
          animation: Listenable.merge([_fanCtrl, _coastCtrl]),
          builder: (context, _) {
            final raw = _fanCtrl.value.clamp(0.0, 1.0);
            final tFan =
                (_fanCtrl.status == AnimationStatus.reverse ||
                    (_fanCtrl.status == AnimationStatus.dismissed &&
                        !_expanded))
                ? Curves.easeOutCubic.transform(raw)
                : Curves.easeInOutCubic.transform(raw);
            return LayoutBuilder(
              builder: (context, constraints) {
                final geom = _geomFor(constraints.maxWidth);
                final collapsedH = geom.stageH + _stageSlack * 2;
                final height = collapsedH + (expandedH - collapsedH) * tFan;
                return SizedBox(
                  key: _stageKey,
                  height: height,
                  child: tFan >= 0.999
                      ? _buildList(n)
                      : tFan <= 0.001
                      ? _buildOrbit(n, geom)
                      : _buildLerp(n, geom, tFan, constraints.maxWidth),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildOrbit(int n, _OrbitGeom geom) {
    final indices = List<int>.generate(n, (i) => i);
    indices.sort((a, b) {
      final c = _poseFor(a, geom).zIndex.compareTo(_poseFor(b, geom).zIndex);
      return c != 0 ? c : a.compareTo(b);
    });

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _stageSlack),
      child: ClipRect(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: _onDragStart,
          onHorizontalDragUpdate: _onDragUpdate,
          onHorizontalDragEnd: _onDragEnd,
          onHorizontalDragCancel: _onDragCancel,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [for (final i in indices) _buildOrbitCard(i, geom)],
          ),
        ),
      ),
    );
  }

  Widget _buildOrbitCard(int index, _OrbitGeom geom) {
    final pose = _poseFor(index, geom);
    if (pose.opacity <= 0.01) return const SizedBox.shrink();
    final cat = widget.categories[index];
    final nearCenter = pose.posX.abs() < 80;
    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 1 / _perspective)
      ..translateByDouble(pose.posX, pose.posY, 0, 1)
      ..rotateY(pose.rotYDeg * math.pi / 180)
      ..rotateZ(pose.rotZDeg * math.pi / 180)
      ..scaleByDouble(pose.scale, pose.scale, pose.scale, 1);

    return Opacity(
      opacity: pose.opacity,
      child: Transform(
        alignment: Alignment.center,
        transform: matrix,
        child: SizedBox(
          width: geom.cardW,
          height: geom.cardH,
          child: GestureDetector(
            onTap: () => _onCardTap(cat),
            child: _cardBody(
              cat,
              _paletteIndex(cat),
              layoutT: 0,
              elevation: nearCenter ? 22 : 12,
              emphasize: nearCenter,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(int n) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _headerPad),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < n; i++)
            Positioned(
              top: i * (_listCardH + _listGap),
              left: 0,
              right: 0,
              height: _listCardH,
              child: GestureDetector(
                onTap: () => _onCardTap(widget.categories[i]),
                child: _cardBody(
                  widget.categories[i],
                  i,
                  layoutT: 1,
                  elevation: 10,
                  emphasize: false,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLerp(int n, _OrbitGeom geom, double t, double stageW) {
    final listLeft = _headerPad;
    final listW = math.max(stageW - _headerPad * 2, 0.0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < n; i++)
          _buildLerpCard(i, geom, t, stageW, listLeft, listW),
      ],
    );
  }

  Widget _buildLerpCard(
    int i,
    _OrbitGeom geom,
    double t,
    double stageW,
    double listLeft,
    double listW,
  ) {
    final stagger = (i / math.max(_n, 1)) * 0.18;
    final localRaw = ((t - stagger) / (1.0 - stagger).clamp(0.001, 1.0)).clamp(
      0.0,
      1.0,
    );
    final collapsing = _fanCtrl.status == AnimationStatus.reverse;
    final lt =
        (collapsing
                ? Curves.easeOutCubic.transform(localRaw)
                : Curves.easeInOutCubic.transform(localRaw))
            .clamp(0.0, 1.0);

    final pose = _poseFor(i, geom);
    final orbitCX = stageW / 2 + pose.posX;
    final orbitCY = _stageSlack + geom.stageH / 2 + pose.posY;
    final listCX = listLeft + listW / 2;
    final listCY = i * (_listCardH + _listGap) + _listCardH / 2;
    final cx = orbitCX + (listCX - orbitCX) * lt;
    final cy = orbitCY + (listCY - orbitCY) * lt;
    final w = geom.cardW + (listW - geom.cardW) * lt;
    final h = geom.cardH + (_listCardH - geom.cardH) * lt;
    final rotY = pose.rotYDeg * (1 - lt);
    final rotZ = pose.rotZDeg * (1 - lt);
    final scale = pose.scale + (1 - pose.scale) * lt;
    final opacity = pose.opacity + (1 - pose.opacity) * lt;
    final nearCenter = pose.posX.abs() < 80;

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, (1 - lt) / _perspective)
      ..rotateY(rotY * math.pi / 180)
      ..rotateZ(rotZ * math.pi / 180)
      ..scaleByDouble(scale, scale, scale, 1);

    return Positioned(
      left: cx - w / 2,
      top: cy - h / 2,
      width: w,
      height: h,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: GestureDetector(
            onTap: () => _onCardTap(widget.categories[i]),
            child: _cardBody(
              widget.categories[i],
              i,
              layoutT: lt,
              elevation: nearCenter ? 22 : 10,
              emphasize: nearCenter && lt < 0.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _cardBody(
    CategoryInfo cat,
    int paletteIndex, {
    required double layoutT,
    double elevation = 10,
    bool emphasize = false,
  }) {
    final color = categoryAccent(cat.id, paletteIndex);
    final dark = isDarkCard(color);
    final fg = dark ? Colors.white : AppTheme.navy;
    final count = widget.counts[cat.id] ?? 0;
    final blur = 10.0 + elevation * 0.5;
    final yOff = 4.0 + elevation * 0.35;

    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(
          color: AppTheme.navy.withValues(alpha: emphasize ? 0.16 : 0.08),
          width: emphasize ? 1.2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navy.withValues(alpha: 0.10 + elevation * 0.006),
            blurRadius: blur,
            offset: Offset(0, yOff),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: layoutT < 0.5
          ? _compactFace(cat, count, fg, dark)
          : _rowFace(cat, count, fg, dark),
    );
  }

  Widget _compactFace(CategoryInfo cat, int count, Color fg, bool dark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: dark ? 0.22 : 0.62),
              borderRadius: BorderRadius.circular(16),
            ),
            child: DoodleIcons.categoryIcon(cat.id, size: 40),
          ),
          const SizedBox(height: 12),
          Text(
            cat.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: fg,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$count 道',
            style: TextStyle(
              color: fg.withValues(alpha: 0.78),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowFace(CategoryInfo cat, int count, Color fg, bool dark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: dark ? 0.22 : 0.62),
              borderRadius: BorderRadius.circular(16),
            ),
            child: DoodleIcons.categoryIcon(cat.id, size: 40),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              cat.name,
              style: TextStyle(
                color: fg,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              color: fg.withValues(alpha: 0.92),
              fontSize: 32,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbitGeom {
  final double cardW;
  final double cardH;
  final double step;
  final double normDivider;
  final double posYFactor;
  final double rotYDeg;
  final double fadeThreshold;
  final double stageH;

  const _OrbitGeom({
    required this.cardW,
    required this.cardH,
    required this.step,
    required this.normDivider,
    required this.posYFactor,
    required this.rotYDeg,
    required this.fadeThreshold,
    required this.stageH,
  });
}

class _CardPose {
  final double posX;
  final double posY;
  final double rotYDeg;
  final double rotZDeg;
  final double scale;
  final double zIndex;
  final double opacity;

  const _CardPose({
    required this.posX,
    required this.posY,
    required this.rotYDeg,
    required this.rotZDeg,
    required this.scale,
    required this.zIndex,
    required this.opacity,
  });

  static const identity = _CardPose(
    posX: 0,
    posY: 0,
    rotYDeg: 0,
    rotZDeg: 0,
    scale: 1,
    zIndex: 50,
    opacity: 1,
  );
}
