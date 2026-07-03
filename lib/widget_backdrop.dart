/// A Material Design [backdrop](https://m2.material.io/components/backdrop):
/// a back layer for context and actions, and a front layer that slides over
/// it.
///
/// Adapted from the backdrop demo in the Flutter team's udacity-course
/// repository (Copyright 2018 The Chromium Authors, BSD-3-Clause) and
/// substantially rewritten.
library;

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// The minimum settle velocity, in front-layer travel distances per second,
/// applied when a drag is released with momentum.
const double _kMinFlingVelocity = 2.0;

/// How a [Backdrop] sizes its front layer.
enum FrontLayerFit {
  /// The front layer fills the backdrop below [Backdrop.openTopOffset].
  ///
  /// When open, the front layer covers the whole back layer except its top
  /// [Backdrop.openTopOffset] logical pixels.
  expand,

  /// The front layer wraps the height of its content, so when open it covers
  /// only as much of the back layer as [Backdrop.frontLayer] and the front
  /// header need. [Backdrop.openTopOffset] acts as an upper bound: the front
  /// layer never reaches closer to the top of the backdrop than that.
  ///
  /// [Backdrop.frontLayer] must have an intrinsic height for this fit to be
  /// meaningful; a widget that expands to fill its parent (for example
  /// [Center] or an unconstrained [ListView]) makes it equivalent to
  /// [expand].
  content,
}

/// Opens and closes the front layer of a [Backdrop], and reports whether it
/// is currently open.
///
/// Create one, pass it to [Backdrop.controller], and dispose it when the
/// owning widget is disposed — the [Backdrop] does not take ownership of it.
/// A controller can be attached to at most one [Backdrop] at a time.
///
/// The controller is a [ChangeNotifier]: it notifies its listeners whenever
/// [isOpen] changes, which happens as soon as the front layer starts moving
/// toward the other state (from a tap, a drag, or one of the methods below).
class BackdropController extends ChangeNotifier {
  _BackdropState? _state;

  /// Whether this controller is attached to a [Backdrop].
  ///
  /// [isOpen], [open], [close], and [toggle] must only be used while the
  /// controller is attached.
  bool get isAttached => _state != null;

  /// Whether the front layer is open, or currently animating toward open.
  bool get isOpen {
    assert(isAttached, 'BackdropController is not attached to a Backdrop.');
    return _state!._isOpen;
  }

  /// Slides the front layer up to its open position.
  void open() {
    assert(isAttached, 'BackdropController is not attached to a Backdrop.');
    _state!._open();
  }

  /// Slides the front layer down to its closed position.
  void close() {
    assert(isAttached, 'BackdropController is not attached to a Backdrop.');
    _state!._close();
  }

  /// Opens the front layer if it is closed, and closes it if it is open.
  void toggle() {
    assert(isAttached, 'BackdropController is not attached to a Backdrop.');
    _state!._toggle();
  }

  void _attach(_BackdropState state) {
    assert(_state == null, 'BackdropController is already attached to a Backdrop.');
    _state = state;
  }

  void _detach(_BackdropState state) {
    if (_state == state) _state = null;
  }

  void _notifyToggled() => notifyListeners();
}

/// A Material Design backdrop with two layers.
///
/// The [backLayer] sits behind everything and typically holds contextual
/// content or navigation. The [frontLayer] is a Material surface that slides
/// vertically over it between two states:
///
///  * **open** — the front layer is raised, covering the back layer down from
///    [openTopOffset].
///  * **closed** — the front layer rests at the bottom of the backdrop,
///    revealing the back layer. If [frontHeaderVisibleWhenClosed] is true,
///    the [frontHeader] keeps peeking above the bottom edge.
///
/// The [frontHeader] acts as the handle: tapping it toggles the front layer
/// and dragging it moves the front layer with the finger. A
/// [BackdropController] can be supplied to open and close the front layer
/// programmatically and to listen for state changes.
class Backdrop extends StatefulWidget {
  /// Creates a backdrop with the given back and front layers.
  const Backdrop({
    super.key,
    required this.backLayer,
    required this.frontLayer,
    this.frontHeader,
    this.frontHeaderHeight = 48.0,
    this.frontHeaderVisibleWhenClosed = true,
    this.frontLayerFit = FrontLayerFit.expand,
    this.openTopOffset = 64.0,
    this.useSafeArea = true,
    this.frontLayerElevation = 12.0,
    this.frontLayerBorderRadius = const BorderRadius.vertical(top: Radius.circular(16.0)),
    this.frontLayerClipBehavior = Clip.antiAlias,
    this.initiallyOpen = true,
    this.duration = const Duration(milliseconds: 450),
    this.curve = Curves.easeInOut,
    this.controller,
  })  : assert(frontHeaderHeight >= 0),
        assert(openTopOffset >= 0),
        assert(frontLayerElevation >= 0);

