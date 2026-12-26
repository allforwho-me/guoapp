# 交接记录

Cursor 和 WorkBuddy 改这个仓库时，都遵守下面三条。

## 共同规则

1. 每次改动之前，先读本文件，再运行 `git log -20 --stat` 和 `git status`。记下对方改了什么、为什么改、工作区里有没有还没提交的改动。如果本文件和当前代码或 git 记录不一致，以当前代码和 git 为准，并告诉用户。
2. 本文件记在对方名下的改动，不要覆盖，也不要回退，除非用户明确要求。工作区若有未提交的改动，先告诉用户，不要自行丢弃。
3. 每次改动之后，在记录区最上方追加一条：北京时间、修改方（Cursor 或 WorkBuddy）、涉及文件、改了什么、为什么、如何验证、还没做完的部分。然后用同样的摘要执行 `git commit`。

## 记录

### 2026-12-26 16:22（北京时间）

- 修改方: Cursor
- 文件: 新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 089734F1F8678BBEC11C335F194ADEECA772637638E3BD0D78BF79A5C5663A42。图标字体已换进 data\flutter_assets\fonts\MaterialIcons-Regular.otf，SHA256 为 7217A4A30369BA71F9D475ECACC2DD0C15CE9130700A6ECAE786EA6628A2361A。旧文件备份后缀为 bak-20261226-162243。
- 改了什么: 把带可见图钉的播放界面装进正在使用的小果影视，并换上含空心、实心图钉字形的图标字体。源码没有再改。
- 为什么: 只换 app.so 时，旧字体没有图钉字形，按钮位置在、图标画不出来。
- 怎么验证: `flutter build windows --release --no-pub` 成功。两份 app.so 哈希一致。安装后的字体里能查到 push_pin_outlined 和 push_pin_rounded。
- 未完成: 若小果影视已经打开，要完全退出再打开才会用上新界面和字体。没有在窗口里再看一眼图钉。没有推送到 GitHub。

### 2026-12-26 16:21（北京时间）

- 修改方: Cursor
- 文件: lib/ui/player/player_on_top_button.dart、test/player_on_top_test.dart、CHANGELOG-HANDOFF.md
- 改了什么: 播放界面置顶按钮改成和其他播控一样的白色图钉，打开后换成实心图钉并用主题色。关闭时是空心图钉。按钮仍在全屏左侧，开关和保存方式不变。
- 为什么: 用户确认按钮在全屏左边，悬停能看到提示，但没有图标。安装目录里的 MaterialIcons 字体还是 12 月 4 日那份，里面没有图钉字形。上次只换了 app.so，没有换字体，所以图标画不出来。
- 怎么验证: `flutter test test/player_on_top_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试里关闭时是白色空心图钉，打开后是主题色实心图钉，重启后仍保持。
- 未完成: 提交时还没换上新界面和字体。新界面和字体已在 16:22 那条记录里换上。没有推送到 GitHub。

### 2026-12-26 15:37（北京时间）

- 修改方: Cursor
- 文件: 新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 F8B93532F6C5A488CF3D3F1E2DD6A495A25E0E0D7B6CE5252A7882925CDE703E。旧界面备份为 data\app.so.bak-20261226-153734。
- 改了什么: 把播放界面「置于顶部」按钮的界面装进正在使用的小果影视。源码没有再改。没有重编 guoapp.exe 或 duanju_core.dll，置顶仍走原来的窗口接口。
- 为什么: 编译时两份 app.so 没有被锁住，按约定可以替换。
- 怎么验证: `flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 小果影视进程还在运行，要完全退出再打开才会用上新界面。没有在窗口里一边玩游戏一边点这个按钮。没有推送到 GitHub。

### 2026-12-26 15:33（北京时间）

- 修改方: Cursor
- 文件: lib/window_on_top.dart、lib/ui/player/player_on_top_button.dart、lib/ui/player/player_surface.dart、test/player_on_top_test.dart、CHANGELOG-HANDOFF.md
- 改了什么: 桌面视频播放界面底部控制栏、全屏按钮左侧增加「置于顶部」。打开后窗口保持在其他窗口上方，关掉后恢复普通叠放。选择写入原来的 windowOnTop，和设置里的「窗口置顶」共用，重启后仍然生效。
- 为什么: 用户在玩游戏时，点游戏界面会把视频窗口盖到下面，需要在播放界面直接开关置顶。
- 怎么验证: `flutter test test/player_on_top_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试里点「置于顶部」后窗口置顶并写入偏好，重新读取后仍保持打开，再点「取消置顶」后关闭。
- 未完成: 提交时还没换上新界面。新界面已在 15:37 那条记录里换上。没有在窗口里一边玩游戏一边点这个按钮。没有推送到 GitHub。

### 2026-12-23 19:25（北京时间）

- 修改方: Cursor
- 文件: 新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 3562597DE2D18F013BC3A49430F88E6C9B73335E2C126D6DDF4BB40186D184F6。旧界面备份为 data\app.so.bak-20261223-192501。
- 改了什么: 把漫画和追漫权限开关的界面装进正在使用的小果影视。源码没有再改。
- 为什么: 编译时两份 app.so 没有被锁住，按约定可以替换。
- 怎么验证: `flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 小果影视进程还在运行，要完全退出再打开才会用上新界面。没有在窗口里亲手改红果的漫画权限。没有推送到 GitHub。没有改红果账号的数据。

### 2026-12-23 19:21（北京时间）

