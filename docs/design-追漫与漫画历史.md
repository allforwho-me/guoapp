# 系统设计：追漫入口 + 观看历史漫画分区

> 项目：guoapp（小果影视）｜技术栈：Flutter + Dart｜状态管理：ChangeNotifier（无 Provider/Riverpod）
> 输入：`docs/prd-追漫与漫画历史.md`（已定稿）
> 已确认决策：① 追漫 = 新增第 6 个 `AppTab`（label「追漫」，与「漫画」并列）；② 历史页 = 「影视 / 漫画」Tab 切换，默认影视。

---

## Part A：系统设计

### 1. 实现方案与框架选型

#### 1.1 核心难点

1. **漫画客户端初始化偏重、且被多处需要**：进入漫画/追漫/历史漫画区都需要 `ComicStore.open() → repository.resourceSettings() → ComicProxy.resolve(settings) → comicInvoke('ping')（校验「禁漫天堂」模块是否安装）→ JmClient(...)`。若三处各自初始化，会重复 ping、重复建 `HttpClient`，且模块未安装时的「缺失态」要写三遍。
2. **历史页影视数据同步、漫画数据异步**：影视历史来自 `widget.store.history`（同步 `List<WatchEntry>`）；漫画历史来自 `ComicStore.progress()`（异步 `Future<List<ComicProgress>>`），两者读取方式不一致，历史页 State 里不能简单沿用同步写法。
3. **`AppTab` 新增枚举值的连锁影响**：`app_shell.dart` 里 `AppTab.values` 驱动了导航数组、switch 表达式、电视顶栏、侧栏、手机底栏。switch 表达式（Dart 3 穷尽检查）漏改会直接编译失败。
4. **`HistoryPage` 存在 root / 非 root 两种入口**：root 形态是历史 Tab（AppShell 内）；非 root 形态来自「我的 → 观看记录」`openPage` 推入。手机/电视上 `openPage` 走 `rootNavigator`（MaterialApp 根导航器），共享漫画上下文必须挂在**根导航器之上**，否则非 root HistoryPage 取不到。

#### 1.2 框架与模式选型（不引入新依赖）

- **沿用项目现有架构**：`AppScope` 是 `InheritedWidget`（提供 `repository`）。新增 **`ComicContext`（`InheritedNotifier<ComicController>`）** 作为共享漫画上下文，与 `AppScope` 同层挂在 `MaterialApp.builder` 内（根导航器之上）。
- **`ComicController extends ChangeNotifier`**：单例化 `ComicStore + JmClient` 的**惰性初始化**与**收藏/进度缓存**，作为单一数据源。追漫页、漫画页、历史漫画区都通过 `ComicContext.of(context)` 响应式读取，任何一处增删收藏/进度都 `notifyListeners` 广播同步。
- **为什么不用 Provider/Riverpod**：PRD 明确「无 Provider/Riverpod」，且项目已用 `ChangeNotifier + InheritedWidget/InheritedNotifier` 自成一派（`AppScope`、`ShellBars`、`DownloadOverview` 等均为此模式）。新增一个 `InheritedNotifier` 成本最低、风格一致、零依赖。
- **UI 模式**：继续复用 `StatusView`（加载/缺失/失败/空态）、`PageHeader`、`ChoiceChip`/`SegmentedButton`、`FocusRing`、`wrapGridRow`/`revealFocus`/`EnterOnce`（电视焦点）等既有组件。

#### 1.3 关键设计决策

| 决策 | 结论 |
|---|---|
| `ComicContext` 挂载位置 | `lib/ui/app.dart` 的 `MaterialApp.builder` 内、`AppScope` 之下、`CoverBlurScope` 之上（**根导航器之上**，保证 root 与非 root HistoryPage 都能取到） |
| 控制器生命周期 | 由 `_DuanjuAppState` 按 `store.profileEpoch` 创建/销毁（与 `AppShell` 的 `_shellKey` 同套路），切换用户档案自动重置 |
| 初始化时机 | **惰性**：控制器创建时**不** ping，由首个使用它的 UI（追漫页/漫画页/历史漫画区）调用 `ensureStarted(repository)` 触发，避免应用启动早期（模块尚未 restore）就误判「未安装」 |
| 漫画页是否迁移到共享上下文 | **是**：`ComicPage` 一并迁移到 `ComicController`，保证全应用只有 1 个 `JmClient`、1 次 ping、收藏/进度缓存一致 |
| 收藏/进度一致性 | 所有写操作收敛到控制器方法（`setFavorite/forget/clearProgress`），详情页/阅读器内部的 `store` 直写在返回后由调用方 `reload()` 兜底同步 |

