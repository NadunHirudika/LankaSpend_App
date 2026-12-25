class BudgetModel {
  final String id;
  final String categoryId;
  final double monthlyLimit;
  final String monthKey; // YYYY-MM

  const BudgetModel({
    required this.id,
    required this.categoryId,
    required this.monthlyLimit,
    required this.monthKey,
  });

  BudgetModel copyWith({
    String? id,
    String? categoryId,
    double? monthlyLimit,
    String? monthKey,
  }) {
    return BudgetModel(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
      monthKey: monthKey ?? this.monthKey,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'category_id': categoryId,
        'monthly_limit': monthlyLimit,
        'month_key': monthKey,
      };

  factory BudgetModel.fromMap(Map<String, Object?> map) => BudgetModel(
        id: map['id'] as String,
        categoryId: map['category_id'] as String,
        monthlyLimit: (map['monthly_limit'] as num).toDouble(),
        monthKey: map['month_key'] as String,
      );
}
