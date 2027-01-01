/// The kitchens of India, as the Cook page groups them. A region's id is the
/// `cuisine` of its dishes; the names people see are in ui/common.dart.
library;

class Region {
  final String id;

  /// The dish whose photo stands for the region.
  final String dish;

  /// The app language spoken there: its regions come first.
  final String lang;
  const Region(this.id, this.dish, [this.lang = '']);
}

const regions = [
  Region('Andhra', 'gutti_vankaya', 'te'),
  Region('Telangana', 'chicken_biryani', 'te'),
  Region('Tamil', 'dosa', 'ta'),
  Region('Karnataka', 'bisi_bele_bath', 'kn'),
  Region('Kerala', 'avial'),
  Region('Punjabi', 'butter_chicken', 'hi'),
  Region('Uttar Pradesh', 'poori', 'hi'),
  Region('Rajasthani', 'dal_baati', 'hi'),
  Region('Gujarati', 'dhokla'),
  Region('Maharashtrian', 'pav_bhaji'),
  Region('Goan', 'goan_fish_curry'),
  Region('Bengali', 'macher_jhol'),
  Region('Odia', 'dalma'),
  Region('Bihari', 'litti_chokha', 'hi'),
  Region('Kashmiri', 'rogan_josh'),
  Region('Madhya Pradesh', 'bhutte_kees', 'hi'),
  Region('North East', 'thukpa'),
  Region('Everyday', 'veg_sandwich'),
];

/// What the AI can choose from: the regions above and wider names, all with a name in every language.
final cuisines = [
  'Indian',
  for (final r in regions) r.id,
  'South Indian', 'North Indian', 'Indo-Chinese', 'Italian', 'Mediterranean', 'Asian', 'Global', //
];

/// The five southern states have the most dishes.
const south = {'Andhra', 'Telangana', 'Tamil', 'Karnataka', 'Kerala'};

/// Regions where [lang] is spoken first, the rest in their usual order.
List<Region> regionsFor(String lang) => [
  for (final r in regions)
    if (r.lang == lang) r,
  for (final r in regions)
    if (r.lang != lang) r,
];
