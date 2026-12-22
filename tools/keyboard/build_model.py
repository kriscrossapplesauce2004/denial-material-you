#!/usr/bin/env python3
"""Builds the keyboard's word model: which words there are, and how likely
each is after the one or two before it.

    build_model.py WORDS.gz SENTENCES OUT.gz

WORDS is one of Denial's word lists (compositor/text-prediction/data), and
SENTENCES a Tatoeba export (eng_sentences.tsv.bz2, CC BY 2.0) or a plain text
file with a sentence a line. Every 50th sentence is left out for testing.

The file, little-endian and gzipped (osk_model.dart reads it):

    'DKM1', then u32 words, bigrams, trigrams, shortcuts
    per word, most frequent first: u8 length, UTF-8 text, u8 cost, u8 flags
    per shortcut: u8 length, typed, u8 length, replacement
    per word:     u32 number of bigrams it starts, u8 backoff cost
    per bigram:   varint step to the next second word, u8 cost, u8 backoff
    per bigram with a backoff: varint number of trigrams
    per trigram:  varint step to the next third word, u8 cost

A cost is -ln(probability): tenths for words, twentieths elsewhere.
"""
import bz2
import gzip
import math
import re
import struct
import sys
import unicodedata
from collections import Counter, defaultdict

TOKEN = re.compile(r"[A-Za-zÀ-ÖØ-öø-ÿ']+|[.!?;:\n\"()]|[0-9]+")
# The names Tatoeba's sentences are full of; elsewhere they are just names.
CROWDED = {'tom', "tom's", 'mary', "mary's", 'boston', 'sami', "sami's",
           'layla', "layla's", 'ziri', 'yanni', 'skura', 'rima', 'algeria',
           'esperanto', 'tatoeba', 'berber', 'kabyle', 'algerian', 'mennad',
           'baya', 'dan', 'linda', 'fadil', "fadil's", "dan's"}
START, BREAK = -1, -2
MIN_BIGRAM, MIN_TRIGRAM = 2, 3
DISCOUNT = 0.75


def fold(word):
    plain = unicodedata.normalize('NFD', word)
    return ''.join(c for c in plain if unicodedata.category(c) != 'Mn').lower()


def sentences(path):
    if path.endswith('.bz2'):
        with bz2.open(path, 'rt', encoding='utf-8') as lines:
            for line in lines:
                yield line.rstrip('\n').split('\t')[-1]
    else:
        with open(path, encoding='utf-8', errors='replace') as lines:
            for line in lines:
                yield line.rstrip('\n')


def cost(probability, scale):
    return max(0, min(254, round(-math.log(max(probability, 1e-30)) * scale)))


def varint(value):
    out = bytearray()
    while value > 127:
        out.append(value & 127 | 128)
        value >>= 7
    out.append(value)
    return out


def main():
    words_path, text_path, target = sys.argv[1:4]
    display, listed, offensive, shortcuts = {}, {}, set(), []
    with gzip.open(words_path, 'rt', encoding='utf-8') as lines:
        for line in lines:
            if line.startswith('#'):
                continue
            part = line.rstrip('\n').split('\t')
            if part[0].startswith('>'):
                shortcuts.append((part[0][1:], part[1]))
                continue
            low = part[0].lower()
            if low not in listed:
                display[low], listed[low] = part[0], int(part[1])
                if len(part) > 2:
                    offensive.add(low)

    unigrams, bigrams, trigrams = Counter(), Counter(), Counter()
    for number, sentence in enumerate(sentences(text_path)):
        if number % 50 == 49:
            continue
        first, second = BREAK, START
        for token in TOKEN.findall(sentence.replace('’', "'")):
            low = token.lower().strip("'")
            if token in '.!?;:\n"()':
                if token in '.!?':
                    first, second = BREAK, START
                continue
            if low not in listed or low in CROWDED:
                first, second = BREAK, BREAK
                continue
            unigrams[low] += 1
            if second != BREAK:
                bigrams[second, low] += 1
                if first != BREAK:
                    trigrams[first, second, low] += 1
            first, second = second, low

    # The list knows rare words and the sentences common ones: half of each.
    base = {w: math.pow(1.15, f - 255) for w, f in listed.items()}
    whole, seen = sum(base.values()), sum(unigrams.values())
    probability = {w: 0.5 * base[w] / whole + 0.5 * unigrams[w] / seen
                   for w in listed}
    order = sorted(listed, key=lambda w: (-probability[w], w))
    index = {w: i + 1 for i, w in enumerate(order)}
    index[START] = 0  # The start of a sentence is word 0.

    def table(counts, least):
        rows, totals = defaultdict(list), Counter()
        for key, count in counts.items():
            context = tuple(index[w] for w in key[:-1])
            totals[context] += count
            if count >= least:
                rows[context].append((index[key[-1]], count))
        return {context: (sorted(row), totals[context])
                for context, row in rows.items()}

    twos, threes = table(bigrams, MIN_BIGRAM), table(trigrams, MIN_TRIGRAM)
    out = bytearray()
    for word in order:
        text = display[word].encode()
        out += bytes([len(text)]) + text
        out += bytes([cost(probability[word], 10), int(word in offensive)])
    for typed, replacement in shortcuts:
        for text in (typed.encode(), replacement.encode()):
            out += bytes([len(text)]) + text
    head, body, counts, tails = bytearray(), bytearray(), bytearray(), bytearray()
    pairs = triples = 0
    for first in range(len(order) + 1):
        row, total = twos.get((first,), ([], 1))
        kept = sum(count - DISCOUNT for _, count in row) / total
        head += struct.pack('<IB', len(row), cost(max(1 - kept, 1e-4), 20))
        last = 0
        for second, count in row:
            pairs += 1
            body += varint(second - last)
            last = second
            third, seen_pair = threes.get((first, second), ([], 1))
            backoff = 255
            if third:
                kept = sum(c - DISCOUNT for _, c in third) / seen_pair
                backoff = cost(max(1 - kept, 1e-4), 20)
                counts += varint(len(third))
                step = 0
                for word, c in third:
                    triples += 1
                    tails += varint(word - step)
                    tails.append(cost((c - DISCOUNT) / seen_pair, 20))
                    step = word
            body += bytes([cost((count - DISCOUNT) / total, 20), backoff])
    data = b'DKM1' + struct.pack('<IIII', len(order), pairs, triples,
                                 len(shortcuts))
    data += bytes(out + head + body + counts + tails)
    with open(target, 'wb') as file:
        file.write(gzip.compress(data, 9, mtime=0))
    print(f'{len(order)} words, {pairs} pairs, {triples} triples, '
          f'{seen} words read, {len(data)} bytes')


if __name__ == '__main__':
    main()
