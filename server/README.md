# CookGenie server

This small program gives every CookGenie user a free AI, without a key in the app. It does two things:

- **Genie's AI:** new dish ideas, full recipes, a photo of a new dish, questions, and reading photos.
- **The shared book:** new dishes that you have checked. Every phone gets them in all five languages.

It runs on Cloudflare's free plan, which gives 10,000 units of AI a day. They start again at 05:30 Indian time. The
server stops at 9,000, and the free plan has no bill: when the units are used up, people are asked to come back
tomorrow. Genie's own answers and all recipes in the app keep working.

## Put it online

You need a free [Cloudflare account](https://dash.cloudflare.com/sign-up) (no card) and [Node.js](https://nodejs.org).

1. In this folder, sign in. A browser page opens; choose **Allow**.

   ```sh
   npx wrangler@4 login
   ```

2. Make the project and its database. Everybody can see the project's name in the address, so choose one without
   personal details. If `cookgenie` is taken, use another name here, in `wrangler.jsonc` and in `package.json`.

   ```sh
   npx wrangler@4 pages project create cookgenie --production-branch main
   npx wrangler@4 d1 create cookgenie
   ```

   Copy the `database_id` it prints into `wrangler.jsonc`. The tables are made by themselves.

3. Choose an owner key of at least 12 characters. It opens your own page, so keep it to yourself. Photos of new
   dishes also need it: the server marks each dish it writes, and makes no other pictures.

   ```sh
   npx wrangler@4 pages secret put OWNER_KEY --project-name cookgenie
   ```

4. Send the server to your account. At the end it prints the address, such as `https://cookgenie.pages.dev`.

   ```sh
   npm run deploy
   ```

5. Tell the app the address. Add this line to `config/firebase.json`, then build the app as usual.

   ```json
   "GENIE_URL": "https://cookgenie.pages.dev"
   ```

After a change in this folder, `npm run deploy` is enough. It sends everything in `public`, so if the web version is
online too, that folder must hold its latest build: see **Web version** in the main README.

## Your page

Open `https://<your address>/owner` and type the owner key. There you can:

- **Make a new dish** from a few words, or leave the box empty for a surprise.
- **Read the dishes people sent.** Check amounts, times and food safety: AI makes mistakes.
- **Make a photo**, or choose one of your own.
- **Put in the app.** The dish is translated, and phones get it the next time the app is opened, at most once an hour.
- **Take out** a dish. Phones drop it the next time they look.

## What it costs in units

| | About |
|---|---|
| New dish ideas | 10 to 15 |
| One full recipe in English and one more language | 20 to 55 |
| One answer to a question | 5 |
| Putting a dish in the app, in all languages | 40 to 55 |
| One photo | 105 |

So a free day is enough for about 150 new recipes, with their ideas, among all users. The numbers were measured
on 1 January 2027; your page shows what was really used today. `wrangler.jsonc` sets how much one phone, one
internet connection and all users together can use in a day.

## What it keeps

- The dishes people chose to share, without a name.
- How many units each phone and each connection used today. A phone is a random number that the app makes up. The
  internet address is turned into a code that changes every day. Both are deleted on the next day.

Questions, photos of food and kitchen details go to the AI models at Cloudflare and are not kept here.

## Where things are

| File | |
|---|---|
| `public/_worker.js` | Where Cloudflare starts the server |
| `public/_routes.json` | Which addresses belong to the server. All others are files of the web version |
| `public/_headers` | Safety and caching rules for the web version |
| `public/_redirects` | Lets an address such as `/dish/idli` open the dish |
| `src/index.js` | Ways in, fair use, the shared book, the owner's actions |
| `src/ai.js` | What the AI models are asked, and translations |
| `src/dish.js` | What a dish looks like, and the checks every dish goes through |
| `src/book.js` | The names of the dishes in the app, so that Genie does not offer them as new |
| `src/owner.js` | The owner's page |

The models are open: Gemma writes and translates, FLUX.2 klein makes photos. To use another one, change its name at the
top of `src/ai.js`. Gemma sometimes slips in a word of another script, or forgets a food rule. The server puts the first
right; the app checks every recipe against the allergies and the diet, asks once more, and warns if it is still wrong.

`npm test` checks everything without using the AI.

After adding dishes to the app, write their names into `src/book.js` again, in the main folder, and deploy:

```
flutter test --dart-define=WRITE=true --name "server knows" test/new_dishes_test.dart
```