  /// The layer that is revealed when the front layer is closed.
  final Widget backLayer;

  /// The content of the sliding front layer, shown below the [frontHeader].
  final Widget frontLayer;

  /// The header row at the top of the front layer.
  ///
  /// It is [frontHeaderHeight] tall and acts as the front layer's handle:
  /// tapping it toggles between open and closed, and dragging it moves the
  /// front layer. If null, a Material-style drag handle is shown instead.
  ///
  /// With [useSafeArea] enabled, the header area additionally covers the
  /// bottom view padding while the backdrop is closed, and the remaining
  /// inset is exposed to this widget through [MediaQuery]. Paint backgrounds
  /// across the whole header so they run edge-to-edge, and wrap the content
  /// in a [SafeArea] to keep it above the home indicator — the default drag
  /// handle already does this. With [useSafeArea] disabled, this widget sees
  /// no bottom inset at all, so such a [SafeArea] applies no padding.
  ///
  /// To have no header at all, set [frontHeaderHeight] to 0.
  final Widget? frontHeader;

  /// The height of the header row.
  ///
  /// Setting this to 0 removes the header entirely; the front layer is then
  /// completely hidden when closed and can only be reopened through a
  /// [controller].
  final double frontHeaderHeight;

  /// Whether the [frontHeader] stays visible above the bottom edge of the
  /// backdrop while the front layer is closed.
  ///
  /// When false, the closed front layer slides completely off screen.
  final bool frontHeaderVisibleWhenClosed;

  /// How the front layer sizes itself; see [FrontLayerFit].
  final FrontLayerFit frontLayerFit;

  /// The distance from the top of the backdrop to the top of the open front
  /// layer, i.e. how much of the back layer stays visible when the front
  /// layer is open.
  ///
  /// With [FrontLayerFit.content] this is a minimum distance; the actual
  /// distance grows as the front layer's content shrinks. When [useSafeArea]
  /// is true, the effective distance is never less than the top view padding,
  /// so the [frontHeader] cannot end up under the status bar.
  final double openTopOffset;

  /// Whether the backdrop keeps the front layer clear of the top and bottom
  /// view padding.
  ///
  /// When true, the closed header area grows to cover the bottom inset (such
  /// as the home indicator area on modern iPhones), so no sliver of the
  /// front layer body shows beneath it. The package never pads the header or
  /// the content: surfaces and backgrounds run edge-to-edge, and the inset
  /// reaches both subtrees through the ambient [MediaQuery] (the header sees
  /// it only while it is near the bottom edge), so scrollables and
  /// [SafeArea] widgets inside them avoid the inset automatically.
  ///
  /// The open front layer also stops below the top view padding (the status
  /// bar and any display cutout), whatever [openTopOffset] says, so the
  /// [frontHeader] always stays reachable for closing the front layer again.
  ///
  /// Side insets are not affected; handling those remains the app's
  /// responsibility.
  final bool useSafeArea;

  /// Elevation of the front layer [Material] surface.
  final double frontLayerElevation;

  /// Border radius of the front layer [Material] surface.
  final BorderRadiusGeometry frontLayerBorderRadius;

  /// Clip behavior of the front layer [Material] surface.
  ///
  /// Keep clipping enabled when [frontLayerBorderRadius] is non-zero and child
  /// content paints a background that should stay inside the rounded corners.
  final Clip frontLayerClipBehavior;

  /// Whether the front layer starts open. Defaults to true, matching the
  /// Material guidance that the front layer is shown at rest.
  final bool initiallyOpen;

  /// How long the open/close animation runs when triggered by a tap on the
  /// header or a [BackdropController].
  ///
  /// Transitions starting partway (for example after a slow drag released
  /// without momentum) take a proportionally shorter time. Drags released
  /// with momentum settle with a physics simulation based on the release
  /// velocity instead and are not affected by this.
  final Duration duration;

  /// The easing applied to the open/close animation when triggered by a tap
  /// on the header or a [BackdropController].
  ///
  /// Like [duration], this does not apply to drags released with momentum,
  /// which settle with a physics simulation.
  final Curve curve;

  /// Opens and closes the front layer programmatically and reports its
  /// state; see [BackdropController].
  final BackdropController? controller;

  @override
  State<Backdrop> createState() => _BackdropState();
}