- 修改方: Cursor
- 文件: lib/local_profiles.dart、lib/local_store.dart、lib/core_bridge.dart、lib/ui/app.dart、lib/ui/app_scope.dart、lib/ui/users/user_editor.dart、lib/ui/users/users_view.dart、lib/ui/shell/app_shell.dart、lib/ui/comic/comic_page.dart、lib/ui/comic/comic_detail_page.dart、lib/ui/comic/comic_reader_page.dart、lib/ui/history/history_page.dart、test/comic_permission_test.dart、CHANGELOG-HANDOFF.md
- 改了什么: 编辑普通用户时增加「允许漫画」和「允许追漫」，做法和原来的站源、下载开关一样。关掉漫画后，该用户看不到漫画站源和漫画记录。关掉追漫后，看不到收藏和已下载，也不能收藏或下载漫画。旧用户没有这两项时仍默认开放。没有改红果账号里已有的收藏、下载或其它资料。
- 为什么: 管理员从自己切到红果时，原先不能选择是否让红果查看漫画站源和收藏、下载内容。
- 怎么验证: `flutter test test/comic_permission_test.dart test/local_store_access_test.dart test/local_store_test.dart test/comic_page_source_test.dart test/core_bridge_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试里旧用户仍可看漫画和追漫；关掉红果的两项后切换过去不能看漫画接口，重启后仍然关闭；编辑页能关掉这两项并保存。
- 未完成: 提交时还没换上新界面。没有推送到 GitHub。没有改红果账号的数据。

### 2026-12-21 03:14（北京时间）

- 修改方: Cursor
- 文件: 新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 90C375CAD0FFF0A0298324DEB65437C1B0715E22E53162922A6AFBCEE7DDE3EC。旧界面备份为 data\app.so.bak-20261221-031226。
- 改了什么: 把搜索框右侧收藏标签的界面装进正在使用的小果影视。源码没有再改。
- 为什么: 编译时两份 app.so 没有被锁住，按约定可以替换。
- 怎么验证: `flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 没有在窗口里亲手点标签按钮。没有推送到 GitHub。若小果影视当时已经打开，要完全退出再打开才会用上新界面。

### 2026-12-21 03:09（北京时间）

- 修改方: Cursor
- 文件: lib/comic/comic_store.dart、lib/comic/comic_controller.dart、lib/local_store.dart、lib/local_snapshot.dart、lib/ui/widgets/recent_search_field.dart、lib/ui/widgets/source_bar.dart、lib/ui/comic/comic_page.dart、lib/ui/search/search_page.dart、lib/ui/explore/explore_page.dart、test/saved_search_tags_test.dart、test/search_history_test.dart、test/comic_page_source_test.dart、test/comic_sort_order_test.dart、test/comic_source_button_test.dart、test/comic_download_background_test.dart、CHANGELOG-HANDOFF.md
- 改了什么: 漫画搜索框、视频搜索框和搜索页的搜索框右侧加了收藏标签按钮。点开后可以添加自定义标签，点标签会填进搜索框。漫画标签存在 userdata 的 comic\tags.json，视频标签存在当前用户设置里，重启后还在。点搜索框仍按原来的顺序列出搜索记录。长按或右键可以去掉一条收藏标签。
- 为什么: 用户要求增加可自定义的标签收藏，放在搜索框右侧，点开后点标签自动填入搜索框，并且重启后还在。
- 怎么验证: `flutter test test/saved_search_tags_test.dart test/search_history_test.dart test/comic_page_source_test.dart test/comic_sort_order_test.dart test/comic_source_button_test.dart test/comic_download_background_test.dart test/local_store_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试里漫画加上「校园」后点它，搜索框变成校园，再点搜索框仍列出甲。视频搜索框点「古装」后填进古装，再点搜索框仍列出丙。搜索页点「悬疑」后填进悬疑。关掉再打开仓库后标签还在。
- 未完成: 提交时还没换上新界面。新界面已在 03:14 那条记录里换上。没有在窗口里亲手点标签按钮。没有推送到 GitHub。

### 2026-12-21 01:44（北京时间）

- 修改方: Cursor
- 文件: lib/comic/comic_store.dart、lib/comic/comic_controller.dart、lib/ui/comic/comic_page.dart、lib/ui/search/search_page.dart、lib/ui/widgets/source_bar.dart、lib/ui/widgets/recent_search_field.dart、test/search_history_test.dart、test/comic_page_source_test.dart、test/comic_sort_order_test.dart、test/comic_source_button_test.dart、test/comic_download_background_test.dart、CHANGELOG-HANDOFF.md。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 E423811D58C9C4F223B9A2B28588DFF6B1EECDB649B82A10356C0F3B10A2D778。旧界面备份为 data\app.so.bak-20261221-014333。
- 改了什么: 漫画搜索会记下每次搜索，存在 userdata 的 comic\searches.json，重启后还在。点漫画搜索框或视频搜索框，会按最近在前的顺序在框下列出之前的搜索。视频原来的最近搜索继续用，点搜索页的框也会列出。已有漫画测试的内存仓库补了空的搜索记录，避免再去读真实文件。
- 为什么: 用户要求保留每次搜索记录，点击搜索框后按顺序列出之前的搜索，漫画和视频都要有，并且重启后还在。
- 怎么验证: `flutter test test/search_history_test.dart test/comic_page_source_test.dart test/comic_sort_order_test.dart test/comic_source_button_test.dart test/comic_download_background_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试里先搜甲再搜乙，点漫画搜索框后依次出现乙、甲；关掉再打开仓库后顺序还在。视频搜索框和搜索页点开后依次出现丁、丙和夏、春。`flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 小果影视进程还在运行，要完全退出再打开才会用上新界面。没有在窗口里亲手点搜索框。没有推送到 GitHub。

### 2026-12-21 01:20（北京时间）

- 修改方: Cursor
- 文件: 新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 582FFFAC1834639ABA073454CED6C2CA1CB06DC0203E09A52E296AC88C1477BF。旧界面备份为 data\app.so.bak-20261221-012007。
- 改了什么: 把禁漫天堂排序按钮会重新搜索的界面装进正在使用的小果影视。源码没有再改。
- 为什么: 编译时两份 app.so 没有被锁住，按约定可以替换。
- 怎么验证: `flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 小果影视进程还在运行，要完全退出再打开才会用上新界面。没有在窗口里亲手点排序。没有推送到 GitHub。

