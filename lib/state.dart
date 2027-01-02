import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/l10n.dart';
import 'data/ingredients.dart';
import 'data/recipes.dart';
import 'logic/kitchen.dart';
import 'logic/quick_add.dart';
import 'models.dart';
import 'services/account.dart';
import 'services/ai_service.dart';
import 'services/device.dart';
import 'services/home_screen.dart';
import 'services/new_dishes.dart';
import 'services/photos.dart';

/// All app data. It lives on the device. Only when someone signs in is a backup
/// kept in their account as well.
class AppState extends ChangeNotifier {
  final SharedPreferences prefs;
  final AiService ai;
  final Voice voice;
  final Ears ears;
  final Reminders reminders;
  final AccountService cloud;
  final NewDishes newDishes;
  final FlutterSecureStorage _secure;

  AppState(
    this.prefs, {
    AiService? ai,
    Voice? voice,
    Ears? ears,
    Reminders? reminders,
    AccountService? cloud,
    NewDishes? newDishes,
  })
    : ai = ai ?? AiService(),
      voice = voice ?? Voice(),
      ears = ears ?? Ears(),
      reminders = reminders ?? Reminders(),
      cloud = cloud ?? AccountService(),
      newDishes = newDishes ?? NewDishes(),
      _secure = const FlutterSecureStorage() {
    _load();
  }

  /// The open tab, for the bottom bar and the side menu.
  final tab = ValueNotifier(0);

  Profile profile = const Profile();
  List<PantryItem> pantry = [];
  List<ShopItem> shopping = [];
  Plan plan = {};
  List<Recipe> myRecipes = [];
  Set<String> favourites = {};
  List<LogEntry> log = [];
  List<ChatMsg> chat = [];
  List<Keep> keeps = [];
  List<Spend> spends = [];
  List<Eaten> diary = [];
  Gas gas = const Gas();

  /// Barcode → what the packet is.
  Map<String, Product> products = {};

  /// Things that ran low and were already put on the list, so that taking one
  /// off the list doesn't bring it straight back.
  Set<String> _lowAsked = {};

  String get lang => profile.lang;

  /// The household with today's fasting rules applied.
  Profile get today => profile.on(DateTime.now());

  String tr(String en, String te, [List<Object?> args = const []]) => trIn(lang, en, te, args);
  List<Recipe> get recipes => [...myRecipes, ...newDishes.recipes(lang), ...builtInRecipes];
  Recipe? recipe(String id) => recipes.where((r) => r.id == id).firstOrNull;

  // ── Storage ─────────────────────────────────────────────────────────────

  T _read<T>(String key, T fallback, T Function(dynamic) parse) {
    final raw = prefs.getString(key);
    if (raw == null) return fallback;
    try {
      return parse(jsonDecode(raw));
    } catch (e) {
      // Keep the unreadable copy instead of silently writing over it.
      prefs.setString('${key}_unreadable', raw);
      debugPrint('Could not read $key: $e');
      return fallback;
    }
  }

  void _load() {
    profile = _read('profile', profile, (j) => Profile.fromJson(j));
    pantry = _read('pantry', pantry, (j) => [for (final e in j) PantryItem.fromJson(e)]);
    shopping = _read('shopping', shopping, (j) => [for (final e in j) ShopItem.fromJson(e)]);
    plan = _read('plan', plan, _planFrom);
    myRecipes = _read('recipes', myRecipes, (j) => [for (final e in j) Recipe.fromJson(e)]);
    favourites = _read('favourites', favourites, (j) => {...(j as List).cast<String>()});
    log = _read('log', log, (j) => [for (final e in j) LogEntry.fromJson(e)]);
    chat = _read('chat', chat, (j) => [for (final e in j) ChatMsg.fromJson(e)]);
    keeps = _read('keeps', keeps, _keepsFrom);
    spends = _read('spends', spends, (j) => [for (final e in j) Spend.fromJson(e)]);
    diary = _read('diary', diary, (j) => [for (final e in j) Eaten.fromJson(e)]);
    gas = _read('gas', gas, (j) => Gas.fromJson(j));
    products = _read('products', products, _productsFrom);
    _lowAsked = _read('lowAsked', _lowAsked, (j) => {...(j as List).cast<String>()});
  }

