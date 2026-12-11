import 'package:hive/hive.dart';

part 'order_item_model.g.dart';

@HiveType(typeId: 12)
class OrderItemModel {
  @HiveField(0) final String mealId;
  @HiveField(1) final String mealName;
  @HiveField(2) final String mealImage;
  @HiveField(3) int quantity;
  @HiveField(4) double unitPrice;
  @HiveField(5) final String cartKey;
  @HiveField(6) final Map<String, String> selectedOptions;
  @HiveField(7) bool isAvailable;

  OrderItemModel({required this.mealId, required this.mealName, required this.mealImage,
    required this.quantity, required this.unitPrice, String? cartKey,
    Map<String, String> selectedOptions = const {},
    this.isAvailable = true})
    : selectedOptions = Map.unmodifiable(selectedOptions),
      cartKey = cartKey ?? _makeCartKey(mealId, selectedOptions);

  static String _makeCartKey(String id, Map<String, String> options) {
    final entries = options.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return entries.isEmpty ? id : '$id::${entries.map((e) => '${e.key}=${e.value}').join('|')}';
  }

  String? get specialNotes {
    final value = selectedOptions['Notes']?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  String get optionsLabel => selectedOptions.entries
      .where((entry) => entry.key.toLowerCase() != 'notes')
      .map((entry) => '${entry.key}: ${entry.value.replaceAll('|', ', ')}')
      .join(' • ');

  Map<String, dynamic> toMap() => {
    'meal_id': mealId, 'meal_name': mealName, 'meal_image': mealImage,
    'quantity': quantity, 'unit_price': unitPrice,
    'selected_options': selectedOptions,
  };

  factory OrderItemModel.fromMap(Map<String, dynamic> data) => OrderItemModel(
    mealId: data['meal_id']?.toString() ?? '',
    mealName: data['meal_name']?.toString() ?? 'Meal',
    mealImage: data['meal_image']?.toString() ?? '',
    quantity: (data['quantity'] as num?)?.toInt() ?? 1,
    unitPrice: (data['unit_price'] as num?)?.toDouble() ?? 0,
    selectedOptions: Map<String, String>.from((data['selected_options'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())) ?? const {}),
  );
}
