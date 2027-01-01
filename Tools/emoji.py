"""Build the offline search index from the Unicode files listed in DATA.md."""
import re, sys, unicodedata, xml.etree.ElementTree as ET
from pathlib import Path
src = Path(sys.argv[1])
terms = {}
for name in ('annotations.xml','annotationsDerived.xml'):
    for node in ET.parse(src/name).iter('annotation'):
        key = node.attrib['cp'].replace('\ufe0f','')
        if node.get('type') != 'tts':
            terms[key] = node.text or ''
def normalize(text):
    return ' '.join(re.findall('[a-z0-9]+',unicodedata.normalize('NFKD',text.lower()).encode('ascii','ignore').decode()))
with open('emoji.txt','w') as out:
    for line in (src/'license.txt').read_text().splitlines():
        print('# '+line.rstrip() if line.strip() else '#',file=out)
    for line in (src/'emoji-test.txt').read_text().splitlines():
        if '; fully-qualified' not in line: continue
        icon,version,title = line.split('# ',1)[1].split(' ',2)
        words = normalize(terms.get(icon.replace('\ufe0f',''),'')).split()
        print(icon,normalize(title),' '.join(dict.fromkeys(words)),sep='\t',file=out)