---

### 2. 文件列表

**新增**

| 路径 | 职责 |
|---|---|
| `lib/comic/comic_controller.dart` | `ComicStatus` 枚举 + `ComicController`（ChangeNotifier），漫画客户端/数据单一来源 |
| `lib/ui/comic/comic_context.dart` | `ComicContext`（InheritedNotifier），向 widget 树暴露 `ComicController` |
| `lib/ui/comic/favorite_comic_page.dart` | 「追漫」Tab 落地页：收藏列表 + 续读/取消收藏/空态/去浏览 |
| `lib/ui/comic/comic_widgets.dart` | 抽取的 `ComicCover` 封面组件（供漫画页/追漫页复用） |
| `lib/ui/history/comic_history_section.dart` | 历史页「漫画」分区（分组渲染、空态、单条删除、续读） |

**修改**

| 路径 | 改动 |
|---|---|
| `lib/comic/comic_store.dart` | 新增 `clearProgress()` |
| `lib/ui/app.dart` | `MaterialApp.builder` 内挂载 `ComicContext` + 控制器按 `profileEpoch` 生命周期管理 |
| `lib/ui/shell/app_shell.dart` | `AppTab` 新增 `favoriteComic`；补 `_tabs`/`_root`/`onKeyEvent` 三个 switch；`_root` 接入 `FavoriteComicPage` |
| `lib/ui/comic/comic_page.dart` | 迁移到 `ComicController`；`_Cover` 替换为共享 `ComicCover` |
| `lib/ui/history/history_page.dart` | 新增「影视/漫画」切换；接入漫画分区（异步 progress 响应式读取 + 续读/删除/清空/空态） |

---

### 3. 数据结构与接口

```mermaid
classDiagram
    class ComicStatus {
        <<enumeration>>
        loading
        missing
        failed
        ready
    }

    class ComicController {
        -AppRepository? _repository
        -bool _opening
        -bool _disposed
        -ComicStatus _status
        -ComicStore? _store
        -JmClient? _client
        -List~ComicFavorite~ _favorites
        -List~ComicProgress~ _progress
        +ComicStatus get status
        +JmClient? get client
        +ComicStore? get store
        +List~ComicFavorite~ get favorites
        +List~ComicProgress~ get progress
        +Future~void~ ensureStarted(AppRepository repository)
        +Future~void~ retry()
        +Future~void~ reload()
        +Future~void~ setFavorite(ComicFavorite row, bool on)
        +Future~void~ forget(String albumId)
        +Future~void~ clearProgress()
        +void dispose()
    }

    class ComicContext {
        <<InheritedNotifier~ComicController~>>
        +static ComicController of(BuildContext context)
        +static ComicController? maybeOf(BuildContext context)
    }

    class ComicStore {
        +static Future~ComicStore~ open()
        +Future~List~ComicProgress~~ progress()
        +Future~void~ remember(ComicProgress row)
        +Future~void~ forget(String albumId)
        +Future~void~ clearProgress()
        +Future~List~ComicFavorite~~ favorites()
        +Future~void~ setFavorite(ComicFavorite row, bool on)
    }

    class JmClient {
        +ComicStore store
        +AppRepository repository
        +Future~ComicBook~ album(String id)
        +Future~ComicChapter~ chapter(String id, String albumId)
        +Future~Uint8List~ loadCover(String url)
        +void close()
    }

    class AppTab {
        <<enumeration>>
        explore
        comic
        favoriteComic
        follow
        history
        mine
        +String label
        +IconData icon
        +IconData selectedIcon
    }

    class AppShellState {
        -List~AppTab~ get _tabs
        -Widget _root(AppTab tab)
        -void _select(AppTab tab)
    }

    class FavoriteComicPage {
        +VoidCallback onBrowse
        -ComicController comic
        -void _open(ComicFavorite row)
        -void _unfavorite(ComicFavorite row)
    }

    class ComicCover {
        +JmClient client
        +String url
    }

    class HistoryPage {
        +LocalStore store
        +bool root
        -bool _showComic
        -TextEditingController _query
        -void _openComic(ComicProgress row)
        -void _forgetComic(ComicProgress row)
        -void _clearComic()
    }

    class ComicHistorySection {
        +List~ComicProgress~ progress
        +String query
        +ValueChanged~ComicProgress~ onOpen
        +ValueChanged~ComicProgress~ onForget
    }

    ComicContext o-- ComicController : notifier
    ComicController --> ComicStatus : _status
    ComicController --> ComicStore : _store
    ComicController --> JmClient : _client
    AppShellState --> ComicContext : provides
    AppShellState --> AppTab : _tabs / _root
    FavoriteComicPage --> ComicContext : of()
    FavoriteComicPage --> ComicCover : builds
    FavoriteComicPage --> JmClient : 续读/详情
    HistoryPage --> ComicContext : of()
    HistoryPage --> ComicHistorySection : 漫画分区
    ComicHistorySection --> ComicController : 读取 progress
    ComicHistorySection --> ComicProgress : 分组渲染
```

