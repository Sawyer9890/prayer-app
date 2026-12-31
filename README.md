# Prayer App

面向海外基督徒的祷告 App，支持 iOS 和 Android。

> `Prayer App` 是暂定名。项目刚起步，目前只有一个能运行的空白首页，功能还没有开始做。

## 技术栈

| 部分 | 选择 | 状态 |
| --- | --- | --- |
| 客户端 | Expo SDK 58（React Native）+ TypeScript | 已搭好，待两人确认 |
| 路由 | Expo Router | 已搭好 |
| 代码检查 | TypeScript、ESLint、Prettier、GitHub Actions | 已搭好 |
| 后端 | 未定 | 见 [产品与待定事项](docs/product.md) |

选 Expo 是因为一套代码可以同时出 iOS 和 Android，而且用 Windows 也能开发。

## 本地运行

需要 Node.js 22.13 或以上的 22.x 版本。

```bash
git clone <仓库地址>
cd prayer-app
npm install
npm start
```

启动后：

- **手机**：装 Expo Go，扫终端里的二维码。提示 SDK 版本不兼容时，先更新 Expo Go。
- **Android 模拟器**：在终端按 `a`。
- **iOS 模拟器**：在终端按 `i`，只能在 Mac 上用。
- **浏览器**：在终端按 `w`，适合快速看界面。

## 常用命令

| 命令 | 作用 |
| --- | --- |
| `npm start` | 启动开发服务 |
| `npm run check` | 提交前跑一遍：类型、代码规范、格式 |
| `npm run format` | 自动整理代码格式 |
| `npx expo install <包名>` | 安装依赖，会自动选和当前 Expo 匹配的版本 |

## 目录结构

```text
src/app/        页面，一个文件对应一个页面
assets/         图标和图片（现在是 Expo 默认图标）
docs/           产品文档
.github/        PR 模板、Issue 模板、自动检查
app.json        App 名称、图标等配置
AGENTS.md       给 AI 编程工具看的 Expo 说明，由 Expo 官方模板生成
```

组件、工具函数等放在 `src/` 下、`src/app/` 之外，例如 `src/components/`。用到时再建，引用写 `@/components/...`。

## 协作方式

`main` 始终保持能运行。每件事开一个分支，通过 PR 合并，由另一个人看过再合。具体步骤见 [CONTRIBUTING.md](CONTRIBUTING.md)。
