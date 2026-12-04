const toyCategories = [
  'Конструктори', 'Ляльки', 'Машинки', 'Настільні ігри', 'М’які іграшки', 'Інше',
];

int? parseToySalePrice(String value) {
  final amount = int.tryParse(value.trim(), radix: 10);
  return amount != null && amount > 0 && amount <= 2147483647 ? amount : null;
}

class Listing {
  final String id, title, description, category, condition, dealType, city, status;
  final int? price, preferredShelf;
  final String brand, modelCode;
  final String? photoPath;
  Listing.fromMap(Map<String, dynamic> m)
    : id = m['id'].toString(), title = m['title'] ?? '', description = m['description'] ?? '',
      category = m['category'] ?? 'Інше', condition = m['condition'] ?? 'used',
      brand = m['brand'] as String? ?? '', modelCode = m['model_code'] as String? ?? '',
      dealType = m['deal_type'] ?? 'gift', city = m['city'] ?? '',
      status = m['status'] ?? 'pending', price = m['price'] as int?, preferredShelf = m['preferred_shelf'] as int?,
      photoPath = m['photo_path'] as String?;
}

