# CookGenie pictures

## Look of the app

| | |
|---|---|
| Colours | all in `lib/core/theme.dart`: curry leaf green, gold, chilli red, steel; light and dark |
| Logo | the smiling chef-hat genie, `assets/brand/genie.webp`; older icons are in `previous_icons/` |
| Dish pictures | photo-like, 4:3, one dish at an angle of 45°, warm window light from the left, dark wooden table, blurred background |

## Dish pictures

They are made with AI on this PC, for free and without a key, from two texts in `tool/photos/`:

- `looks1.txt` to `looks5.txt`: one line per dish, what is in it and what it is served in (`@c` = clay bowl);
- `style.json`: the light, table, angle and dishes that all pictures share.

```sh
cd tool/photos
pip install numpy pillow protobuf onnxruntime-directml
python make.py get                # the image model, only the first time (5.3 GB)
python make.py photos idli dosa   # these dishes, about 20 seconds each
python make.py sheet idli dosa    # out/sheet.jpg shows them side by side
```

New pictures go to `out/`. Look at each one, then copy it to `assets/dishes/`.

**Change one picture:** edit the dish's line in `looks*.txt`. To get another try with the same words, add a line
`idli 3` to `redo.txt` (dish and any number). Say what is seen, not what it is like: "round like a garlic bulb" gives garlic.

**Change the look of all pictures:** edit `style.json`, try it on three or four dishes, then run `make.py photos`
with an empty `out/` (about 3 hours for 556 dishes).

**A new dish:** add its line to `looks5.txt`, make the picture, copy it.

Check that the picture shows this dish and not a similar one, no meat on a vegetarian dish, no text, no hands,
and nothing impossible such as two rims or a floating spoon.

`flutter test test/photos_test.dart` fails if a dish has no picture or no line in `looks*.txt`, if two dishes share
a picture, or if one is larger than 100 KB.

## Checking pages

`flutter test design_samples/look_test.dart --dart-define=LANG=te --dart-define=THEME=dark` draws the real pages
into `out/`.