class _BackdropState extends State<Backdrop> with SingleTickerProviderStateMixin {
  final GlobalKey _frontLayerKey = GlobalKey(debugLabel: 'Backdrop front layer');
  late final AnimationController _animationController;
  late bool _lastReportedOpen;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: widget.duration,
      // A value of 0 means closed; a value of 1 means open.
      value: widget.initiallyOpen ? 1.0 : 0.0,
      vsync: this,
    )..addStatusListener(_handleStatusChanged);
    _lastReportedOpen = widget.initiallyOpen;
    widget.controller?._attach(this);
  }

  @override
  void didUpdateWidget(Backdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (oldWidget.duration != widget.duration) {
      _animationController.duration = widget.duration;
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _animationController.dispose();
    super.dispose();
  }

  bool get _isOpen =>
      _animationController.status == AnimationStatus.forward ||
      _animationController.status == AnimationStatus.completed;

  // animateBack (not animateTo) is required for closing so that the status
  // becomes [AnimationStatus.reverse], which _isOpen relies on.
  void _open() => _animationController.animateTo(1.0, curve: widget.curve);

  void _close() => _animationController.animateBack(0.0, curve: widget.curve);

  void _toggle() => _isOpen ? _close() : _open();

  void _handleStatusChanged(AnimationStatus status) {
    final bool isOpen = _isOpen;
    if (isOpen == _lastReportedOpen) return;
    _lastReportedOpen = isOpen;
    widget.controller?._notifyToggled();
  }

  double get _bottomInset => widget.useSafeArea ? MediaQuery.paddingOf(context).bottom : 0.0;

  /// The effective open-position offset: with [Backdrop.useSafeArea] the open
  /// front layer never reaches into the top view padding, keeping the header
  /// under the user's finger rather than under the status bar.
  double get _openTopOffset {
    final double topInset = widget.useSafeArea ? MediaQuery.paddingOf(context).top : 0.0;
    return math.max(widget.openTopOffset, topInset);
  }

  /// The height of the front layer that stays visible when closed.
  double get _closedPeekHeight => widget.frontHeaderHeight > 0.0 && widget.frontHeaderVisibleWhenClosed
      ? widget.frontHeaderHeight + _bottomInset
      : 0.0;

  /// The distance the front layer travels between closed and open, used to
  /// convert drag deltas and velocities into animation values so the front
  /// layer tracks the finger exactly.
  double get _travelDistance {
    final RenderObject? frontLayer = _frontLayerKey.currentContext?.findRenderObject();
    final double frontLayerHeight = frontLayer is RenderBox ? frontLayer.size.height : 0.0;
    return math.max(1.0, frontLayerHeight - _closedPeekHeight);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _animationController.value -= details.primaryDelta! / _travelDistance;
  }

  void _handleDragEnd(DragEndDetails details) {
    final double flingVelocity = details.velocity.pixelsPerSecond.dy / _travelDistance;
    if (flingVelocity < 0.0) {
      _animationController.fling(velocity: math.max(_kMinFlingVelocity, -flingVelocity));
    } else if (flingVelocity > 0.0) {
      _animationController.fling(velocity: math.min(-_kMinFlingVelocity, -flingVelocity));
    } else if (_animationController.value < 0.5) {
      // Released without momentum: settle to the nearest state with the
      // configured duration and curve.
      _close();
    } else {
      _open();
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = _bottomInset;

    Widget frontLayer = _FrontLayer(
      key: _frontLayerKey,
      animation: _animationController,
      header: widget.frontHeader,
      headerHeight: widget.frontHeaderHeight,
      bottomInset: bottomInset,
      fit: widget.frontLayerFit,
      onTap: _toggle,
      onVerticalDragUpdate: _handleDragUpdate,
      onVerticalDragEnd: _handleDragEnd,
      elevation: widget.frontLayerElevation,
      borderRadius: widget.frontLayerBorderRadius,
      clipBehavior: widget.frontLayerClipBehavior,
      child: widget.frontLayer,
    );
    if (widget.useSafeArea) {
      // The open front layer never extends under the status bar, so the top
      // view padding must not apply inside it. The bottom padding is left in
      // place: the surface runs edge-to-edge and the content decides how to
      // avoid the inset (scrollables and SafeArea pick it up automatically).
      frontLayer = MediaQuery.removePadding(
        context: context,
        removeTop: true,
        child: frontLayer,
      );
    }

    return ClipRect(
      child: Stack(
        children: <Widget>[
          widget.backLayer,
          CustomSingleChildLayout(
            delegate: _FrontLayerLayoutDelegate(
              animation: _animationController,
              closedPeekHeight: _closedPeekHeight,
              openTopOffset: _openTopOffset,
              fit: widget.frontLayerFit,
            ),
            child: frontLayer,
          ),
        ],
      ),
    );
  }
}

/// Lays out the front layer inside the backdrop and slides it, in pixels,
/// between its closed position (only [closedPeekHeight] visible at the
/// bottom) and its open position (its top edge at [openTopOffset], or higher
/// up for a content-sized front layer).
class _FrontLayerLayoutDelegate extends SingleChildLayoutDelegate {
  _FrontLayerLayoutDelegate({
    required this.animation,
    required this.closedPeekHeight,
    required this.openTopOffset,
    required this.fit,
  }) : super(relayout: animation);

  final Animation<double> animation;
  final double closedPeekHeight;
  final double openTopOffset;
  final FrontLayerFit fit;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final double maxHeight = math.max(0.0, constraints.maxHeight - openTopOffset);
    return switch (fit) {
      FrontLayerFit.expand => BoxConstraints.tight(Size(constraints.maxWidth, maxHeight)),
      FrontLayerFit.content => BoxConstraints(
          minWidth: constraints.maxWidth,
          maxWidth: constraints.maxWidth,
          maxHeight: maxHeight,
        ),
    };
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final double closedTop = size.height - closedPeekHeight;
    final double openTop = size.height - childSize.height;
    return Offset(0.0, lerpDouble(closedTop, openTop, animation.value)!);
  }

  @override
  bool shouldRelayout(_FrontLayerLayoutDelegate oldDelegate) =>
      animation != oldDelegate.animation ||
      closedPeekHeight != oldDelegate.closedPeekHeight ||
      openTopOffset != oldDelegate.openTopOffset ||
      fit != oldDelegate.fit;
}

