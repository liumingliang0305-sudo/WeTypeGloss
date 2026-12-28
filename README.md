# WeTypeGloss

macOS 26 菜单栏小工具。微信拼音单行候选出现时，在旁边显示前 6 项中已查到的英文。编号与微信一致，缺词先跳过，翻译返回后补上。浮窗不接收鼠标和键盘，不抢输入焦点。

**灵感来源**　感谢 [jsogn](https://github.com/jsogn) 的 [Glint](https://github.com/jsogn/Glint)。在输入法候选旁显示英文的想法来自 Glint。WeTypeGloss 专注于微信拼音，使用 Swift 和 AppKit 独立实现，可单独安装运行。

## 开始使用

首次使用需要从源码构建。请在 macOS 26 上安装 Xcode 和 Swift 6.3 工具链，然后运行以下命令。

```sh
git clone https://github.com/liumingliang0305-sudo/WeTypeGloss.git
cd WeTypeGloss
Scripts/build-app.sh
mkdir -p ~/Applications
open -R dist/WeTypeGloss.app
```

在访达中把选中的 `WeTypeGloss.app` 拖到个人应用程序文件夹（按 ⌘⇧G，输入 `~/Applications`）。请在安装后再授权，以免系统记住旧的构建版本。

1. 打开 `~/Applications/WeTypeGloss.app`，点菜单栏的「译!」→「开启辅助功能权限…」。在系统设置的「隐私与安全性」→「辅助功能」打开 WeTypeGloss。若列表中没有它，用加号选择该 App。常规使用无需录屏。原版 Glint 的授权不能共用。
2. 切到微信拼音，点「译」确认显示「正在跟随微信拼音」。若刚授权后仍然显示感叹号，退出再打开一次。如两款提示重叠，可暂时暂停原版 Glint。
3. 在文本编辑里输入 `nengli`、`nihao`、`nenglibuzu`，对应首选词应为「能力 ability」「你好 hello」「能力不足 lack of ability」。快速改字后只保留最新译文，选词或按 Esc 后浮窗收起。候选排序受微信个人词频影响。
4. 菜单可暂停显示、关闭本机翻译或启动自动试打。没有安装 Apple 中英翻译包时，内存词典仍可用。短词、多义词与罕见人名的英文仅供参考。

只识别 `com.tencent.inputmethod.wetype.pinyin`，只向 `com.tencent.inputmethod.wetype` 请求辅助功能数据。全局事件仅用来唤醒读取，不查看键值，不访问编辑器正文，不保存输入历史。已授权且使用微信拼音时，活动后约 105 ms 内每次读取完成后等约 4 ms 再检查。候选仍在时降到约 90 ms 一次，无候选时停止定时读取。输入源、前台应用或候选行变化时废弃旧结果。词典先提交，只有生词的本机翻译会等 55 ms，减少连续输入时的无用请求。

## 构建与复测

在项目根目录运行，使用本机 Swift 6.3 及 macOS 26 SDK，无第三方运行库。

```sh
Scripts/test.sh
Scripts/build-app.sh
app="$PWD/dist/WeTypeGloss.app"
"$app/Contents/MacOS/WeTypeGloss" --check
"$app/Contents/MacOS/WeTypeGloss" --bench --translate-test
open "$app"
```

测试脚本仅对当前命令使用完整 Xcode，避开本机命令行工具单独运行 `swift test` 找不到 Testing 模块的问题。构建产物在 `dist/WeTypeGloss.app`，标识为 `local.liumingliang.WeTypeGloss`，与原版 Glint 分开。构建默认使用本机临时签名，未公证。重新构建后需退出并替换旧版，可能要重新授权。可通过环境变量 `SIGN_IDENTITY` 指定已有签名身份。日常只需启动一份。

### 实测记录

2026-12-28，Apple Silicon，macOS 26.3.2，微信输入法 3.0.2，Release 本机版。10 项 Swift Testing 测试通过。覆盖候选拆分、表情、重复词、快速改字、移动、收起、双屏和边缘定位。查词和浮窗回放见 [原始输出](Measurements/replay.txt)。

| 测量范围 | 样本与结果 |
| --- | --- |
| 载入 101,222 个词条 | 该次启动 23.28 ms |
| 解析一行样例文本 | 300 次，P95 0.05442 ms |
| 独立查 6 个词，含未命中 | 300 次，P95 0.00550 ms |
| 样例文本已在内存，到 AppKit 绘制并提交 | 300 次，P50 1.35 ms，P95 2.38 ms，最大 4.15 ms |
| Apple 本地翻译 | 同一批两句分别在请求后 83.28 和 91.65 ms 返回，不含等待 55 ms |
| 未授权、闲置 | 10 秒内进程累计 CPU 时间均显示 0.40 秒，采样 CPU 0.0%，物理内存占用约 28.3 MiB。未测授权后持续输入时的占用 |
| 授权后实测 | 三组首选词及英文均已通过独立窗口截图核对。30 次试打中 30 组取得画面变化，按两行稳定像素的时间差重算 P95 约 50 ms，未达到目标。[采样日志](Measurements/live.txt) |
| 真实读取到提交 | 只有 nihao 的 10 次首选词在最后一键后出现。该组 P95 末键到读取 42.52 ms，读取到提交 5.84 ms，末键到提交 46.38 ms |

这次测试中，输入 nengl 和 nenglibuz 时微信就已显示「能力」和「能力不足」。因此日志中这两组末键样本为 0。原脚本要求 30 次末键都命中，未自动输出屏幕 P95。现已分开统计。屏幕估算取 [原始记录](Measurements/live.txt) 的 30 个 delta 从小到大第 29 个数，包含一次负值。像素变化并不保证每次都精确对应目标文字首次出现，结果仅供排查延迟，不能作为通过验收的依据。

回放取实测的 `1 能力 2 能利 3 能离 4 能来 5 能立 6 能里 7 能` 和两组构造或按画面整理的文本。每组先运行一次，首次分别为 9.21、6.02、1.15 ms，随后交替更新同一个真实浮窗 300 次。回放关闭生词补充，查词单独计时。P95 取排序后第 95% 向上取整的样本。回放不包含微信响应、读取候选和屏幕刷新。**中文出现到英文出现的 P95 ≤ 16 ms 仍未达标。**

### 授权后测真实延迟

- 菜单「测试微信候选延迟…」在独立测试窗口中依次试打三组拼音各 10 次。测试只向自己的输入上下文送键，用 Esc 清除，不操作其他文档。保持窗口在前台，关闭窗口或切到别的应用即可停止。只统计末键后首选词变成预期内容并提交译文的样本，同时报告各组命中数。末键触发读取由测试程序直接唤醒，不含全局事件分发。读到首选词的时间包括输入法处理与候选发现，浮窗提交时间不等于肉眼看到的时间。
- 要测日常输入，退出其他 WeTypeGloss 实例后，可在有权限的启动环境中运行 `open -n -W --stdout "$PWD/.build/measure.log" ~/Applications/WeTypeGloss.app --args --measure 30`。30 秒内手工输入并切换候选，结束时在 .build/measure.log 输出最近事件到读取结果、该次读取、结果到首次浮窗提交的汇总。最近事件可能是辅助功能通知，不能当成末键时间。若命令行显示 `trusted=false`，优先用菜单测试。
- 可选的 `swift Scripts/frames.swift` 需要运行脚本的终端已获录屏权限。脚本会启动已安装版进行试打，使用 ScreenCaptureKit 仅采样微信输入法与测试进程在测试区域的画面，不写图像。使用本机 3.0.2 绿色选中样式、候选高 32 点、浮窗在下方的布局。比较第一项中英文最终稳定图像的起始帧时间戳，仅在 30 次组合完成并取得 30 对画面变化时计算估计值。录屏帧率、丢帧、内容相似或主题变化会影响结果。它不能测量面板物理发光时间。若有效帧率只有 60 Hz，一帧约 16.7 ms，不足以可靠区分 16 ms 临界值。必要时用高速相机逐帧复核。

## 词典与来源

内置 [CC-CEDICT](https://www.mdbg.net/chinese/dictionary?page=cc-cedict) 的简体词与英文短释，经筛选、去重、去注解、转 TSV，另在 Swift 中指定少量高频词义。词表衍生数据按 [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) 提供，署名及版本见 [NOTICE](Sources/WeTypeGloss/Resources/NOTICE.txt)，随 App 打包。无需访问 Glint 的资源或设置。参考了 [Glint 的微信适配思路](https://github.com/jsogn/Glint/blob/cf6489b85af675287f92ab0e7c6ddcd123088259/Packages/GlintMac/Sources/GlintMac/Accessibility/WeTypeCandidateReader.swift)，独立编写读取与渲染逻辑。

更新词表时下载官方文本导出，以下命令会重建 Words.tsv 与 NOTICE.txt，版本取自文件头。

```sh
mkdir -p .build
curl -fL https://www.mdbg.net/chinese/export/cedict/cedict_1_0_ts_utf-8_mdbg.txt.gz -o .build/cedict.gz
python3 Scripts/dictionary.py .build/cedict.gz
```
