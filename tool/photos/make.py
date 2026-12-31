"""Makes the dish photos on this PC: no service, no key, no cost.

    pip install numpy pillow protobuf onnxruntime-directml
    python make.py get                 # the image model, once (5.3 GB, FLUX.2 klein 4B, Apache 2.0)
    python make.py photos idli dosa    # these dishes again
    python make.py photos              # every dish that has no photo in out/ yet
    python make.py sheet idli dosa     # out/sheet.jpg, to look at many together

New photos go to out/. Look at every one, then copy the good ones to assets/dishes/.
Needs Windows, a graphics card with 4 GB and about 20 seconds a photo. The work can be stopped with Ctrl+C
and started again. It pauses on battery and keeps the screen on."""
import ctypes, hashlib, io, json, math, os, re, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.environ.get('PHOTO_WORK', HERE + '/work')
OUT = HERE + '/out'
W, H, STEPS = 768, 576, 4
CARD = int(os.environ.get('PHOTO_CARD', 1))  # 0 is often the small built-in graphics chip
REPOS = {
    'danyalmalik/FLUX.2-klein-4B-ONNX-WebGPU': ['transformer.onnx', 'transformer.onnx.data'],
    'hlhc/FLUX.2-klein-4B-onnx-int4': [
        'text_encoder.onnx', 'text_encoder.onnx.data', 'vae_decoder.onnx', 'tokenizer/tokenizer.json', 'LICENSE.md'],
}


def model(name):
    return f'{WORK}/klein/' + ('danyalmalik/' if name.startswith('transformer') else 'hlhc/') + name


# ── The model files ──
def get():
    import urllib.request
    def web(u, h={}):
        return urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': 'curl/8', **h}), timeout=60)
    for repo, files in REPOS.items():
        tree = {x['path']: x for x in json.load(web(f'https://huggingface.co/api/models/{repo}/tree/main?recursive=true'))}
        for f in files:
            to, size = f'{WORK}/klein/{repo.split("/")[0]}/{f}', tree[f]['size']
            os.makedirs(os.path.dirname(to), exist_ok=True)
            while (have := os.path.getsize(to) if os.path.exists(to) else 0) < size:
                try:
                    with web(f'https://huggingface.co/{repo}/resolve/main/{f}', {'Range': f'bytes={have}-'} if have else {}) as r:
                        with open(to, 'ab' if r.status == 206 else 'wb') as w:
                            while b := r.read(1 << 20):
                                w.write(b)
                except OSError as e:
                    print('  again:', e)
                    time.sleep(4)
            want, h = (tree[f].get('lfs') or {}).get('oid'), hashlib.sha256()
            if want:
                with open(to, 'rb') as r:
                    while b := r.read(1 << 22):
                        h.update(b)
                assert h.hexdigest() == want, f + ' is damaged: delete it and start again'
            print('ok', f, size >> 20, 'MB', flush=True)
    pauses('transformer.onnx', r'/single\.\d+/residual/Add|/joint/Concat|/double\.\d+/ff_residual_context/Add')
    pauses('text_encoder.onnx', r'/base/layers\.\d+/Add_1')


def pauses(name, where):
    """Adds a tiny step for the processor after every block. The card then gets its work in pieces of a fraction of
    a second. In one piece of over 2 seconds, Windows takes the card for dead and resets it."""
    from google.protobuf import descriptor_pb2, descriptor_pool, message_factory
    # Only the part of the ONNX format that is needed; everything else is kept as it is.
    f = descriptor_pb2.FileDescriptorProto(name='onnx_part.proto', package='part', syntax='proto2')
    def msg(n, *fields):
        m = f.message_type.add(name=n)
        for a, num, kind, many in fields:
            m.field.add(name=a, number=num, label=3 if many else 1, **(
                {'type': 11, 'type_name': '.part.' + kind} if isinstance(kind, str) else {'type': kind}))
    msg('Attr', ('name', 1, 9, 0), ('i', 3, 3, 0), ('type', 20, 5, 0))
    msg('Node', ('input', 1, 9, 1), ('output', 2, 9, 1), ('name', 3, 9, 0), ('op_type', 4, 9, 0), ('attribute', 5, 'Attr', 1))
    msg('Tensor', ('dims', 1, 3, 1), ('data_type', 2, 5, 0), ('name', 8, 9, 0), ('raw_data', 9, 12, 0))
    msg('Graph', ('node', 1, 'Node', 1), ('initializer', 5, 'Tensor', 1))
    msg('Model', ('graph', 7, 'Graph', 0))
    pool = descriptor_pool.DescriptorPool()
    pool.Add(f)
    cls = {n: message_factory.GetMessageClass(pool.FindMessageTypeByName('part.' + n)) for n in ('Model', 'Node')}
    m = cls['Model']()
    m.ParseFromString(open(model(name), 'rb').read())
    m.graph.initializer.add(name='yes', data_type=9, dims=[1], raw_data=b'\1')
    new = []
    for n in m.graph.node:
        n = cls['Node'].FromString(n.SerializeToString())
        new.append(n)
        if re.fullmatch(where, n.name):
            o = n.output[0]
            n.output[0] = o + '_c'
            c = cls['Node'](op_type='Compress', name=n.name + '/pause', input=[o + '_c', 'yes'], output=[o])
            c.attribute.add(name='axis', type=2, i=0)
            new.append(c)
    del m.graph.node[:]
    m.graph.node.extend(new)
    open(model(name).replace('.onnx', '_s.onnx'), 'wb').write(m.SerializeToString())