  static List<Keep> _keepsFrom(dynamic j) => [
    for (final e in j)
      if (ingredients.containsKey(e['ing'])) Keep.fromJson(e),
  ];
  static Map<String, Product> _productsFrom(dynamic j) => {
    for (final e in (j as Map<String, dynamic>).entries) e.key: Product.fromJson(e.value),
  };

  static Plan _planFrom(dynamic j) => {
    for (final d in (j as Map<String, dynamic>).entries)
      d.key: {
        for (final m in (d.value as Map<String, dynamic>).entries)
          Meal.values.byName(m.key): m.value as String,
      },
  };

  Map<String, dynamic Function()> get _sections => {
    'profile': () => profile.toJson(),
    'pantry': () => [for (final e in pantry) e.toJson()],
    'shopping': () => [for (final e in shopping) e.toJson()],
    'plan': () => {
      for (final d in plan.entries) d.key: {for (final m in d.value.entries) m.key.name: m.value},
    },
    'recipes': () => [for (final e in myRecipes) e.toJson()],
    'favourites': () => favourites.toList(),
    'log': () => [for (final e in log) e.toJson()],
    'chat': () => [for (final e in chat) e.toJson()],
    'keeps': () => [for (final e in keeps) e.toJson()],
    'spends': () => [for (final e in spends) e.toJson()],
    'diary': () => [for (final e in diary) e.toJson()],
    'gas': () => gas.toJson(),
    'products': () => {for (final e in products.entries) e.key: e.value.toJson()},
    'lowAsked': () => _lowAsked.toList(),
  };

  void _save(Set<String> keys) {
    if (keys.contains('pantry') || keys.contains('keeps')) keys = {...keys, ..._checkLow()};
    for (final k in keys) {
      prefs.setString(k, jsonEncode(_sections[k]!()));
    }
    if (keys.any(const {'pantry', 'profile', 'gas', 'plan', 'recipes'}.contains)) _tellPhone();
    if (account != null) _backUpLater();
    notifyListeners();
  }

  /// Puts things that just ran low on the shopping list, once.
  Set<String> _checkLow() {
    final low = runningLow(keeps, pantry), ids = {for (final k in low) k.ingId};
    final fresh = [
      for (final k in low)
        if (!_lowAsked.contains(k.ingId)) k,
    ];
    if (fresh.isEmpty && _lowAsked.length == ids.length && _lowAsked.containsAll(ids)) return const {};
    _lowAsked = ids;
    shopping = mergeShopping(shopping, [for (final k in fresh) refill(k, pantry)], atLeast: true);
    return const {'lowAsked', 'shopping'};
  }

  Timer? _tell;

  /// Reminders and the home screen widget follow the data, a moment later so
  /// that several changes in a row cost one update.
  void _tellPhone() {
    if (!reminders.supported) return;
    _tell?.cancel();
    _tell = Timer(const Duration(seconds: 2), refreshPhone);
  }

  void refreshPhone() {
    reminders.reschedule(pantry, profile, gas);
    updateHomeScreen(this);
  }

  @override
  void dispose() {
    _tell?.cancel();
    _later?.cancel();
    super.dispose();
  }

  /// Dishes that came after this version: what the phone has, then what is new.
  Future<void> loadNewDishes() async {
    if (ai.server.isNotEmpty) {
      ai.phone = prefs.getString('phone') ?? '';
      if (ai.phone.isEmpty) prefs.setString('phone', ai.phone = newId());
    }
    await newDishes.load();
    if (newDishes.recipes(lang).isNotEmpty) notifyListeners();
    final last = DateTime.tryParse(prefs.getString('looked') ?? '');
    if (last != null && DateTime.now().difference(last).inMinutes.abs() < 60) return;
    final found = await newDishes.look();
    if (found == null) return;
    if (found) notifyListeners();
    prefs.setString('looked', DateTime.now().toIso8601String());
  }

