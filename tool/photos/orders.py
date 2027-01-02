"""Turns looks*.txt (how each dish looks) and style.json (how every photo looks)
into picture orders: a JSON list of [dish id, prompt, seed].

    python orders.py out.json [id id ...]

`redo.txt` holds a new seed for pictures that did not come out right: `id seed`."""
import glob, json, os, re, sys, zlib

here = os.path.dirname(os.path.abspath(__file__))
style = json.load(open(here + '/style.json', encoding='utf-8'))
redo = {}
if os.path.exists(here + '/redo.txt'):
    for l in open(here + '/redo.txt', encoding='utf-8'):
        if l.strip() and l[0] != '#':
            redo[l.split()[0]] = int(l.split()[1])

out, only = [], set(sys.argv[2:])
for f in sorted(glob.glob(here + '/looks*.txt')):
    for l in open(f, encoding='utf-8'):
        if not l.strip() or l[0] == '#':
            continue
        id, dish = (x.strip() for x in l.split(':', 1))
        if only and id not in only:
            continue
        white = re.search(r'@(w|pl|g|g2|gb)\b', dish)
        flat = re.search(r'@(sp|lf|t|pl|bd|lb)\b', dish)
        dish = re.sub(r'@\w+', lambda m: style['vessels'][m[0]], dish)
        out.append([id, style['look'].format(
            dish=dish,
            angle=style['flat_angle' if flat else 'angle'],
            table=style['white_table' if white else 'table'],
        ), redo.get(id, style['seed'] + zlib.crc32(id.encode()) % 5)])
json.dump(out, open(sys.argv[1], 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
print(len(out), 'orders, longest', max(len(x[1].split()) for x in out), 'words')
