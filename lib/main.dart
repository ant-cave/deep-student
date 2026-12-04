import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'client.dart';
import 'app/theme.dart';
import 'app/mobile_shell.dart';

/// Host WS endpoint override: `--dart-define=DS_HOST_URL=ws://ip:1428/api/ws`
/// and optional `DS_WEB_TOKEN`.
const hostUrl = String.fromEnvironment(
  'DS_HOST_URL',
  defaultValue: 'ws://10.0.2.2:1428/api/ws',
);
const hostToken = String.fromEnvironment('DS_WEB_TOKEN', defaultValue: '');

void main() {
  runApp(const DsApp());
}

class DsApp extends StatelessWidget {
  const DsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DeepStudent',
      debugShowCheckedModeBanner: false,
      theme: DsTheme.light(),
      darkTheme: DsTheme.dark(),
      themeMode: ThemeMode.dark,
      home: const DsHome(),
    );
  }
}

class DsHome extends StatefulWidget {
  const DsHome({super.key});

  @override
  State<DsHome> createState() => _DsHomeState();
}

class _DsHomeState extends State<DsHome> {
  late final DsProtocolClient client = DsProtocolClient(hostUrl, token: hostToken.isEmpty ? null : hostToken);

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
    return MobileShell();
  }
}
