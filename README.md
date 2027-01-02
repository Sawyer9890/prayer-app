# Selah

面向美国基督徒的祷告 App，iOS 原生，用 SwiftUI 编写。界面和文案以 Selah demo 为准。

## 运行

需要 Mac 和 Xcode 26 或以上，App 支持 iOS 17 及以上的 iPhone。

1. 克隆仓库，用 Xcode 打开 `Selah.xcodeproj`。没有第三方依赖，不用另外安装。
2. 顶部选一个 iPhone 模拟器，按 `⌘R` 运行，按 `⌘U` 跑测试。
3. 装到真机：在 Selah target 的 Signing & Capabilities 里选自己的 Team。

没有 Mac 也能看效果：每个 PR 会在 GitHub 的云端 Mac 上编译和测试，并把每个页面截图。打开 PR 的 Checks，进入 CI，在页面底部下载 `screenshots-1`。给 PR 加上 `full-test` 标签，会把全部测试跑 5 轮。

## 目录结构

```text
Selah/Content/    祷告词、问卷和文案，都是 JSON，改文字只改这里
Selah/Model/      数据规则：记录、问卷、日期、页面跳转
Selah/Services/   朗读、语音输入、生成祷告词、订阅
Selah/Design/     颜色、字体、图标
Selah/Views/      页面
SelahTests/       规则测试
SelahUITests/     从头到尾点一遍 App，并截图
scripts/          检查每日祷告词的脚本
docs/             产品文档
```

新建的文件放进对应文件夹即可，Xcode 会自动加入项目。

## 中英文

默认跟随手机语言，也可以在 Settings 的 Language 里选。中文都在 `Selah/Content/` 里带 `zh-Hans` 的文件：

- `prayers.zh-Hans.json`、`copy.zh-Hans.json`：和同名英文文件的结构、`id` 一致，两边要一起改。
- `interface.zh-Hans.json`：按钮、提示和日期格式，左边是代码里的英文原文，右边是中文。英文改了，左边要跟着改，否则会显示英文。
- `questions.json` 只有一份，因为答案按英文保存；它的中文也在 `interface.zh-Hans.json`。

麦克风和语音识别的授权说明在 `Selah/en.lproj` 和 `Selah/zh-Hans.lproj`。
用词：称神为“祢”“神”，经文用和合本。

## 每日祷告词

Today 的祷告词按日期轮换，App 每天检查一次有没有新内容，更新不用重新上架。做法见 [docs/daily-prayers.md](docs/daily-prayers.md)。

## 还没接的部分

- **AI 生成**：每日反思现在用 demo 的固定模板。接入位置是 `Services/PrayerGenerator.swift`，密钥要放在自己的后端，不能放进 App。
- **苹果订阅**：`Services/PlusStore.swift` 是占位。Debug 版点购买会直接解锁，重启 App 后恢复；Release 版不能解锁。
- **App 图标和 Bundle ID**：图标还没有。Bundle ID 暂用 `com.sawyer9890.selah`，上架前确认。

## 协作方式

`main` 始终保持能运行。每件事开一个分支，通过 PR 合并，由另一个人看过再合。具体步骤见 [CONTRIBUTING.md](CONTRIBUTING.md)。
