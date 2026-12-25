enum SmsRuleType {
  merchantCategory,
  ignoreKeyword,
  incomeKeyword,
  expenseKeyword,
}

class SmsRuleModel {
  final String id;
  final String keyword;
  final SmsRuleType ruleType;
  final String? categoryId;
  final bool enabled;

  const SmsRuleModel({
    required this.id,
    required this.keyword,
    required this.ruleType,
    this.categoryId,
    this.enabled = true,
  });

  SmsRuleModel copyWith({
    String? id,
    String? keyword,
    SmsRuleType? ruleType,
    String? categoryId,
    bool? enabled,
  }) {
    return SmsRuleModel(
      id: id ?? this.id,
      keyword: keyword ?? this.keyword,
      ruleType: ruleType ?? this.ruleType,
      categoryId: categoryId ?? this.categoryId,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'keyword': keyword,
        'rule_type': ruleType.name,
        'category_id': categoryId,
        'enabled': enabled ? 1 : 0,
      };

  factory SmsRuleModel.fromMap(Map<String, Object?> map) => SmsRuleModel(
        id: map['id'] as String,
        keyword: map['keyword'] as String,
        ruleType: SmsRuleType.values.firstWhere(
          (e) => e.name == (map['rule_type'] as String? ?? 'merchantCategory'),
          orElse: () => SmsRuleType.merchantCategory,
        ),
        categoryId: map['category_id'] as String?,
        enabled: (map['enabled'] as num?)?.toInt() != 0,
      );
}
