# Deep Student WebUI WebSocket 协议笔记（供第二阶段写 UI 用）

来源：上游仓库只读精读（`web/shared/wire.ts`、`web/server/ws.ts`、`web/server/gateway.ts`、`web/server/auth.ts`、`docs/WEBUI-AND-PWA.md`、`web/client/bootstrap.ts`、`electron/shell/bridge-messages.ts`）。本文件是 Flutter 客户端的协议规格参考。

## 1. 端点与鉴权

- 传输：`ws(s)://<host>/api/ws`，RFC 6455，服务端是零依赖自研实现（`web/server/ws.ts`）。
- 鉴权三种携带方式（任一即可，常量时间比对）：
  - `?token=<DS_WEB_TOKEN>` 查询参数（首次访问换 Cookie）
  - `Authorization: Bearer <token>`
  - Cookie `ds_web_session=<sessionToken>`（由 `POST /api/auth/session` 下发，30 天，HMAC v1 格式）
- `DS_WEB_NO_AUTH=1` / `--no-auth` 关闭鉴权（MVP 冒烟即用此模式）。
- `/api/ws` Upgrade 单独校验：先同源（`Origin` host vs `Host` 头，无 Origin 视为同源），再鉴权；失败分别 403 / 401。
- 爆破限流：同客户端 60s 内失败 15 次 → 429 + Retry-After。
- 反向代理要求：`Host` 透传对外域名、Upgrade/Connection 透传、`Range` 透传；改写 Host 需 `DS_WEB_TRUST_PROXY=1`。

## 2. 消息模型（RendererToMain / MainToRenderer）

与 Electron 桌面共用同一套 IPC 协议（`electron/shell/bridge-messages.ts`），WebUI 只是换了传输层。

### 出站（客户端 → Host）

- **invoke（JSON 载荷）**：UTF-8 文本帧，JSON：
  `{type:'invoke', cmd, callback, error, payload:{contentType:'application/json', data:<JSON文本>}, headers:{小写键}}`
- **invoke（二进制载荷）**：二进制帧 `[u32be 头长度][UTF-8 JSON 头][原始字节]`，头：
  `{wire:'invoke-raw', cmd, callback, error, headers}`
- 约束（服务端 `checkInvokeMessage` 校验）：
  - `callback`/`error` 必须是 u32 (0..0xffffffff)，惯例 `crypto.getRandomValues` 生成、不为 0
  - `cmd` 非空字符串，≤1024 字符
  - headers 总长（键+值）≤1MB；JSON 载荷按 UTF-16 码元、二进制按字节 ≤320MB
  - 其他出站类型（drag-drop 等）WebUI 服务端直接忽略；二进制帧 wire 只认 `invoke-raw`

### 入站（Host → 客户端）

- **result**（文本帧 JSON）：`{type:'result', callbackId, otherId, body:{kind:'json',data:<JSON文本>}, diagnostic?}`
  - 成功：`callbackId = 请求的 callback`，`otherId = 请求的 error`
  - 失败：`callbackId = 请求的 error`，`otherId = 请求的 callback`（另一个 id 随之注销）
  - body `kind:'json'` 的 data 是字符串，需再 jsonDecode 一次得到实际值
- **result-raw**（二进制帧）：头 `{wire:'result-raw', callbackId, otherId}` + 原始字节（`body.kind:'raw'`）
- **callback**：文本 `{type:'callback', id, body}`；二进制头 `{wire:'callback-raw', id}`（`Channel.send`/runCallback）
- **channel**：`{type:'channel', id, index, body?}`（body 缺省 = 通道结束）；二进制头 `{wire:'channel-raw', id, index}`
- **listen-js / emit-js / window-drag-start**：事件监听注册 / 事件载荷（payload 为已序列化 JSON 文本）/ 拖动模拟
- 解压：若协商了 permessage-deflate，文本帧可能带 RSV1 压缩（服务端只在 ≥256 字节时压缩，`no_context_takeover`）；二进制帧永不压缩。客户端可以不协商 deflate（不发 `Sec-WebSocket-Extensions`），服务端就不压。

