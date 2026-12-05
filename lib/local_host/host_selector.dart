/// B9：HostSelector —— 内核位置双模式（本地/远程/自动）。
///
/// 设计（~/ds_spike/FEASIBILITY.md）：自动 = 先试本地，READY_TIMEOUT（上游语义
/// 120s）内未就绪 → 切远程。MVP 数据层二选一不双活：本地走 WebView 内 OPFS
/// SQLite，远程走服务器库，两端数据不互通；切模式时由设置页提示。
library;



enum HostMode { local, remote, auto }

/// 模式持久化键（设置页用 shared_preferences 存取）。
const String kHostModePrefKey = 'ds_host_mode';

HostMode hostModeFromString(String? s) {
  switch (s) {
    case 'local':
      return HostMode.local;
    case 'remote':
      return HostMode.remote;
    case 'auto':
    default:
      return HostMode.auto;
  }
}

String hostModeToString(HostMode m) {
  switch (m) {
    case HostMode.local:
      return 'local';
    case HostMode.remote:
      return 'remote';
    case HostMode.auto:
      return 'auto';
  }
}

/// HostSelector 决策结果。
class SelectorDecision {
  final bool useLocal;
  final String reason;
  const SelectorDecision(this.useLocal, this.reason);
}

/// 模式决策器（纯逻辑，单测覆盖）。
class HostSelector {
  /// 自动模式：本地启动在 [timeout] 内成功则用本地，否则切远程。
  static SelectorDecision decide(HostMode mode, {bool? localStartOk}) {
    switch (mode) {
      case HostMode.local:
        return const SelectorDecision(true, '强制本地');
      case HostMode.remote:
        return const SelectorDecision(false, '强制远程');
      case HostMode.auto:
        if (localStartOk == true) {
          return const SelectorDecision(true, '自动：本地内核就绪，优先本地');
        }
        return const SelectorDecision(
            false, '自动：本地内核未就绪/超时，切换远程');
    }
  }
}

/// 切换提示文案（MVP 二选一不双活；设置页展示）。
const String kModeSwitchWarning =
    '本地内核与远程服务器数据不互通（本地存手机 OPFS，远程存服务器库）。'
    '切换模式后请重新导入/同步所需数据。';
