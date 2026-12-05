import 'package:flutter/material.dart';

/// Canonical view ids, 1:1 with upstream CurrentView (mobile subset).
enum DsView { chatV2, learningHub, media, todo, skillsManagement, flashcards, dataManagement, notes, mindmap, practice, insights, settings, pomodoro, learningToday, chatDeep }

extension DsViewMeta on DsView {
  String get id => switch (this) {
        DsView.chatV2 => 'chat-v2',
        DsView.learningHub => 'learning-hub',
        DsView.media => 'media',
        DsView.todo => 'todo',
        DsView.skillsManagement => 'skills-management',
        DsView.flashcards => 'flashcards',
        DsView.dataManagement => 'data-management',
        DsView.notes => 'notes',
        DsView.mindmap => 'mindmap',
        DsView.practice => 'practice',
        DsView.insights => 'insights',
        DsView.settings => 'settings',
        // B7 新增（上游 navigation.ts 未注册，id 为本端命名）
        DsView.pomodoro => 'pomodoro',
        DsView.learningToday => 'learning-today',
        DsView.chatDeep => 'chat-deep',
      };

  /// Launcher label (upstream mobile.label fallback).
  String get launcherLabel => switch (this) {
        DsView.chatV2 => '会话',
        DsView.learningHub => '资源',
        DsView.media => '音视频',
        DsView.todo => '待办',
        DsView.skillsManagement => '技能',
        DsView.flashcards => '闪卡',
        DsView.dataManagement => '数据',
        DsView.notes => '笔记',
        DsView.mindmap => '导图',
        DsView.practice => '练习',
        DsView.insights => '洞察',
        DsView.settings => '设置',
        // B7 新增（上游 navigation.ts 未注册，launcher label 为本端命名）
        DsView.pomodoro => '番茄钟',
        DsView.learningToday => '今日学习',
        DsView.chatDeep => '对话检索',
      };

  String get title => switch (this) {
        DsView.chatV2 => '新会话',
        DsView.learningHub => '资源库',
        DsView.media => '音视频',
        DsView.todo => '待办',
        DsView.skillsManagement => '技能管理',
        DsView.flashcards => '闪卡',
        DsView.dataManagement => '数据管理',
        DsView.notes => '笔记',
        DsView.mindmap => '思维导图',
        DsView.practice => '练习',
        DsView.insights => '学习洞察',
        DsView.settings => '设置',
        DsView.pomodoro => '番茄钟',
        DsView.learningToday => '今日学习',
        DsView.chatDeep => '对话检索',
      };

  /// Launcher grid entries in upstream registration order (settings excluded —
  /// it lives in the drawer header gear, placement:'settings').
  static const launcherOrder = [
    DsView.chatV2,
    DsView.learningHub,
    DsView.media,
    DsView.todo,
    DsView.skillsManagement,
    DsView.flashcards,
    DsView.dataManagement,
    // B6 新增模块（上游 navigation.ts 未注册，按模块序追加 launcher 滚动区）。
    DsView.notes,
    DsView.mindmap,
    DsView.practice,
    DsView.insights,
    // B7 新增模块（上游 navigation.ts 未注册，按模块序追加 launcher 滚动区）。
    DsView.pomodoro,
    DsView.learningToday,
    DsView.chatDeep,
  ];

  /// Views whose page-level back should go home (mobileBackToHome default true;
  /// chat-v2 is false).
  bool get mobileBackToHome => this != DsView.chatV2;
}