## 3. 连接生命周期

- **outbound 排队冲刷**：`bootstrap.ts` 允许 socket open 前发 invoke——入 `outboundQueue`，`open` 事件里立刻顺序冲刷并把超时的（>出队上限时间）reject。Dart 实现已对齐（`DsProtocolClient.invoke` 可在 connect() 前调用）。
- 重连：指数退避 500ms×1.8^n（±15% 抖动），上限 10s；重连后必须**重发所有 activeListeners 的 `plugin:event|listen`**，且每次用全新随机 callback/error id（不能复用 0）。
- 心跳：服务端每 25s 发 PING，两个周期无任何入站帧则断开；客户端任意入站帧都会重置计数（客户端可以只靠被动 PONG）。
- 服务端 payload 上限 320MB，写队列超过 2×maxPayload 直接断开。
- 多标签页复用：每条 WS 是一个独立 tab，服务端多路复用到虚拟窗口 `main`；callback id 是 tab-local 的。

## 4. 命令（cmd）清单要点

- cmd 形如 `plugin:app|version`、`plugin:event|listen`、`get_setting`、`chat_v2_*` 等；完整契约在 `contracts/ipc/*.json`（F1-kernel / F2-shell / F3-storage / F4-security / L01-L19），生成物在 `contracts/ipc/generated/*.ts`。
- 内置插件在 `electron/shell/runtime.ts` + `web/server/gateway.ts`（WebUI 覆盖：path/app/resources/fs/http/event/notification/updater/global-shortcut/process）。
- WebUI 下不可用：`browser.*` 系列（直接抛错）、`plugin:default_window_icon`、`fetch_data_store_identifiers` 等（见 gateway.ts 的 createPure*Plugin / createNoop*Plugin）。
- 客户端本地应答（不用发到服务端）：`plugin:window|*`、`plugin:dialog|*`、`plugin:clipboard-manager|*`、`plugin:opener|*`（bootstrap.ts 里浏览器直接回 result）。
- 已实测可用命令（MVP 冒烟）：
  - `plugin:app|version`（args `{}` 或 null）→ `"0.20.20"`
  - `plugin:app|name` → 产品名
- 事件监听：`plugin:event|listen` args `{event, target, handler}`；target 用 `{kind:'Any'}` 可收全部广播。

## 5. 非 WS 的 HTTP 端点（第二阶段 UI 需要）

- `GET /api/protocol/<scheme>/<encodedPath>?mime=...`：文件资源流式读取（206 Range，单区间上限 1000KiB，multipart 多区间）。**用路径段传 path，不要 `?path=`**（会与后续 `?mime=` 冲突）。
- `POST /api/files/stage`：上传文件到服务端暂存（≤200MiB，需同源），随后发 `tauri://drag-drop` 事件。
- `POST /api/files/prepare-save` / `GET /api/files/export/<id>`：导出（exportId 30 分钟有效）。
- 事件流式 PDF/媒体：`pdfstream` / `filestream` scheme 走上面的 protocol 端点。

## 6. Dart 实现对应文件（~/ds_flutter_client）

- `lib/wire.dart`：帧编解码（encodeRendererMessage / decodeMainMessage），对齐 wire.ts 全部字段。
- `lib/client.dart`：`DsProtocolClient`——连接、鉴权（现用 no-auth 模式）、outbound 队列冲刷、callback/error 双路由分发、超时。
- `lib/main.dart`：最简冒烟页（连接 → invoke app version/name → 显示结果）。
- `bin/smoke.dart`：CLI 冒烟（dart run）。
- `test/wire_test.dart`：6 个帧编解码单元测试。
- 依赖仅 `web_socket_channel`。

## 7. 环境备忘（算力机）

