class CategoryModel {
  final String id;
  final String name;
  final String type; // 'expense', 'income', or 'both'
  final String iconKey;
  final int colorValue;
  final bool isCustom;

  const CategoryModel({
    required this.id,
    required this.name,
    required this.type,
    required this.iconKey,
    required this.colorValue,
    this.isCustom = false,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'type': type,
        'icon_key': iconKey,
        'color_value': colorValue,
        'is_custom': isCustom ? 1 : 0,
      };

  factory CategoryModel.fromMap(Map<String, Object?> map) => CategoryModel(
        id: map['id'] as String,
        name: map['name'] as String,
        type: (map['type'] as String?) ?? 'expense',
        iconKey: (map['icon_key'] as String?) ?? 'category',
        colorValue: (map['color_value'] as num?)?.toInt() ?? 0xFF6366F1,
        isCustom: (map['is_custom'] as num?)?.toInt() == 1,
      );
}
