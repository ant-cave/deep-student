/// B9：本地内核页面（方案A spike 页面的正式化版本）。
///
/// 用途：调试/真机验证入口。完整路由接入（mobile_shell/设置页）由集成代理完成；
/// 本页只暴露 LocalHostController 的启动/状态/invoke 冒烟。
library;

import 'package:flutter/material.dart';

import 'local_host/local_host_controller.dart';

/// 本地内核调试页：启动本地内核并显示版本与状态。
class LocalHostPage extends StatefulWidget {
  const LocalHostPage({super.key});

  @override
  State<LocalHostPage> createState() => _LocalHostPageState();
}

class _LocalHostPageState extends State<LocalHostPage> {
  LocalHostController? _controller;
  String _status = '未启动';
  String _version = '-';
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final c = _controller ??= LocalHostController();
    setState(() => _status = '启动中（托管 assets/dist + WebView 加载）…');
    final r = await c.start();
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _status = '本地内核就绪';
        _version = r.version ?? '-';
        _error = null;
      } else {
        _status = '启动失败';
        _error = r.error;
      }
    });
    if (r.ok) {
      final v = await c.invoke('plugin:app|version', {});
      if (mounted) {
        setState(() {
          _status = v.ok ? '冒烟 invoke 通过' : '冒烟 invoke 失败: ${v.error}';
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.close();
    _controller = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('本地内核（方案A）')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('状态: $_status',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('内核版本: $_version'),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text('错误: $_error',
                  style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 16),
            const Text(
              '注意：本地内核数据存手机 OPFS（.deep-student），与远程服务器库不互通。',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