- Node 24 在 `/opt/node24`（系统 node 22 不支持 host 需要的 `zlib.zstdCompress`，必须用 24 跑 `--experimental-strip-types`）。
- WebUI Host 启动：`cd ~/deep-student && /opt/node24/bin/node --experimental-strip-types web/server/main.ts --no-auth --host 127.0.0.1 --port 1428`（默认端口 1428；日志 /tmp/webhost.log）。
- Android SDK：`/root/android-sdk`（platform 36 + build-tools 35.0.0 + NDK r27 手动装于 ndk/27.0.12077973，licenses 已签）；`ANDROID_HOME=/root/android-sdk`，Flutter 3.35.3 在 `/opt/flutter`。

## 8. 聊天流式事件帧（B2 实测探明，2026-12-05）

- 聊天流**不走** wire 的 channel/callback 帧，走 **emit-js 事件帧**（Tauri 事件语义）：
  - `chat_v2_event_<sessionId>`：block 级事件，payload `{sequenceId, sessionId?, type, phase, messageId?, blockId?, chunk?, result?, error?, toolName?...}`
  - `chat_v2_session_<sessionId>`：会话级事件，payload `{sequenceId, sessionId, eventType, messageId?, streamGeneration?, durationMs?, timestamp, usage?...}`
- 注册：`plugin:event|listen`，args `{event, target:{kind:'Any'}, handler:<u32 callbackId>}`；服务端回 `listen-js{event, eventId, target, handlerId}` 帧确认；事件以 `emit-js{event, payload:<JSON字符串>, ids:[eventId]}` 下发，payload 需再 jsonDecode 一次。
- type（EVENT_TYPE）常用：`thinking | content | tool_call | tool_call_preparing | rag | memory | web_search | mcp_tool | image_gen | anki_cards | variant_start/end | ...`（可扩展，未知类型上游按 generic 兜底）
- phase（EVENT_PHASE）：`start | chunk | end | error`；end 帧可带 `result:{content|toolOutput}` 作为批量尾部补齐（batcher 合并后的一帧）。
- eventType（SESSION_EVENT_TYPE）常用：`stream_start | stream_complete | stream_error | stream_cancelled | save_complete | summary_updated | ...`
- block 结构（src/features/chat/core/types/block.ts）：`{id, type, status(pending|running|success|error), messageId, content?, toolName?, toolOutput?, error?}`；UI 按 block 渲染：thinking 折叠、content markdown、工具类 chips。
- 历史加载：`chat_v2_load_messages_page {sessionId, offset?, limit?}` → `{messages: ChatMessage[], blocks: MessageBlock[], totalMessageCount, ...}`；会话列表：`chat_v2_list_sessions {status?, groupId?, limit?, offset?}` → ChatSession[]（id/title/updatedAt）。
- 发送：`chat_v2_send_message {request:{sessionId, content, userMessageId, assistantMessageId}}` → 返回 assistantMessageId。
- 单元测试对应：test/block_events_test.dart；实现：lib/app/block_events.dart（reducer）+ lib/app/chat_page.dart（UI）。

## 9. 手机端本地跑后端可行性调研（B5 追加任务，时间盒 60min，仅结论不实现）

调研对象：上游官方安卓端架构（`mobile/` + `docs/WEBUI-AND-PWA.md` §4.2 Local-Worker 全离线 PWA）。
核心事实：上游安卓 = Capacitor 壳 + 系统 WebView 里跑 vite 构建的 UI，**后端 Host 是一个 Web Worker**
（`mobile/dist/assets/host-worker-*.js`），SQLite 用 `@sqlite.org/sqlite-wasm` 的 **OPFS `opfs-sahpool` VFS**
（`dstu-opfs` / `.deep-student` / 32 初始容量，占用冲突重试 7 次累计 9.5s），插件装配来自
`host/profiles/mobile.json`（37 模块静态导入），主线程经 `MessageChannel`（`{kind:'dstu-connect', port}`）
把 port 交给 Worker，协议与桌面 Electron utilityProcess 完全同构（`host/kernel/connection.ts serveHost`）。

