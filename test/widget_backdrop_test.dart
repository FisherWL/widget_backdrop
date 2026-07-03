import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:widget_backdrop/widget_backdrop.dart';

// The default test view is 800x600 logical pixels.
const double kViewHeight = 600.0;
const double kHeaderHeight = 48.0;

const Key kBodyKey = Key('front layer body');

Widget buildBackdrop({
  BackdropController? controller,
  bool initiallyOpen = false,
  FrontLayerFit fit = FrontLayerFit.expand,
  bool frontHeaderVisibleWhenClosed = true,
  double openTopOffset = 0.0,
  double bottomPadding = 0.0,
  double topPadding = 0.0,
  bool useSafeArea = true,
  double frontHeaderHeight = kHeaderHeight,
  Widget? frontHeader = const Text('Grip'),
  Widget frontLayer = const SizedBox(key: kBodyKey, height: 100.0),
  double frontLayerElevation = 12.0,
  BorderRadiusGeometry frontLayerBorderRadius = const BorderRadius.vertical(top: Radius.circular(16.0)),
  Clip frontLayerClipBehavior = Clip.antiAlias,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(padding: EdgeInsets.only(bottom: bottomPadding, top: topPadding)),
      child: Backdrop(
        controller: controller,
        initiallyOpen: initiallyOpen,
        frontHeaderVisibleWhenClosed: frontHeaderVisibleWhenClosed,
        frontLayerFit: fit,
        openTopOffset: openTopOffset,
        useSafeArea: useSafeArea,
        backLayer: const ColoredBox(color: Colors.blueGrey),
        frontHeader: frontHeader,
        frontHeaderHeight: frontHeaderHeight,
        frontLayerElevation: frontLayerElevation,
        frontLayerBorderRadius: frontLayerBorderRadius,
        frontLayerClipBehavior: frontLayerClipBehavior,
        frontLayer: frontLayer,
      ),
    ),
  );
}

/// The y coordinate of the front layer's top edge, which coincides with the
/// top of the header.
double frontLayerTop(WidgetTester tester) => tester.getTopLeft(find.text('Grip')).dy;

