"""Writes the adhkar into the app. The texts in adhkar.json were taken by a program out of the hadith books themselves; do not edit them by hand."""
import json,sys,os
here=os.path.dirname(os.path.abspath(__file__)); J=json.load(open(here+'/adhkar.json',encoding='utf8')); L,DAYS=J['lists'],J['days']
q=lambda s: json.dumps(s,ensure_ascii=False)
V=json.load(open(here+'/voices.json',encoding='utf8')) if os.path.exists(here+'/voices.json') else {}   # text -> the name of its recording
seen=[]
for l in L:
    for i in l['items']:
        if i['text'] not in seen: seen.append(i['text'])
if len(sys.argv)>1:   # for the iPhone
    o='// Written by tools/adhkar.py out of adhkar.json. Do not edit.\n\nextension Adhkar {\n    static let texts = [\n'+',\n'.join('        '+q(t) for t in seen)+']\n    static let voices = ['+', '.join(q(V.get(t,'')) for t in seen)+']\n'
    o+='    static let lists: [(name: String, items: [Item])] = [\n'+',\n'.join('        ('+q(l['name'])+', [\n'+',\n'.join(f"            Item(text: {seen.index(i['text'])}, times: {i['times']}, source: {q(i['source'])}, note: {q(i['note'])})" for i in l['items'])+'])' for l in L)+']\n}\n\nextension Days {\n    static let all = [\n'+',\n'.join(f"        Day(group: {d['group']}, month: {d['month']}, day: {d['day']}, title: {q(d['title'])}, text: {q(d['text'])}, source: {q(d['source'])})" for d in DAYS)+']\n}\n'
    open(sys.argv[1],'w',encoding='utf8').write(o)
else:
    o='package com.mawaqeet.app;\n\n/** Written by tools/adhkar.py out of adhkar.json. Do not edit. */\nfinal class AdhkarTable {\n    static final String[] TEXTS = {\n'+',\n'.join('        '+q(t) for t in seen)+'};\n    static final int[] VOICES = {'+', '.join('R.raw.'+V[t] if t in V else '0' for t in seen)+'};\n'
    o+='    static final String[] NAMES = {'+', '.join(q(l['name']) for l in L)+'};\n'
    o+='    static final Adhkar.Item[][] LISTS = {\n'+',\n'.join('        {'+',\n         '.join(f"new Adhkar.Item({seen.index(i['text'])}, {i['times']}, {q(i['source'])}, {q(i['note'])})" for i in l['items'])+'}' for l in L)+'};\n    static final Days.Day[] DAYS = {\n'+',\n'.join(f"        new Days.Day({d['group']}, {d['month']}, {d['day']}, {q(d['title'])}, {q(d['text'])}, {q(d['source'])})" for d in DAYS)+'};\n}\n'
    open(here+'/../app/src/main/java/com/mawaqeet/app/AdhkarTable.java','w',encoding='utf8').write(o)
print(len(seen),'texts')
