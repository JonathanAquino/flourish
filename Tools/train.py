"""Build word counts and bounded bigram counts using only the Tatoeba CC0 export."""
import bz2, re, sys, collections
from pathlib import Path
word = collections.Counter()
forms = collections.defaultdict(collections.Counter)
context_forms = collections.defaultdict(collections.Counter)
pair = collections.defaultdict(collections.Counter)
with bz2.open(sys.argv[1], 'rt', encoding='utf8') as source:
    for line in source:
        _, lang, sentence, _ = line.rstrip('\n').split('\t')
        assert lang == 'eng'
        # Skip the beginning of every sentence. Sentence capitals alone are
        # not evidence that the word is a name.
        for segment in re.split(r'[.!?;:\n]', sentence.replace('’', "'")):
            tokens = re.findall(r"[a-zA-Z]+(?:'[a-zA-Z]+)?", segment)
            for left, spelling in zip(tokens,tokens[1:]):
                context_forms[left.lower(),spelling.lower()][spelling] += 1
                forms[spelling.lower()][spelling] += 1
        for part in re.split(r'[.!?;:\n]', sentence.lower().replace('’', "'")):
            tokens = re.findall(r"[a-z]+(?:'[a-z]+)?", part)
            word.update(tokens)
            for left, right in zip(tokens,tokens[1:]):
                pair[left][right] += 1
# Supplement everyday messaging terms and Canadian spellings.
for token in """swipe keyboard autocorrect typing texting pickup groceries playlist latte email iphone wifi
download upload app chat online offline video lunch dinner colour neighbour favourite centre organise
travelling tomorrow tonight weekend meeting appointment message calendar call phone thanks please
okay yep nope sorry hello hey hi home school morning afternoon evening family good love happy birthday
busy soon later shopping coffee work ride park ready address text today friend weather book doctor""".split():
    word[token] += 130
for phrase in ['very good','my god','good morning','thank you','see you','you soon',
               'on my','my way','at home','happy birthday','call me','talk later']:
    a,b = phrase.split()
    pair[a][b] += 120
    word[a]+=120
    word[b]+=120
vocab = [w for w,n in word.most_common() if len(w)<=24 and (len(w)>1 or w in ['a','i'])]
# Keep the app name available without shifting existing word IDs.
if 'topbox' not in vocab:
    vocab.append('topbox')
    word['topbox'] = 3
keep = set(vocab)
total = 0
with Path('words.txt').open('w') as f:
    for w in vocab:
        followers = [f'{v}:{n}' for v,n in pair[w].most_common(14) if v in keep and n>=3]
        total += len(followers)
        print(w,word[w],*followers,file=f)
print(len(vocab),'words',total,'pairs')

# Separate from word IDs, so ranking and existing user histories stay stable.
# Infer usual spellings from repeated occurrences inside sentences only.
with Path('casing.txt').open('w') as f:
    for token in sorted(keep):
        if token == 'topbox':
            print('Topbox',file=f)
            continue
        if len(token)<2 or not forms[token]: continue
        spelling, n = forms[token].most_common(1)[0]
        if spelling != token and n >= 2 and forms[token][token] < 3 and n >= 0.90*sum(forms[token].values()):
            print(spelling,file=f)
    # Ambiguous words can have a consistent spelling after particular words.
    for (left, token), counts in sorted(context_forms.items()):
        if token not in keep or len(token)<2 or not forms[token]: continue
        if not forms[token][token]: continue
        spelling, n = counts.most_common(1)[0]
        if spelling != token and n >= 3 and n == sum(counts.values()):
            print(left,spelling,file=f)
