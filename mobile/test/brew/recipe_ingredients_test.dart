// Uji entitas bahan tambahan resep user (C).

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:pbl_sem5/features/brew/domain/entities/brew_recipe.dart';

void main() {
  test('fromJson menerima amount int/double/absen dan unit null', () {
    final susu = RecipeIngredient.fromJson({
      'name': ' Susu UHT ',
      'amount': 150,
      'unit': 'ml',
    });
    expect(susu.name, 'Susu UHT');
    expect(susu.amount, 150);
    expect(susu.unit, 'ml');

    final gula = RecipeIngredient.fromJson({
      'name': 'Gula',
      'amount': 1.5,
      'unit': ' sdm ',
    });
    expect(gula.amount, 1.5);
    expect(gula.unit, 'sdm');

    final kayuManis = RecipeIngredient.fromJson({'name': 'Kayu manis'});
    expect(kayuManis.amount, isNull);
    expect(kayuManis.unit, isNull);

    final unitKosong = RecipeIngredient.fromJson({'name': 'Es', 'unit': '  '});
    expect(unitKosong.unit, isNull);
  });

  test('toJson → roundtrip (null tidak ikut dikirim)', () {
    const ingredient = RecipeIngredient(
      name: 'Susu UHT',
      amount: 150,
      unit: 'ml',
    );
    final json = ingredient.toJson();
    expect(json, {'name': 'Susu UHT', 'amount': 150.0, 'unit': 'ml'});

    final again = RecipeIngredient.fromJson(Map<String, dynamic>.from(json));
    expect(again.name, ingredient.name);
    expect(again.amount, ingredient.amount);
    expect(again.unit, ingredient.unit);

    expect(const RecipeIngredient(name: 'Kayu manis').toJson(), {
      'name': 'Kayu manis',
    });
  });

  test('label: takaran bulat, desimal, dan tanpa takaran', () {
    expect(
      const RecipeIngredient(name: 'Susu', amount: 150, unit: 'ml').label,
      'Susu 150 ml',
    );
    expect(
      const RecipeIngredient(name: 'Gula', amount: 1.5, unit: 'sdm').label,
      'Gula 1.5 sdm',
    );
    expect(
      const RecipeIngredient(name: 'Kayu manis').label,
      'Kayu manis',
    );
    expect(
      const RecipeIngredient(name: 'Bubuk', amount: 2).label,
      'Bubuk 2',
    );
  });

  test('listFromJson toleran: List, String JSON lama, null, entri rusak', () {
    final fromList = RecipeIngredient.listFromJson([
      {'name': 'Susu', 'amount': 150, 'unit': 'ml'},
      {'name': '  '}, // tanpa nama → dibuang
      'bukan objek', // bukan Map → dibuang
    ]);
    expect(fromList, hasLength(1));
    expect(fromList.single.name, 'Susu');

    final fromString = RecipeIngredient.listFromJson(
      jsonEncode([
        {'name': 'Gula', 'amount': 2, 'unit': 'sdt'},
      ]),
    );
    expect(fromString.single.label, 'Gula 2 sdt');

    expect(RecipeIngredient.listFromJson(null), isEmpty);
    expect(RecipeIngredient.listFromJson(''), isEmpty);
    expect(RecipeIngredient.listFromJson('bukan json'), isEmpty);
    expect(RecipeIngredient.listFromJson({'name': 'objek'}), isEmpty);
  });

  test('BrewRecipe default ingredients kosong', () {
    const recipe = BrewRecipe(
      recipeId: 'M001-R1',
      species: 'Arabica',
      qualityProfile: 'High',
      roastContext: 'Light',
      source: 'KB',
    );
    expect(recipe.ingredients, isEmpty);
  });
}