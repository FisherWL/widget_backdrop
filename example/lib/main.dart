import 'package:flutter/material.dart';
import 'package:widget_backdrop/widget_backdrop.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Backdrop Example',
      home: BackdropExample(),
    );
  }
}

class BackdropExample extends StatefulWidget {
  const BackdropExample({super.key});

  @override
  State<BackdropExample> createState() => _BackdropExampleState();
}

class _BackdropExampleState extends State<BackdropExample> {
  final BackdropController _controller = BackdropController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Backdrop Example'),
        backgroundColor: Colors.blue,
        actions: [
          // The app bar sits outside the Backdrop subtree, so it drives the
          // backdrop through the shared controller. An action that only
          // calls the controller needs no rebuild mechanism.
          IconButton(
            tooltip: 'Toggle front layer',
            icon: const Icon(Icons.swap_vert),
            onPressed: _controller.toggle,
          ),
        ],
      ),
      body: Backdrop(
        controller: _controller,
        // useSafeArea: false,
        backLayer: ColoredBox(
          color: colors.primaryContainer,
          child: Center(
            // The controller notifies whenever the front layer opens or closes.
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Front layer is ${_controller.isOpen ? 'open' : 'closed'}'),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: _controller.toggle,
                    child: Text(_controller.isOpen ? 'Close front layer' : 'Open front layer'),
                  ),
                ],
              ),
            ),
          ),
        ),
        // frontHeader: const Center(child: Text('Tap or drag me')),
        // With FrontLayerFit.content the front layer wraps this child's
        // height, so give it an intrinsic height (a widget that expands to
        // fill its parent, like Center, would cover the whole backdrop).
        frontLayer: Container(
          height: 160,
          color: Colors.orange,
          child: Center(
            child: Text('Front layer content', textAlign: TextAlign.center),
          ),
        ),
        // frontLayerFit: FrontLayerFit.content,
        // curve: Curves.bounceInOut,
        // duration: const Duration(milliseconds: 3500),
        // The orange runs edge-to-edge (the closed header area also covers
        // the home indicator); the SafeArea reads the inset from MediaQuery
        // and keeps the label above it.
        // frontHeader: Container(
        //   color: Colors.orangeAccent,
        //   child: const SafeArea(top: false, child: Center(child: Text('Tap or drag me'))),
        // ),
        // If you opt out (false), no space is reserved for the home
        // indicator and the closed header sits behind it; the header sees no
        // bottom inset, so a SafeArea inside it applies no padding.
        useSafeArea: false,
      ),
    );
  }
}