### 2026-12-21 01:15（北京时间）

- 修改方: Cursor
- 文件: lib/ui/comic/comic_page.dart、test/comic_sort_order_test.dart、CHANGELOG-HANDOFF.md
- 改了什么: 禁漫天堂点最新、人气、喜欢时，如果上一轮列表还在加载，也会按新排序重新搜索第一页。刷新去重改成同时看站源、排序、搜索词和分类，不再只看站源。
- 为什么: 排序按钮点下去会刷新，但同一站源的刷新如果还没结束，新的搜索会被丢掉。第一页仍用旧顺序，后面翻页才带上新排序，看起来顺序没变。
- 怎么验证: `flutter test test/comic_sort_order_test.dart test/comic_page_source_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。列表出来后点人气，第一页请求带 mv。第一页还在加载时点人气，随后第一页请求也带 mv，并显示人气结果。
- 未完成: 提交时小果影视还在运行。新界面已在 01:20 那条记录里换上。没有在窗口里亲手点排序。没有推送到 GitHub。

### 2026-12-20 21:42（北京时间）

- 修改方: Cursor
- 文件: 新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 D4B187C4E4D732D1ADC1EF63A2CB681C645CE9BFD553789E7A354152B38435AB。旧界面备份为 data\app.so.bak-20261220-214247。
- 改了什么: 把漫画图片失败后重建连接的界面装进正在使用的小果影视。源码没有再改。
- 为什么: 编译时两份 app.so 没有被锁住，按约定可以替换。
- 怎么验证: `flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 小果影视进程还在运行，要完全退出再打开才会用上新界面。没有在窗口里再打开一本刚才失败的漫画。没有推送到 GitHub。

### 2026-12-20 21:39（北京时间）

