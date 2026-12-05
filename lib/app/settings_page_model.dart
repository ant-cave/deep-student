/// B5-settings: 设置模型（服务器地址/token 持久化的纯函数校验）。
library;

/// 校验并归一化 WS 地址：允许 ws://、wss://，host:port 不可空。
/// 返回 null 表示非法。
String? normalizeHostUrl(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  if (!s.startsWith('ws://') && !s.startsWith('wss://')) {
    s = 'ws://$s'; // 允许省略 scheme，默认 ws
  }
  final uri = Uri.tryParse(s);
  if (uri == null || uri.host.isEmpty) return null;
  if (!s.contains('/api/ws')) {
    // 允许只填 host:port，补默认路径
    s = s.endsWith('/') ? '${s}api/ws' : '$s/api/ws';
    final recheck = Uri.tryParse(s);
    if (recheck == null || recheck.host.isEmpty) return null;
  }
  return s;
}

/// token 校验：非空即可（DS_WEB_TOKEN 任意字符串）。
bool isValidToken(String raw) => raw.trim().isNotEmpty;

/// 设置键名（shared_preferences）。
const kPrefHostUrl = 'ds.host-url';
const kPrefToken = 'ds.web-token';
const kPrefThemeMode = 'ds.theme-mode'; // 'system' | 'light' | 'dark'
