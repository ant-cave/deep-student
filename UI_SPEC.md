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

## 7. 源码级交互细节（第二版补充，逐条标注上游出处）

### 7.1 抽屉几何与手势（MobileSlidingLayout.tsx）
- 抽屉宽度：sidebarWidth='auto' 时 = 容器宽 − mainContentPeekWidth(默认 60px)，最小 280px（L375-377）——即**主内容始终露出 ~60px 作视觉提示**，不是全遮盖。
- 边缘起手宽度：20px（edgeWidth 默认，L209）；边缘内起手布局手势优先，保证"随时可滑回"（L706-717）。
- 切换阈值：位移 > 抽屉宽 × 0.3（threshold 默认 0.3，L210）。
- fling 判定：指数平滑速度（0.7 旧 + 0.3 新瞬时），阈值 0.30 px/ms；松手前停顿 >100ms 视为无惯性不算 fling（P2-11，L596-606）。
- 拖动中每帧直写 DOM 不走 setState（applyVisualTranslate）→ Flutter 实现用 Translation 手势直驱，settle 动画 250–350ms cubic-bezier(0.22,1,0.36,1)。
- 手势豁免：input/textarea/contenteditable 内横向拖动是光标拖选，不触发布局手势（GESTURE_OPT_OUT_SELECTOR）；横向可滚动内容（代码块/宽表格/横滑卡片）放行原生滚动；PDF 查看器/思维导图画布/富文本编辑器内默认豁免（DEFAULT_GESTURE_IGNORE_SELECTOR），但边缘 20px 内起手仍优先布局手势。

### 7.2 系统返回键完整优先链（androidBackCoordinator.ts）
MainActivity.OnBackPressedCallback → handleAndroidBack()，按优先级数值降序（同优先级后注册先执行，栈语义）：
1. **overlay 档 (100)**：Dialog/Sheet/抽屉/输入栏组合面板等显式注册的浮层；同档共存按注册时序（最后打开的先关）。
2. **Radix 浮层兜底**：未显式注册但有 data-state="open" 的浮层（dialog/alertdialog/menu/listbox）→ 派发 Escape 关最上层。先于 view/navigation，保证"浮层还开着返回键不切走视图"。
3. **view 档 (50)**：视图内部导航（如 Learning Hub 内部历史）。
4. **navigation 档 (0)**：应用级视图历史 fallback（canGoBack ? goBack : false）。
5. 都不消费 → native **moveTaskToBack**（退后台不杀进程），不是退出 App。
- 抽屉打开时以 overlay 档注册 close；可见性守卫：保活但隐藏的实例（visibility:hidden 或无布局盒）不得吞返回键。
- **Flutter 对应**：PopScope 栈 = 浮层(对话框/底部面板，后开先关) → 页内子导航 → 应用级返回（非 chat-v2 回 chat-v2）→ chat-v2 时 moveTaskToBack（App 退后台，用 moveToBackground 语义而非 pop）。

### 7.3 启动器 Dock 磁贴规格（MobileSidebarNavigation.tsx）
- 网格：grid-cols-3（无设置磁贴时），gap 2px（L154 grid gap-[2px]）。
- 磁贴：min-h 56px、flex-col 居中、gap 6px（1.5=6px）、圆角 xl(12px)、px 0.5 py 2；图标 22px + 标签 text-xs(12px) medium；注释明确"56px 高度配 22px 图标 + text-xs，兼顾中英文避免截断"。
- 激活态：bg primary/0.14 + 文字 shell-navigation-foreground + 内描边 ring primary/0.28（ring-1 inset）；非激活：文字 muted，hover 变亮。
- 图标颜色：激活 text-primary，非激活 muted，hover foreground；transition-colors 150ms。
- 标签单行截断（max-w-full truncate）；aria-current='page' 标记当前页。
- 点击 → resolveNavEntryClick（闪卡中心保持在组内当前分区，否则回最近访问分区）→ navigate + 关抽屉。

### 7.4 顶栏补充（UnifiedMobileHeader.tsx）
- 按钮槽位优先级已记录（§3），补充：前进按钮槽位保留——后退产生前向历史时按钮只切 disabled，标题与右侧操作不横跳。
- chrome 消失/出现走 motion presence（exit 沿 --panel-close-dur 350ms，opacity 过渡）。
- 横屏（<md 且横屏）顶栏 40px；竖屏 56px + safe-area-top。
- 侧边距：竖屏 calc(0.75rem + safe-area-left)；横屏 max(12px, safe-area-left)。

### 7.5 视图切换（useAppViewState.ts）
- 方向语义：目标在访问栈内 → 返回(-1)，新视图 → 前进(+1)；切换方向与视图同批更新，动画首帧方向即正确（<768px 层滑动画消费）。
- 保活：visitedViews LRU（Map<view, timestamp>），只渲染访问过的页面，防无限增长。
- URL ?shortcut= 消费后清除（library→learning-hub, review→flashcards, chat→chat-v2）；默认视图恒为 chat-v2。