- 修改方: Cursor
- 文件: lib/comic/jm_client.dart、test/comic_image_reconnect_test.dart、CHANGELOG-HANDOFF.md
- 改了什么: 漫画封面或页图加载失败时，先把站源、漫画编号和错误写进 userdata\logs\app.log，再重建这一份 JmClient 的 HTTP 连接并重试一次。下载仍用同一个 JmClient，重建时不强制掐掉还在进行的请求。
- 为什么: 用户确认：图片加载失败后自动重建连接，并且在刷新之前先把失败原因写进日志。
- 怎么验证: `flutter test test/comic_image_reconnect_test.dart test/comic_download_test.dart test/comic_download_background_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。第一次请求返回 HTTP 500 后，日志里有 jmcomic、1499678 和错误，重试拿到图片；连接被关掉后也会重建并重试。下载相关测试仍通过。
- 未完成: 提交时小果影视还在运行。新界面已在 21:42 那条记录里换上。没有在窗口里再打开一本刚才失败的漫画。没有推送到 GitHub。

### 2026-12-20 19:39（北京时间）

- 修改方: Cursor
- 文件: lib/ui/follow/follow_page.dart、lib/ui/shell/app_shell.dart、lib/download_collections.dart、test/follow_download_test.dart、CHANGELOG-HANDOFF.md。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 A18A0F66D9D1D43C31BEA3C682B76C72D4BDA810A740FDD5D80565E2D7C93BD6。旧界面备份为 data\app.so.bak-20261220-193942。
- 改了什么: 追剧顶部可以在追剧和已下载之间切换。已下载按站源列出本机已下完的剧，点开后先取本地文件再播放；看到过的那一集如果已经下载，就从那一集接着播。原来的追剧搜索、筛选、编辑和取消追剧都还在。
- 为什么: 用户要求已下载的视频也像已下载的漫画放进追漫一样，放进追剧里。
- 怎么验证: `flutter test test/follow_download_test.dart test/download_collections_test.dart test/follow_list_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试里追剧仍显示正在追的剧，切到已下载后出现已下载的剧，点开后请求了本地播放地址，没有打开在线详情。`flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 没有在窗口里亲手点开一部已下载的剧看本地播放。没有推送到 GitHub。正在运行的小果影视要完全退出再打开，才会用上新界面。

### 2026-12-19 21:15（北京时间）

- 修改方: Cursor
- 文件: lib/comic/image_decode.dart、lib/comic/jm_client.dart、lib/ui/comic/comic_download_banner.dart、lib/ui/app.dart、test/comic_blocklist_test.dart、test/comic_download_background_test.dart、CHANGELOG-HANDOFF.md。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 FA35323F15BFEDB1FAA1AAF18910040B20F5C8F7597151515E6E27EA2DAE4BDF。旧界面备份为 data\app.so.bak-20261219-211535。
- 改了什么: 漫画页还原（解码、裁切、再编码）改到后台 isolate，下载和阅读都走这条路。后台下载进度改成右下角小卡片，不再铺在窗口顶部。
- 为什么: 下载时滚轮翻浏览页、点开一本漫画会卡住。原因是禁漫页还原在界面 isolate 上同步做，三页一起下时界面线程被占住。磁盘写入本身是异步的，进度也是按页通知下载任务，不是按字节刷整页。顶部进度条挡住浏览。
- 怎么验证: `flutter test test/comic_download_background_test.dart test/comic_download_test.dart test/comic_blocklist_test.dart test/comic_page_source_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。后台还原结果和原来一致。点后台后进度卡片宽小于 240、高小于 72，并且在窗口右下。`flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 没有在窗口里一边下载一边滚浏览页、点开漫画。没有推送到 GitHub。正在运行的小果影视要完全退出再打开，才会用上新界面。

### 2026-12-18 03:36（北京时间）

- 修改方: Cursor
- 文件: lib/comic/comic_download.dart、lib/comic/comic_controller.dart、lib/ui/comic/comic_download_dialog.dart、lib/ui/comic/comic_download_banner.dart、test/comic_download_background_test.dart、CHANGELOG-HANDOFF.md。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 E5F0B1461D4EAB8D13C3F29710B9661FAB4E74327F7C6EA8D629A46E7182245A。updater\tag-filter\build 原先没有，已按当前引擎哈希 30494FB08F9F101A8FBE42568110AAA160EFBD7341F3CFE877DC14214BE3A233 补回 engine.sha256。
- 改了什么: 下载每保存一页只刷新下载任务自己。对话框和顶部进度条仍跟着页数走。漫画列表、阅读页和其它听漫画控制器的界面不再因为每一页保存而整页重建。开始、收到后台、取消、结束仍会通知一次漫画控制器。
- 为什么: 用户要求优化整体代码和架构。整套界面、Go 核心和各站脚本不适合重写，已上线的下载、阅读和分类会一起被换掉。真正多余的结构是：下载进度挂在整个漫画控制器上，每存一页就把所有漫画界面刷一遍。
- 怎么验证: `flutter test test/comic_download_background_test.dart test/comic_download_test.dart test/comic_page_source_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。新测试确认保存一页时漫画控制器只在开始和结束各通知一次，后台下载仍能跑完并提示已保存 4 页。`flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 没有重写整套架构，也没有把打开漫画、翻页、换站源的等待时间变短，那些时间主要花在网站和图片传输上。没有在窗口里再下一本看进度条。没有推送到 GitHub。正在运行的小果影视要关掉再打开。

### 2026-12-16 20:30（北京时间）

- 修改方: Cursor
- 文件: lib/ui/comic/comic_download_dialog.dart、lib/ui/comic/comic_download_banner.dart、lib/ui/app.dart、lib/comic/comic_controller.dart、test/comic_download_background_test.dart、CHANGELOG-HANDOFF.md。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 7BDE51B0260223B03CBD87892FF836B9230DB38902FDB88788A99DDD38AEBD37。
- 改了什么: 点「后台」时先标记下载继续，再关对话框。屏幕顶部留下进度条，并提示「已转到后台，下载还在继续」。下完后的提示会马上换上，不再排在上一条后面。
- 为什么: 点后台后对话框消失，底部那条进度又不显眼，看起来像下载断了。磁盘上的页还在继续写入，这一本最后 141 页都保存了。
- 怎么验证: `flutter test test/comic_download_background_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。点后台后下载仍在跑，出现继续下载的提示，结束后提示已保存 4 页。`flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 没有在窗口里再点一次后台看顶部进度。没有推送到 GitHub。正在运行的小果影视要关掉再打开。

### 2026-12-16 20:08（北京时间）

- 修改方: Cursor
- 文件: lib/comic/comic_download.dart、lib/comic/comic_controller.dart、lib/ui/comic/comic_download_dialog.dart、lib/ui/comic/comic_download_banner.dart、lib/ui/app.dart、test/comic_download_background_test.dart、CHANGELOG-HANDOFF.md。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 21904BC6B329A0AD25388074F1BA6C360B452E332716B76B323C6A6FD8E4298A。
- 改了什么: 漫画下载对话框加了「后台」。点下去对话框关掉，下载继续。屏幕底部留一条进度，点它能把对话框打开，也可以在这条上取消。下完后提示保存了多少页。换站源时不会把正在下的连接关掉。
- 为什么: 用户要求下载时可以收到后台，不必一直停在下载框上。
- 怎么验证: `flutter test test/comic_download_background_test.dart test/comic_download_test.dart test/comic_page_source_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试里点「后台」后下载还在跑，进度条还在，结束后提示已保存 4 页。`flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 没有在窗口里把一本漫画收到后台再接着翻别的页。没有推送到 GitHub。正在运行的小果影视要关掉再打开。

### 2026-12-16 19:51（北京时间）

- 修改方: Cursor
- 文件: lib/ui/comic/comic_page.dart、CHANGELOG-HANDOFF.md。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 71E27949708DB6458D53251613CDFCF986E4E5079B08739461CE01EB3172C792。
- 改了什么: 漫画浏览页的站源分类改成和黄果 AI 发现页一样的下划线分类栏。第一项是全部，后面是这个站源自己的大分类。分类多到放不下时，右侧可以打开全部分类。点开一个大分类后，它的小分类仍出现在分类栏下面。书名、标签、浏览、收藏和排序留在原来的小按钮上。
- 为什么: 用户要求先看黄果 AI 的分类做法，再给漫画各站源加上同样的分类。各站分类数据已经在，只是挤在筛选按钮里，不像发现页那一排。
- 怎么验证: `flutter test test/comic_page_source_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试里点「韩漫」后才出现「更新中」，请求带上对应分类。`flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 没有在窗口里逐个点开分类。禁漫天堂当前接口忽略分类参数，列表不会变，所以仍没有它的分类栏。没有推送到 GitHub。正在运行的小果影视要关掉再打开。

### 2026-12-16 17:02（北京时间）

- 修改方: Cursor
- 文件: modules/drmh/main.js、modules/drmh/manifest.json、modules/index.json、lib/comic/comic_download.dart、lib/ui/comic/favorite_comic_page.dart、test/comic_download_test.dart、CHANGELOG-HANDOFF.md。大人漫画脚本已复制到 userdata\modules\drmh。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 C485838424890C6C74308444F19C5C26EE1731B4743091444269359C2C1717DB。
- 改了什么: 大人漫画详情改从书名和封面缩略图读取，不再把「阅读」「继续读」当成书名或章节。章节用「第01话」这类名字。下载时补上书名、封面和章节名。已下载里如果缺封面或名字是按钮文字，打开追漫时会补上，卡片显示章节名。
- 为什么: 已下载只显示占位图，书名是「阅读」，章节是「继续读」。站点详情页的书名、封面和话数都在，解析读到了阅读按钮上。
- 怎么验证: `flutter test test/comic_download_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。对照大人漫画一本详情页，封面在缩略图的 data-original 上，章节链接文字是第01话，阅读按钮会被跳过。`flutter build windows --release --no-pub` 成功。node --check 通过。
- 未完成: 没有在窗口里重新打开已下载看封面是否补上。没有推送到 GitHub。正在运行的小果影视要关掉再打开，再进一次追漫的已下载。

