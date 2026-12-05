import 'package:flutter/material.dart';

import '../protocol.dart';
import 'views.dart';
import '../pages.dart';
import 'back_background.dart';
import 'app_launcher.dart';

/// Mobile shell: three-screen push-pull layout (drawer ← main view), 1:1
/// with upstream MobileSlidingLayout (right panel omitted in phase 2).
///
/// - Drawer slides from the left edge via drag or menu button; the main view
///   translates with it (push-pull, not overlay).
/// - Header (56px + safe area): back arrow / menu button priority per
///   UnifiedMobileHeader, title center-left, right actions slot.
/// - Android back button walks the stack: drawer open → close; page-level
///   back for pages with mobileBackToHome; otherwise exit.
class MobileShell extends StatefulWidget {
  final DsProtocolClient? client;
  final VoidCallback? onThemeChanged;
  const MobileShell({super.key, this.client, this.onThemeChanged});

  @override
  State<MobileShell> createState() => _MobileShellState();
}

const dsSettleDuration = Duration(milliseconds: 300);
final Curve dsSettleCurve = Curves.easeOutCubic; // ≈ cubic-bezier(0.22,1,0.36,1)

class _MobileShellState extends State<MobileShell> {
  // §7.1: drawer = container - 60px main-content peek, min 280px
  // (MobileSlidingLayout sidebarWidth='auto', mainContentPeekWidth 60).
  static const mainContentPeekWidth = 60.0;
  static const drawerMinWidth = 280.0;

  DsView currentView = DsView.chatV2;
  bool drawerOpen = false;
  double _drag = 0; // 0..1 drawer progress during gestures
  bool _dragging = false;
  // Directional page transition (upstream viewNavDirection: forward +1 / back -1).
  bool _lastNavWasBack = false;

  double get drawerWidth {
    final w = MediaQuery.sizeOf(context).width;
    return (w - mainContentPeekWidth).clamp(drawerMinWidth, w);
  }

  void openDrawer() => setState(() => drawerOpen = true);
  void closeDrawer() => setState(() => drawerOpen = false);

  void navigate(DsView view) {
    setState(() {
      _lastNavWasBack = false;
      currentView = view;
      drawerOpen = false;
    });
  }

