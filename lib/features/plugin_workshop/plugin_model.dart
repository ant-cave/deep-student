// plugin_model.dart — 插件工坊数据模型 + 协议解析
// 协议出处（上游只读精读）:
// - contracts/ipc/F1-kernel.json:
//   plugin_list() -> PluginInfo[]
//   plugin_get_status(id) -> PluginStatusSnapshot
//   plugin_set_enabled(id, enabled) -> null
//   plugin_get_config(id) -> serde_json::Value
//   plugin_start(id) / plugin_stop(id) / plugin_begin_login / plugin_cancel_login /
//   plugin_logout / plugin_unbind / plugin_set_config
// - $defs: PluginInfo {id,label,blurb,kind,state,enabled,configured,bound,error?}
//   PluginStatusSnapshot {state,enabled,configured,bound,loginStatus?,accountId?,
//   userId?,lastError?} / PluginKind / PluginState
// - 上游 UI: src/features/plugin-workshop/（工坊提案/生成/验证生命周期）——
//   该生命周期依赖 host 端 JS 扩展热加载，Flutter 移动端不可行（降级说明见
//   SPEC），本模块做展示层：已装插件列表/启停/状态/配置查看。
import 'dart:convert';

const kPluginStates = ['stopped', 'starting', 'running', 'error', 'disabled'];

class PluginInfo {
  final String id;
  final String label;
  final String blurb;
  final String kind; // channel|...
  final String state; // stopped|starting|running|error
  final bool enabled;
  final bool configured;
  final bool bound;
  final String? error;

  const PluginInfo({
    required this.id,
    required this.label,
    required this.blurb,
    required this.kind,
    required this.state,
    required this.enabled,
    required this.configured,
    required this.bound,
    this.error,
  });

  factory PluginInfo.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return PluginInfo(
      id: (m['id'] ?? '') as String,
      label: (m['label'] ?? '') as String,
      blurb: (m['blurb'] ?? '') as String,
      kind: (m['kind'] ?? '') as String,
      state: (m['state'] ?? 'stopped') as String,
      enabled: m['enabled'] == true,
      configured: m['configured'] == true,
      bound: m['bound'] == true,
      error: m['error'] as String?,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id, 'label': label, 'blurb': blurb, 'kind': kind,
        'state': state, 'enabled': enabled, 'configured': configured,
        'bound': bound, 'error': error,
      };
}

class PluginStatusSnapshot {
  final String state;
  final bool enabled;
  final bool configured;
  final bool bound;
  final String? loginStatus;
  final String? accountId;
  final String? userId;
  final String? lastError;

  const PluginStatusSnapshot({
    required this.state,
    required this.enabled,
    required this.configured,
    required this.bound,
    this.loginStatus,
    this.accountId,
    this.userId,
    this.lastError,
  });

  factory PluginStatusSnapshot.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return PluginStatusSnapshot(
      state: (m['state'] ?? 'stopped') as String,
      enabled: m['enabled'] == true,
      configured: m['configured'] == true,
      bound: m['bound'] == true,
      loginStatus: m['loginStatus'] as String?,
      accountId: m['accountId'] as String?,
      userId: m['userId'] as String?,
      lastError: m['lastError'] as String?,
    );
  }
}

List<PluginInfo> parsePluginList(Object? decoded) => (decoded as List? ?? const [])
    .map((e) => PluginInfo.fromJson(e))
    .toList();

PluginStatusSnapshot? parsePluginStatus(Object? decoded) =>
    decoded is Map ? PluginStatusSnapshot.fromJson(decoded) : null;

/// 状态徽标色（Material color code，供 UI 映射）
int stateColorOf(String state) => switch (state) {
      'running' => 0xFF4CAF50, // green
      'starting' => 0xFFFFC107, // amber
      'error' => 0xFFF44336, // red
      'disabled' => 0xFF9E9E9E, // grey
      _ => 0xFF757575, // stopped
    };

/// 排序：enabled 优先，再按 id（稳定展示）
List<PluginInfo> sortPlugins(List<PluginInfo> list) {
  final l = [...list];
  l.sort((a, b) {
    if (a.enabled != b.enabled) return a.enabled ? -1 : 1;
    return a.id.compareTo(b.id);
  });
  return l;
}

/// 配置 JSON 摘要（plugin_get_config 返回 serde_json::Value，展示脱敏）
/// secret 类字段值不回传（上游 WorkshopSetting 语义：only `saved` comes back）
String summarizeConfig(Object? decoded) {
  if (decoded == null) return '（无配置）';
  try {
    final s = decoded is String ? decoded : jsonEncode(decoded);
    return s.length > 500 ? '${s.substring(0, 500)}…' : s;
  } catch (_) {
    return '（配置不可序列化）';
  }
}
