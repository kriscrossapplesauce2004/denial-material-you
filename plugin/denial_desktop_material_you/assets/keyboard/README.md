# The keyboard's words

`en.model.gz` is what the keyboard knows of English: 157,340 words, and which
ones follow each other. `build_model.py` made it from

- the sentences of [Tatoeba](https://tatoeba.org) by its contributors,
  [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/), counted into
  word, pair and triple frequencies;
- the English word list Denial ships, from the Android Open Source Project,
  [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0).

Other languages use the word lists installed with Denial, without knowledge of
which words follow each other.
