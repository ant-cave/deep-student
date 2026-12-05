import 'package:flutter/material.dart';

import 'package:ds_flutter_client/protocol.dart';

import 'app/views.dart';
import 'app/chat_page.dart' as chat;
import 'app/flashcards_page.dart' as fc;
import 'app/learning_hub_page.dart' as hub;
import 'app/media_page.dart' as media;
import 'app/todo_page.dart' as todo;
import 'app/skills_page.dart' as skills;
import 'app/data_page.dart' as data;
import 'app/settings_page.dart' as settings;
import 'features/notes/notes_page.dart' as notes;
import 'features/mindmap/mindmap_page.dart' as mindmap;
import 'features/practice/practice_page.dart' as practice;
import 'features/insights/insights_page.dart' as insights;
import 'features/pomodoro/pomodoro_page.dart' as pomodoro;
import 'features/learning_today/learning_today_page.dart' as learning_today;
import 'features/chat_deep/chat_deep_page.dart' as chat_deep;
import 'features/pdf_deep/pdf_deep_page.dart' as pdf_deep;
import 'features/settings/settings_page.dart' as settings_deep;

/// Page factory for shell views (B1 §6). chat-v2 uses the full B2 ChatPage.
/// B5: media/todo/skills/data/settings 五个入口从占位换成真功能页。
/// B7-集成: pomodoro/learningToday/chatDeep 三入口加入；settings 改为
/// 旧页(连接/主题) + 新 SettingsDeepPage 二合一（同页分段切换，见 settings_page.dart）。
Widget buildPage(BuildContext context, DsView view, {DsProtocolClient? client,
    void Function()? onThemeChanged}) {
  if (view == DsView.chatV2) return chat.ChatPage(client: client);
  if (view == DsView.learningHub) return hub.LearningHubPage(client: client);
  if (view == DsView.flashcards) return fc.FlashcardsPage(client: client);
  if (view == DsView.media) return media.MediaPage(client: client);
  if (view == DsView.todo) return todo.TodoPage(client: client);
  if (view == DsView.skillsManagement) return skills.SkillsPage(client: client);
  if (view == DsView.dataManagement) return data.DataPage(client: client);
  if (view == DsView.notes) return notes.NotesPage(client: client);
  if (view == DsView.mindmap) return mindmap.MindmapPage(client: client!); // MindmapPage 要求非空 client
  if (view == DsView.practice) return practice.PracticePage(client: client);
  if (view == DsView.insights) return insights.InsightsPage(client: client);
  if (view == DsView.pomodoro) return pomodoro.PomodoroPage(client: client);
  if (view == DsView.learningToday) return learning_today.LearningTodayPage(client: client);
  if (view == DsView.chatDeep) return chat_deep.ChatDeepPage(client: client);
  if (view == DsView.settings) {
    return settings.SettingsPage(
      client: client,
      onThemeChanged: onThemeChanged,
      deepChild: settings_deep.SettingsDeepPage(client: client),
    );
  }
  // 不可达：所有 DsView 均已落地真页面。
  return Center(child: Text(view.title));
}
