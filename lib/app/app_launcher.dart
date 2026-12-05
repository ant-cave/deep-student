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
            // §7.3: grid gap 2px (upstream gap-[2px])
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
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
        DsView.notes => Icons.edit_note_outlined,
        DsView.mindmap => Icons.account_tree_outlined,
        DsView.practice => Icons.quiz_outlined,
        DsView.insights => Icons.insights_outlined,
        DsView.pomodoro => Icons.timer_outlined,
        DsView.learningToday => Icons.today_outlined,
        DsView.chatDeep => Icons.manage_search_outlined,
        DsView.settings => Icons.settings_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12), // §7.3 rounded-xl
      child: Container(
        constraints: const BoxConstraints(minHeight: 56), // §7.3 min-h 56px
        decoration: BoxDecoration(
          // §7.3 active: bg primary/0.14 + inset ring primary/0.28
          color: selected ? scheme.primary.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: selected
              ? Border.all(color: scheme.primary.withValues(alpha: 0.28), width: 1)
              : null,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_icon, size: 22, color: selected ? scheme.primary : scheme.onSurfaceVariant),
            const SizedBox(height: 6),
            Text(
              view.launcherLabel,
              style: TextStyle(
                fontSize: 12, // §7.3 text-xs
                fontWeight: FontWeight.w500,
                color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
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
