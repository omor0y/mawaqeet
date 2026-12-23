"""adhkar.json -> App/AdhkarTable.swift. The texts were taken by a program out of the hadith books themselves, word by word; do not edit them by hand. Run: python3 ios/tools/adhkar.py"""
import json, os
H = os.path.dirname(os.path.abspath(__file__)); J = json.load(open(H + '/adhkar.json', encoding='utf8')); L, D = J['lists'], J['days']; V = json.load(open(H + '/voices.json', encoding='utf8'))   # text -> the name of its recording in Voices
q = lambda s: json.dumps(s, ensure_ascii=False); T = []
for l in L:
    for i in l['items']:
        if i['text'] not in T: T.append(i['text'])
o = '// Written by tools/adhkar.py out of adhkar.json. Do not edit.\n\nextension Adhkar {\n    static let texts: [String] = [\n' + ',\n'.join('        ' + q(t) for t in T) + '\n    ]\n    static let voices: [String] = [' + ', '.join(q(V.get(t, '')) for t in T) + ']\n    static let names: [String] = [' + ', '.join(q(l['name']) for l in L) + ']\n'
for n, l in enumerate(L): o += f'    private static let list{n}: [Item] = [\n' + ',\n'.join(f"        Item(text: {T.index(i['text'])}, times: {i['times']}, source: {q(i['source'])}, note: {q(i['note'])})" for i in l['items']) + '\n    ]\n'
o += '    static let lists: [[Item]] = [' + ', '.join(f'list{n}' for n in range(len(L))) + ']\n}\n\nextension Days {\n    static let all: [Day] = [\n' + ',\n'.join(f"        Day(group: {d['group']}, month: {d['month']}, day: {d['day']}, title: {q(d['title'])}, text: {q(d['text'])}, source: {q(d['source'])})" for d in D) + '\n    ]\n}\n'
open(H + '/../App/AdhkarTable.swift', 'w', encoding='utf8').write(o); print(len(T), 'texts')