#### 关键签名说明

```dart
// lib/comic/comic_store.dart —— 新增
Future<void> clearProgress() async {
  await _progress.writeAsString(jsonEncode([]));
}

// lib/comic/comic_controller.dart —— 新增
enum ComicStatus { loading, missing, failed, ready }

class ComicController extends ChangeNotifier {
  ComicStatus get status;
  JmClient? get client;
  ComicStore? get store;
  List<ComicFavorite> get favorites;
  List<ComicProgress> get progress;

  /// 惰性初始化，幂等：首次调用才 open/ping/建 client；
  /// status 已 ready 或正在 opening 时直接返回。
  Future<void> ensureStarted(AppRepository repository);

  /// 模块缺失/网络失败后重新 ping。
  Future<void> retry();

  /// 重读 favorites() + progress() 并 notifyListeners。
  Future<void> reload();

  /// 收藏/取消收藏（内部写 store 后 reload）。
  Future<void> setFavorite(ComicFavorite row, bool on);

  /// 删除单条进度。
  Future<void> forget(String albumId);

  /// 清空全部进度。
  Future<void> clearProgress();
}

// lib/ui/comic/comic_context.dart —— 新增
class ComicContext extends InheritedNotifier<ComicController> {
  const ComicContext({super.key, required ComicController controller, required super.child})
      : super(notifier: controller);
  static ComicController of(BuildContext context);
  static ComicController? maybeOf(BuildContext context);
}
```

```dart
// lib/ui/shell/app_shell.dart —— AppTab 新增（插入在 comic 与 follow 之间，保证导航顺序「发现/漫画/追漫/追剧/历史/我的」）
enum AppTab {
  explore('发现', Icons.explore_outlined, Icons.explore),
  comic('漫画', Icons.menu_book_outlined, Icons.menu_book_rounded),
  favoriteComic('追漫', Icons.favorite_border_rounded, Icons.favorite_rounded),
  follow('追剧', Icons.bookmark_border_rounded, Icons.bookmark_rounded),
  history('历史', Icons.history_rounded, Icons.history_rounded),
  mine('我的', Icons.person_outline_rounded, Icons.person_rounded);
  ...
}
```

```dart
// lib/ui/history/history_page.dart —— State 新增字段
bool _showComic = false; // false=影视(默认), true=漫画

// 漫画分区数据不落地到本地 State，而是响应式读 controller：
final comic = ComicContext.maybeOf(context);
final progress = comic?.progress ?? const <ComicProgress>[];
```

---

### 4. 程序调用流程

#### 4.1 进入追漫 Tab：初始化 + 续读