  /// Ids of Genie's dishes this person has offered to everyone.
  Set<String> get offered => {...?prefs.getStringList('offered')};

  Future<void> offer(Recipe r) async {
    await newDishes.offer(r, ai.phone);
    prefs.setStringList('offered', {...offered, r.id}.toList());
    keepRecipe(r);
    notifyListeners();
  }

  Future<void> loadKey() async {
    try {
      ai.apiKey = await _secure.read(key: 'ai_key');
      notifyListeners();
    } catch (e) {
      debugPrint('Key storage: $e');
    }
  }

  // ── Account and backup ──────────────────────────────────────────────────

  Account? account;

  /// When the account last got a copy, and which one this phone's data is from.
  DateTime? backedUp;
  String? _copy;

  /// Another phone saved something newer; the person decides which one stays.
  bool newerCopy = false;
  bool backingUp = false;
  Timer? _later;

  Future<void> loadAccount() async {
    if (!cloud.available) return;
    try {
      account = Account.fromText(await _secure.read(key: 'account'));
    } catch (e) {
      debugPrint('Account storage: $e');
    }
    if (account == null) return;
    backedUp = DateTime.tryParse(prefs.getString('backedUp') ?? '');
    _copy = prefs.getString('copy');
    notifyListeners();
    if (prefs.getBool('unsaved') ?? false) return backUp();
    // Something may have been cooked on the other phone since.
    try {
      final there = await cloud.load(account!);
      if (there != null && there.version != _copy) {
        newerCopy = true;
        notifyListeners();
      }
    } on AccountException catch (e) {
      debugPrint('Backup: $e');
      if (e.kind == AccountError.signedOut) await signOut();
    }
  }

  Future<void> _setAccount(Account? a) async {
    account = a;
    notifyListeners();
    try {
      a == null ? await _secure.delete(key: 'account') : await _secure.write(key: 'account', value: a.toText());
    } catch (e) {
      debugPrint('Account storage: $e');
    }
  }

  void _kept(CloudCopy c) {
    _copy = c.version;
    backedUp = c.at;
    newerCopy = false;
    prefs.setString('copy', c.version);
    prefs.setString('backedUp', c.at.toIso8601String());
    // Something may have changed while the copy was on its way.
    prefs.setBool('unsaved', _later?.isActive ?? false);
  }

  /// After signing in: returns the copy in the account when there is one and
  /// this phone has data of its own, so that the person can choose. With an
  /// empty phone the copy is simply brought in.
  Future<CloudCopy?> signedIn(Account a) async {
    await _setAccount(a);
    final there = await cloud.load(a);
    if (there == null) {
      await backUp(force: true);
      return null;
    }
    if (there.text == exportBackup()) {
      _kept(there);
      notifyListeners();
      return null;
    }
    final bare = pantry.isEmpty && shopping.isEmpty && plan.isEmpty && myRecipes.isEmpty && favourites.isEmpty && log.isEmpty;
    if (!bare) {
      newerCopy = true;
      notifyListeners();
      return there;
    }
    bringIn(there);
    return null;
  }

  void bringIn(CloudCopy c) {
    final a = account;
    account = null;
    importBackup(c.text);
    account = a;
    _later?.cancel();
    _later = null;
    _kept(c);
    notifyListeners();
  }

  void _backUpLater() {
    prefs.setBool('unsaved', true);
    if (newerCopy) return;
    _later?.cancel();
    _later = Timer(const Duration(seconds: 20), backUp);
  }

  Future<void> backUpIfNeeded() async {
    if (prefs.getBool('unsaved') ?? false) await backUp();
  }

