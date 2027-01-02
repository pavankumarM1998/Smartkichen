# CookGenie

## ▶ Open the app: [cookgenie.pages.dev](https://cookgenie.pages.dev)

It runs in the browser on a phone, tablet or computer, with nothing to install. The Android app is not in the Play Store
yet; [For developers](#for-developers) says how to build it.

**Cook with what you have.** CookGenie is a kitchen app for Indian homes, in English, Telugu, Hindi, Tamil and
Kannada. It knows what is in your kitchen, suggests what to cook before food goes bad, plans the week, and lists
only what you need to buy.

No ads, and no account needed: signing in with a mail address only adds a backup. Everything works offline except
Genie, sign-in and backup, barcode lookup and, on some phones, speech. Version 1.3.0, for Android 7.0 and newer, and
for browsers.

[![Kitchen, Cook, regions and a recipe](docs/screens.jpg)](https://cookgenie.pages.dev)

## What it does

| Tab | |
|---|---|
| **Kitchen** | What is at home, with use-by dates, leftovers and the household tools below. Cannot decide? Spin the Genie's thali: it only lands on dishes that suit your kitchen |
| **Cook** | 556 dishes from 17 regions of India, each with a photo and cooked the way that region cooks them. Browse by region or by festival, or add your own recipes |
| **Plan** | Fills a week of meals from your pantry, your diet and each person's needs, one day at a time |
| **Shop** | Lists what the plan needs and you do not have, and basics that are running low. Remove one item or clear the list, each with Undo |
| **Profile** | Your picture, name and cook's rank, saved dishes, own recipes, food rules, budget, sign-in and backup, settings |

The round **Genie** button answers cooking questions for free and without internet: what to cook now, what to use
first, how long food keeps, what to use instead, how to save a dish that went wrong, and more, in all five languages.
With the free AI server it also shows dishes that are not in the app yet, writes their recipes, reads photos of the
fridge or a bill and answers any other question. A new dish can be shared; once checked, everyone gets it.

### Adding food
Type a list ("2 kg onions, milk 1L, 6 eggs"), say it in any of the five languages, or scan a barcode.

### Cooking
- One step at a time in large type, read aloud, with timers that keep running while you move on.
- Each step lists the amounts that go in, for the number of people you are cooking for.
- Every dish shows the flame, how to tell a step went right, and tips for fixing and storing.
- Hands-free: say "next", "repeat", "timer" or "ingredients".

### Planning
- Uses up food that expires first and avoids repeats. Tiffin boxes are included.
- Swap or remove any meal, or add just that meal to the shopping list. Fill the empty ones, start over or clear the plan, each with Undo.
- Respects everyone at the table: vegetarian, Jain, diabetes, a child, allergies, no onion or garlic. Pork dishes stay
  hidden until you untick pork under Profile, Each person.
- Knows Hindu, Muslim and Christian festivals, Ekadashi and other fasting days, and Ramadan meals.

### Running the kitchen
- Monthly food budget, with cheaper swaps
- Gas cylinder: how long it lasts and when to book
- Basics that should never run out
- A page or WhatsApp message for the person who cooks
- Food diary with calories and protein
- Daily reminder of food to use soon, at the time you choose, and a home screen widget with today's meals

## Start in a minute

1. Choose your language, how many people eat, and any allergies.
2. Tick what is at home.
3. Open **Plan** and tap **Plan my week**, then **Make shopping list**.

## In a browser

The web version is the same app. On a computer it has a menu on the left, dishes in a grid, and the ingredients next to
the method. It also works without internet after the first visit; dishes you have not seen yet then show a drawing
instead of their photo.

- Every dish has its own address, such as `/#/dish/idli`, so a link to it can be sent to anyone.
- While cooking, the arrow keys turn the steps and Esc leaves. Keep the tab open for the timer bell.
- Choose **Install** or **Add to Home screen** in the browser to open it like an app.
- There is no daily reminder and no home screen widget. Reading aloud needs a voice for your language in the browser;
  speaking to the app works in Chrome, Edge and Safari.
- The data is kept in that browser. Sign in to have the same kitchen on your phone.

## Privacy

Your pantry, plans, diary and recipes are kept on the phone. If you sign in, one copy is also kept in your account so
that another phone can bring it back; only you can open it, and Profile can delete it and the account at any time.
The photos of your own recipes and the AI key are not part of that copy. Settings can also copy a backup by hand.

| What leaves the phone | When |
|---|---|
| Your mail address and password, and a copy of your kitchen data, to Google Firebase | Only if you create an account |
| The barcode number, to Open Food Facts | When you look up a packet |
| Technical data about the scanner (phone model, app version, speed, errors), to Google | When the barcode scanner runs. It is Google's ML Kit; the camera picture and the barcode stay on the phone |
| Your question or photo, and the kitchen details it needs (no names from your profile), to the CookGenie server and the AI models at Cloudflare | When you ask for new dishes, a photo is read, or you ask something the app cannot answer itself. With your own Claude key it goes to the Claude API instead |
| A dish you made with Genie | Only when you tap **Share with everyone** |
| A request for new dishes, without anything about you | When the app is opened, at most once an hour, if the free AI is part of the app |
| Your voice, to the phone's own speech service | When you speak to the app, if that service works online |

In a browser the scanner is part of the app and sends nothing, and your voice goes to the browser's own speech service.

| Permission | Used for |
|---|---|
| Camera | Barcodes, and photos for Genie or your own recipes |
| Microphone | Adding food by voice, and hands-free cooking |
| Notifications and alarms | Use-soon reminders and kitchen timers |
| Internet | Sign-in and backup, barcode lookup and Genie |

## Where it runs

| Platform | State |
|---|---|
| Android | Tested on a real phone, in all five languages, light and dark |
| Web | Online at [cookgenie.pages.dev](https://cookgenie.pages.dev). Tested in Chrome on a computer, at phone, tablet and computer sizes, in all five languages, light and dark. Not tried yet in Safari or Firefox |
| iOS | Project files are included, but it has not been built or tested yet |

---

# For developers

One Flutter project. Use Flutter 3.38.5 or newer.

```sh
flutter pub get
flutter test
flutter run                      # connected phone, or -d chrome
flutter build apk --release --target-platform android-arm,android-arm64 --dart-define-from-file=config/firebase.json
```

That APK is for real phones and leaves out the PC emulator libraries. On an emulator use `flutter run`.

## Web version

```sh
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run --pwa-strategy=none --dart-define-from-file=config/firebase.json
dart run tool/web/pack.dart --server
cd server
npm run deploy
```

The second command gets the build ready and copies it into `server/public`, so the app and the Genie server share one
address. Without `--server` it only prepares `build/web`. To try both on this computer, run
`npx wrangler@4 pages dev` in `server` instead of the last command.

- A first visit downloads about 5 MB. Hindi, Tamil and Kannada letters and the dish photos come when they are needed.
- `web/sw.js` keeps the app for use without internet. A new build is shown on the next visit.
- Nothing is loaded from other sites. `server/public/_headers` allows only the services the app uses; add a new one there.
- `web/zxing/` reads barcodes in browsers that cannot do it themselves. It has to be the version that `mobile_scanner`
  asks for (`lib/src/web/web_library_versions.dart` in that package); the top of `reader.js` says what was changed.

## Login and backup

Login uses Firebase Authentication (mail and password) and Cloud Firestore, both on the free plan without billing.
`config/firebase.json` names the project and is ignored by git:

```json
{"FIREBASE_KEY": "<Web API key>", "FIREBASE_PROJECT": "<project id>"}
```

A build without that file works, and simply shows no login. To use another project: create it in the Firebase console,
switch on Email/Password sign-in, create a Firestore database, publish `firebase/firestore.rules` (each person can
reach only their own copy), and put the two values in the file. The Web API key only names the project; the rules
protect the data.

## Genie

Genie answers from the app itself first: it finds the foods, dishes and words it knows in a question, and replies from
the recipes, the pantry and the shelf-life and substitute lists. That costs nothing and nothing leaves the phone. The
words it knows are in `lib/data/genie_words.dart`, the answers in `lib/logic/genie.dart`.

New dishes, photos and questions the app cannot answer itself need an AI. There are two ways:

- **Free, for everybody:** a small server in [`server/`](server/README.md) runs open AI models on Cloudflare's free plan.
  Nobody needs a key. Its README says how to put it online. Then add its address to `config/firebase.json` as
  `GENIE_URL` and build as usual. It also keeps the shared book: dishes that people sent and the owner checked reach every
  phone in all five languages.
- **Your own Claude key:** a person can paste a key in Settings. It is used instead of the free AI, is kept in the phone's
  secure storage and is never part of a backup.

Without both, Genie answers from the book and the AI buttons say what is missing. Do not put a key in the source or in a
published app: anyone can take it out.

## Play Store signing

Create a signing key, then add `android/key.properties` (already ignored by git):

```properties
storeFile=C:/path/to/upload-key.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

Without this file the release build is signed with the debug key, which is fine for testing on your own phone.
Keep the key and its passwords backed up.

## Where things are

| Path | |
|---|---|
| `lib/data/` | 190 ingredients (nutrition, price, shelf life, allergens), substitutes, festival dates |
| `lib/data/book/` | The recipes, grouped by region. Files that start with `/// Made by` come from `tool/book/` |
| `tool/book/` | Short dish texts and the script that turns them into recipes in five languages |
| `lib/data/strings.dart` | Hindi, Tamil and Kannada screen texts, by their English text |
| `lib/logic/` | Matching, diet and allergy rules, planner, shopping, calendar, typed and spoken lists, Genie's free answers |
| `lib/services/` | Login and backup, AI, new dishes from the server, voice, speech, reminders, photos, barcode lookup, home screen widget |
| `lib/state.dart` | App data, saving, backup |
| `lib/ui/` | Screens |
| `assets/dishes/` | One picture per dish, named by the dish id |
| `server/` | The free AI and the shared book of new dishes, for Cloudflare. The web version goes online with it |
| `web/`, `tool/web/` | Start page and offline use in a browser, and the script that gets a build ready |
| `packages/speech_to_text/` | The speech plugin with one fix; its README says what and when to go back |
| `test/` | Rules, recipes, translations, main flows, and every screen in five languages at four sizes |
| `tool/photos/` | What each dish looks like, and the script that turns that into pictures |
| `design_samples/` | The look of the app and how to change its pictures. The app does not use this folder |

**Add a recipe:** copy an entry in `lib/data/book/`. The format is described in `lib/data/recipes.dart`. Then add its
picture as described in `design_samples/STYLE.md`.

**Add a screen text:** write English and Telugu in place with `context.tr`, and the other three languages in
`strings.dart`.

The tests fail if a recipe or text is missing in any of the five languages, or a dish has no picture. The screen tests are long;
`flutter test test/app_test.dart --dart-define=LANGS=te,hi` runs only some languages.

## Good to know

- Nutrition, prices and use-by dates are estimates, not medical or food-safety advice.
- Festival dates cover 2027 to 2030 (`lib/data/festivals.dart`). Moon-based dates can differ by a day between
  regions and sightings, so check each year against a printed calendar before it starts.
- The dish pictures are made with AI (FLUX.2 klein 4B, Apache 2.0) on an ordinary laptop, from a written description
  of each dish. They show how a dish looks, but small details can differ from the real one. No credits are needed.
- The Anek fonts are under the SIL Open Font License (`assets/fonts/OFL.txt`); their line spacing was adjusted.
- The barcode reader for browsers is [zxing-wasm](https://github.com/Sec-ant/zxing-wasm) (MIT), made from zxing-cpp (Apache 2.0).
- Product names come from [Open Food Facts](https://openfoodfacts.org), an open database under the ODbL.