### 2026-12-16 16:52（北京时间）

- 修改方: Cursor
- 文件: lib/ui/comic/favorite_comic_page.dart、lib/ui/comic/comic_page.dart、lib/ui/shell/app_shell.dart、lib/comic/comic_download.dart、test/comic_download_test.dart、CHANGELOG-HANDOFF.md。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 5FC8C202BA8F3D7F63AF6CF59CCBE1D3879E1FC3629E51BB95909F8F450779B0。
- 改了什么: 已下载从漫画浏览页挪到追漫。追漫顶部可以在收藏和已下载之间切换。已下载按站源分组，点进一本打开下载详情，能看章节并删除。浏览页不再放已下载。
- 为什么: 用户要求把下载详情放进追漫，并自由切换收藏和已下载。
- 怎么验证: `flutter test test/comic_download_test.dart test/comic_page_source_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。两个站源的下载会一起列出来。`flutter build windows --release --no-pub` 成功，两份 app.so 已替换。
- 未完成: 没有在窗口里点开追漫切换。没有推送到 GitHub。正在运行的小果影视要关掉再打开。

### 2026-12-16 16:19（北京时间）

- 修改方: Cursor
- 文件: lib/comic/comic_download.dart、lib/comic/comic_store.dart、lib/comic/jm_client.dart、lib/ui/comic/comic_download_dialog.dart、lib/ui/comic/comic_detail_page.dart、lib/ui/comic/comic_reader_page.dart、lib/ui/comic/comic_page.dart、test/comic_download_test.dart、CHANGELOG-HANDOFF.md。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 4E3F042DAEDE2E3F4EE23F5EE9D97FDBB1997BB9AB81F788A81A118D66A1576A。
- 改了什么: 漫画详情可以下载整本，阅读页可以下载当前这一话。图片保存在本机漫画目录的 downloads 里。漫画页书名、收藏那一排加上「已下载」，点开后不用再向网站要正文。已下载的详情里可以删除。
- 为什么: 用户要求给漫画加下载。
- 怎么验证: `flutter test test/comic_download_test.dart test/comic_reader_paging_test.dart test/comic_page_source_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。下载目录会记住书名，后补的一话不会把书名改掉。`flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 没有在窗口里实际下一本。没有推送到 GitHub。正在运行的小果影视要关掉再打开，才会出现下载按钮。

### 2026-12-14 20:01（北京时间）

- 修改方: Cursor
- 文件: modules/wnacg/main.js、modules/wnacg/manifest.json、modules/index.json、CHANGELOG-HANDOFF.md。同样的脚本已复制到安装目录 userdata\modules\wnacg。
- 改了什么: 绅士漫画阅读页从画廊脚本里取出图片地址时，把校验参数一并保留。站点自己的收藏提示图不再放进正文。
- 为什么: 浏览页能打开，点进一本后阅读界面图片出不来。画廊给出的正文地址不带校验参数时，图片站返回 403。
- 怎么验证: 用当前画廊页跑了解析，20 张正文地址都带着校验参数，收藏提示图不在里面。其中一张用本机代理请求，返回 200 的 webp；去掉校验参数的同一地址返回 403。node --check 通过。
- 未完成: 没有在窗口里重新打开一本绅士漫画。没有推送到 GitHub。正在运行的小果影视要关掉再打开，才会用上新的站源脚本。

### 2026-12-14 17:16（北京时间）

- 修改方: Cursor
- 文件: lib/comic/reader_paging.dart、lib/ui/comic/comic_reader_page.dart、test/comic_reader_paging_test.dart、CHANGELOG-HANDOFF.md。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 E8D3EEC40A37821D5C463CF2814EAF3480D04DEDE4FD3A108BA69FD4096FC857。
- 改了什么: 漫画阅读里，某一页从占位高度变成真实高度时，如果这一页在视口上方，或者变矮后视口会落到它下面，滚动位置会跟着挪，让眼前这一页留在原地。
- 为什么: 往上滚时，上一页先按比较高的占位排进来。真实图片更矮时，同一滚动位置会落到后面那一页，看起来像滚轮向上却跳到了下一页。
- 怎么验证: `flutter test test/comic_reader_paging_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试把 1000 像素高的页缩成 400，滚动停在这一页底部附近，校正后仍停在这一页上。`flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。
- 未完成: 没有在窗口里用滚轮来回翻页。没有推送到 GitHub。正在运行的小果影视要关掉再打开，才会用上这个阅读修正。

### 2026-12-14 17:00（北京时间）

- 修改方: Cursor
- 文件: lib/ui/comic/comic_page.dart、lib/comic/comic_controller.dart、lib/comic/jm_client.dart、test/comic_page_source_test.dart，以及 modules 里除禁漫天堂以外的漫画站源 main.js、manifest.json、modules/index.json、CHANGELOG-HANDOFF.md。脚本已复制到安装目录 userdata\modules。新界面 app.so 已换进 data\app.so 和 updater\tag-filter\build\app.so，SHA256 为 BB9C9F851240A48C343C8E8FEB74EB594C6E53CB872B4C3505B3B370DD20D45B。
- 改了什么: 漫画页书名、标签那一排加上各站自己的大分类。点开一个大分类，才在同一排出现它的小分类。选中后列表按这个分类重新加载。拷贝漫画的大分类是题材首字母，点开后才是具体题材。大鸟、大人是地区或类型，点开后是连载和完结。第一漫画点开后是连载和全本。绅士漫画点开后是汉化、日语、English。包子漫画点开地区后是题材。nhentai 和 hitomi 点开类型后是语言。ACG 漫画网的导航分类没有下一层。
- 为什么: 用户要求把站源原有的分类查看放进红框那一排，并且只有点开大分类才显示对应小分类。
- 怎么验证: `flutter test test/comic_page_source_test.dart test/comic_source_button_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试里点「韩漫」后才出现「更新中」，请求里带上对应分类。`flutter build windows --release --no-pub` 成功，两份 app.so 哈希一致。分类网址对照过各站自己的分类页。
- 未完成: 没有在窗口里逐个点开分类。禁漫天堂当前接口忽略分类参数，列表不会变，所以没有加它的分类按钮。没有推送到 GitHub。正在运行的小果影视要关掉再打开，才会用上新界面。

