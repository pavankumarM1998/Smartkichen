import 'package:cookgenie/data/recipes.dart';
import 'package:cookgenie/logic/kitchen.dart';
import 'package:cookgenie/logic/quick_add.dart';
import 'package:cookgenie/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// An ingredient the way an AI writes it: any name, and our best guess of what it is.
RecipeIng ai(String name) => RecipeIng(findIngredient(name), name, 10, 'g');

void main() {
  test('nothing changes for the dishes of the book', () {
    for (final r in builtInRecipes) {
      for (final i in r.ings) {
        expect(tagsOf(i), same(i.ing!.tags), reason: '${r.id}: ${i.name}');
      }
    }
  });

  bool blocked(String name, Profile p) {
    final i = ai(name);
    return allergicIng(i, p) || dietForbids(i, p);
  }

  // The AI can forget a rule, so these have to be caught whatever it calls the food.
  const caught = {
    'nuts': ['cashew paste', 'cashew butter', 'cashew cream', 'almond flour', 'almond milk', 'almond butter', 'badam powder', 'kaju', 'kaju paste', 'walnuts', 'mixed nuts', 'pistachio', 'hazelnut spread', 'pine nuts', 'charoli', 'chironji', 'akhrot', 'nut mix', 'chopped nuts', 'dry fruits'],
    'peanut': ['peanut oil', 'groundnut oil', 'peanut butter', 'roasted peanuts', 'moongphali', 'peanut chutney'],
    'dairy': ['milk powder', 'khoya', 'mawa', 'condensed milk', 'whey', 'ghee roasted rava', 'butter milk', 'sour cream', 'mozzarella', 'parmesan', 'paneer cubes', 'hung curd', 'dahi', 'malai', 'rabri', 'yogurt'],
    'egg': ['egg noodles', 'eggs', 'egg yolk', 'mayonnaise', 'egg white'],
    'gluten': ['wheat flour', 'maida', 'wheat noodles', 'sooji', 'rava', 'semolina', 'vermicelli', 'bread crumbs', 'barley', 'dalia', 'seviyan', 'pasta', 'asafoetida (wheat)'],
    'soy': ['soy milk', 'soy sauce', 'tofu cubes', 'soya chunks', 'soybean oil'],
    'fish': ['fish sauce', 'dried fish', 'hilsa', 'anchovies', 'bombay duck', 'pomfret', 'seer fish', 'rohu', 'mackerel', 'sardines', 'tuna'],
    'shellfish': ['dried prawns', 'shrimp paste', 'crab meat', 'squid rings', 'clams'],
    'sesame': ['sesame oil', 'gingelly oil', 'til', 'til powder', 'white sesame seeds', 'tahini'],
    'mustard': ['mustard oil', 'mustard seeds', 'rai', 'kasundi'],
  };
  test('an allergy is caught under every name', () {
    final missed = [
      for (final e in caught.entries)
        for (final n in e.value)
          if (!blocked(n, Profile(allergies: {e.key}))) '${e.key}: $n (${findIngredient(n)})',
    ];
    expect(missed, isEmpty);
  });

  test('food against the diet is caught under every name', () {
    const veg = Profile(diet: Diet.vegetarian), vegan = Profile(diet: Diet.vegan), jain = Profile(diet: Diet.jain);
    const all = {
      veg: ['duck', 'chicken stock', 'bacon', 'ham', 'pork belly', 'lard', 'beef', 'goat meat', 'mutton keema', 'quail', 'turkey', 'sausage', 'salami', 'gelatin', 'fish sauce', 'shrimp paste', 'dried fish', 'egg noodles', 'mayonnaise', 'lamb mince', 'liver', 'bone broth', 'rabbit', 'snails', 'crab'],
      vegan: ['honey', 'khoya', 'milk powder', 'buttermilk', 'paneer cubes', 'mawa', 'yogurt', 'cheese slices', 'whey'],
      jain: ['ginger garlic paste', 'spring onion', 'shallots', 'garlic powder', 'onion powder', 'yam', 'elephant yam', 'colocasia', 'arbi', 'taro root', 'turnip', 'sweet potato', 'tapioca root', 'fresh turmeric', 'leek', 'chives', 'pearl onions', 'baby potatoes', 'honey', 'eggs', 'mushrooms'],
    };
    final missed = [
      for (final e in all.entries)
        for (final n in e.value)
          if (!blocked(n, e.key)) '${e.key.diet.name}: $n (${findIngredient(n)})',
    ];
    expect(missed, isEmpty);
  });

  test('an allergen that only a step mentions is caught', () {
    Recipe r(String step, {bool mine = false}) => Recipe.fromJson({
      'id': 'x', 'en': 'X', 'cuisine': 'Indian', 'meals': ['lunch'], 'level': 1, 'prep': 1, 'cook': 1, 'serves': 4, 'form': 'bowl', 'color': 0,
      'titles': {'en': 'X'}, 'ings': [ai('rice').toJson(), ai('coconut').toJson()], 'steps': [{'t': step, 'm': null}], 'mine': mine,
    });
    const p = Profile(allergies: {'nuts', 'egg', 'fish', 'mustard'});
    expect(conflicts(r('Garnish with fried cashews and serve.'), p).single.label('en'), 'cashew');
    expect(conflicts(r('Let the mustard seeds crackle, then add the egg.'), p), hasLength(2));
    expect(conflicts(r('Add the coconut. Cook until it smells nutty, with no lumps.'), p), isEmpty);
    expect(conflicts(r('Garnish with fried cashews.'), const Profile(allergies: {'egg'})), isEmpty);
  });

  test('innocent names are left alone', () {
    const fine = {
      'nuts': ['coconut', 'grated coconut', 'nutmeg powder', 'coconut milk', 'butternut squash', 'peanuts', 'roasted peanuts', 'water chestnut flour'],
      'egg': ['eggplant', 'eggless cake', 'eggplant slices'],
      'dairy': ['coconut milk', 'coconut cream', 'almond milk', 'soy milk', 'oat milk', 'peanut butter', 'cashew butter', 'butter beans', 'bean curd', 'cocoa butter', 'cream of tartar', 'creamy potatoes', 'butternut squash'],
      'gluten': ['rice flour', 'rice noodles', 'jowar flour', 'ragi flour', 'besan', 'buckwheat flour', 'rice rava', 'corn flour', 'rice vermicelli'],
      'fish': ['prawns', 'mushroom'],
      'sesame': ['tilapia', 'lentils'],
      'mustard': ['raisins'],
    };
    final wrong = [
      for (final e in fine.entries)
        for (final n in e.value)
          if (blocked(n, Profile(allergies: {e.key}))) '${e.key}: $n (${findIngredient(n)})',
      for (final n in ['mushrooms', 'eggplant', 'hamburger bun', 'vegetable stock', 'jackfruit', 'soya keema', 'turmeric powder', 'champignons', 'graham flour', 'delivery', 'olives', 'coconut meat', 'crab apple'])
        if (blocked(n, const Profile(diet: Diet.vegetarian))) 'vegetarian: $n (${findIngredient(n)})',
      for (final n in ['turmeric powder', 'cabbage', 'pumpkin', 'raw banana', 'beans', 'sabudana'])
        if (blocked(n, const Profile(diet: Diet.jain))) 'jain: $n (${findIngredient(n)})',
    ];
    expect(wrong, isEmpty);
  });
}
