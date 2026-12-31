# 协作规范

## 分支

只有 `main` 是长期分支。其他分支都从最新的 `main` 开，合并后删除。

| 前缀 | 用途 | 例子 |
| --- | --- | --- |
| `feat/` | 新功能 | `feat/prayer-list` |
| `fix/` | 修 bug | `fix/reminder-timezone` |
| `docs/` | 文档 | `docs/mvp-scope` |
| `chore/` | 依赖、配置、重构 | `chore/upgrade-expo` |

分支尽量小，最好两三天内能合并。拖得越久，冲突越多。

## 做一件事的流程

1. 开一个 Issue 写清楚要做什么，并指派给自己，避免两个人做重。
2. 从最新的 `main` 开分支：

   ```bash
   git switch main
   git pull
   git switch -c feat/prayer-list
   ```

3. 写代码，提交前运行 `npm run check`。
4. 推送并开 PR：

   ```bash
   git push -u origin feat/prayer-list
   ```

5. 自动检查通过、另一个人批准后，用 **Squash and merge** 合并，然后删除分支。

开发期间 `main` 有更新时，把它合进自己的分支：

```bash
git fetch origin
git merge origin/main
```

## 提交信息

格式是 `类型: 做了什么`，类型和分支前缀一致，例如 `feat: add prayer list screen`。

## 必须遵守

- 不直接推 `main`。
- 不提交密钥。密钥放在 `.env`，这个文件已被 Git 忽略。
- `EXPO_PUBLIC_` 开头的变量会打包进 App，任何人都能看到，不能放密钥。
- 不提交真实用户的祷告内容，包括测试数据和截图。
- 改依赖时，`package.json` 和 `package-lock.json` 一起提交。
- App 界面文字用英文。
