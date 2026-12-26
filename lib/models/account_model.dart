enum AccountType { cash, bank, wallet, card, other }

class AccountModel {
  final String id;
  final String name;
  final AccountType type;
  final double initialBalance;
  final String? lastFour;
  final String? bankKey;
  final String? smsSenderTag;
  final int colorValue;
  final String iconKey;
  final bool isDefault;

  const AccountModel({
    required this.id,
    required this.name,
    required this.type,
    this.initialBalance = 0.0,
    this.lastFour,
    this.bankKey,
    this.smsSenderTag,
    required this.colorValue,
    required this.iconKey,
    this.isDefault = false,
  });

  AccountModel copyWith({
    String? id,
    String? name,
    AccountType? type,
    double? initialBalance,
    String? lastFour,
    bool clearLastFour = false,
    String? bankKey,
    String? smsSenderTag,
    bool clearSmsSenderTag = false,
    int? colorValue,
    String? iconKey,
    bool? isDefault,
  }) {
    return AccountModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      initialBalance: initialBalance ?? this.initialBalance,
      lastFour: clearLastFour ? null : (lastFour ?? this.lastFour),
      bankKey: bankKey ?? this.bankKey,
      smsSenderTag:
          clearSmsSenderTag ? null : (smsSenderTag ?? this.smsSenderTag),
      colorValue: colorValue ?? this.colorValue,
      iconKey: iconKey ?? this.iconKey,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'type': type.name,
        'initial_balance': initialBalance,
        'last_four': lastFour,
        'bank_key': bankKey,
        'sms_sender_tag': smsSenderTag,
        'color_value': colorValue,
        'icon_key': iconKey,
        'is_default': isDefault ? 1 : 0,
      };

  factory AccountModel.fromMap(Map<String, Object?> map) => AccountModel(
        id: map['id'] as String,
        name: map['name'] as String,
        type: AccountType.values.firstWhere(
          (e) => e.name == (map['type'] as String? ?? 'cash'),
          orElse: () => AccountType.other,
        ),
        initialBalance: (map['initial_balance'] as num?)?.toDouble() ?? 0.0,
        lastFour: map['last_four'] as String?,
        bankKey: map['bank_key'] as String?,
        smsSenderTag: map['sms_sender_tag'] as String?,
        colorValue: (map['color_value'] as num?)?.toInt() ?? 0xFF6366F1,
        iconKey: (map['icon_key'] as String?) ?? 'account_balance_wallet',
        isDefault: (map['is_default'] as num?)?.toInt() == 1,
      );
}