```mermaid
sequenceDiagram
    participant U as 用户
    participant S as AppShell
    participant F as FavoriteComicPage
    participant C as ComicController
    participant ST as ComicStore
    participant J as JmClient
    participant D as ComicDetailPage
    participant R as ComicReaderPage

    U->>S: 点击「追漫」Tab
    S->>F: _root(AppTab.favoriteComic)（IndexedStack 常驻）
    F->>C: ensureStarted(repository)
    alt 首次初始化
        C->>ST: open()
        ST-->>C: ComicStore
        C->>C: resourceSettings() + ComicProxy.resolve()
        C->>C: comicInvoke('ping')
        alt ping 失败（未安装禁漫天堂）
            C-->>F: notifyListeners(status=missing)
            F-->>U: StatusView「还没有安装禁漫天堂」+ 重新检查 → retry()
        else ping 成功
            C->>J: new JmClient(store, repository, proxy)
            C->>ST: favorites() + progress()
            ST-->>C: favorites, progress
            C-->>F: notifyListeners(status=ready)
        end
    end
    F-->>U: 渲染收藏列表（封面/书名/作者/续读进度）
    U->>F: 点击某部漫画
    alt 有 progress（albumId 命中）
        F->>R: openPage(ComicReaderPage(client, albumId, chapterId, title, initialPage))
    else 无 progress
        F->>D: openPage(ComicDetailPage(client, book))
    end
    R-->>F: 返回（阅读过程中已 remember 进度）
    F->>C: reload()
    C->>ST: favorites() + progress()
    ST-->>C: 最新数据
    C-->>F: notifyListeners（续读提示刷新）
```

#### 4.2 历史页切到漫画分区

```mermaid
sequenceDiagram
    participant U as 用户
    participant H as HistoryPage
    participant C as ComicController
    participant ST as ComicStore
    participant R as ComicReaderPage

    H->>C: didChangeDependencies → ensureStarted(repository)
    U->>H: 点击「漫画」SegmentedButton
    H->>H: setState(_showComic=true)
    H->>C: 响应式读取 progress（InheritedNotifier 依赖）
    C-->>H: List~ComicProgress~
    H-->>U: ComicHistorySection 按 WatchPeriod 分组渲染
    U->>H: 点击某条漫画记录
    H->>R: openPage(ComicReaderPage(albumId, chapterId, title, page))
    R-->>H: 返回
    H->>C: reload()
    C->>ST: progress()
    ST-->>C: 最新
    C-->>H: notifyListeners
    U->>H: 点「清空漫画」
    H->>H: 确认弹窗
    H->>C: clearProgress()
    C->>ST: clearProgress() + progress()
    ST-->>C: []
    C-->>H: notifyListeners（空态）
```

---

### 5. Anything UNCLEAR（待明确事项 / 假设）

1. **续读「话数」文案的字段限制**：`ComicProgress` 只有 `title`（章节标题字符串）与 `page`（0 起始页），**没有独立的章序数字**。追漫卡片与历史条目中的续读提示采用「续读：`{title}` · 第 `{page + 1}` 页」，无法精确显示「第 N 话」。若需要章序，需扩展 `ComicProgress` 存 `chapterIndex`（改动更大，默认不做）。
2. **导航拥挤风险**：手机底栏 6 项（`NavigationBar` 固定高度 72）、电视顶栏 6 项 + `SourceBar` 可能偏挤。默认接受（label 均为 2 字）；若验收时过挤，再评估压缩 icon/label 或分组，不阻塞本次实现。
3. **`ComicPage` 迁移范围**：已决策把 `ComicPage` 一并迁移到 `ComicController`（单客户端、缓存一致）。若希望最小化对现有漫画页的改动，可退化为「漫画页保留自有 client，追漫/历史共享 ComicContext」，此时存在 2 个 client（功能可用但收藏状态可能跨页短暂不同步）。
4. **漫画历史「编辑多选」与「封面」**：PRD 定为 P2，本期不做。单条删除直接提供删除按钮（可加轻量确认弹窗）。
5. **控制器销毁时的并发安全**：`dispose()` 关闭 `HttpClient` 前用 `_disposed` 标志位，`ensureStarted` 的后续 `notifyListeners` 需检查 `_disposed`，避免切档案时在已销毁的 ChangeNotifier 上通知。

