import 'package:flutter/material.dart';

import 'views.dart';
import 'chat_page.dart' as chat;
import 'flashcards_page.dart' as fc;
import 'learning_hub_page.dart' as hub;
import '../protocol.dart';

/// Page factory for shell views (B1 §6). chat-v2 uses the full B2 ChatPage.
Widget buildPage(BuildContext context, DsView view, {DsProtocolClient? client}) {
  if (view == DsView.chatV2) return chat.ChatPage(client: client);
  if (view == DsView.learningHub) return hub.LearningHubPage(client: client);
  if (view == DsView.flashcards) return fc.FlashcardsPage(client: client);
  return PlaceholderPage(view: view);
}

/// Placeholder page for views whose real content lands in B3-B4.
class PlaceholderPage extends StatelessWidget {
  final DsView view;
  const PlaceholderPage({super.key, required this.view});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(view.title,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: scheme.onSurface)),
          const SizedBox(height: 8),
          Text('页面内容在 B3-B4 实现', style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
