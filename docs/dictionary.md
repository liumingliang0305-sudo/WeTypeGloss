# 词典与来源

内置 [CC-CEDICT](https://www.mdbg.net/chinese/dictionary?page=cc-cedict) 的简体词与英文短释，经筛选、去重、去注解、转 TSV，另在 Swift 中指定少量高频词义。词表衍生数据按 [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) 提供，署名及版本见 [NOTICE](../Sources/WeTypeGloss/Resources/NOTICE.txt)，随 App 打包。

在仓库根目录使用 Python 3 运行以下命令，从官方导出重新生成词表和署名。数据版本取自文件头。

```sh
mkdir -p .build
curl -fL https://www.mdbg.net/chinese/export/cedict/cedict_1_0_ts_utf-8_mdbg.txt.gz -o .build/cedict.gz
python3 Scripts/dictionary.py .build/cedict.gz
```