---

## Part B：任务分解

### 6. Required Packages（依赖包）

预期**无新增**第三方依赖，仅复用项目现有依赖：

```
# 无新增；沿用已声明的：
# flutter / flutter_localizations / path / path_provider / crypto
```

### 7. Task List（按实现顺序）

#### T01：漫画共享上下文基础设施（P0，无依赖）

在根导航器之上建立单一 `ComicController + ComicContext`，补齐 `clearProgress`，并让 `ComicPage` 迁移到共享上下文。

**Source Files**
- `lib/comic/comic_controller.dart`（新增）
- `lib/ui/comic/comic_context.dart`（新增）
- `lib/comic/comic_store.dart`（修改：+`clearProgress()`）
- `lib/ui/app.dart`（修改：`MaterialApp.builder` 挂载 `ComicContext`，`_DuanjuAppState` 增加 `_comic/_comicEpoch` 按 `profileEpoch` 生命周期管理）
- `lib/ui/comic/comic_page.dart`（修改：`didChangeDependencies` 改为 `comic.ensureStarted(repo)`；`_client/_start/_missing/_failed/_opening` 由 `comic.status` 派生；收藏/进度改读 `comic.favorites/progress`；`_toggleFavorite`→`comic.setFavorite`；`_openBook` 返回后 `comic.reload()`）

**Dependencies**：无
**Priority**：P0

#### T02：追漫导航 + 追漫页（P0，依赖 T01）

新增第 6 个 `AppTab`，实现追漫 Tab 落地页与共享封面组件。

**Source Files**
- `lib/ui/shell/app_shell.dart`（修改：`AppTab` 插入 `favoriteComic`；补 `_tabs`/`_root`/`onKeyEvent` 三个 switch；`_root` 接入 `FavoriteComicPage(onBrowse: () => _select(AppTab.comic))`）
- `lib/ui/comic/favorite_comic_page.dart`（新增：收藏列表 + 续读/取消收藏/空态/去浏览；支持 phone/pad/window/television 四形态，电视复用 `wrapGridRow`/`revealFocus`）
- `lib/ui/comic/comic_widgets.dart`（新增：抽取 `ComicCover`）
- `lib/ui/comic/comic_page.dart`（修改：私有 `_Cover` 替换为共享 `ComicCover`）

**Dependencies**：T01
**Priority**：P0

#### T03：历史页漫画分区（P0，依赖 T01）

历史页新增「影视 / 漫画」切换与漫画记录分区（异步 progress 响应式读取 + 续读/单删/清空/空态）。

**Source Files**
- `lib/ui/history/history_page.dart`（修改：`_showComic` 状态；顶部 `SegmentedButton` 切换；`_comicBody` 分支；`_openComic/_forgetComic/_clearComic`；影视路径 header 加入切换控件，漫画路径隐藏源筛选 chips）
- `lib/ui/history/comic_history_section.dart`（新增：漫画记录分组渲染、按书名过滤、空态、单条删除按钮、续读回调）
- `lib/comic/comic_controller.dart`（复用：`progress/forget/clearProgress/reload`）
- `lib/comic/comic_store.dart`（复用：`progress/forget/clearProgress`）

**Dependencies**：T01
**Priority**：P0

> 说明：T02 与 T03 互不依赖，可并行；两者都仅依赖 T01。

### 8. Shared Knowledge（跨文件约定）

#### 8.1 AppTab 新增枚举值的连锁点（务必逐一核对）

在 `lib/ui/shell/app_shell.dart` 中，`AppTab` 新增 `favoriteComic` 后：