### 方案对比

**方案 A（隐区内嵌无头 WebView 跑上游 Worker Host）——结论：可行但有明确成本，不建议现在做**
- **产物现成**：`mobile/dist` 已是完整构建（85MB，含 `host-worker-qXXv-85B.js`、`sqlite3-Con_VOcu.wasm`、
  `sqlite3-opfs-async-proxy` 等全部 Worker/OPFS 资产），不需要自己重新装配内核。
- **WebView 限制**：
  - `opfs-sahpool` 不需要 COOP/COEP 头（区别于 opfs VFS 的 SAB 路线），Android 系统 WebView（Chrome 109+）
    支持 OPFS 同步访问句柄；上游已用 `webview-compat.ts` 兜底 URL.parse/AbortSignal.any（WebView <115），
    说明上游官方也接受系统 WebView 版本碎片化，最低线大致 Android 9 / WebView 109。
  - **同源独占**：一个 origin 只能有一个 Worker 持 OPFS 句柄 → 无头 WebView 与（若未来想）同 app 内
    打开的其他 WebView 页不能共享内核，必须独占。
  - **持久化风险**：WebView 是应用数据目录，卸载即清空；OPFS 有配额管理，`persistent-storage.ts` 已申请
    persist 权限的模式可抄。
- **桥接成本（最大成本项）**：上游主线程 ↔ Worker 走 `MessageChannel` port + `attach(port)` 壳协议。
  Flutter 侧有两条路：
  1. **JS bridge 直通**：无头 WebView 里一个 3 行胶水页 `new Worker(url)` + `MessageChannel`，把 port 的
     消息经 `JavascriptChannel` 序列化转发给 Flutter（base64/JSON）。Dart 侧把现有 `DsProtocolClient`
     的 WS 帧编解码换成 port 消息编解码（`wire.dart` 的 InvokeMessage 结构不变，传输层替换）。
     估计 **3-5 天**，风险在二进制帧（rawBody）与背压。
  2. **本地 HTTP 适配器**：WebView 内胶水页把 Host 协议适配成 `fetch` HTTP 服务（Host 本身有 WebUI
     的 HTTP/WS 语义），Flutter 照旧走现有 `DsProtocolClient`。但 Worker 内无法监听 TCP 端口，只能
     Service Worker 拦截或长轮询桥接——**成本反而更高，否决**。
- **离线可用性**：方案 A 完成后即全离线（数据+内核都在端上），这是唯一能带来离线收益的方案；
  缺点 dist 85MB 全打进 APK（现 APK 51.5MB → 约 130MB+）。
- **UI 复刻联动**：若接受内嵌 WebView 跑上游 UI 本体（而非无头），界面 1:1 复刻问题同时消解——
  这实际上就是"直接用上游 Capacitor 壳"，那 Flutter 客端的存在意义只剩原生插件差异，需要产品层决策。

**方案 B（Flutter 原生重写数据层）——否决**：Host 内核是 37 模块的 Rust→TS 全栈（vfs/todo/media/
governance/FSRS…），重写等于第二支产品，工作量人月级且永远追着上游契约跑。

**方案 C（维持远程 Host，现状）——当前最优**：已全量落地并 e2e 验证；代价是无网不可用、延迟受 RTT。

### 建议
1. 近期维持方案 C；把"上游 UI 1:1 复刻"继续按控件结构对齐推进（B5 各页已按上游布局结构实现）。
2. 若离线是硬需求：优先评估"直接分发上游 Capacitor 安卓端"（零开发成本拿到全离线）而非方案 A；
   方案 A 仅在"要 Flutter 原生体验 + 离线"同时成立时立项，立项先做 JS bridge 的 1 天 spike 验证
   port 消息过 `JavascriptChannel` 的吞吐与二进制帧。
3. 无论哪条路，`mobile/dist` 构建产物与 `host/profiles/mobile.json` 是现成资产，不要重新装配内核。
