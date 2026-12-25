class SavingsGoalModel {
  final String id;
  final String title;
  final double targetAmount;
  final double savedAmount;
  final DateTime? targetDate;
  final String? coverImagePath;
  final int colorValue;
  final String iconKey;
  final DateTime createdAt;

  const SavingsGoalModel({
    required this.id,
    required this.title,
    required this.targetAmount,
    this.savedAmount = 0.0,
    this.targetDate,
    this.coverImagePath,
    required this.colorValue,
    this.iconKey = 'savings',
    required this.createdAt,
  });

  double get progress =>
      targetAmount <= 0 ? 0.0 : (savedAmount / targetAmount).clamp(0.0, 1.0);

  bool get isCompleted => targetAmount > 0 && savedAmount >= targetAmount;

  SavingsGoalModel copyWith({
    String? id,
    String? title,
    double? targetAmount,
    double? savedAmount,
    DateTime? targetDate,
    bool clearTargetDate = false,
    String? coverImagePath,
    bool clearCoverImage = false,
    int? colorValue,
    String? iconKey,
    DateTime? createdAt,
  }) {
    return SavingsGoalModel(
      id: id ?? this.id,
      title: title ?? this.title,
      targetAmount: targetAmount ?? this.targetAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      targetDate: clearTargetDate ? null : (targetDate ?? this.targetDate),
      coverImagePath:
          clearCoverImage ? null : (coverImagePath ?? this.coverImagePath),
      colorValue: colorValue ?? this.colorValue,
      iconKey: iconKey ?? this.iconKey,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'target_amount': targetAmount,
        'saved_amount': savedAmount,
        'target_date': targetDate?.millisecondsSinceEpoch,
        'cover_image_path': coverImagePath,
        'color_value': colorValue,
        'icon_key': iconKey,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory SavingsGoalModel.fromMap(Map<String, Object?> map) =>
      SavingsGoalModel(
        id: map['id'] as String,
        title: map['title'] as String,
        targetAmount: (map['target_amount'] as num).toDouble(),
        savedAmount: (map['saved_amount'] as num?)?.toDouble() ?? 0.0,
        targetDate: map['target_date'] != null
            ? DateTime.fromMillisecondsSinceEpoch(
                (map['target_date'] as num).toInt(),
              )
            : null,
        coverImagePath: map['cover_image_path'] as String?,
        colorValue: (map['color_value'] as num?)?.toInt() ?? 0xFF10B981,
        iconKey: (map['icon_key'] as String?) ?? 'savings',
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['created_at'] as num?)?.toInt() ??
              DateTime.now().millisecondsSinceEpoch,
        ),
      );
}
