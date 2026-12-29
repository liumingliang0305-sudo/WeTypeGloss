# 词表维护

WeTypeGloss 在构建词表时完成选词。输入时仍只查询一份内存词典，不会查网络，也不用加载三份原始数据库。

## 如何选释义

1. **CC-CEDICT** 提供简体中文和多个英文义项。保留分号后的同义词，去掉量词注解、词典交叉引用和冗长的说明。英文动词省略开头的 `to`，保留 `log in` 这类完整短语。
2. **英文 Wiktionary** 补充短语和专业词。优先读取标为简体的词形，过滤部分方言、古义和重定向，给计算机用法加分。同一个英文释义若在两份词典中都出现，会额外加分。
3. **ECDICT** 仅用英文词频辅助排序。优先使用 `frq`，缺失时用 `bnc`。排名在前 5,000 的词加 2 分，前 30,000 的其余词加 1 分。不会反向猜测中文释义，也不会把词频当成唯一依据。
4. **[精选词表](../Dictionary/Preferred.tsv)** 最后覆盖通用译法，优先照顾聊天、办公、业务、软件开发场景。每行一个中文词、一个制表符和一条英文短释，重复词会中止生成。
5. **Apple 本机翻译** 仅在运行时补充缺词。对纯汉字输入，过滤忽略大小写、空格、标点和声调后只剩原词拼音的模型结果。这个过滤不影响词库中已有的北京、上海等地名。多音字和不同拼写仍可能漏过。

每个候选只显示一个译法，不读取正文猜测上下文。例如「登录」优先显示 `log in`，「库存」优先显示 `inventory`，「收到」按聊天场景显示 `got it`。

## v0.2.0 数据

| 最终采用的释义来自 | 词条数 |
| --- | ---: |
| 仅 CC-CEDICT 给出该释义 | 64,103 |
| 两库都给出该释义 | 33,372 |
| 仅 Wiktionary 给出该释义 | 52,518 |
| 精选词表 | 685 |
| 总计 | 150,678 |

构建时还对同一批候选译法执行了一次不加词频分的排序。加入词频后，4,344 条结果发生变化。此数字只反映选词变化，未衡量准确率。

## 重新生成

日常编译无需下载词库。在仓库根目录使用 Python 3.9 及以上版本执行下列命令。两份在线导出会滚动更新，若摘要不同，请核对版本和授权，同步更新署名后再提交新词表。

```sh
mkdir -p .build/dictionaries
curl -fL https://www.mdbg.net/chinese/export/cedict/cedict_1_0_ts_utf-8_mdbg.txt.gz -o .build/cedict.gz
curl -fL https://raw.githubusercontent.com/skywind3000/ECDICT/39cfb9672c0906b63569e0453c2e6abfb9ab182a/ecdict.csv -o .build/dictionaries/ecdict.csv
curl -fL https://kaikki.org/dictionary/Chinese/kaikki.org-dictionary-Chinese.jsonl.gz -o .build/dictionaries/zh.jsonl.gz
shasum -a 256 .build/cedict.gz .build/dictionaries/ecdict.csv .build/dictionaries/zh.jsonl.gz
python3 Scripts/test_dictionary.py
python3 Scripts/dictionary.py .build/cedict.gz .build/dictionaries/ecdict.csv .build/dictionaries/zh.jsonl.gz
Scripts/test.sh
```

默认写入 [Words.tsv](../Sources/WeTypeGloss/Resources/Words.tsv)。可用 `--output .build/preview.tsv` 先比较结果。当前版本输入文件的 SHA-256 如下。

```text
b56226f37b9264c87d5cb31d7e0bd257d44740a45ee9e818aa47b1fbfdc79e45  cedict.gz
d1ecbdf9ee2b920afb6f430ca6b6bb9f559588cf0dff86e04bd255f9390843cc  ecdict.csv
9663c01322014cea417fbe4812cc073ca2d6a6998946edb244bf4f26853819c9  zh.jsonl.gz
```

## 来源和署名

- [CC-CEDICT 社区词典](https://www.mdbg.net/chinese/dictionary?page=cc-cedict)，MDBG 发布，2026-12-27 导出。
- [英文 Wiktionary 中文词条](https://kaikki.org/dictionary/Chinese/index.html)，2026-10-01 数据，2026-10-30 由 Wiktextract 提取。可在 [Wiktionary](https://en.wiktionary.org/) 输入词条查看页面历史及贡献者。若简体词指向繁体主词条，请打开主词条。详见 [Wiktionary 版权说明](https://en.wiktionary.org/wiki/Wiktionary:Copyrights)。
- [ECDICT](https://github.com/skywind3000/ECDICT/tree/39cfb9672c0906b63569e0453c2e6abfb9ab182a)，使用英文频率字段。[MIT 许可](../Sources/WeTypeGloss/Resources/LICENSE-ECDICT.txt)随应用分发。
- 合并、筛选、补充后的词表按 [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) 提供。详见随 App 打包的 [NOTICE](../Sources/WeTypeGloss/Resources/NOTICE.txt)。
