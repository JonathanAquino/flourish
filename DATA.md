# Model provenance

The bundled words.txt contains counts generated from the English CC0 subset of Tatoeba on 29 December 2026, with original additions in Tools/train.py. The general Tatoeba download has other licences. Use only the CC0 subset for this recipe.

- [Source and licence information](https://tatoeba.org/en/downloads)
- [English CC0 export](https://downloads.tatoeba.org/exports/per_language/eng/eng_sentences_CC0.tsv.bz2)
- Input SHA-256 5f618742ccf2485934b2f56573d6b4f61bc7a6ccc6e87e0c12ddb6a47f554cfa
- Output SHA-256 1f78ea586872ec70065ac18875506824a0feb91caf548760923b42c4dc7584e6

Run `python3 Tools/train.py /path/to/eng_sentences_CC0.tsv.bz2` in the project directory. The upstream snapshot changes regularly. The bundled model contains 39,063 word types and 13,987 bigram counts, including uncommon terms, names and potentially offensive words. Review suggestion quality and vocabulary before distribution. No personal training history is bundled. No licence for public distribution of the app source has been chosen yet.

## Usual spelling

The same CC0 input produces casing.txt, separate from the unchanged word and pair counts. For a lowercase key, Flourish looks up its usual spelling using the last token of a row. Two-token rows include the preceding lowercase word as context. The training script ignores sentence-initial words, requires a repeated form with at least 90% agreement and fewer than three lowercase observations, and records context-specific spellings after three or more unanimous examples. This snapshot has 2,079 standalone spellings and 350 context rows. Some words have several meanings and the source can reflect topic bias.

- casing.txt SHA-256 10f4068ab12c55a57ab34a5a1cce58a3a5a9e914107036cdc946965a1d74e509

## Offline emoji search

Run `python3 Tools/emoji.py DIRECTORY` with [emoji-test.txt](https://unicode.org/Public/emoji/16.0/emoji-test.txt), CLDR 46 English [annotations](https://raw.githubusercontent.com/unicode-org/cldr/release-46/common/annotations/en.xml) and [derived annotations](https://raw.githubusercontent.com/unicode-org/cldr/release-46/common/annotationsDerived/en.xml) saved as annotations.xml and annotationsDerived.xml, and [license.txt](https://www.unicode.org/license.txt). The bundled emoji.txt contains the Unicode license, fully qualified emoji sequences, normalized English names and keywords. The keyboard uses the system font.

## Empty-field suggestions

Count the first English word in each of the 41,516 Tatoeba rows above. Lowercase, normalize curly apostrophes and keep contractions intact. Skip the repeated example name Tom and its possessive (2,853 and 463 occurrences). This is a corpus estimate. The keyboard sorts these starters by your saved overall word counts, breaking ties in this order.

| Starter | Sentences |
|---|---:|
| The | 4,561 |
| I | 3,015 |
| He | 1,143 |
| They | 851 |
| I'm | 743 |
| She | 710 |
| You | 669 |
| We | 658 |
| In | 642 |
| A | 636 |
| It's | 634 |
| What | 606 |
| It | 546 |
| Do | 542 |
| Is | 482 |
| This | 473 |
| If | 445 |
| How | 410 |
| There | 375 |
| Why | 371 |
