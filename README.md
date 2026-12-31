# CookGenie

**Cook with what you have.** CookGenie is a kitchen app for Indian homes, in English, Telugu, Hindi, Tamil and
Kannada. It knows what is in your kitchen, suggests what to cook before food goes bad, plans the week, and lists
only what you need to buy.

No ads, and no account needed: signing in with a mail address only adds a backup. Everything works offline except
Genie, sign-in and backup, barcode lookup and, on some phones, speech. Version 1.3.0, for Android 7.0 and newer.

![Kitchen, Cook, Plan and a recipe](docs/screens.jpg)

## What it does

| Tab | |
|---|---|
| **Kitchen** | What is at home, with use-by dates, leftovers and the household tools below. Cannot decide? Spin the Genie's thali: it only lands on dishes that suit your kitchen |
| **Cook** | 556 dishes from 17 regions of India, each with a photo and cooked the way that region cooks them. Browse by region or by festival, or add your own recipes |
| **Plan** | Fills a week of meals from your pantry, your diet and each person's needs, one day at a time |
| **Shop** | Lists what the plan needs and you do not have, and basics that are running low. Remove one item or clear the list, each with Undo |
| **Profile** | Your picture, name and cook's rank, saved dishes, own recipes, food rules, budget, sign-in and backup, settings |

The round **Genie** button is optional AI: scan the fridge or a bill, invent a recipe, ask a cooking question.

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

## Privacy

Your pantry, plans, diary and recipes are kept on the phone. If you sign in, one copy is also kept in your account so
that another phone can bring it back; only you can open it, and Profile can delete it and the account at any time.
Photos and the AI key never leave the phone. Settings can also copy a backup by hand.

| What leaves the phone | When |
|---|---|
| Your mail address and password, and a copy of your kitchen data, to Google Firebase | Only if you create an account |
| The barcode number, to Open Food Facts | When you look up a packet |
| Technical data about the scanner (phone model, app version, speed, errors), to Google | When the barcode scanner runs. It is Google's ML Kit; the camera picture and the barcode stay on the phone |
| Your question or photo, and the kitchen details it needs, to the Claude API | Only if you turn Genie on |
| Your voice, to the phone's own speech service | When you speak to the app, if that service works online |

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
| Web | Same code; being prepared as the next version |
| iOS | Project files are included, but it has not been built or tested yet |

---

# For developers

One Flutter project. Use Flutter 3.38.5 or newer.

```sh
flutter pub get
flutter test
flutter run                      # connected phone, or -d chrome
flutter build apk --release --target-platform android-arm,android-arm64 --dart-define-from-file=config/firebase.json
flutter build web --release --dart-define-from-file=config/firebase.json
```

That APK is for real phones and leaves out the PC emulator libraries. On an emulator use `flutter run`.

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

## Genie (AI)

Genie uses the Claude API and is off until someone turns it on. For personal use, each person pastes their own API
key in the app. The key is kept in the phone's secure storage and is never part of a backup.

Do not put a key in the source or in a published app: anyone can extract it. For a public release, run a small
server that adds the key and limits use, then build with:

```sh
flutter build apk --release --dart-define=AI_BASE_URL=https://your-server
```

The server receives normal `POST /v1/messages` requests without a key.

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
| `lib/logic/` | Matching, diet and allergy rules, planner, shopping, calendar, typed and spoken lists |
| `lib/services/` | Login and backup, AI, voice, speech, reminders, photos, barcode lookup, home screen widget |
| `lib/state.dart` | App data, saving, backup |
| `lib/ui/` | Screens |
| `assets/dishes/` | One picture per dish, named by the dish id |
| `packages/speech_to_text/` | The speech plugin with one fix; its README says what and when to go back |
| `test/` | Rules, recipes, translations, main flows, and every screen in five languages at three sizes |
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
- Product names come from [Open Food Facts](https://openfoodfacts.org), an open database under the ODbL.