def session(name, whole=False):
    import onnxruntime as ort
    o = ort.SessionOptions()
    o.log_severity_level = 3
    o.enable_mem_pattern = False
    if not whole:
        o.add_session_config_entry('ep.dml.disable_graph_fusion', '1')
    s = ort.InferenceSession(model(name), o, providers=[('DmlExecutionProvider', {'device_id': CARD}), 'CPUExecutionProvider'])
    assert s.get_providers()[0].startswith('Dml'), 'the graphics card is not used'
    return s


def ready():
    'Keeps the screen on, and waits while the PC runs on battery.'
    k, told = ctypes.windll.kernel32, False
    p = (ctypes.c_ubyte * 12)()
    while k.GetSystemPowerStatus(p) and p[0] == 0:
        if not told:
            k.SetThreadExecutionState(0x80000000)
            told = print('waiting for the charger', flush=True) is None
        time.sleep(10)
    k.SetThreadExecutionState(0x80000003)


# ── Words → numbers → picture ──
class Words:
    'The Qwen word pieces, for plain English.'
    CUT = re.compile(r"(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\r\nA-Za-z0-9]?[A-Za-z]+|[0-9]| ?[^\sA-Za-z0-9]+[\r\n]*|\s*[\r\n]+|\s+(?!\S)|\s+")

    def __init__(self):
        t = json.load(open(model('tokenizer/tokenizer.json'), encoding='utf8'))
        self.ids = t['model']['vocab']
        self.rank = {(m if isinstance(m, str) else ' '.join(m)): i for i, m in enumerate(t['model']['merges'])}
        self.special = {a['content']: a['id'] for a in t['added_tokens']}
        plain = [*range(33, 127), *range(161, 173), *range(174, 256)]
        rest = [b for b in range(256) if b not in plain]
        self.byte = {b: chr(b) for b in plain} | {b: chr(256 + i) for i, b in enumerate(rest)}
        self.split = re.compile('(' + '|'.join(map(re.escape, sorted(self.special, key=len, reverse=True))) + ')')

    def word(self, w):
        p = [self.byte[x] for x in w.encode()]
        while len(p) > 1:
            i = min(range(len(p) - 1), key=lambda i: self.rank.get(p[i] + ' ' + p[i + 1], 1 << 30))
            if p[i] + ' ' + p[i + 1] not in self.rank:
                break
            p[i:i + 2] = [p[i] + p[i + 1]]
        return [self.ids[x] for x in p]

    def __call__(self, text):
        out = []
        for part in self.split.split(f'<|im_start|>user\n{text}<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n'):
            if part in self.special:
                out.append(self.special[part])
            else:
                for m in self.CUT.finditer(part):
                    out += self.word(m.group())
        return out


def todo(kind, end):
    L = json.load(open(WORK + '/now.json', encoding='utf8'))
    os.makedirs(f'{WORK}/{kind}', exist_ok=True)
    return [(id, p, seed, f'{WORK}/{kind}/{id}.{end}') for id, p, seed in L if not os.path.exists(f'{WORK}/{kind}/{id}.{end}')]


def save(np, path, a):
    np.save(path + '.part.npy', a)
    os.replace(path + '.part.npy', path)


def text():
    import numpy as np
    if not (L := todo('text', 'npy')):
        return
    s, words = session('text_encoder_s.onnx', whole=True), Words()
    for id, prompt, _, to in L:
        ready()
        t = words(prompt)
        assert len(t) <= 512, id + ': the description is too long'
        n = 512 - len(t)
        e = s.run(None, {'input_ids': np.array([t + [151643] * n]), 'attention_mask': np.array([[1] * len(t) + [0] * n])})[0]
        save(np, to, e.astype(np.float16))