  /// Sends the data to the account. Quiet when there is no internet: it is
  /// tried again after the next change and when the app starts.
  Future<void> backUp({bool force = false, bool say = false}) async {
    final a = account;
    if (a == null || (newerCopy && !force)) return;
    if (backingUp) return _backUpLater();
    _later?.cancel();
    _later = null;
    backingUp = true;
    notifyListeners();
    try {
      _kept(await cloud.save(a, exportBackup(), over: _copy, force: force));
    } on AccountException catch (e) {
      debugPrint('Backup: $e');
      if (e.kind == AccountError.newerCopy) newerCopy = true;
      if (e.kind == AccountError.signedOut) await signOut();
      if (say) rethrow;
    } finally {
      backingUp = false;
      notifyListeners();
    }
  }

  /// The data stays on this phone.
  Future<void> signOut() async {
    _later?.cancel();
    cloud.forget();
    _copy = backedUp = null;
    newerCopy = false;
    for (final k in ['copy', 'backedUp', 'unsaved']) {
      prefs.remove(k);
    }
    await _setAccount(null);
  }

  Future<void> deleteAccount(String password) async {
    await cloud.delete(account!, password);
    await signOut();
  }

  Future<void> checkMail() async {
    final a = account;
    if (a == null || a.verified) return;
    await _setAccount(await cloud.refreshed(a));
  }

  Future<void> setKey(String? key) async {
    ai.apiKey = key;
    notifyListeners();
    if (key == null) {
      await _secure.delete(key: 'ai_key');
    } else {
      await _secure.write(key: 'ai_key', value: key);
    }
  }

  // ── Profile ─────────────────────────────────────────────────────────────

  void setProfile(Profile p) {
    profile = p;
    _save({'profile'});
  }

  // ── Pantry ──────────────────────────────────────────────────────────────

  void addToPantry(Iterable<Parsed> items) {
    final now = DateTime.now();
    pantry = putAway(pantry, [for (final i in items) newPantryItem(i.ingId, i.name, i.qty, i.unit, now)]);
    _save({'pantry'});
  }

  void updatePantry(PantryItem item) {
    pantry = [for (final p in pantry) p.id == item.id ? item : p];
    _save({'pantry'});
  }

  /// Removes an item and returns a function that undoes it.
  VoidCallback removeFromPantry(PantryItem item, {LogKind? why}) {
    final pantryBefore = pantry, logBefore = log;
    pantry = [
      for (final p in pantry)
        if (p.id != item.id) p,
    ];
    if (why != null) {
      log = [...log, LogEntry(why, DateTime.now(), item.name, rupees: item.value, grams: item.grams)];
    }
    _save({'pantry', 'log'});
    return () {
      pantry = pantryBefore;
      log = logBefore;
      _save({'pantry', 'log'});
    };
  }

  List<PantryItem> get useSoon => [
    for (final p in pantry)
      if ((p.daysLeft() ?? 99) <= 3) p,
  ]..sort((a, b) => a.expiry!.compareTo(b.expiry!));

  List<String> get haveNames => {
    for (final p in pantry)
      if (!p.expired) p.name,
  }.toList();
  List<String> get useSoonNames => {
    for (final p in useSoon)
      if (!p.expired) p.name,
  }.toList();

  // ── Cooking ─────────────────────────────────────────────────────────────

  List<Match>? _ranked;
  @override
  void notifyListeners() {
    _ranked = null;
    super.notifyListeners();
  }

  List<Match> get ranked => _ranked ??= rankRecipes(recipes, pantry, today);

  /// Dishes for another day, which may have its own fasting rules.
  List<Match> rankedOn(DateTime day) {
    final p = profile.on(day);
    return p.fasting == today.fasting ? ranked : rankRecipes(recipes, pantry, p);
  }

  /// What suits one person at home, whatever the others eat.
  List<Match> rankedFor(Person who) => rankRecipes(recipes, pantry, today.only(who));