| # | 位置 | 影响 | 处理 |
|---|---|---|---|
| 1 | `enum AppTab`（28–39 行） | 插入 `favoriteComic`，位于 `comic` 与 `follow` 之间 | 显式新增（带 label/icon/selectedIcon） |
| 2 | `_navigators`（106–108）、`_tabFocus`（109）、`_tabScrolls`（110） | `for (final _ in AppTab.values)` 生成数组 | **自动扩容，无需手改**（依赖枚举声明顺序，勿打乱） |
| 3 | `_tabs` getter（193–204） | switch 表达式**穷尽检查** | **必须补** `AppTab.favoriteComic` 到 `explore||comic||follow||mine => true` 分支，否则编译失败 |
| 4 | `_root(tab)`（309–326） | switch 表达式**穷尽检查** | **必须补** `AppTab.favoriteComic => FavoriteComicPage(onBrowse: () => _select(AppTab.comic))` |
| 5 | `build` 内 `onKeyEvent` 的 `entry` switch（425–430） | switch 表达式**穷尽检查** | **必须补** `AppTab.favoriteComic` 到 `explore||comic||history => null` 分支（追漫页无专用 entryFocus） |
| 6 | `_televisionHeader()`（455–482） | 遍历 `_tabs` | 自动生效（`_tabFocus[tab.index]` 用命名 index，自动正确） |
| 7 | `_wide()`/`_SideBar`（484+） | 遍历 `tabs` | 自动生效 |
| 8 | 手机 `NavigationBar`（388–401） | 遍历 `tabs`，`selectedIndex: tabs.indexOf(_tab)` | 自动 6 项 |
| 9 | `_followFocus`（269–279） | `_tabFocus[_tab.index]` / `indexWhere` | 自动（命名 index） |
| 10 | `_badged`（451） | 仅 mine 有 badge | 无需改动 |
| 11 | `_root` 内 `AppTab.follow.index`（315）、`AppTab.mine.index`（324） | 是**命名枚举 `.index`**，非裸整数 | 插入新枚举后自动 +1，**无需手改** |

> 结论：真正会「编译失败强制提醒」的是 **#3/#4/#5 三个 switch 表达式**；其余数组、遍历、`.index` 引用均自动。

#### 8.2 ComicContext / ComicController 使用约定

- **挂载层级**：`ComicContext` 在 `MaterialApp.builder` 内、根 Navigator 之上；所有页面（含 `openPage` 推到根导航器的非 root `HistoryPage`）都能 `ComicContext.of(context)`。
- **惰性初始化**：创建控制器**不 ping**；首个使用 UI 调用 `ensureStarted(AppScope.of(context).repository)`（幂等）。
- **写操作收敛**：增删收藏/进度一律走 `comic.setFavorite/forget/clearProgress`；不要绕过控制器直接写 `client.store`（详情页/阅读器内部的 `store` 直写保留，但调用方在 `openPage` 返回后必须 `comic.reload()`）。
- **响应式读取**：`ComicContext.of(context)` 建立依赖，控制器 `notifyListeners` 自动重建；不要在 State 里缓存 `favorites/progress` 副本。
- **生命周期**：`_DuanjuAppState` 按 `store.profileEpoch` 重建控制器并 `dispose`（关闭 `HttpClient`），切换用户档案自动隔离。

#### 8.3 历史页漫画分区数据约定

- 漫画数据是**异步**的，不要塞进影视同步的 `_View`；统一通过 `comic.progress` 响应式读取，`didChangeDependencies` 只负责 `ensureStarted`。
- 时间分组复用 `WatchPeriod.of`，但 `ComicProgress.at` 是**毫秒时间戳**，需 `DateTime.fromMillisecondsSinceEpoch(row.at)` 后再调用。
- 漫画条目 ≤ 20（`remember` 保留最近 20 条），无需分页；空态文案「还没有漫画观看记录」。
- 影视与漫画的「清空/删除」**相互独立**，避免误删另一类数据。

#### 8.4 通用约定

- 续读统一构造 `ComicReaderPage(client, albumId, chapterId, title, initialPage)`；无 progress 的收藏回退 `ComicDetailPage(client, book)`。
- 列表内容过 `comicBlocked([...])` 过滤（沿用 `lib/comic/blocklist.dart`）。
- 页面字符串与提示均为中文。

### 9. Task Dependency Graph

```mermaid
graph TD
    T01[T01 漫画共享上下文基础设施]
    T02[T02 追漫导航 + 追漫页]
    T03[T03 历史页漫画分区]
    T01 --> T02
    T01 --> T03
```
