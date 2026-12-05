import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../protocol.dart';
import 'settings_page_model.dart';

/// B5-settings: 设置页（硬需求：服务器地址 + token 可配置并持久化）。
///
/// - 服务器地址/token：shared_preferences 持久化，保存后**重启应用生效**
///   （DsProtocolClient 在 main 里以常量初始化；改动写入后提示重启）
/// - 主题：system/light/dark
/// - B7-集成：新增「全量设置」分段，承载 B7 SettingsDeepPage（本机连接配置
///   为客户端功能，上游 Settings.tsx 无此语义，故保留旧页并同页切换）。
class SettingsPage extends StatefulWidget {
  final DsProtocolClient? client;
  final VoidCallback? onThemeChanged;
  final Widget? deepChild; // B7 SettingsDeepPage，由 pages.dart 注入
  const SettingsPage({super.key, this.client, this.onThemeChanged, this.deepChild});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _urlController = TextEditingController();
  final _tokenController = TextEditingController();
  bool _obscureToken = true;
  String _themeMode = 'dark';
  String? _savedHint;
  String? _urlError;
  int _segment = 0; // 0=连接与主题 1=全量设置(B7)

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _urlController.text = prefs.getString(kPrefHostUrl) ?? '';
      _tokenController.text = prefs.getString(kPrefToken) ?? '';
      _themeMode = prefs.getString(kPrefThemeMode) ?? 'dark';
    });
  }

  Future<void> _saveConnection() async {
    final url = normalizeHostUrl(_urlController.text);
    if (url == null) {
      setState(() => _urlError = '地址非法（需 ws://host:port 或 host:port）');
      return;
    }
    final token = _tokenController.text.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kPrefHostUrl, url);
    if (token.isEmpty) {
      await prefs.remove(kPrefToken);
    } else {
      await prefs.setString(kPrefToken, token);
    }
    if (!mounted) return;
    setState(() {
      _urlError = null;
      _savedHint = '已保存：$url${token.isEmpty ? '（无 token）' : '（token 已存）'}。重启应用后生效。';
    });
  }

  Future<void> _setTheme(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kPrefThemeMode, mode);
    setState(() => _themeMode = mode);
    widget.onThemeChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final deep = widget.deepChild;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, icon: Icon(Icons.settings_input_antenna), label: Text('连接与主题')),
              ButtonSegment(value: 1, icon: Icon(Icons.tune), label: Text('全量设置')),
            ],
            selected: {_segment},
            onSelectionChanged: (s) => setState(() => _segment = s.first),
          ),
        ),
        Expanded(
          // IndexedStack 保活：连接配置输入不因切换分段丢失。
          child: deep == null
              ? _legacyBody(scheme)
              : IndexedStack(index: _segment, children: [_legacyBody(scheme), deep]),
        ),
      ],
    );
  }

  Widget _legacyBody(ColorScheme scheme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('服务器连接', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        TextField(
          controller: _urlController,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            labelText: 'WebSocket 地址',
            hintText: 'ws://192.168.1.10:1428/api/ws',
            errorText: _urlError,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _tokenController,
          obscureText: _obscureToken,
          decoration: InputDecoration(
            labelText: 'Token（DS_WEB_TOKEN，可留空）',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(_obscureToken ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _obscureToken = !_obscureToken),
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _saveConnection, child: const Text('保存连接配置')),
        if (_savedHint != null) ...[
          const SizedBox(height: 8),
          Text(_savedHint!,
              style: TextStyle(fontSize: 12, color: scheme.primary)),
        ],
        const SizedBox(height: 24),
        Text('主题', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'system', icon: Icon(Icons.brightness_auto), label: Text('跟随系统')),
            ButtonSegment(value: 'light', icon: Icon(Icons.light_mode), label: Text('浅色')),
            ButtonSegment(value: 'dark', icon: Icon(Icons.dark_mode), label: Text('深色')),
          ],
          selected: {_themeMode},
          onSelectionChanged: (s) => _setTheme(s.first),
        ),
        const SizedBox(height: 24),
        Text('关于', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        const ListTile(
          leading: Icon(Icons.school_outlined),
          title: Text('DeepStudent Flutter 客户端'),
          subtitle: Text('v0.2.0 · WebUI WebSocket 协议（PROTOCOL_NOTES.md）\n'
              '对话 / 资源库 / 闪卡 / 音视频 / 待办 / 技能 / 数据 / 设置'),
          isThreeLine: true,
        ),
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('协议规格'),
          subtitle: const Text('端点 <host>/api/ws · token 走 query + Bearer'),
          onTap: () {},
        ),
      ],
    );
  }
}
