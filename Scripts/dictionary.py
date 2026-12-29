"""Precompute one short gloss per word. No ranking or extra databases at runtime."""
import argparse
import csv
import gzip
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RESOURCES = ROOT / "Sources/WeTypeGloss/Resources"
ANNOTATION = re.compile(r"\([^()]*\)")
META = re.compile(
    r"^(?:CL:|classifier |surname |variant (?:of|form)|see [一-鿿]|also (?:written|pr\.)|abbr\.|"
    r"old (?:form|variant)|lit\. |short for |alternative (?:form|spelling) of |(?:simplified|traditional) (?:form of |Chinese character)|"
    r"transliteration |used (?:to |other |as )|form of |same as |literally )", re.I
)
DIALECT = {"archaic", "obsolete", "literary", "historical", "dialectal", "Cantonese",
           "Hokkien", "Hakka", "Teochew", "Wu", "Min-Nan", "Jin", "rare", "dated",
           "alt-of", "form-of", "nonstandard", "classical", "vulgar", "derogatory"}


def english_ranks(path):
    # ECDICT is English -> Chinese. Never reverse its translations into guesses.
    ranks = {}
    with path.open(encoding="utf-8-sig", newline="") as source:
        for row in csv.DictReader(source):
            rank = int(row["frq"] or 0) or int(row["bnc"] or 0)
            if rank > 0:
                word = row["word"].lower()
                ranks[word] = min(rank, ranks.get(word, rank))
    return ranks


def alternatives(definition):
    # Prefer a single usable gloss over a list of synonyms or cross-references.
    if META.match(definition):
        return
    clean = ANNOTATION.sub("", definition)
    for position, piece in enumerate(clean.split(";")):
        gloss = " ".join(piece.split()).strip('"').removeprefix("fig. ").removeprefix("to ").strip()
        gloss = re.sub(r"\b(sb|sth)\b", lambda m: "someone" if m[1] == "sb" else "something", gloss)
        if not 1 <= len(gloss) <= 35 or META.match(gloss) or gloss.startswith(("used in ", "lit. ")):
            continue
        if not re.fullmatch(r"[A-Za-zÀ-ÖØ-öø-ÿĀ-ž0-9 %&+'/.,!?-]+", gloss) or not re.search("[a-zA-Z]", gloss):
            continue
        if re.search(r"^(?:a|an|the|of|or|and)$|(?: or| and|,)$", gloss):
            continue
        yield position, gloss


def collect(choices, word, definition, source, priority):
    for position, gloss in alternatives(definition):
        # A later synonym can win through independent agreement or a better domain.
        score = priority - min(position, 4) - min(8, len(gloss) // 8) - gloss.count(" ")
        scores = choices[word].setdefault(gloss, {})
        scores[source] = max(score, scores.get(source, -100))


def read_cedict(path, choices):
    with gzip.open(path, "rt", encoding="utf8") as source:
        for line in source:
            if line.startswith("#"):
                continue
            head, *definitions = line.strip().split("/")
            _, word, reading = head.split(" ", 2)
            if not re.search("[一-鿿]", word):
                continue
            for index, definition in enumerate(definitions):
                score = 10 - min(index, 5) - 5 * reading[1].isupper()
                if "(computing)" in definition:
                    score += 5
                if re.search(r"\((?:archaic|literary|old|dialect|derog|slang|euphemism)", definition):
                    score -= 6
                collect(choices, word, definition, "CC-CEDICT", score)


def read_wiktionary(path, choices):
    with gzip.open(path, "rt", encoding="utf8") as source:
        for line in source:
            entry = json.loads(line)
            if entry.get("lang_code") != "zh" or entry["pos"] not in {
                "noun", "verb", "adj", "adv", "intj", "phrase", "pron", "conj", "num"
            }:
                continue
            forms = [f["form"] for f in entry.get("forms", []) if f.get("tags") == ["Simplified-Chinese"]]
            word = forms[0] if forms else entry["word"]
            if not re.fullmatch("[一-鿿]{2,10}", word):
                continue
            for index, sense in enumerate(entry["senses"]):
                glosses = sense.get("glosses")
                if not glosses or DIALECT.intersection(sense.get("tags", [])):
                    continue
                technical = "computing" in sense.get("topics", [])
                score = 8 - min(index, 4) + 4 * technical
                collect(choices, word, glosses[-1], "Wiktionary", score)


def choose(options, ranks):
    def score(gloss):
        sources = options[gloss]
        rank = ranks.get(gloss.lower(), 0)
        bonus = 2 if 0 < rank <= 5000 else int(0 < rank <= 30000)
        return max(sources.values()) + 4 * (len(sources) - 1) + bonus
    return max(options, key=score)


def generate(args):
    ranks = english_ranks(args.ecdict)
    choices = defaultdict(dict)
    read_cedict(args.cedict, choices)
    read_wiktionary(args.wiki, choices)
    preferred = {}
    for line in (ROOT / "Dictionary/Preferred.tsv").read_text(encoding="utf8").splitlines():
        if not line or line.startswith("#"):
            continue
        word, gloss = line.split("\t")
        if word in preferred or not word or not gloss or len(gloss) > 35:
            raise ValueError(f"Invalid or duplicate preferred word: {word}")
        preferred[word] = gloss
    counts = Counter()
    changed_by_frequency = 0
    entries = {}
    for word, options in choices.items():
        if word in preferred:
            continue
        gloss = choose(options, ranks)
        counts[" + ".join(options[gloss])] += 1
        if len(options) > 1 and gloss != choose(options, {}):
            changed_by_frequency += 1
        entries[word] = gloss
    entries.update(preferred)
    print(dict(counts), "preferred", len(preferred), "total", len(entries))
    print("Selections changed by ECDICT frequency:", changed_by_frequency)
    with args.output.open("w", encoding="utf8") as out:
        for word, gloss in sorted(entries.items()):
            print(word, gloss, sep="\t", file=out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cedict", type=Path)
    parser.add_argument("ecdict", type=Path)
    parser.add_argument("wiki", type=Path)
    parser.add_argument("--output", type=Path, default=RESOURCES / "Words.tsv")
    generate(parser.parse_args())