### 2026-12-14 16:33（北京时间）

- 修改方: Cursor
- 文件: modules/daniao、modules/drmh、modules/diyimh、modules/acgxmh 的 main.js 和 manifest.json，modules/index.json，CHANGELOG-HANDOFF.md。同样的脚本已复制到安装目录 userdata\modules。
- 改了什么: 列表不再要求封面必须是链接里面的 img。大鸟、大人的封面在链接自己的 data-original 上，书名在 title 上，现在能收进列表。第一漫画预览用图片上的书名，不再把「韩漫 / 连载」这类分类当成书名。ACG 的书名在链接和图片的 title、alt 上，链接里没有文字，现在也会收进列表。
- 为什么: 这三个站源打开后是「没有找到漫画」。第一漫画预览页只显示分类，点进去才有书名。对照站点返回的页面，封面和书名都不在旧解析器读取的位置。
- 怎么验证: 用站点页面跑了同一套解析。大鸟 151 本、大人 67 本、第一漫画 20 本，书名里没有「分类 / 连载」这种短标签。ACG 用和软件相同的浏览器指纹打开标签页，页面里有 /h/ 链接，解析会取 title 和 alt。node --check 通过。
- 未完成: 没有在窗口里重新打开这四个站源看一眼。没有推送到 GitHub。

### 2026-12-14 16:09（北京时间）

- 修改方: Cursor
- 文件: modules/daniao、modules/drmh、modules/baozi、modules/wnacg、modules/acgxmh、modules/diyimh 的 main.js 和 manifest.json，modules/index.json，CHANGELOG-HANDOFF.md。同样的脚本已复制到安装目录 userdata\modules。
- 改了什么: 大鸟禁漫在 daniao3.com 失败后试 www.daniao3.com、daniao2.com。大人漫画在 drmh3.com 失败后试 drmh2.com。包子漫画先试实测能返回目录的接口，目录失败再换下一个；章节页遇到验证页或没有正文时，再试 webmota、kukuc、twmanga、dinnerku。绅士漫画先试实测能打开的网址，失败再换下一个，发布页加上 wnacglink.com。ACG 漫画网和第一漫画各加上不带 www 的同一域名。这四个网页站源的请求函数原先把系统接口名盖住了，请求根本发不出去，这次一并改掉。连上的域名会记住 6 小时。
- 为什么: 用户要求给连不上或容易连不上的漫画站源加备用网址，连不上时自动换下一个。
- 怎么验证: node --check 通过这六个 main.js。备用域名是上一轮经本机代理实测返回目录页的地址。没有把测过连不上的域名加进优先列表。
- 未完成: 没有在窗口里逐个打开站源。ACG 漫画网目前仍会被验证页拦住，没有找到另一套相同路径的活站点。第一漫画没有找到能用同一路径的第二站。没有重新编译 app.so，也没有推送到 GitHub。

