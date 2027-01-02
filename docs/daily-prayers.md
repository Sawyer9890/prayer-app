# 更新 Today 的祷告词

Today 的祷告词都在 [`Selah/Content/daily.json`](../Selah/Content/daily.json)。现在有 30 组，每组 5 篇，每篇有中文和英文。App 按日期取当天那一组，同一天所有人看到的都一样，30 天用完从头循环。

## 怎么更新

不用重新上架，用浏览器就能做：

1. 在 GitHub 上打开 `daily.json`，点铅笔图标编辑。可以改现有的，也可以增加或减少组数。
2. 把最上面的 `version` 加 1。手机只下载版本号更大的内容。
3. 提交时选择新建分支并开 PR。自动检查会指出格式错误、漏掉的时段或语言，以及忘记改版本号。
4. 另一个人看过内容，合并。几分钟后新内容就发布了。

用户下次打开 App 时会收到，每台手机每天最多检查一次，所以全部更新大约要一天。组数变了，当天对应的是哪一组也会跟着变。

要撤回改动，把内容改回去，`version` 仍然加 1。

## 格式

```json
{
  "version": 2,
  "daily": [
    {
      "morning": {
        "en": ["Heavenly Father,", "…", "In Jesus’ name, Amen."],
        "zh-Hans": ["亲爱的天父：", "…", "奉主耶稣基督的名祷告，阿们。"]
      },
      "midday": {}, "afternoon": {}, "evening": {}, "bedtime": {}
    }
  ]
}
```

每句话一个字符串，朗读时一句一句高亮。引用经文时，英文用 Berean Standard Bible，中文用和合本，两者都可以免费使用。

## 怎么运作

- 合并到 `main` 后，`.github/workflows/daily-prayers.yml` 把文件发布到 <https://sawyer9890.github.io/prayer-app/daily.json>。
- App 自带一份，没有网络也能用。下载失败或内容不完整时，继续用已有的，下次打开再试。
- 下载时不发送用户的任何资料。

## 要注意的设置

- **首次使用**：仓库 Settings → Pages → Source 选 **GitHub Actions**，只需要做一次。
- **仓库改成私有**：免费账号的 GitHub Pages 会自动下线，App 会停在最后一次收到的内容。GitHub Pro 可以在私有仓库继续使用。
- **不要改仓库名或用户名**：已经安装的 App 只认上面这个网址。