  /// §7.2 back priority chain (androidBackCoordinator semantics):
  /// drawer (overlay) → close; view-level: non-home page → home;
  /// navigation fallback on chat-v2: moveTaskToBack (退后台，不杀进程).
  Future<bool> _onWillPop() async {
    if (drawerOpen) {
      closeDrawer();
      return false;
    }
    if (currentView.mobileBackToHome) {
      setState(() {
        _lastNavWasBack = true;
        currentView = DsView.chatV2;
      });
      return false;
    }
    // chat-v2: 退到后台而非退出（上游 native moveTaskToBack）。
    BackToBackground.moveTaskToBack();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final dw = drawerWidth; // §7.1: container − 60px peek, min 280px
    final progress = _dragging ? _drag : (drawerOpen ? 1.0 : 0.0);
    final animProgress = _dragging ? progress : progress;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final exit = await _onWillPop();
        if (exit && context.mounted) {
          Navigator.of(context, rootNavigator: true).maybePop();
        }
      },
      child: Scaffold(
        body: GestureDetector(
          // Left-edge horizontal drag opens/closes the drawer (push-pull).
          onHorizontalDragStart: (d) {
            // §7.1 axis lock + edge priority: edge starts (<=20px) always
            // engage ("随时可滑回"); elsewhere require a horizontal-dominant
            // start. Vertical-content conflicts are settled by Flutter's
            // gesture arena (vertical scrollables win vertical moves).
            final edge = d.globalPosition.dx <= 20;
            if (!edge && !drawerOpen && d.globalPosition.dx > 40) return;
            _dragging = true;
            _drag = drawerOpen ? 1.0 : 0.0;
          },
          onHorizontalDragUpdate: (d) {
            if (!_dragging) return;
            setState(() {
              _drag = (_drag + d.primaryDelta! / dw).clamp(0.0, 1.0);
            });
          },
          onHorizontalDragEnd: (d) {
            if (!_dragging) return;
            // §7.1 fling: |v| > 0.30 px/ms switches regardless of distance
            // (Flutter gives px/s; 0.30 px/ms == 300 px/s); otherwise the
            // 0.3-of-width distance threshold decides.
            final v = d.primaryVelocity ?? 0;
            final fling = v.abs() > 300;
            final pastThreshold = _drag.abs() > 0.3;
            final opened = _drag > 0;
            setState(() {
              _dragging = false;
              drawerOpen = fling
                  ? (opened || v > 0)
                  : (pastThreshold ? opened : drawerOpen);
              _drag = 0;
            });
          },
          child: Stack(children: [
            // Main view column: header + page, translated by the drawer push.
            AnimatedBuilder(
              animation: AlwaysStoppedAnimation(animProgress),
              builder: (context, _) {
                final offset = progress * dw;
                return Transform.translate(
                  offset: Offset(offset, 0),
                  child: SizedBox.expand(
                    child: Column(children: [
                      _Header(
                        view: currentView,
                        drawerOpen: drawerOpen,
                        canGoBack: currentView != DsView.chatV2,
                        onMenu: drawerOpen ? closeDrawer : openDrawer,
                        onBack: () => navigate(DsView.chatV2),
                      ),
                      Expanded(
                        child: _PageTransition(
                          back: _lastNavWasBack,
                          child: buildPage(context, currentView,
                              client: widget.client,
                              onThemeChanged: widget.onThemeChanged),
                        ),
                      ),
                    ]),
                  ),
                );
              },
            ),
            // Scrim over the main view while the drawer is open.
            IgnorePointer(
              ignoring: progress == 0,
              child: Opacity(
                opacity: progress * 0.45,
                child: Container(color: Colors.black),
              ),
            ),
            // Drawer layer (full height, left).
            Transform.translate(
              offset: Offset(-dw + dw * progress, 0),
              child: SizedBox(
                width: dw,
                height: double.infinity,
                child: Material(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  elevation: 0,
                  child: SafeArea(
                    child: SingleChildScrollView(
                      child: AppLauncher(
                        currentView: currentView,
                        onNavigate: navigate,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Unified mobile header, 56px + safe area. Button priority mirrors
/// UnifiedMobileHeader: page back arrow > menu (drawer) > global back.
class _Header extends StatelessWidget implements PreferredSizeWidget {
  final DsView view;
  final bool drawerOpen;
  final bool canGoBack;
  final VoidCallback onMenu;
  final VoidCallback onBack;

  const _Header({
    required this.view,
    required this.drawerOpen,
    required this.canGoBack,
    required this.onMenu,
    required this.onBack,
  });

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // showMenu for chat-v2 (menu button opens drawer); other pages show back.
    final showMenuButton = view == DsView.chatV2 || drawerOpen;
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: IconButton(
                icon: Icon(drawerOpen ? Icons.menu_open : (showMenuButton ? Icons.menu : Icons.arrow_back)),
                tooltip: drawerOpen ? '关闭侧边栏' : '打开侧边栏',
                onPressed: showMenuButton ? onMenu : onBack,
              ),
            ),
            Expanded(
              child: Text(
                drawerOpen ? 'DeepStudent' : view.title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // rightActions slot (pages may add actions in B2-B4).
            const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
}

/// Directional slide between pages: forward enters from right, back from left
/// (upstream viewNavDirection semantics). KeepAlive not needed for placeholders.
class _PageTransition extends StatelessWidget {
  final bool back;
  final Widget child;

  const _PageTransition({required this.back, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(back),
      tween: Tween(begin: 0, end: 1),
      duration: dsSettleDuration,
      curve: dsSettleCurve,
      builder: (context, t, child) {
        return FadeTransition(
          opacity: AlwaysStoppedAnimation(t),
          child: SlideTransition(
            position: AlwaysStoppedAnimation(Offset((1 - t) * (back ? -0.08 : 0.08), 0)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