  void finishCooking(
    Recipe r,
    int servings, {
    required bool takeFromPantry,
    bool side = false,
    required int stars,
    List<PantryItem> leftovers = const [],
    Eaten? ate,
  }) {
    final now = DateTime.now();
    var rescued = <LogEntry>[];
    if (takeFromPantry) {
      final d = deduct(r, servings.toDouble(), pantry, profile, now, side: side);
      pantry = d.pantry;
      rescued = d.rescued;
    }
    pantry = [...pantry, ...leftovers];
    if (ate != null) diary = [...diary, ate];
    log = [...log, ...rescued, LogEntry(LogKind.cooked, now, r.id, stars: stars)];
    if (r.own && recipe(r.id) == null) myRecipes = [r, ...myRecipes];
    _save({'pantry', 'log', 'recipes', 'diary'});
  }

  /// A cooked dish kept for later, with the short life cooked food has.
  PantryItem leftover(Recipe? r, String kind, double portions) {
    final now = DateTime.now();
    final (:ing, :qty, :unit) = switch (kind) {
      'rice' => (ing: 'cooked_rice', qty: 180.0, unit: 'g'),
      'roti' => (ing: 'chapati', qty: 1.0, unit: 'pc'),
      _ => leftoverOf(r!),
    };
    final days = ingredients[ing]!.shelfDays;
    return PantryItem(
      ingId: ing,
      name: kind == 'dish' ? r!.title(lang) : ingredients[ing]!.en,
      qty: qty * portions,
      unit: unit,
      expiry: addDays(dayOf(now), days),
      dish: kind == 'dish' ? r!.id : '',
    );
  }

  void addLeftovers(List<PantryItem> items) {
    pantry = [...pantry, ...items];
    _save({'pantry'});
  }

  List<PantryItem> get leftovers => [
    for (final p in pantry)
      if (p.leftover) p,
  ];

  void toggleFavourite(Recipe r) {
    favourites = {...favourites};
    if (!favourites.remove(r.id)) {
      favourites.add(r.id);
      keepRecipe(r);
    }
    _save({'favourites'});
  }

  void keepRecipe(Recipe r) {
    if (!r.own || recipe(r.id) != null) return;
    myRecipes = [r, ...myRecipes];
    _save({'recipes'});
  }

  /// Saves a recipe someone wrote, new or changed.
  void saveOwn(Recipe r) {
    final known = myRecipes.any((x) => x.id == r.id);
    myRecipes = known ? [for (final x in myRecipes) x.id == r.id ? r : x] : [r, ...myRecipes];
    _save({'recipes'});
  }

  /// Stores a photo and returns its name.
  Future<String> addPhoto(Uint8List bytes) async {
    final name = await savePhoto(newId(), bytes);
    photoCache[name] = bytes;
    return name;
  }

  /// The recipe with its new photo.
  Future<Recipe> givePhoto(Recipe r, Uint8List bytes) async {
    // It can have been deleted while the photo was being made.
    if (recipe(r.id) == null) return r;
    final made = r.withPhoto(await addPhoto(bytes));
    saveOwn(made);
    return made;
  }

  Future<void> loadPhotos() async {
    for (final p in [profile.photo, for (final r in myRecipes) r.photo]) {
      if (p == null || photoCache.containsKey(p)) continue;
      final b = await readPhoto(p);
      if (b != null) photoCache[p] = b;
    }
    notifyListeners();
  }

  void deleteRecipe(Recipe r) {
    if (r.photo != null) deletePhoto(r.photo!);
    myRecipes = [
      for (final x in myRecipes)
        if (x.id != r.id) x,
    ];
    favourites = {...favourites}..remove(r.id);
    plan = {
      for (final d in plan.entries)
        d.key: {
          for (final m in d.value.entries)
            if (m.value != r.id) m.key: m.value,
        },
    };
    _save({'recipes', 'favourites', 'plan'});
  }

  // ── Shopping ────────────────────────────────────────────────────────────