def draw():
    import numpy as np
    if not (L := todo('drawn', 'npy')):
        return
    s, h, w = session('transformer_s.onnx'), H // 16, W // 16
    n = h * w
    a, b = 8.73809524e-05 * n + 1.89833333, 0.00016927 * n + 0.45666666
    mu = b if n > 4300 else (b - a) / 190 * (STEPS - 200) + b
    noise = [math.exp(mu) / (math.exp(mu) + 1 / x - 1) for x in np.linspace(1, 1 / STEPS, STEPS)] + [0.0]
    kind = {'tensor(float)': np.float32, 'tensor(float16)': np.float16}
    kind = {i.name: kind[i.type] for i in s.get_inputs()}
    at, words = np.zeros((1, n, 4)), np.zeros((1, 512, 4))
    at[0, :, 1], at[0, :, 2], words[0, :, 3] = np.repeat(np.arange(h), w), np.tile(np.arange(w), h), np.arange(512)
    for id, _, seed, to in L:
        ready()
        t, ctx = time.time(), np.load(f'{WORK}/text/{id}.npy')
        x = np.random.default_rng(seed).standard_normal((1, n, 128)).astype(np.float32)
        for i in range(STEPS):
            feed = {'x': x, 'x_ids': at, 'ctx': ctx, 'ctx_ids': words, 'timesteps': np.array([noise[i]])}
            r = s.run(None, {k: v.astype(kind[k]) for k, v in feed.items()})[0]
            x = x + (noise[i + 1] - noise[i]) * r.reshape(1, n, 128).astype(np.float32)
        assert np.isfinite(x).all(), id
        save(np, to, x.reshape(h, w, 128).transpose(2, 0, 1)[None].astype(np.float32))
        print(id, round(time.time() - t), 's', flush=True)


def finish():
    import numpy as np
    from PIL import Image
    if not (L := todo('png', 'png')):
        return
    s = session('vae_decoder.onnx')
    os.makedirs(OUT, exist_ok=True)
    for id, _, _, to in L:
        ready()
        y = s.run(None, {'latents': np.load(f'{WORK}/drawn/{id}.npy')})[0][0]
        im = Image.fromarray(((np.clip(y, -1, 1) + 1) * 127.5).round().astype(np.uint8).transpose(1, 2, 0))
        im.save(to)
        for q in (84, 80, 76, 72, 66, 60, 54):
            b = io.BytesIO()
            im.save(b, 'WEBP', quality=q, method=6)
            if b.tell() < 70 * 1024:
                break
        open(f'{OUT}/{id}.webp', 'wb').write(b.getvalue())


def photos(only):
    os.makedirs(WORK, exist_ok=True)
    subprocess.run([sys.executable, HERE + '/orders.py', WORK + '/all.json', *only], check=True)
    L = json.load(open(WORK + '/all.json', encoding='utf8'))
    assert not (bad := set(only) - {x[0] for x in L}), f'no description in looks*.txt for {bad}'
    for id in only:
        for f in (f'text/{id}.npy', f'drawn/{id}.npy', f'png/{id}.png'):
            if os.path.exists(f'{WORK}/{f}'):
                os.remove(f'{WORK}/{f}')
    L = [x for x in L if only or not os.path.exists(f'{OUT}/{x[0]}.webp')]
    for k in range(0, len(L), 40):
        json.dump(L[k:k + 40], open(WORK + '/now.json', 'w', encoding='utf8'))
        for step in ('text', 'draw', 'finish'):  # one after the other, so that only one model is in memory
            subprocess.run([sys.executable, '-X', 'utf8', os.path.abspath(__file__), step], check=True)
        print(min(k + 40, len(L)), 'of', len(L), flush=True)


def sheet(ids):
    from PIL import Image, ImageDraw, ImageFont
    ids = ids or sorted(f[:-5] for f in os.listdir(OUT) if f.endswith('.webp'))
    s = Image.new('RGB', (2000, 328 * -(-len(ids) // 5)), 'white')
    d, font = ImageDraw.Draw(s), ImageFont.truetype('C:/Windows/Fonts/segoeui.ttf', 20)
    for i, n in enumerate(ids):
        x, y = i % 5 * 400, i // 5 * 328
        s.paste(Image.open(f'{OUT}/{n}.webp').convert('RGB').resize((394, 296)), (x + 3, y))
        d.text((x + 6, y + 298), n, fill='black', font=font)
    s.save(OUT + '/sheet.jpg', quality=82)


if __name__ == '__main__':
    what, rest = (sys.argv[1:2] or ['help'])[0], sys.argv[2:]
    if what in ('photos', 'sheet'):
        globals()[what](rest)
    elif what in ('get', 'text', 'draw', 'finish'):
        globals()[what]()
    else:
        print(__doc__)
