import 'package:flutter/material.dart';
import 'package:native_glass_kit/native_glass_kit.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  bool _isDark = false;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'native_glass_kit',
    theme: ThemeData(brightness: _isDark ? Brightness.dark : Brightness.light),
    // Tell the glass which theme the app is in, once.
    builder: (context, child) =>
        GlassTheme(brightness: Theme.of(context).brightness, child: child!),
    home: Gallery(
      isDark: _isDark,
      onDarkChanged: (value) => setState(() => _isDark = value),
    ),
  );
}

class Gallery extends StatefulWidget {
  const Gallery({super.key, required this.isDark, required this.onDarkChanged});

  final bool isDark;
  final ValueChanged<bool> onDarkChanged;

  @override
  State<Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<Gallery> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    // Lets the page run under the tab bar, so the glass has a backdrop.
    extendBody: true,
    body: Stack(
      children: [
        const Positioned.fill(child: _Backdrop()),
        SafeArea(
          bottom: false,
          child: switch (_tab) {
            0 => const _Surfaces(),
            1 => _Controls(
              isDark: widget.isDark,
              onDarkChanged: widget.onDarkChanged,
            ),
            _ => const _Search(),
          },
        ),
      ],
    ),
    bottomNavigationBar: GlassTabBar(
      selectedIndex: _tab,
      onTap: (index) => setState(() => _tab = index),
      tabs: const [
        GlassTab(
          label: 'Glass',
          icon: GlassIcon.symbol('square.on.square', fallback: Icons.layers),
        ),
        GlassTab(
          label: 'Controls',
          icon: GlassIcon.symbol('slider.horizontal.3', fallback: Icons.tune),
          badge: '3',
        ),
        GlassTab(
          label: 'Search',
          icon: GlassIcon.symbol('magnifyingglass', fallback: Icons.search),
        ),
      ],
      action: GlassTabAction(
        icon: const Icon(Icons.add),
        semanticLabel: 'Open a sheet',
        onPressed: () => showGlassSheet<void>(
          context: context,
          builder: (context) => Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: [
                const Text('Flutter content on native glass.'),
                GlassButton(
                  prominent: true,
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Surfaces extends StatefulWidget {
  const _Surfaces();

  @override
  State<_Surfaces> createState() => _SurfacesState();
}

class _SurfacesState extends State<_Surfaces> {
  bool _isApart = true;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 32,
      children: [
        LiquidGlass(
          shape: GlassShape.rounded(28),
          child: const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Any widget goes on the glass'),
          ),
        ),
        const LiquidGlass(
          style: GlassStyle.clear,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Text('Clear glass', style: TextStyle(color: Colors.white)),
          ),
        ),
        // One native view, whose pieces flow together when they get close.
        GlassGroup(
          spacing: 24,
          child: TweenAnimationBuilder(
            tween: Tween<double>(end: _isApart ? 40 : 4),
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOut,
            builder: (context, gap, _) => Row(
              mainAxisSize: MainAxisSize.min,
              spacing: gap,
              children: [
                for (final (icon, label) in const [
                  (Icons.skip_previous, 'Previous'),
                  (Icons.play_arrow, 'Play'),
                  (Icons.skip_next, 'Next'),
                ])
                  GlassButton.icon(
                    size: 56,
                    semanticLabel: label,
                    onPressed: () => setState(() => _isApart = !_isApart),
                    icon: Icon(icon),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Controls extends StatefulWidget {
  const _Controls({required this.isDark, required this.onDarkChanged});

  final bool isDark;
  final ValueChanged<bool> onDarkChanged;

  @override
  State<_Controls> createState() => _ControlsState();
}

class _ControlsState extends State<_Controls> {
  double _level = 0.4;
  int _range = 0;
  String _sort = 'Name';

  Future<void> _delete(BuildContext button) async {
    final choice = await showGlassActionSheet<String>(
      context: context,
      anchor: button,
      actions: const [
        GlassAction(
          'Delete',
          value: 'deleted',
          style: GlassActionStyle.destructive,
        ),
        GlassAction('Cancel', style: GlassActionStyle.cancel),
      ],
    );
    if (choice == null || !mounted) return;
    await showGlassAlert<void>(
      context: context,
      title: 'Photo $choice',
      actions: const [GlassAction('OK')],
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: GlassSwitch(
          value: widget.isDark,
          onChanged: widget.onDarkChanged,
          semanticLabel: 'Dark theme',
        ),
      ),
      const SizedBox(height: 24),
      GlassSlider(
        value: _level,
        onChanged: (value) => setState(() => _level = value),
        semanticLabel: 'Level',
      ),
      const SizedBox(height: 24),
      GlassSegmentedControl(
        segments: const [
          GlassSegment('Day'),
          GlassSegment('Week'),
          GlassSegment('Month'),
        ],
        selectedIndex: _range,
        onChanged: (index) => setState(() => _range = index),
      ),
      const SizedBox(height: 24),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          GlassMenuButton(
            label: _sort,
            icon: const GlassIcon.symbol(
              'arrow.up.arrow.down',
              fallback: Icons.swap_vert,
            ),
            entries: [
              for (final name in ['Name', 'Date', 'Size'])
                GlassMenuItem(
                  label: name,
                  isChecked: name == _sort,
                  onSelected: () => setState(() => _sort = name),
                ),
            ],
          ),
          Builder(
            builder: (button) => GlassButton(
              onPressed: () => _delete(button),
              child: const Text('Delete'),
            ),
          ),
        ],
      ),
    ],
  );
}

class _Search extends StatefulWidget {
  const _Search();

  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  String _query = '';

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      spacing: 24,
      children: [
        GlassSearchBar(
          placeholder: 'Search',
          showsCancelButton: true,
          onChanged: (text) => setState(() => _query = text),
        ),
        if (_query.isNotEmpty) Text('Looking for “$_query”'),
      ],
    ),
  );
}

/// Something colorful for the glass to bend.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: SweepGradient(
        center: Alignment(0.3, -0.4),
        colors: [
          Color(0xFFFF9A56),
          Color(0xFFE0457B),
          Color(0xFF5B5BD6),
          Color(0xFF12A5BF),
          Color(0xFF7BCB7F),
          Color(0xFFFF9A56),
        ],
      ),
    ),
  );
}
