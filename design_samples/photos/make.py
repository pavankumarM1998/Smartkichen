"""Makes the dish photos of the app from the list in photos.json.

    pip install pillow numpy
    python -I design_samples/photos/make.py            all dishes
    python -I design_samples/photos/make.py idli dosa  only these
    python -I design_samples/photos/make.py --credits  only the credits file

It downloads each original once (into originals/), crops it to 4:3, gives it the
common look below and writes assets/dishes/<dish>.webp. Then it writes the
credits in lib/data/dish_photos.dart.

To change a photo, edit its entry in photos.json. `crop` is left, top, right and
bottom as parts of the picture, 0 to 1; null takes the middle.
"""
import hashlib, html, json, re, sys, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance, ImageFilter, ImageOps

# ── The look. Change it here and run again: every photo follows. ────────────
SIZE = (1000, 750)    # what the app stores; lists unpack only what they show
QUALITY = 72          # WebP quality
WHITE = .6            # how far a colour cast is taken out, 0 to 1
WARMTH = (1.02, 1.0, .975)  # red, green, blue
BRIGHTNESS = .50      # every photo ends up with this middle brightness
CONTRAST = .34        # 0 none, 1 strong
COLOUR = 1.16         # 1 leaves colours as they are
SHARPEN = 70          # percent
SOFT_EDGE = 1         # blur of the corners, 0 none
DARK_EDGE = .20       # how much darker the corners get
# ────────────────────────────────────────────────────────────────────────────

HERE = Path(__file__).resolve().parent
APP = HERE.parent.parent
KEEP = HERE / 'originals'
AGENT = {'User-Agent': 'dish-photo-search/1.0'}
Image.MAX_IMAGE_PIXELS = 300_000_000


def original(e):
    crop = e['crop'] or [0, 0, 1, 1]
    need = SIZE[0] / max(.05, crop[2] - crop[0])
    width = next((x for x in (1280, 1920, 3840) if x >= need * .95), 3840)
    url = e['url'] if e['w'] <= width else re.sub(r'/\d+px-', f'/{width}px-', e['thumb'])
    path = KEEP / (hashlib.md5(url.encode()).hexdigest()[:12] + '.img')
    if not path.exists():
        KEEP.mkdir(exist_ok=True)
        for _ in range(6):
            try:
                path.write_bytes(urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=60).read())
                break
            except urllib.error.HTTPError as x:
                time.sleep(max(20, int(x.headers.get('Retry-After') or 0)))
        time.sleep(1)
    return path


def look(im, crop):
    im = ImageOps.exif_transpose(im).convert('RGB')
    w, h = im.size
    a, b, c, d = crop or (0, 0, 1, 1)
    im = im.crop((int(a * w), int(b * h), int(c * w), int(d * h)))
    w, h = im.size
    nw = min(w, int(h * SIZE[0] / SIZE[1]))
    nh = int(nw * SIZE[1] / SIZE[0])
    x, y = (w - nw) // 2, (h - nh) // 2
    im = im.crop((x, y, x + nw, y + nh)).resize(SIZE, Image.LANCZOS)
    v = np.asarray(im).astype(np.float32) / 255
    # White balance from the brightest, least coloured parts.
    lum, sat = v.mean(2), v.max(2) - v.min(2)
    m = (lum > np.quantile(lum, .75)) & (sat < np.quantile(sat, .35))
    if m.sum() > 2000:
        g = v[m].mean(0)
        v = v * np.clip(1 + (g.mean() / g - 1) * WHITE, .82, 1.22)
    v = v * np.array(WARMTH)
    lo, hi = np.quantile(v.mean(2), [.004, .994])
    v = np.clip((v - lo * .85) / max(.35, hi - lo * .85), 0, 1)
    med = float(np.median(v.mean(2)))
    v = v ** np.clip(np.log(BRIGHTNESS) / np.log(np.clip(med, .05, .95)), .62, 1.3)
    v = v * (1 - CONTRAST) + (v * v * (3 - 2 * v)) * CONTRAST
    yy, xx = np.mgrid[0:SIZE[1], 0:SIZE[0]]
    r = np.sqrt(((xx - SIZE[0] / 2) / (SIZE[0] * .64)) ** 2 + ((yy - SIZE[1] / 2) / (SIZE[1] * .667)) ** 2)
    q = np.clip((r - .62) / .62, 0, 1)[..., None]
    im = Image.fromarray((np.clip(v, 0, 1) * 255).astype(np.uint8))
    im = ImageEnhance.Color(im).enhance(COLOUR).filter(ImageFilter.UnsharpMask(1.4, SHARPEN, 3))
    s = np.asarray(im).astype(np.float32)
    soft = np.asarray(im.filter(ImageFilter.GaussianBlur(5))).astype(np.float32)
    s = s * (1 - q * SOFT_EDGE) + soft * q * SOFT_EDGE
    s *= 1 - DARK_EDGE * q
    return Image.fromarray(np.clip(s, 0, 255).astype(np.uint8))


def text(s):
    return re.sub(r'\s+', ' ', html.unescape(re.sub('<[^>]+>', '', s))).strip()


def dart(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$') + "'"


def credits(photos):
    rows = []
    for k in sorted(photos):
        e = photos[k]
        title = re.sub(r'\.(jpe?g|png)$', '', text(e['title'][5:]), flags=re.I).strip(' "_')
        page = urllib.parse.unquote(e['page']).replace(' ', '_')
        rows.append(f"  {dart(k)}: PhotoCredit({', '.join(map(dart, (title, text(e['author']), e['license'], e['licenseUrl'], page)))}),")
    (APP / 'lib/data/dish_photos.dart').write_text('''/// Where a dish photo in `assets/dishes` comes from. [title] is the name its
/// photographer gave it: a few dishes borrow the photo of a very similar dish.
/// Written by design_samples/photos/make.py.
class PhotoCredit {
  final String title, author, license, licenseUrl, page;
  const PhotoCredit(this.title, this.author, this.license, this.licenseUrl, this.page);
}

const dishPhotos = <String, PhotoCredit>{
''' + '\n'.join(rows) + '\n};\n', encoding='utf-8', newline='\n')


if __name__ == '__main__':
    photos = json.loads((HERE / 'photos.json').read_text(encoding='utf-8'))
    args = sys.argv[1:]
    if '--credits' not in args:
        out = APP / 'assets/dishes'
        out.mkdir(parents=True, exist_ok=True)
        for k in args or photos:
            look(Image.open(original(photos[k])), photos[k]['crop']).save(out / f'{k}.webp', quality=QUALITY, method=6)
            print(k, flush=True)
    credits(photos)