### 2026-12-14 15:26（北京时间）

- 修改方: Cursor
- 文件: CHANGELOG-HANDOFF.md。安装目录里换上的是已编译的 data/app.so，以及启动器用来回写界面的 updater/tag-filter/build/app.so。源码没有新的行为改动。
- 改了什么: 把 14:09 那次修好的界面重新放回正在运行的小果影视，并换成启动器下次启动时会恢复的那一份。旧的启动器副本备份为 updater/tag-filter/build/app.so.bak-20261213-223033。
- 为什么: 15:22 启动器再次执行「恢复标签筛选和漫画阅读」，用 12 月 13 日 22:30 的 app.so 盖掉了 14:09 的修复。那一版在站源列表还没出来时把地球按钮关掉，按钮变灰，点击没有反应。引擎 flutter_windows.dll 的 SHA256 仍是 30494FB08F9F101A8FBE42568110AAA160EFBD7341F3CFE877DC14214BE3A233，和这次界面是同一套构建，可以换回去。
- 如何验证: 换上之后再走一遍启动器。data/app.so 的 SHA256 仍是 CB6EEE5D3CC308EBE7F4D6AFA5CBE2B6C19D872D93B1720BCF2C70B1D79241E1，没有被旧界面盖掉。guoapp.exe 已重新打开（pid 25684）。
- 未完成: 没有在窗口里亲手点地球图标。没有推送到 GitHub。以后换界面，除了 data/app.so，还要同时更新 updater/tag-filter/build/app.so，否则下次从启动器打开会把旧界面写回来。

### 2026-12-14 14:09（北京时间）

- 修改方: Cursor
- 文件: lib/ui/comic/comic_page.dart、test/comic_page_source_test.dart、CHANGELOG-HANDOFF.md；已安装目录的 data/app.so
- 改了什么: 漫画页自己监听站源控制器。换站源时立刻改标题、清掉上一站的书，等新站源连上后再按那个站源搜索。没有改 WorkBuddy 的锁定白名单，也没有改「列表一拿到就广播」。已重新编译，新的 app.so 换进 G:\com.yingshib.xg\data\（旧文件备份为 app.so.bak-20261214-140953），并重新打开了小果影视。
- 为什么: 地球按钮能选中别的站源，selected.json 也会写成新站源，但页面构建过程中控制器的通知到不了漫画页，标题和书架就停在禁漫天堂。
- 如何验证: `G:\flutter\bin\flutter.bat test test/comic_page_source_test.dart test/comic_source_button_test.dart --dart-define=DISABLE_REMOTE_IMAGES=true` 通过。测试里从禁漫天堂换到拷贝漫画后，标题变成「拷贝漫画」，书架换成新站源的书。`flutter build windows --release --no-pub` 成功。安装目录里的 app.so 与这次构建产物 SHA256 一致：CB6EEE5D3CC308EBE7F4D6AFA5CBE2B6C19D872D93B1720BCF2C70B1D79241E1。
- 未完成: 没有在已打开的窗口里亲手点另一个站源再看一眼。没有推送到 GitHub。没有提交 Go 编译缓存和 duanju_core.dll。当前 userdata/comic/selected.json 是用户刚才选中的 baozi，没有改回禁漫天堂。

### 2026-12-14 13:13（北京时间）

- 修改方: Cursor
- 文件: lib/comic/comic_controller.dart、lib/ui/comic/comic_source.dart、CHANGELOG-HANDOFF.md；已安装目录的 data/app.so
- 改了什么: 地球按钮不再因为站源列表为空而被关掉。列表还在读时点下去会等到列表出来再打开面板；一个站源都没有时弹出「还没有可切换的漫画站源」。连接还没结束时选中的站源会先记下，连接结束后再切换，不再被丢掉。保留 13:06 那次「列表一拿到就广播」和 WorkBuddy 的锁定白名单。已用当前源码重新编译，并把新的 app.so 换进 G:\com.yingshib.xg\data\（旧文件备份为 app.so.bak-20261214-131302）。
- 为什么: 13:06 的修复还在源码里，正在运行的是 12 月 13 日的界面。设了软件密码后读设置会慢或失败，这段时间按钮的 onPressed 是空的，点击没有反应。
- 如何验证: `G:\flutter\bin\flutter.bat test test/comic_source_button_test.dart` 两条都通过。`flutter build windows --release` 成功。新 app.so 已换上，guoapp.exe 能启动并保持运行。
- 未完成: 没有在已设密码的界面里亲手点地球图标确认面板弹出。没有推送到 GitHub。没有提交 Go 编译缓存和 duanju_core.dll。

### 2026-12-14 13:06（北京时间）

- 修改方: Cursor
- 文件: lib/comic/comic_controller.dart、lib/ui/comic/comic_source.dart、test/comic_source_button_test.dart、CHANGELOG-HANDOFF.md
- 改了什么: 漫画站源列表一拿到就广播，不再等资源设置和后面的 ping。地球按钮在列表还没到、设置还在读时仍保留点击，点下去会等到列表出来再打开「漫画站源」。没有撤掉 WorkBuddy 把 `comicInvoke` 放进锁定白名单的改动。
- 为什么: 设了软件密码后，读设置会失败，地球按钮的 `onPressed` 要等站源列表公布才有。列表又被挡在这次失败和后续连接后面，这段时间点击没有反应。白名单没有修掉这个空点击。
- 如何验证: `G:\flutter\bin\flutter.bat test test/comic_source_button_test.dart`，设了密码和没设密码两条都通过。安装包要重新编译 Flutter 后，完全退出再打开，漫画页地球图标应能弹出站源。
- 未完成:
  1. 没有推送到 GitHub。
  2. 没有重新编译，也没有替换已安装的小果影视。本次只跑了上面这条测试。
  3. 需要用户完全退出后，用这次源码重新编译再打开，确认地球按钮能切换站源。

