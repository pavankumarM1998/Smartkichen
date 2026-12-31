"""Builds the regional recipe books from the short notes in this folder.

  python tool/book/make.py            writes lib/data/book/<name>.dart
  python tool/book/make.py --check    only reports mistakes

phrases.txt  the cooking steps in five languages
words.txt    how ingredients are called inside a sentence
tips.txt     good-to-know lines that fit many dishes
<name>.txt   the dishes. One dish:

  # id | cuisine | meals | level prep cook serves | form | colour
  T title in English | Telugu | Hindi | Tamil | Kannada
  = ingredient 200 g; other 1 tsp ?
  temper oil > mustard,cumin          a step: phrase, lists split by >
  gravy @12l                          timer in minutes and flame l, m or h
  soak rice ~4h                       a time in the words: 20, 4h, night
  pressure toor ^3                    cups of water; whistles after a slash: ^3/4
  soak rice ~4h -                     a minus at the end leaves the sign out
  ! own step in five languages, split by |, and @ if it has a timer
  + own sign for the step above, in five languages
  * own tip in five languages, or * name of a line in tips.txt
"""
import re, sys, os
D = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
R = D + '/../../lib/data/'
L = ['en', 'te', 'hi', 'ta', 'kn']

def rows(name):
    for n, l in enumerate(open(f'{D}/{name}', encoding='utf-8'), 1):
        l = l.strip()
        if l and not (l.startswith('# ') and name in ('phrases.txt', 'words.txt', 'tips.txt')):
            yield n, l

def five(s, where):
    p = [x.strip() for x in s.split('|')]
    if len(p) != 5: raise SystemExit(f'{where}: {len(p)} languages in: {s[:80]}')
    return p

shop = {}
src = open(R + 'ingredients.dart', encoding='utf-8').read()
for l in src.split('\n'):
    f = l.split('|')
    if len(f) == 15: shop[f[0].strip()] = [f[1].strip().lower().split(' (')[0], f[2].strip().split(',')[0]]
for l in open(R + 'names.dart', encoding='utf-8'):
    f = l.strip().split('|')
    if len(f) == 4 and f[0] in shop: shop[f[0]] += [x.split(',')[0] for x in f[1:]]

words = dict(shop)
for n, l in rows('words.txt'):
    p = [x.strip() for x in l.split('|')]
    if len(p) != 6: raise SystemExit(f'words.txt:{n}: {len(p)} parts')
    base = shop.get(p[0], [''] * 5)
    words[p[0]] = [a or b for a, b in zip(p[1:], base)]
    if not all(words[p[0]]) : raise SystemExit(f'words.txt:{n}: empty {p[0]}')

phrases, last = {}, None
for n, l in rows('phrases.txt'):
    if l.startswith('+'): last[1] = five(l[1:], f'phrases.txt:{n}')
    else:
        k, s = l.split('|', 1)
        last = [five(s, f'phrases.txt:{n}'), None]
        phrases.setdefault(k.strip(), []).append(last)
tips = {l.split('|', 1)[0].strip(): five(l.split('|', 1)[1], f'tips.txt:{n}') for n, l in rows('tips.txt')}

def listed(items, i, where):
    w = []
    for k in items:
        if k not in words: raise SystemExit(f'{where}: unknown word {k}')
        w.append(words[k][i])
    if not w: raise SystemExit(f'{where}: empty list')
    if len(w) == 1: return w[0]
    j = {'en': ' and ', 'hi': ' और '}.get(L[i], ', ')
    return ', '.join(w[:-1]) + j + w[-1]

def cups(s, i):
    if s in ('0.5', '.5'): return ['half a cup of water', 'అర కప్పు నీళ్ళు', 'आधा कप पानी', 'அரை கப் தண்ணீர்', 'ಅರ್ಧ ಕಪ್ ನೀರು'][i]
    if s == '1': return ['a cup of water', 'ఒక కప్పు నీళ్ళు', 'एक कप पानी', 'ஒரு கப் தண்ணீர்', 'ಒಂದು ಕಪ್ ನೀರು'][i]
    s = s.replace('.5', '½').replace('.25', '¼')
    return [f'{s} cups of water', f'{s} కప్పుల నీళ్ళు', f'{s} कप पानी', f'{s} கப் தண்ணீர்', f'{s} ಕಪ್ ನೀರು'][i]