void main() {
  testWidgets('closed front layer peeks by the header height', (WidgetTester tester) async {
    await tester.pumpWidget(buildBackdrop());
    expect(frontLayerTop(tester), kViewHeight - kHeaderHeight);
  });

  testWidgets('front layer material shape is configurable', (WidgetTester tester) async {
    const BorderRadius borderRadius = BorderRadius.vertical(top: Radius.circular(28.0));
    await tester.pumpWidget(buildBackdrop(
      frontLayerElevation: 4.0,
      frontLayerBorderRadius: borderRadius,
      frontLayerClipBehavior: Clip.hardEdge,
    ));

    final Iterable<Material> materials = tester.widgetList<Material>(find.byType(Material));
    final Material frontLayerMaterial = materials.firstWhere((Material material) {
      return material.child is Column;
    });

    expect(frontLayerMaterial.elevation, 4.0);
    expect(frontLayerMaterial.borderRadius, borderRadius);
    expect(frontLayerMaterial.clipBehavior, Clip.hardEdge);
  });

  testWidgets('drag follows the finger exactly', (WidgetTester tester) async {
    await tester.pumpWidget(buildBackdrop());

    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('Grip')));
    // The first move consumes the touch slop, so only measure from here on.
    await gesture.moveBy(const Offset(0.0, -50.0));
    await tester.pump();
    final double topAfterFirstMove = frontLayerTop(tester);

    await gesture.moveBy(const Offset(0.0, -100.0));
    await tester.pump();
    expect(frontLayerTop(tester), topAfterFirstMove - 100.0);

    await gesture.moveBy(const Offset(0.0, 30.0));
    await tester.pump();
    expect(frontLayerTop(tester), topAfterFirstMove - 70.0);

    // Released before the midpoint with no velocity: settles back closed.
    await gesture.up();
    await tester.pumpAndSettle();
    expect(frontLayerTop(tester), kViewHeight - kHeaderHeight);
  });

  testWidgets('drag past the midpoint settles open', (WidgetTester tester) async {
    await tester.pumpWidget(buildBackdrop());

    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('Grip')));
    // The first move is consumed by gesture acceptance; the second one drags
    // the front layer well past the midpoint of its travel distance.
    await gesture.moveBy(const Offset(0.0, -50.0));
    await gesture.moveBy(const Offset(0.0, -350.0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    // Fully open with FrontLayerFit.expand and openTopOffset 0.
    expect(frontLayerTop(tester), 0.0);
  });

  testWidgets('tapping the header toggles the front layer', (WidgetTester tester) async {
    await tester.pumpWidget(buildBackdrop());

    await tester.tap(find.text('Grip'));
    await tester.pumpAndSettle();
    expect(frontLayerTop(tester), 0.0);

    await tester.tap(find.text('Grip'));
    await tester.pumpAndSettle();
    expect(frontLayerTop(tester), kViewHeight - kHeaderHeight);
  });

  testWidgets('controller opens, closes, and notifies', (WidgetTester tester) async {
    final BackdropController controller = BackdropController();
    addTearDown(controller.dispose);
    int notifications = 0;
    controller.addListener(() => notifications++);

    await tester.pumpWidget(buildBackdrop(controller: controller));
    expect(controller.isAttached, isTrue);
    expect(controller.isOpen, isFalse);

    controller.open();
    expect(controller.isOpen, isTrue);
    expect(notifications, 1);
    await tester.pumpAndSettle();
    expect(frontLayerTop(tester), 0.0);
    expect(notifications, 1);

    controller.close();
    expect(controller.isOpen, isFalse);
    expect(notifications, 2);
    await tester.pumpAndSettle();
    expect(frontLayerTop(tester), kViewHeight - kHeaderHeight);

    controller.toggle();
    expect(controller.isOpen, isTrue);
    expect(notifications, 3);

    await tester.pumpWidget(const SizedBox());
    expect(controller.isAttached, isFalse);
  });

  testWidgets('openTopOffset keeps part of the back layer visible when open', (WidgetTester tester) async {
    await tester.pumpWidget(buildBackdrop(initiallyOpen: true, openTopOffset: 40.0));
    expect(frontLayerTop(tester), 40.0);
  });

  testWidgets('FrontLayerFit.content sizes the front layer to its child', (WidgetTester tester) async {
    await tester.pumpWidget(buildBackdrop(fit: FrontLayerFit.content));
    expect(frontLayerTop(tester), kViewHeight - kHeaderHeight);

    await tester.tap(find.text('Grip'));
    await tester.pumpAndSettle();
    expect(frontLayerTop(tester), kViewHeight - kHeaderHeight - 100.0);
    expect(tester.getBottomLeft(find.byKey(kBodyKey)).dy, kViewHeight);
  });

  testWidgets('null frontHeader shows a default drag handle that toggles', (WidgetTester tester) async {
    await tester.pumpWidget(buildBackdrop(frontHeader: null));

    // Closed: the header area still peeks by its height, so the body starts
    // exactly at the bottom edge.
    expect(tester.getTopLeft(find.byKey(kBodyKey)).dy, kViewHeight);

    // Tapping the handle area opens the front layer.
    await tester.tapAt(const Offset(400.0, kViewHeight - kHeaderHeight / 2));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(kBodyKey)).dy, kHeaderHeight);
  });

  testWidgets('frontHeaderHeight of 0 removes the header entirely', (WidgetTester tester) async {
    final BackdropController controller = BackdropController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(buildBackdrop(controller: controller, frontHeaderHeight: 0.0));

    // Closed: nothing peeks; the front layer is completely off screen.
    expect(tester.getTopLeft(find.byKey(kBodyKey)).dy, kViewHeight);

    controller.open();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(kBodyKey)).dy, 0.0);
  });

  testWidgets('hidden front header slides completely off screen when closed', (WidgetTester tester) async {
    await tester.pumpWidget(buildBackdrop(frontHeaderVisibleWhenClosed: false));
    expect(frontLayerTop(tester), kViewHeight);
  });

  testWidgets('useSafeArea keeps the open front layer below the top inset', (WidgetTester tester) async {
    const double topInset = 59.0;
    await tester.pumpWidget(buildBackdrop(initiallyOpen: true, topPadding: topInset));
    expect(frontLayerTop(tester), topInset);

    // An explicit openTopOffset larger than the inset wins.
    await tester.pumpWidget(buildBackdrop(initiallyOpen: true, topPadding: topInset, openTopOffset: 100.0));
    expect(frontLayerTop(tester), 100.0);

    // Opting out of safe area handling restores the raw offset.
    await tester.pumpWidget(buildBackdrop(initiallyOpen: true, topPadding: topInset, useSafeArea: false));
    expect(frontLayerTop(tester), 0.0);
  });

  testWidgets('useSafeArea keeps the closed header content above the bottom inset', (WidgetTester tester) async {
    const double inset = 34.0;
    await tester.pumpWidget(buildBackdrop(
      bottomPadding: inset,
      frontHeader: const SafeArea(child: Text('Grip')),
    ));

    // Closed: the header area peeks by its height plus the inset; a SafeArea
    // inside the header sees the inset through MediaQuery and keeps the
    // content in the part above it.
    expect(frontLayerTop(tester), kViewHeight - kHeaderHeight - inset);
    expect(tester.getSize(find.text('Grip')).height, kHeaderHeight);

    // Open: the header returns to its plain height and the content surface
    // runs edge-to-edge.
    await tester.tap(find.text('Grip'));
    await tester.pumpAndSettle();
    expect(frontLayerTop(tester), 0.0);
    expect(tester.getSize(find.text('Grip')).height, kHeaderHeight);
    expect(tester.getBottomLeft(find.byKey(kBodyKey)).dy, kViewHeight);
  });

  testWidgets('closed header area includes the bottom inset for edge-to-edge backgrounds', (WidgetTester tester) async {
    const double inset = 34.0;
    await tester.pumpWidget(buildBackdrop(bottomPadding: inset));

    // Closed: a plain header widget is given the full area including the
    // inset, so anything it paints runs edge-to-edge.
    expect(tester.getSize(find.text('Grip')).height, kHeaderHeight + inset);

    // Open: the header area shrinks back to its configured height.
    await tester.tap(find.text('Grip'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.text('Grip')).height, kHeaderHeight);
  });

  testWidgets('ambient bottom inset does not leak into the header when useSafeArea is off',
      (WidgetTester tester) async {
    const double inset = 34.0;
    // No frontHeader, so the default drag handle (the only Container in the
    // tree) is used; its SafeArea must see a bottom padding of zero and keep
    // the pill centered in the header instead of pushed toward its top.
    await tester.pumpWidget(buildBackdrop(bottomPadding: inset, useSafeArea: false, frontHeader: null));
    expect(tester.getCenter(find.byType(Container)).dy, kViewHeight - kHeaderHeight / 2.0);
  });

  testWidgets('useSafeArea hands the insets to the front layer content via MediaQuery', (WidgetTester tester) async {
    const double bottomInset = 34.0;
    const double topInset = 59.0;
    await tester.pumpWidget(buildBackdrop(
      initiallyOpen: true,
      bottomPadding: bottomInset,
      topPadding: topInset,
      frontLayer: const SafeArea(child: SizedBox.expand(key: kBodyKey)),
    ));

    // A SafeArea inside the content sees the bottom inset through MediaQuery
    // and keeps the content above the home indicator, while the surface
    // itself stays edge-to-edge. The top padding is removed for the front
    // layer subtree (the open front layer already stops below it), so the
    // SafeArea must not apply it again below the header.
    expect(tester.getTopLeft(find.byKey(kBodyKey)).dy, topInset + kHeaderHeight);
    expect(tester.getBottomLeft(find.byKey(kBodyKey)).dy, kViewHeight - bottomInset);
  });
}
