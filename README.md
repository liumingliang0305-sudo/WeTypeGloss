<h1 align="center">WeTypeGloss</h1>

<p align="center"><strong>微信拼音打中文，英文紧跟候选显示。</strong></p>
<p align="center">
  从中文候选出现到英文显示，<strong>中位延迟约 31 毫秒</strong>，<strong>P95 约 50 毫秒</strong>。<br>
  <sub>v0.1.0 · 30 次真实试打，按屏幕画面变化估算 · <a href="Measurements/README.md">查看测量方法与原始数据</a></sub>
</p>
<p align="center">
  <a href="https://github.com/liumingliang0305-sudo/WeTypeGloss/releases/download/v0.2.0/WeTypeGloss-0.2.0-macOS-arm64.zip"><strong>下载 v0.2.0 · Apple Silicon</strong></a>
  &nbsp; · &nbsp; <a href="https://github.com/liumingliang0305-sudo/WeTypeGloss/releases/latest">版本说明与校验值</a>
  &nbsp; · &nbsp; <a href="#常见问题">常见问题</a>
</p>

<p align="center">
  <img src="docs/images/wetype.png" width="510" alt="输入 nengli，微信拼音首选词是能力"><br>
  <img src="docs/images/gloss.png" width="278" alt="WeTypeGloss 在下方用相同编号显示英文，第一项为 ability">
</p>

<p align="center">用微信实测的 <code>nengli</code> 候选回放新版浮窗。只返回拼音的项会跳过，其他编号保持不变。</p>