def spell(s, i):
    if s == 'night': return ['overnight', 'రాత్రంతా', 'रात भर', 'இரவு முழுவதும்', 'ರಾತ್ರಿಯಿಡೀ'][i]
    if s.endswith('h'):
        n = s[:-1]
        return ([['an hour', 'గంటసేపు', 'एक घंटा', 'ஒரு மணி நேரம்', 'ಒಂದು ಗಂಟೆ'][i]] if n == '1' else
                [[f'{n} hours', f'{n} గంటలు', f'{n} घंटे', f'{n} மணி நேரம்', f'{n} ಗಂಟೆ'][i]])[0]
    return [f'{s} minutes', f'{s} నిమిషాలు', f'{s} मिनट', f'{s} நிமிடம்', f'{s} ನಿಮಿಷ'][i]

def step(line, d, where):
    """Returns five sentences, five signs or None, and the timer."""
    timer = ''
    m = re.search(r'\s@(\d*[lmh]?)(?=\s|$)', line)
    if m: timer, line = m[1], line[:m.start()] + line[m.end():]
    if line.startswith('!'): return five(line[1:], where), None, timer
    quiet = line.endswith(' -')
    line = line.removesuffix(' -')
    t = c = k = None
    for x in line.split()[1:]:
        if x[0] == '~': t = x[1:]
        elif x[0] == '^': c, _, k = x[1:].partition('/')
    lists = [[y for y in p.replace(' ', '').split(',') if y] for p in
             ' '.join(x for x in line.split()[1:] if x[0] not in '~^').split('>')]
    key = line.split()[0]
    if not any(lists): key = {'serve': 'hot', 'servecool': 'cold'}.get(key, key)
    if key not in phrases: raise SystemExit(f'{where}: unknown phrase {key}')
    v = phrases[key]
    text, sign = v[(d['turn'] + d['used'].get(key, 0)) % len(v)]
    d['used'][key] = d['used'].get(key, 0) + 1
    if quiet or (sign and sign[0] in d['signs']): sign = None
    if sign: d['signs'].add(sign[0])
    out = []
    for i in range(5):
        s = text[i]
        for n, p in enumerate(lists, 1):
            if p and f'{{{n}}}' in s: s = s.replace(f'{{{n}}}', listed(p, i, where))
        if '{s}' in s: s = s.replace('{s}', listed(['w_' + p for p in lists[0]], i, where))
        if '{c}' in s:
            if not c: raise SystemExit(f'{where}: {key} needs ^cups')
            s = s.replace('{c}', cups(c, i))
        if '{n}' in s:
            if not k: raise SystemExit(f'{where}: {key} needs ^cups/whistles')
            s = s.replace('{n}', k)
        if '{t}' in s:
            if not t: raise SystemExit(f'{where}: {key} needs ~time')
            s = s.replace('{t}', spell(t, i))
        if '{' in s: raise SystemExit(f'{where}: {key} misses a list: {s}')
        s = s.strip()
        out.append(s[0].upper() + s[1:])
    return out, sign, timer

wrong = []

def dishes(name):
    d = None
    for n, l in rows(name):
        where = f'{name}:{n}'
        if l.startswith('# '):
            if d: yield d
            d = {'id': l[2:].split('|')[0].strip(), 'head': l, 'steps': [], 'tips': [], 'used': {}, 'signs': set(), 'where': where}
            d['turn'] = sum(map(ord, d['id'])) % 7
        elif l.startswith('T '): d['title'] = five(l[2:], where)
        elif l.startswith('= '): d['ings'] = l
        elif l.startswith('+ '): d['steps'][-1][1] = five(l[2:], where)
        elif l.startswith('* '):
            s = l[2:].strip()
            if '|' not in s and s not in tips: wrong.append(f'{where}: unknown tip {s}'); continue
            d['tips'].append(five(s, where) if '|' in s else tips[s])
        else:
            try: d['steps'].append(list(step(l, d, where)))
            except SystemExit as e: wrong.append(str(e)); d['steps'].append([['?'] * 5, None, ''])
    if d: yield d

