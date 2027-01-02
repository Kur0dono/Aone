import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/page_glow.dart';
import '../features/home/screens/home_screen.dart';
import '../features/library/screens/library_screen.dart';
import '../features/library/widgets/downloaded_tab.dart';
import '../features/player/widgets/mini_player.dart';
import '../features/search/screens/search_screen.dart';

/// The app's frame: the three tabs, the bottom bar and the mini player.
/// - tabs slide sideways in tab order (220 ms, no fade);
/// - each tab keeps its state while you're on another one;
/// - Back on Search or Library goes to Home first (or first ends a selection in the Downloaded tab).
/// Full-screen pages (Now Playing, New playlist…) are pushed with Navigator over this, so they cover the bar.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with SingleTickerProviderStateMixin {
  static const _tabs = [
    (label: 'Home', icon: Icons.home_rounded),
    (label: 'Search', icon: Icons.search_rounded),
    (label: 'Library', icon: Icons.library_music_rounded),
  ];

  // Built once and kept alive, so a tab doesn't lose its scroll position or search when you leave it.
  final _pages = const [HomeScreen(), SearchScreen(), LibraryScreen()];

  int _tab = 0;
  int _from = 0;
  late final _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  void _go(int tab) {
    if (tab == _tab) return;
    setState(() {
      _from = _tab;
      _tab = tab;
    });
    _slide.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_tab == 2 && ref.read(downloadSelectionProvider).isNotEmpty) {
          ref.read(downloadSelectionProvider.notifier).clear();
        } else {
          _go(0);
        }
      },
      child: Stack(
        children: [
          const PageGlow(), // behind the bar too
          Scaffold(
            backgroundColor: Colors.transparent,
            body: AnimatedBuilder(
              animation: _slide,
              builder: (context, _) {
                final t = Curves.fastOutSlowIn.transform(_slide.value);
                final dir = _tab > _from
                    ? 1.0
                    : -1.0; // moving right: new tab comes in from the right
                final sliding = _slide.isAnimating;
                return Stack(
                  children: [
                    for (var i = 0; i < _pages.length; i++)
                      _layer(
                        _pages[i],
                        shown: i == _tab || (sliding && i == _from),
                        dx: i == _tab ? (1 - t) * dir : -t * dir,
                      ),
                  ],
                );
              },
            ),
            bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MiniPlayer(),
                _TabBar(tabs: _tabs, selected: _tab, onSelect: _go),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A tab page: slid by [dx] screen widths, or kept alive but hidden (no drawing, no taps, no animations).
  Widget _layer(Widget page, {required bool shown, required double dx}) =>
      Offstage(
        offstage: !shown,
        child: TickerMode(
          enabled: shown,
          child: FractionalTranslation(translation: Offset(dx, 0), child: page),
        ),
      );
}

class _TabBar extends StatelessWidget {
  const _TabBar({
    required this.tabs,
    required this.selected,
    required this.onSelect,
  });
  final List<({String label, IconData icon})> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelMedium!;
    return ColoredBox(
      color: AoneColors.navBar,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              for (final (i, tab) in tabs.indexed)
                Expanded(
                  child: Semantics(
                    selected: i == selected,
                    button: true,
                    child: InkWell(
                      onTap: () => onSelect(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            Icon(
                              tab.icon,
                              color: i == selected
                                  ? Colors.white
                                  : AoneColors.faint,
                            ),
                            Text(
                              tab.label,
                              style: labelStyle.copyWith(
                                color: i == selected
                                    ? Colors.white
                                    : AoneColors.faint,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
