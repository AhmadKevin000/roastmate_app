/// Referensi sumber resep (`brew_recipes.source`) dari Lampiran B
/// `docs/ARCHITECTURE_ML.md` — kode `BR###` → author + URL.
library;

class BrewSourceReference {
  final String code;
  final String author;
  final String url;

  const BrewSourceReference({
    required this.code,
    required this.author,
    required this.url,
  });
}

const Map<String, BrewSourceReference> brewSourceRegistry = {
  'BR001': BrewSourceReference(
    code: 'BR001',
    author: 'andmos/Coffee',
    url: 'https://github.com/andmos/Coffee',
  ),
  'BR002': BrewSourceReference(
    code: 'BR002',
    author: 'BrewSpec',
    url: 'https://brewspec.coffee/',
  ),
  'BR003': BrewSourceReference(
    code: 'BR003',
    author: 'Coffee Master Recipes',
    url: 'https://coffeemaster.app/recipes',
  ),
  'BR004': BrewSourceReference(
    code: 'BR004',
    author: 'afrians19/coffee-app',
    url: 'https://github.com/afrians19/coffee-app',
  ),
  'BR005': BrewSourceReference(
    code: 'BR005',
    author: 'Specialty Atlas',
    url: 'https://specialtyatlas.com/brew/recipes/',
  ),
};

/// Referensi untuk [code]; `null` bila kode belum tercatat di registri.
BrewSourceReference? brewSourceFor(String code) => brewSourceRegistry[code];