def main():
    seen, bad, count = {}, [], {}
    old = {f for f in os.listdir(R + 'book')}
    names = [f for f in sorted(os.listdir(D)) if f.endswith('.txt') and f not in ('phrases.txt', 'words.txt', 'tips.txt')]
    for f in old:
        if f[:-5] + '.txt' in names: continue
        for m in re.finditer(r'^# ([a-z_0-9]+) \| ([^|]+) \|', open(R + 'book/' + f, encoding='utf-8').read(), re.M):
            seen[m[1]] = f; count[m[2]] = count.get(m[2], 0) + 1
    for name in names:
        out = []
        for d in dishes(name):
            if d['id'] in seen: bad.append(f"{d['where']}: {d['id']} is already in {seen[d['id']]}")
            seen[d['id']] = name
            h = [x.strip() for x in d['head'].split('|')]
            if len(h) != 6 or len(h[3].split()) != 4 or not re.fullmatch('[0-9A-F]{6}', h[5]) or h[4] not in 'curry dry rice flat soup glass bowl'.split(): bad.append(f"{d['where']}: head {h}")
            count[h[1]] = count.get(h[1], 0) + 1
            en = ' '.join(s[0][0] for s in d['steps']).lower()
            for part in d['ings'][2:].split(';'):
                p = part.split()
                if p[0] not in shop: bad.append(f"{d['where']}: unknown ingredient {p[0]}"); continue
                names_ = {shop[p[0]][0], words[p[0]][0], p[0].replace('_', ' ')}
                if p[-1] != '?' and not any(x in en for x in names_): bad.append(f"{d['where']} {d['id']}: no step uses {p[0]}")
            for s in d['steps']:
                for k in re.findall(r'\{', ' '.join(s[0])): bad.append(f"{d['where']}: slot left")
            if not d['tips']: bad.append(f"{d['where']}: no tip")
            timers = sum(int(re.match(r'\d*', s[2])[0] or 0) for s in d['steps'])
            _, prep, cook, _ = map(int, h[3].split())
            if timers > prep + cook + 35: bad.append(f"{d['where']} {d['id']}: timers {timers}, time {prep + cook}")
            out.append(d['head']); out.append(d['ings'])
            for i, g in enumerate(L):
                out.append(f"{g}: {d['title'][i]}")
                for text, sign, timer in d['steps']:
                    out.append((timer + '|' if timer and i == 0 else '') + text[i])
                    if sign: out.append('+ ' + sign[i])
                out += ['* ' + t[i] for t in d['tips']]
        text = '\n'.join(out)
        if "'''" in text or '$' in text or '\\' in text: bad.append(f'{name}: sign that Dart reads as code')
        var = re.sub(r'_(\w)', lambda m: m[1].upper(), name[:-4])
        made = f'{R}book/{name[:-4]}.dart'
        if os.path.exists(made) and not open(made, encoding='utf-8').readline().startswith('/// Made by tool/book/make.py'):
            print(f'STOP: {made} was written by hand. Give {name} another name.'); return
        if '--check' not in sys.argv and not wrong:
            with open(f'{R}book/{name[:-4]}.dart', 'w', encoding='utf-8', newline='\n') as o:
                o.write(f"/// Made by tool/book/make.py from tool/book/{name}. Change it there.\nconst {var} = '''\n{text}\n''';\n")
    bad = wrong + bad
    print('\n'.join(bad) or 'no mistakes')
    print(sum(count.values()), 'dishes:', ', '.join(f'{k} {v}' for k, v in sorted(count.items(), key=lambda x: -x[1])))

main()