  void addToShopping(List<ShopItem> items) {
    shopping = mergeShopping(shopping, items);
    _save({'shopping'});
  }

  /// Lists what the coming week's plan needs beyond the pantry and beyond what
  /// is already ticked as bought. Returns how many things are missing.
  int shopForPlan() {
    final bought = [
      for (final s in shopping)
        if (s.done) newPantryItem(s.ingId, s.name, s.qty, s.unit, DateTime.now()),
    ];
    final need = shoppingFor(plannedRecipes(dayOf(DateTime.now()), 7), [...pantry, ...bought], profile);
    shopping = mergeShopping(shopping, need, atLeast: true);
    _save({'shopping'});
    return need.length;
  }

  void addParsedToShopping(Iterable<Parsed> items) => addToShopping([
    for (final i in items) ShopItem(ingId: i.ingId, name: i.name, qty: i.qty, unit: i.unit),
  ]);

  void updateShopping(ShopItem item) {
    shopping = [for (final s in shopping) s.id == item.id ? item : s];
    _save({'shopping'});
  }

  VoidCallback removeFromShopping(ShopItem item) {
    final before = shopping;
    shopping = [
      for (final s in shopping)
        if (s.id != item.id) s,
    ];
    _save({'shopping'});
    return () {
      shopping = before;
      _save({'shopping'});
    };
  }

  /// Empties the list and returns a function that brings it back.
  VoidCallback clearShopping() {
    final before = shopping;
    shopping = [];
    _save({'shopping'});
    return () {
      shopping = before;
      _save({'shopping'});
    };
  }

  /// Everything ticked goes into the pantry with a fresh expiry date.
  int putAwayShopping({double? paid}) {
    final done = [
      for (final s in shopping)
        if (s.done) s,
    ];
    final now = DateTime.now();
    pantry = putAway(pantry, [for (final s in done) newPantryItem(s.ingId, s.name, s.qty, s.unit, now)]);
    shopping = [
      for (final s in shopping)
        if (!s.done) s,
    ];
    final cost = paid ?? done.fold<double>(0, (a, s) => a + s.cost);
    if (cost > 0) spends = [...spends, Spend(now, cost, done.map((s) => s.name).join(', '))];
    _save({'pantry', 'shopping', 'spends'});
    return done.length;
  }

  // ── Always at home ──────────────────────────────────────────────────────

  Keep? keepOf(String? ingId) => keeps.where((k) => k.ingId == ingId).firstOrNull;

  /// [k] with a quantity of 0 stops watching it.
  void setKeep(Keep k) {
    keeps = [
      for (final x in keeps)
        if (x.ingId != k.ingId) x,
      if (k.qty > 0) k,
    ];
    _lowAsked = {..._lowAsked}..remove(k.ingId);
    _save({'keeps'});
  }

  // ── Money, diary, gas ───────────────────────────────────────────────────

  void addSpend(Spend s) {
    spends = [...spends, s]..sort((a, b) => a.at.compareTo(b.at));
    _save({'spends'});
  }

  VoidCallback removeSpend(Spend s) {
    final before = spends;
    spends = [
      for (final x in spends)
        if (x.id != s.id) x,
    ];
    _save({'spends'});
    return () {
      spends = before;
      _save({'spends'});
    };
  }

  double spentIn(int year, int month) =>
      spends.where((s) => s.at.year == year && s.at.month == month).fold(0, (a, s) => a + s.rupees);

  void addEaten(Eaten e) {
    diary = [...diary, e];
    _save({'diary'});
  }

  VoidCallback removeEaten(Eaten e) {
    final before = diary;
    diary = [
      for (final x in diary)
        if (x.id != e.id) x,
    ];
    _save({'diary'});
    return () {
      diary = before;
      _save({'diary'});
    };
  }

  List<Eaten> eatenOn(DateTime day) => [
    for (final e in diary)
      if (dateKey(e.at) == dateKey(day)) e,
  ];