WeTypeGloss 是一款 macOS 菜单栏工具，只适配微信拼音的单行候选。灵感来自 [jsogn 的 Glint](https://github.com/jsogn/Glint)，感谢原作者。WeTypeGloss 可以独立运行，无需安装 Glint。

## 常用词先显示，不等整行翻完

输入 `nengli` 时，词典一查到「能力」就显示 **ability**。同一行里有生词，Apple 本机翻译会稍后补上。继续打字时，旧候选的译文会被丢弃。

| 测量范围 | 中位耗时 | P95 |
| --- | ---: | ---: |
| v0.1.0 中文候选出现 → 英文显示（30 次试打，屏幕估算） | 约 31 毫秒 | 约 50 毫秒 |
| v0.2.0 拿到样例文本 → 提交浮窗（两轮各 300 次回放） | 1.02–1.63 毫秒 | 2.49–2.57 毫秒 |

P95 表示约 95% 的样本耗时不超过该值。回放不含发现候选和屏幕刷新。屏幕估算存在采样误差，首版尚未达到 P95 16 毫秒的目标。

想在自己的 Mac 上试试？点击「译 → 测试微信候选延迟…」可自动试打 30 次，查看应用内部耗时。

## v0.2.0 · 更贴近办公和聊天的英文

「登录」显示 **log in**，「部署」显示 **deploy**，「库存」显示 **inventory**。对话里常用的「收到」和「辛苦了」也可以直接查到。

<p align="center">
  <img src="docs/images/software.png" width="559" alt="六个软件与办公词的英文示例"><br>
  <sub>浮窗回放示例　1 登录　2 部署　3 项目　4 权限　5 性能　6 库存</sub>
</p>

合并后的词典共 **150,678 条**，其中 685 条由人工精选。多词典选词和英文词频排序都在打包前完成，打字时只查一份本地词表。[查看新旧版回放对比](Measurements/README.md) · [查看选词规则](docs/dictionary.md)

## 第一次使用

**适用环境**　Apple Silicon Mac（M 系列芯片），macOS 26 或更高版本。已在 macOS 26.3.2、微信输入法 3.0.2 上实测。当前仅提供 arm64 安装包。

> [!IMPORTANT]
> v0.2.0 使用本机临时签名，未经 Apple 公证。请核对下载来源。若 macOS 提示无法验证开发者，请先阅读 [Apple 关于打开未知开发者 App 的说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)。也可以[从源码构建](#从源码构建)。

1. **安装**　下载上方 ZIP，解压后把 `WeTypeGloss.app` 移到「应用程序」再打开。它在屏幕顶部的菜单栏显示 **译!**，没有主窗口。
2. **授权**　点 **译! → 开启辅助功能权限…**，在「系统设置 → 隐私与安全性 → 辅助功能」打开 **WeTypeGloss**。找不到它时，点列表下方的 **＋**，选择刚安装的应用。
3. **试打**　切到微信拼音，在文本编辑里输入 `nengli`，先别按空格。看到「能力」下方的 **ability** 就说明已正常工作。选词或按 Esc 可收起提示。

| 试着输入 | 中文候选 | 对应英文 |
| --- | --- | --- |
| `nengli` | 能力 | ability |
| `nihao` | 你好 | hello |
| `nenglibuzu` | 能力不足 | lack of ability |

## 输入时会发生什么

- **跟着候选走**　最多显示前六项的英文，编号与微信一致。浮窗不接收点击，也不抢输入焦点。屏幕下方空间不足时会移到候选栏上方。
- **离线查词**　内置约 15 万个词条。如果只想用词典，可以在「译」菜单关闭「用本机翻译补充生词」。
- **只在本机处理**　辅助功能用于读取微信输入法的候选和位置。按键事件只用来唤醒读取，应用不检查按键内容、不读取编辑器正文，也不保存输入历史。日常使用无需录屏权限。

## 常见问题

**开关已经打开，为什么菜单里还是「译!」？**

先退出并重新打开 WeTypeGloss。更新版本或重新构建后，系统可能仍记着旧签名。在辅助功能列表中移除旧的 WeTypeGloss，再用 **＋** 添加当前安装的那一份并打开开关。Glint 的授权不能共用。

**有「译」，却看不到英文？**

点开菜单，检查是否显示「正在跟随微信拼音」。如果已暂停，点「继续显示」。确认正在使用微信拼音的单行候选，并用 `nengli` 试打。若有两个浮窗重叠，请暂时暂停 Glint，或退出重复启动的 WeTypeGloss。

**为什么有些编号没有英文，或者显示的是拼音？**

表情和没有译文的候选会跳过，后面的编号保持不变。新版会过滤 Apple 本机翻译原样返回的拼音，例如「能利 → Nengli」。词典中的地名会保留。生词补充需要安装 Apple 中英翻译包。每个词只显示一个释义，多义词、姓名和不同的拼音写法仍可能判断不准。

## 从源码构建

需要 Swift 6.3、macOS 26 SDK。建议安装完整 Xcode 以运行测试，词表已随仓库提供。

```sh
git clone https://github.com/liumingliang0305-sudo/WeTypeGloss.git
cd WeTypeGloss
Scripts/test.sh
Scripts/build-app.sh
open -R dist/WeTypeGloss.app
```

把访达中选中的应用移到「应用程序」再打开。测试脚本只为当前命令选择 Xcode，不改变系统的开发工具设置。默认使用临时签名，也可以用环境变量 `SIGN_IDENTITY` 指定签名身份。

## 致谢与数据许可

- **[Glint](https://github.com/jsogn/Glint)** 提供了在输入法候选旁显示译文的灵感。项目参考了它的[微信适配思路](https://github.com/jsogn/Glint/blob/cf6489b85af675287f92ab0e7c6ddcd123088259/Packages/GlintMac/Sources/GlintMac/Accessibility/WeTypeCandidateReader.swift)，用 Swift 和 AppKit 独立实现候选读取和浮窗。
- **[CC-CEDICT](https://www.mdbg.net/chinese/dictionary?page=cc-cedict)** 和 **[英文 Wiktionary](https://kaikki.org/dictionary/Chinese/index.html)** 提供中英释义，**[ECDICT](https://github.com/skywind3000/ECDICT)** 提供选词用的英文词频。合并词表按 [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) 提供。[署名与来源](Sources/WeTypeGloss/Resources/NOTICE.txt) · [ECDICT 许可](Sources/WeTypeGloss/Resources/LICENSE-ECDICT.txt) · [词表生成方法](docs/dictionary.md)
