import 'package:flutter/material.dart';

import 'views.dart';

/// Drawer chrome: brand row + settings gear (head), then the 2x3 launcher
/// grid (MobileSidebarNavigation default form). 1:1 with upstream structure.
class AppLauncher extends StatelessWidget {
  final DsView currentView;
  final void Function(DsView view) onNavigate;

  const AppLauncher({super.key, required this.currentView, required this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Brand row: logo + title left, settings gear right (fixed head).
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.school, size: 18, color: scheme.onPrimary),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'DeepStudent',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -0.4),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: '设置',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => onNavigate(DsView.settings),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        // Launcher grid: 3 columns, upstream launcher order.
        Padding(
          padding: const EdgeInsets.all(12),
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.15,
            children: [
              for (final view in DsViewMeta.launcherOrder)
                _LauncherTile(
                  view: view,
                  selected: view == currentView,
                  onTap: () => onNavigate(view),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LauncherTile extends StatelessWidget {
  final DsView view;
  final bool selected;
  final VoidCallback onTap;

  const _LauncherTile({required this.view, required this.selected, required this.onTap});

  IconData get _icon => switch (view) {
        DsView.chatV2 => Icons.chat_bubble_outline,
        DsView.learningHub => Icons.menu_book_outlined,
        DsView.media => Icons.play_circle_outline,
        DsView.todo => Icons.check_circle_outline,
        DsView.skillsManagement => Icons.auto_awesome_outlined,
        DsView.flashcards => Icons.style_outlined,
        DsView.dataManagement => Icons.storage_outlined,
        DsView.settings => Icons.settings_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer.withValues(alpha: 0.5) : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_icon, size: 26, color: selected ? scheme.primary : scheme.onSurfaceVariant),
            const SizedBox(height: 6),
            Text(
              view.launcherLabel,
              style: TextStyle(
                fontSize: 12,
                color: selected ? scheme.primary : scheme.onSurface,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
