import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'client.dart';
import 'app/theme.dart';
import 'app/mobile_shell.dart';
import 'app/settings_page_model.dart';

/// Host WS endpoint override: `--dart-define=DS_HOST_URL=ws://ip:1428/api/ws`
/// and optional `DS_WEB_TOKEN`. B5-settings: 运行时可在设置页覆盖
/// （shared_preferences 持久化，优先于 dart-define 默认值）。
const hostUrlDefault = String.fromEnvironment(
  'DS_HOST_URL',
  defaultValue: 'ws://10.0.2.2:1428/api/ws',
);
const hostTokenDefault = String.fromEnvironment('DS_WEB_TOKEN', defaultValue: '');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final url = normalizeHostUrl(prefs.getString(kPrefHostUrl) ?? '') ?? hostUrlDefault;
  final token = prefs.getString(kPrefToken) ?? hostTokenDefault;
  final themeMode = switch (prefs.getString(kPrefThemeMode)) {
    'light' => ThemeMode.light,
    'system' => ThemeMode.system,
    _ => ThemeMode.dark,
  };
  runApp(DsApp(hostUrl: url, hostToken: token, initialThemeMode: themeMode));
}

class DsApp extends StatefulWidget {
  final String hostUrl;
  final String hostToken;
  final ThemeMode initialThemeMode;

  const DsApp({
    super.key,
    required this.hostUrl,
    required this.hostToken,
    required this.initialThemeMode,
  });

  @override
  State<DsApp> createState() => _DsAppState();
}

class _DsAppState extends State<DsApp> {
  late ThemeMode _themeMode = widget.initialThemeMode;

  void setThemeMode(ThemeMode mode) => setState(() => _themeMode = mode);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DeepStudent',
      debugShowCheckedModeBanner: false,
      theme: DsTheme.light(),
      darkTheme: DsTheme.dark(),
      themeMode: _themeMode,
      home: DsHome(
        hostUrl: widget.hostUrl,
        hostToken: widget.hostToken,
        onThemeChanged: () {
          // 设置页改动后由 DsHome 冒泡：读取 prefs 最新值应用
          SharedPreferences.getInstance().then((p) {
            setState(() {
              _themeMode = switch (p.getString(kPrefThemeMode)) {
                'light' => ThemeMode.light,
                'system' => ThemeMode.system,
                _ => ThemeMode.dark,
              };
            });
          });
        },
      ),
    );
  }
}

class DsHome extends StatefulWidget {
  final String hostUrl;
  final String hostToken;
  final VoidCallback? onThemeChanged;

  const DsHome({
    super.key,
    required this.hostUrl,
    required this.hostToken,
    this.onThemeChanged,
  });

  @override
  State<DsHome> createState() => _DsHomeState();
}

class _DsHomeState extends State<DsHome> {
  late final DsProtocolClient client = DsProtocolClient(
    widget.hostUrl,
    token: widget.hostToken.isEmpty ? null : widget.hostToken,
  );

  @override
  void initState() {
    super.initState();
    // Fire-and-forget connect: protocol client auto-reconnects with backoff.
    if (!kIsWeb) client.connect();
  }

  @override
  void dispose() {
    client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileShell(client: client, onThemeChanged: widget.onThemeChanged);
  }
}