  void setGas(Gas g) {
    gas = g;
    _save({'gas'});
  }

  /// A new cylinder was connected on [day]; the old one's life is remembered.
  void newCylinder(DateTime day) {
    final old = gas.since == null ? 0 : daysBetween(gas.since!, day);
    setGas(Gas(since: dayOf(day), lasted: [...gas.lasted, if (old >= 7) old]));
  }

  void rememberProduct(String code, Product p) {
    products = {...products, code: p};
    _save({'products'});
  }

  // ── Plan ────────────────────────────────────────────────────────────────

  Map<Meal, Recipe> planFor(DateTime day) => {
    for (final m in (plan[dateKey(day)] ?? const <Meal, String>{}).entries) m.key: ?recipe(m.value),
  };

  void setMeal(DateTime day, Meal meal, Recipe? r) {
    if (r != null) keepRecipe(r);
    final slots = {...?plan[dateKey(day)]};
    r == null ? slots.remove(meal) : slots[meal] = r.id;
    plan = {...plan, dateKey(day): slots};
    _save({'plan'});
  }

  /// Takes every dish out of these days. Other days stay as they are.
  VoidCallback clearPlan(DateTime start, int days) {
    final before = plan;
    final range = {for (var d = 0; d < days; d++) dateKey(addDays(start, d))};
    plan = {
      for (final e in plan.entries)
        if (!range.contains(e.key)) e.key: e.value,
    };
    _save({'plan'});
    return () {
      plan = before;
      _save({'plan'});
    };
  }

  /// Fills the empty meals, or replans the days when [replace] is true.
  VoidCallback fillPlan(DateTime start, int days, Set<Meal> meals, {bool replace = false}) {
    final before = plan;
    final range = {for (var d = 0; d < days; d++) dateKey(addDays(start, d))};
    final inRange = {
      for (final e in plan.entries)
        if (range.contains(e.key) && !replace) e.key: e.value,
    };
    final made = makePlan(
      start: start,
      days: days,
      meals: meals,
      recipes: recipes,
      pantry: pantry,
      profile: profile,
      favourites: favourites,
      keep: inRange,
    );
    plan = {...plan, ...made};
    _save({'plan'});
    return () {
      plan = before;
      _save({'plan'});
    };
  }

  /// Planned dishes that no longer suit their day, because a person or an
  /// allergy was added or the day became a fasting day.
  Map<DateTime, Set<Meal>> misfits(DateTime start, int days) => {
    for (final MapEntry(key: day, value: slots) in plannedDays(start, days).entries)
      if (slots.values.any((r) => !suitable(r, profile.on(day))))
        day: {
          for (final e in slots.entries)
            if (!suitable(e.value, profile.on(day))) e.key,
        },
  };

  /// Swaps those dishes, and only those, for ones that suit.
  VoidCallback changeMisfits(DateTime start, int days) {
    final before = plan, wrong = misfits(start, days);
    for (final MapEntry(key: day, value: meals) in wrong.entries) {
      plan = {
        ...plan,
        dateKey(day): {
          for (final e in (plan[dateKey(day)] ?? const <Meal, String>{}).entries)
            if (!meals.contains(e.key)) e.key: e.value,
        },
      };
    }
    for (final MapEntry(key: day, value: meals) in wrong.entries) {
      final made = makePlan(
        start: day,
        days: 1,
        meals: meals,
        recipes: recipes,
        pantry: pantry,
        profile: profile,
        favourites: favourites,
        keep: {
          for (var d = 0; d < days; d++) dateKey(addDays(start, d)): ?plan[dateKey(addDays(start, d))],
        },
      );
      plan = {...plan, ...made};
    }
    _save({'plan'});
    return () {
      plan = before;
      _save({'plan'});
    };
  }

  /// Every planned dish with the number of people it is for.
  List<(Recipe, int)> plannedRecipes(DateTime start, int days) => [
    for (var d = 0; d < days; d++)
      for (final e in planFor(addDays(start, d)).entries) (e.value, servingsFor(e.key, profile)),
  ];

