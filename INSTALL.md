# DeepStudent Flutter 客户端 安装与联调说明

## 1. APK

- **路径（算力机）**：`/root/ds_flutter_client/build/app/outputs/flutter-apk/app-release.apk`
- **大小**：51.4 MB（49 MiB），release 构建（字体 tree-shaking：MaterialIcons 1.6MB → 10KB）
- **UI 结构**：各页控件类型/位置/层级对齐上游手机版（todo 底部扁平 QuickAdd、skills 卡片列表等）
- **签名**：debug 签名（不上架，仅真机安装），manifest 未设 debuggable，release 默认 `android:debuggable=false`
- **安装**：传到手机（adb install / 网盘 / 局域网传输均可），允许"安装未知来源应用"后点开安装。

## 2. 算力机 Host 启动

工程在 `/root/deep-student`（上游仓库只读，客户端仓库是 `/root/ds_flutter_client`）。

### 2.1 冒烟模式（无鉴权，仅限可信局域网）

```bash
cd /root/deep-student && /opt/node24/bin/node --experimental-strip-types \
  web/server/main.ts --no-auth --host 0.0.0.0 --port 1428
# 日志: tee /tmp/webhost.log
```

> ⚠️ 此前联调用的是 `--host 127.0.0.1`，那只允许本机访问；**手机连必须绑 0.0.0.0**（或走 frp）。

### 2.2 真机联调建议：加 token 鉴权（推荐）

```bash
export DS_WEB_TOKEN="换成一个足够长的随机串"
cd /root/deep-student && /opt/node24/bin/node --experimental-strip-types \
  web/server/main.ts --host 0.0.0.0 --port 1428
```

鉴权方式（任一即可，服务端常量时间比对，60 秒内失败 15 次限流 429）：
- WebSocket 连接 URL 加 `?token=<DS_WEB_TOKEN>`
- `Authorization: Bearer <token>` 头

端点固定为 `ws://<host>:1428/api/ws`（协议细节见 `PROTOCOL_NOTES.md`）。

## 3. 手机端连接

App 内填 Host 地址：

| 场景 | 地址 |
|------|------|
| 同一局域网（手机连同一 WiFi） | `ws://<算力机内网IP>:1428/api/ws`（公网机则 `ws://36.140.139.24:1428/api/ws`，需放行防火墙/安全组 1428） |
| 经 frp 隧道（算力机无公网入站时） | `ws://<frp服务器IP>:<映射端口>/api/ws` |

frpc 隧道示例（算力机上无现成 frpc，需自行配置；frp 服务器见运营文档）：

```toml
# frpc.toml
[[proxies]]
name = "ds-webhost"
type = "tcp"
localIP = "127.0.0.1"
localPort = 1428
remotePort = 14280
```

手机端填 `ws://103.79.184.23:14280/api/ws`（frps 公网地址按实际为准）。

## 3.5 设置页（B5 新增）

服务器地址与 token 现在**可在 App 内直接配置并持久化**（shared_preferences），不再必须 --dart-define：

- **服务器连接**：填 `ws://<host>:1428/api/ws`（也接受省略 scheme / 只填 host:port，自动补全）；token 可留空（no-auth 模式）
- **保存后需重启 App 生效**（协议客户端在启动时初始化）
- **主题**：跟随系统 / 浅色 / 深色，即时生效并持久化
- 优先级：设置页保存值 > `--dart-define=DS_HOST_URL/DS_WEB_TOKEN` > 默认 `ws://10.0.2.2:1428/api/ws`

## 3.6 页面功能清单（B5 全量落地）

| 入口 | 功能 | 端到端状态 |
|------|------|-----------|
| 对话 | chat-v2（流式块渲染） | OK |
| 资料库 | dstu 目录浏览 + 文档/PDF/媒体预览 | OK |
| 闪卡 | 今日复习 / 卡库 / FSRS 会话 | OK |
| 音视频 | media_library_list 库列表 + 筛选（全部/在看/未转写/已转写）+ 搜索 + filestream 206 流式播放 | OK（命令层已验证） |
| 待办 | todo_ensure_inbox + todo_list_items + 增 / 勾选（toggle）/ 删 | OK（命令层已验证） |
| 技能 | plugin:manager declarative-skills + 全局目录枚举 + 启用/禁用（本地覆盖持久化） | OK（命令层已验证） |
| 数据 | 健康快照 + 备份列表 + 发起备份 / 导出 Zip（写操作结果明确标注，失败不静默） | OK（命令层已验证） |
| 设置 | 服务器地址 + token 持久化、主题、关于 | OK（硬需求已落地） |

## 4. 已知限制（来自各阶段报告缺口清单）

- **PDF**：只读浏览（pdfx），无标注/高亮/批注功能。
- **闪卡**：新创建的卡 due 时间在短窗口内可能不出现在"今日待复习"（FSRS 调度边界），稍后或次日出现。
- **UI 手感**：布局/动效未经真机长时间反馈打磨，小屏适配可能有问题——装真机后请反馈。
- **鉴权**：客户端目前主要按 no-auth 模式联调，token 模式走 `?token=` / Bearer 头，如遇 401 请先核对 token。
- **音视频**：依赖 Host 的 HTTP 206 流式端点，弱网下拖动进度可能卡顿。
- **待办/技能/数据**：写操作依赖 Host 权限，被拒时页面内明确报错（不静默）；技能启停为客户端本地覆盖语义（对齐上游 skillEnableStorage），同步到 Host 的会话目录冻结机制未接。
- **数据管理**：导出 Zip 的产物在服务器侧，移动端仅展示路径、无下载通道；恢复/删除备份等破坏性操作不在此页开放。
