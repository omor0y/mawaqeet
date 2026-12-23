"""words.txt -> Shared/Table.swift and the names that iOS itself shows. Arabic | English | Urdu | Hindi | Filipino. Run: python3 ios/tools/words.py"""
import os, json, re, glob
H = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); rows = {}
shared = None
for n, l in enumerate((open(H + '/words.txt', encoding='utf8').read() + '\n#app\n' + open(H + '/words-app.txt', encoding='utf8').read()).split('\n'), 1):
    if l == '#app': shared = len(rows)
    if not l.strip() or l.startswith('#'): continue
    c = [x.strip() for x in l.split('|')]; assert len(c) == 5, (n, l); ar, en, ur, hi, fil = c; assert en and ar not in rows, (n, l)
    rows[ar] = r = [ar, en, ur or ar, hi or en, fil or en]
    for x in r[1:]: assert x.count('%s') == ar.count('%s') and x.count('%d') == ar.count('%d'), (n, x)
code = '\n'.join(open(f, encoding='utf8').read() for f in glob.glob(H + '/*/*.swift') if not f.endswith(('Table.swift', 'Words.swift')) and '/Tests/' not in f)
used = {s for s in re.findall(r'"((?:[^"\\]|\\.)*)"', code) if re.search('[\u0600-\u06ff]', s) and '\\(' not in s}; missing = used - set(rows) - {'ش', 'ق', 'ج', 'غ', 'كَانَ', 'قال النبي ﷺ: ', 'أ'}; assert not missing, missing
q = lambda s: json.dumps(s, ensure_ascii=False)
open(H + '/Shared/Table.swift', 'w', encoding='utf8').write('/// Written by tools/words.py from words.txt: Arabic, English, Urdu, Hindi, Filipino.\nenum Table {\n    static let rows: [[String]] = [\n' + ',\n'.join('        [' + ', '.join(map(q, r)) + ']' for r in list(rows.values())[:shared]) + '\n    ]\n}\n')
open(H + '/App/AppWords.swift', 'w', encoding='utf8').write('/// Written by tools/words.py from words-app.txt: the words that only the app needs, not the widgets.\nenum AppWords {\n    static let rows: [[String]] = [\n' + ',\n'.join('        [' + ', '.join(map(q, r)) + ']' for r in list(rows.values())[shared:]) + '\n    ]\n}\n')
app, name, place, alarm = 'أوان', 'مواقيت الصلاة', 'يحدد مكانك عشان يحسب المواقيت ويعرف اسمه. ما ينحفظ إلا في جوالك.', 'عشان يطلع الأذان بوقته حتى لو الجوال صامت.'
for i, l in enumerate(['ar', 'en', 'ur', 'hi', 'fil']):
    for t in ('App', 'Widget'):
        d = f'{H}/{t}/{l}.lproj'; os.makedirs(d, exist_ok=True)
        open(d + '/InfoPlist.strings', 'w', encoding='utf8').write(f'CFBundleDisplayName = {q(rows[app][i])};\n' + (f'NSLocationWhenInUseUsageDescription = {q(rows[place][i])};\nNSAlarmKitUsageDescription = {q(rows[alarm][i])};\n' if t == 'App' else ''))
        open(d + '/Localizable.strings', 'w', encoding='utf8').write(f'"City" = {q(rows["المدينة"][i])};\n"Color" = {q(rows["اللون"][i])};\n"Prayer Times" = {q(rows[name][i])};\n')
print(len(rows), 'texts in five languages,', len(set(rows) - used - {place, alarm, app, name}), 'unused:', *list(set(rows) - used - {place, alarm, app, name})[:8])