/// The front layer surface: a Material with an optional header row on top of
/// the front layer content.
///
/// When [bottomInset] is nonzero, the header area grows by the inset while
/// the backdrop is closed, so it covers the home indicator area. Neither the
/// header nor the body is padded: surfaces and backgrounds run edge-to-edge,
/// and both subtrees see the inset through the ambient [MediaQuery] bottom
/// padding instead (the header's copy is animated, since the inset only
/// applies to it while it is near the bottom edge).
class _FrontLayer extends StatelessWidget {
  const _FrontLayer({
    super.key,
    required this.animation,
    required this.header,
    required this.headerHeight,
    required this.bottomInset,
    required this.fit,
    required this.onTap,
    required this.onVerticalDragUpdate,
    required this.onVerticalDragEnd,
    required this.elevation,
    required this.borderRadius,
    required this.clipBehavior,
    required this.child,
  });

  final Animation<double> animation;
  final Widget? header;
  final double headerHeight;
  final double bottomInset;
  final FrontLayerFit fit;
  final VoidCallback onTap;
  final GestureDragUpdateCallback onVerticalDragUpdate;
  final GestureDragEndCallback onVerticalDragEnd;
  final double elevation;
  final BorderRadiusGeometry borderRadius;
  final Clip clipBehavior;
  final Widget child;

  Widget _buildHeader(BuildContext context) {
    final Widget effectiveHeader = header ?? const _DragHandle();
    // The bottom MediaQuery padding inside the header is always owned by the
    // backdrop: the header travels the full backdrop height, so the ambient
    // inset is stale for most of its positions and must not leak in.
    //
    // While the backdrop closes, the header area grows by the bottom inset so
    // that at rest it also covers the home indicator area. The remaining
    // inset is exposed to the header subtree as MediaQuery padding: painted
    // backgrounds run edge-to-edge, and a SafeArea inside the header (the
    // default drag handle has one) keeps the content above the inset. When no
    // inset is managed (useSafeArea is off, or there is none), the header
    // sees a bottom padding of zero.
    final Widget sizedHeader = bottomInset > 0.0
        ? AnimatedBuilder(
            animation: animation,
            builder: (BuildContext context, Widget? headerChild) {
              final double inset = bottomInset * (1.0 - animation.value);
              final MediaQueryData mediaQuery = MediaQuery.of(context);
              return SizedBox(
                height: headerHeight + inset,
                child: MediaQuery(
                  data: mediaQuery.copyWith(
                    padding: mediaQuery.padding.copyWith(bottom: inset),
                    viewPadding: mediaQuery.viewPadding.copyWith(bottom: inset),
                  ),
                  child: headerChild!,
                ),
              );
            },
            child: effectiveHeader,
          )
        : SizedBox(
            height: headerHeight,
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: effectiveHeader,
            ),
          );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onVerticalDragUpdate: onVerticalDragUpdate,
      onVerticalDragEnd: onVerticalDragEnd,
      child: sizedHeader,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: elevation,
      borderRadius: borderRadius,
      clipBehavior: clipBehavior,
      child: Column(
        mainAxisSize: fit == FrontLayerFit.content ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (headerHeight > 0.0) _buildHeader(context),
          if (fit == FrontLayerFit.content) Flexible(child: child) else Expanded(child: child),
        ],
      ),
    );
  }
}

/// The default front header: a Material-style drag handle pill, like the one
/// on Material bottom sheets.
class _DragHandle extends StatelessWidget {
  const _DragHandle();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Center(
        child: Container(
          width: 32.0,
          height: 4.0,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(2.0),
          ),
        ),
      ),
    );
  }
}
