# DeepStudent Flutter 客户端 UI 复刻规格（B1）

来源：上游只读精读（`src/ui-plugins/official/shell/index.ts`、`src/components/layout/MobileSlidingLayout.tsx`、`MobileSidebarNavigation.tsx`、`UnifiedMobileHeader.tsx`、`src/config/mobileLayout.ts`、`src/app/shell/useAppViewState.ts`、`src/app/navigation/androidBackCoordinator.ts`）。视觉（颜色/圆角/字体/动效）自由发挥；**交互结构、页面清单、按钮位置 1:1**。

## 1. 页面清单（官方 ShellView 注册顺序）

默认视图 = `chat-v2`（`resolveInitialViewFromShortcut` 默认值）。

| view id | 中文名（launcher 标签） | shell 特性 | 移动端入口 |
|---|---|---|---|
| chat-v2 | 会话 | chatHeader，`mobileBackToHome: false` | launcher 首格 |
| learning-hub | 资源（资源库） | 页内返回按钮 + toolbar | launcher |
| media | 音视频 | toolbar | launcher |
| todo | 待办 | toolbar | launcher |
| skills-management | 技能（技能管理） | toolbar | launcher |
| flashcards | 闪卡 | cardsHubTabs | launcher |
| data-management | 数据（数据管理） | — | launcher |
| settings | 设置 | `placement: 'settings'`（不在 launcher 网格） | 抽屉头部右侧齿轮 |

（`dashboard`、`task-dashboard`、`template-management`、`pdf-reader`、`sandbox-workbench`、dev-only 的 `ui-lab/crepe-demo/chat-v2-test/llm-playground` 不在移动 launcher 内；B2+ 按需补。）

## 2. 抽屉（MobileSlidingLayout 三屏推拉布局的左屏）

- 左缘滑出（触摸拖拽 + 按钮触发），推拉式：主视图随抽屉整体平移（不是覆盖式遮罩）。三屏：左侧栏 ← 主视图 → 右侧面板（右侧面板阶段二暂不实现）。
- 抽屉铬层（自上而下）：
  1. **品牌行**（fixed，不随滚动）：左 = DeepStudent logo + "DeepStudent" 标题；右 = 设置齿轮（`settingsOnly` 入口 → `settings` 页）。
  2. **应用启动器**：二行三列等宽入口格（MobileSidebarNavigation 默认形态），顺序与会话/资源/音视频/待办/技能/闪卡/数据（7 项，网格 3 列，第 7 项独占一格）；点击 → `setCurrentView(view)` 并关闭抽屉。
- 当前页面内容占抽屉关闭后的主区域；抽屉打开时主区域仍可见（推拉）。

## 3. 顶栏（UnifiedMobileHeader，56px + 安全区）

- 左→右按钮槽位（优先级）：
  1. `showBackArrow`（页内返回，如资源库）→ 返回箭头；
  2. `showMenu`（chat-v2 等主页面）→ 菜单/抽屉按钮（打开左抽屉）；
  3. 全局历史：`canGoBack` → 全局返回；后退产生前向历史时显示前进按钮（disabled 槽位保留）。
- 中：当前页标题（无注册配置时取导航标签兜底）。
- 右：`rightActions`（页面自定义，阶段二留空）。
- 横屏高度 40px（`LANDSCAPE_HEADER_HEIGHT`）。

## 4. 页面栈与系统返回键（androidBackCoordinator 语义）

返回键逐级：抽屉开 → 关抽屉；页内子级（如资源库子页）→ 页内返回；当前页 ≠ chat-v2 → 回 chat-v2（`mobileBackToHome` 默认 true；chat-v2 自身 `false`，再按返回 = 退出 App 交系统）。左滑/右滑手势 = 三屏切换（抽屉 ↔ 主视图）。

## 5. 动效

- 抽屉 settle 250–350ms，`cubic-bezier(0.22, 1, 0.36, 1)`。
- 小屏视图切换带方向动画（前进 +1 / 返回 -1，LRU 保活已访问页）。
- `prefers-reduced-motion` 时关闭动画。

## 6. Flutter 实现对应（B1 交付）

- `lib/app/shell/mobile_shell.dart`：三屏推拉布局 + 抽屉 + 顶栏。
- `lib/app/shell/app_launcher.dart`：品牌行 + 二行三列启动器（7 入口 + 头部齿轮）。
- `lib/app/pages/*.dart`：8 个页面占位实现（结构对齐上游，内容 B2-B4 填充）。
- `lib/app/theme.dart`：深色模式（Material 3 dark）+ 中文字体栈。
- 系统返回键：PopScope 逐级回退（§4）。