  Map<DateTime, Map<Meal, Recipe>> plannedDays(DateTime start, int days) => {
    for (var d = 0; d < days; d++) addDays(start, d): planFor(addDays(start, d)),
  };

  // ── Chat ────────────────────────────────────────────────────────────────

  void addChat(ChatMsg m) {
    chat = [...chat, m];
    if (chat.length > 100) chat = chat.sublist(chat.length - 100);
    _save({'chat'});
  }

  /// Remembers which recipe an idea became, so that it opens again without the AI.
  void ideaMade(Idea idea, Recipe r) {
    chat = [
      for (final m in chat)
        m.ideas.contains(idea)
            ? ChatMsg(
                m.mine,
                m.text,
                free: m.free,
                ideas: [for (final i in m.ideas) i == idea ? Idea(i.title, i.local, i.about, r.id) : i],
              )
            : m,
    ];
    _save({'chat'});
  }

  void dropLastChat() {
    if (chat.isEmpty) return;
    chat = chat.sublist(0, chat.length - 1);
    _save({'chat'});
  }

  void clearChat() {
    chat = [];
    _save({'chat'});
  }

  // ── Backup ──────────────────────────────────────────────────────────────

  /// Everything except the AI key.
  String exportBackup() =>
      jsonEncode({'app': 'cookgenie', 'version': 1, for (final s in _sections.entries) s.key: s.value()});

  /// Throws a FormatException when the text isn't a CookGenie backup. Parses
  /// everything first, so a broken backup never replaces good data.
  void importBackup(String text) {
    final dynamic j;
    try {
      j = jsonDecode(text.trim());
    } catch (_) {
      throw const FormatException('not json');
    }
    if (j is! Map<String, dynamic> || j['app'] != 'cookgenie') {
      throw const FormatException('not a backup');
    }
    try {
      final p = Profile.fromJson(j['profile']);
      final pa = [for (final e in j['pantry']) PantryItem.fromJson(e)];
      final sh = [for (final e in j['shopping']) ShopItem.fromJson(e)];
      final pl = _planFrom(j['plan']);
      final re = [for (final e in j['recipes']) Recipe.fromJson(e)];
      final fa = {...(j['favourites'] as List).cast<String>()};
      final lo = [for (final e in j['log']) LogEntry.fromJson(e)];
      final ch = [for (final e in j['chat']) ChatMsg.fromJson(e)];
      // Added in version 1.1; an older backup simply doesn't have them.
      final ke = _keepsFrom(j['keeps'] ?? const []);
      final sp = [for (final e in j['spends'] ?? const []) Spend.fromJson(e)];
      final di = [for (final e in j['diary'] ?? const []) Eaten.fromJson(e)];
      final ga = j['gas'] == null ? const Gas() : Gas.fromJson(j['gas']);
      final pr = _productsFrom(j['products'] ?? const <String, dynamic>{});
      final lw = {...((j['lowAsked'] ?? const []) as List).cast<String>()};
      profile = p;
      pantry = pa;
      shopping = sh;
      plan = pl;
      myRecipes = re;
      favourites = fa;
      log = lo;
      chat = ch;
      keeps = ke;
      spends = sp;
      diary = di;
      gas = ga;
      products = pr;
      _lowAsked = lw;
    } catch (_) {
      throw const FormatException('damaged backup');
    }
    _save(_sections.keys.toSet());
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);
  static AppState of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext c) => c.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

extension AppContext on BuildContext {
  /// Rebuilds when anything changes. Use [appRead] inside callbacks.
  AppState get app => AppScope.of(this);
  AppState get appRead => AppScope.read(this);

  /// Picks the text for the current language.
  String tr(String en, String te, [List<Object?> args = const []]) =>
      trIn(AppScope.of(this).lang, en, te, args);
}
