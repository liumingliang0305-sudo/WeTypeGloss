"""Build compact simplified Chinese glosses from the MDBG text export."""
import gzip
import re
import sys
from pathlib import Path

target = Path(__file__).resolve().parents[1] / "Sources/WeTypeGloss/Resources"
entries = {}
with gzip.open(sys.argv[1], "rt", encoding="utf8") as source:
    for line in source:
        if line.startswith("#! date="):
            date = line.split("=", 1)[1].strip()
        if line.startswith("#"):
            continue
        head, *definitions = line.strip().split("/")
        _, word, reading = head.split(" ", 2)
        if not re.search("[一-鿿]", word):
            continue
        for definition in definitions:
            gloss = re.sub(r"\([^()]*\)", "", definition).split(";")[0].strip()
            if not 1 <= len(gloss) <= 35 or not re.search("[a-zA-Z]", gloss):
                continue
            if re.search(r"[一-鿿\[\]|\t]|^(CL:|surname |variant |see |also written |abbr\. |old form |old variant )", gloss):
                continue
            rank = (reading[1].isupper(), len(gloss) > 22)
            if word not in entries or rank < entries[word][0]:
                entries[word] = (rank, gloss)
            if len(gloss) <= 22:
                break
with (target / "Words.tsv").open("w", encoding="utf8") as out:
    for word, (_, gloss) in sorted(entries.items()):
        print(word, gloss, sep="\t", file=out)
(target / "NOTICE.txt").write_text(f"""WeTypeGloss – Words.tsv
Derived from CC-CEDICT by the CC-CEDICT contributors, published by MDBG.
Source export {date}
https://www.mdbg.net/chinese/dictionary?page=cc-cedict
Referenced work: CEDICT, Copyright (C) 1997, 1998 Paul Andrew Denisowski.
Changes: selected simplified forms and brief English glosses, removed
annotations and duplicates, converted to TSV. No endorsement implied.
The adapted dictionary remains under Creative Commons Attribution-ShareAlike
4.0 International. https://creativecommons.org/licenses/by-sa/4.0/
""", encoding="utf8")
print(len(entries), date)