### 2026-12-14 12:38（北京时间）

- 修改方: Cursor
- 文件: CHANGELOG-HANDOFF.md、README.md、lib/core_bridge.dart、lib/comic/comic_controller.dart、lib/comic/comic_store.dart、lib/comic/jm_client.dart、lib/comic/reader_paging.dart、lib/ui/app.dart、lib/ui/shell/app_shell.dart、lib/ui/settings/settings_sections.dart、lib/ui/comic/comic_page.dart、lib/ui/comic/comic_detail_page.dart、lib/ui/comic/comic_reader_page.dart、lib/ui/comic/comic_context.dart、lib/ui/comic/comic_source.dart、lib/ui/comic/comic_widgets.dart、lib/ui/comic/favorite_comic_page.dart、lib/ui/history/history_page.dart、lib/ui/history/comic_history_section.dart、modules/index.json、modules/jmcomic/、modules/acgxmh/、modules/baozi/、modules/copymanga/、modules/daniao/、modules/diyimh/、modules/drmh/、modules/hitomi/、modules/nhentai/、modules/wnacg/、native/core/app_runtime.go、native/core/app_download_transfer.go、native/core/provider_host.go、native/core/module_comic_test.go、test/comic_blocklist_test.dart、test/comic_reader_paging_test.dart、test/comic_search_page_test.dart、docs/
- 改了什么: 把工作区里尚未提交的最新源码打成一次提交，供上传 GitHub。保留 WorkBuddy 01:10 那条还没入库的改动（`comicInvoke` 在锁定时放行；读代理设置失败时用默认设置继续），并带上当前代码里的其余改动：漫画多站源模块与索引、Go 侧 `comicInvoke('sources')` 枚举、阅读页与切换站源、追漫与漫画历史、按站源代理合并漫画站源、下载断流后从 `.part` 续传。没有改写或回退 WorkBuddy 的记录和代码。
- 为什么: 用户要求把最新版上传 GitHub。
- 如何验证: `git log -1` 能看到这次提交；`git status` 只剩下未纳入的构建产物；GitHub 上 `allforwho-me/guoapp` 的 `main` 最新提交与本地 SHA 一致。
- 未完成:
  1. 未提交 `native/.gocache`（Go 编译缓存）、`native/bridge/duanju_core.dll`，以及 cgo 生成的 `native/bridge/duanju_core.h`。这些路径仓库原先不跟踪。
  2. 没有推 `origin`（github.com/Xanerix/guoapp）。当前账号没有 push 权限，那是上游。
  3. 沿用 WorkBuddy 的未完成项：需重新编译并部署 Go 核心后，在应用里确认锁定状态下能切换漫画站源。本次没有新开修复。
  4. 追漫、漫画历史、下载断流续传需要在应用里实测。

### 2026-12-14 01:10（北京时间）

- 修改方: WorkBuddy
- 文件: lib/core_bridge.dart、lib/comic/comic_controller.dart
- 改了什么:
  1. `core_bridge.dart` 的 `_call()` 里，把 `action == 'comicInvoke'` 加入 `unrestricted` 白名单，使漫画浏览/站源枚举这类只读操作在「锁定」（用户设密码）状态下不再被 `access?.locked` 拦截。
  2. `comic_controller.dart` 的 `_connect()` 里，给 `repository.resourceSettings()` 加 try-catch 兜底，锁定/非管理员环境下读代理设置失败时用 `const ResourceSettings()` 继续，避免漫画站源枚举被连带中断；并补 `import '../resource_settings.dart'`。
- 为什么: 用户给小果影视设了软件密码（locked=true），导致漫画板块切换站源按钮灰掉、无法切换。根因是 `comicInvoke` 的 action 不在 `_call()` 的 `unrestricted` 白名单里，被「请先解锁当前用户」拦截，站源列表拉取失败走兜底单站源；配合 Go 侧 `comicInvoke('sources')`（Cursor 新增）需要重新编译核心 dll 才能枚举多站源。
- 如何验证: 重新编译 Flutter 与 Go 核心后，启动应用，漫画板块右上角地球图标可点击，弹出「漫画站源」面板并列出多个漫画站源。
- 未完成:
  1. 本次改动**尚未提交 git**（用户要求暂缓，等待与 Cursor 协商提交范围）。
  2. 需用户重启小果影视实测「切换站源」是否恢复。
  3. Go 核心 `duanju_core.dll` 需重新编译并部署（`comicInvoke('sources')` 的 `comicSourceList()` 分支是 Cursor 新增的，运行目录旧 dll 不含此分支）。

### 2026-12-14 01:02（北京时间）

- 修改方: Cursor
- 文件: CHANGELOG-HANDOFF.md
- 改了什么: 创建这份交接文件，并写上双方都要遵守的共同规则。
- 为什么: Cursor 和 WorkBuddy 此前各自改代码，互相看不到对方的改动。
- 如何验证: 文件在仓库根目录；`git log` 能看到这次提交。
- 未完成: 这份文件没有未完成项。
