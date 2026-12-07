import 'package:cloud_firestore/cloud_firestore.dart';

/// Stored in Firestore as [key]. Shown in the UI as [label].
enum MealCategory {
  grills('grills', 'Grills'),
  sandwiches('sandwiches', 'Sandwiches'),
  burgers('burgers', 'Burgers'),
  pizza('pizza', 'Pizza'),
  mainCourse('main_course', 'Main Course'),
  starters('starters', 'Appetizers'),
  salads('salads', 'Salads'),
  juices('juices', 'Juices'),
  drinks('drinks', 'Drinks'),
  desserts('desserts', 'Desserts');

  const MealCategory(this.key, this.label);
  final String key;
  final String label;

  /// Legacy Firestore keys remain readable so existing meals stay visible.
  static MealCategory fromKey(String? key) {
    if (key == 'appetizers') return MealCategory.starters;
    return values.firstWhere(
      (category) => category.key == key,
      orElse: () => MealCategory.mainCourse,
    );
  }
}

class MealOption {
  const MealOption({required this.name, this.priceAdjustment = 0});
  final String name;
  final double priceAdjustment;
  Map<String, dynamic> toMap() => {'name': name, 'priceAdjustment': priceAdjustment};
  factory MealOption.fromMap(Map<String, dynamic> map) => MealOption(
    name: map['name']?.toString() ?? '',
    priceAdjustment: (map['priceAdjustment'] as num?)?.toDouble() ?? 0,
  );
}

enum MealSelectionType { single, multiple }

class MealOptionGroup {
  const MealOptionGroup({
    required this.name,
    required this.options,
    this.required = false,
    this.selectionType = MealSelectionType.single,
    this.minSelections = 0,
    this.maxSelections = 1,
  });

  final String name;
  final List<MealOption> options;
  final bool required;
  final MealSelectionType selectionType;
  final int minSelections;
  final int maxSelections;

  Map<String, dynamic> toMap() => {
    'name': name,
    'required': required,
    'selectionType': selectionType.name,
    'minSelections': minSelections,
    'maxSelections': maxSelections,
    'options': options.map((option) => option.toMap()).toList(),
  };

  factory MealOptionGroup.fromMap(Map<String, dynamic> map) {
    final type = MealSelectionType.values.firstWhere(
      (value) => value.name == map['selectionType'],
      orElse: () => MealSelectionType.single,
    );
    final isRequired = map['required'] as bool? ?? false;
    return MealOptionGroup(
      name: map['name']?.toString() ?? '',
      required: isRequired,
      selectionType: type,
      minSelections: (map['minSelections'] as num?)?.toInt() ?? (isRequired ? 1 : 0),
      maxSelections: (map['maxSelections'] as num?)?.toInt() ??
          (type == MealSelectionType.single ? 1 : 99),
      options: (map['options'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => MealOption.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class MealModel {
  const MealModel({
    required this.id, required this.name, required this.category,
    required this.price, required this.imageUrl, this.description = '',
    this.isAvailable = true, this.localImagePath, this.localImageName,
    this.customizationGroups = const [], this.customizationConfigured = false, this.ratingAverage = 0, this.ratingCount = 0,
  });

  final String id, name, imageUrl, description;
  final MealCategory category;
  final double price;
  final bool isAvailable;
  final String? localImagePath, localImageName;
  final List<MealOptionGroup> customizationGroups;
  /// True when the admin explicitly chose which customer options to show.
  /// False keeps legacy category defaults for older meals.
  final bool customizationConfigured;
  final double ratingAverage;
  final int ratingCount;

  @override
  bool operator ==(Object other) => identical(this, other) || other is MealModel &&
    id == other.id && name == other.name && category == other.category && price == other.price &&
    imageUrl == other.imageUrl && description == other.description && isAvailable == other.isAvailable &&
    localImagePath == other.localImagePath && localImageName == other.localImageName &&
    customizationConfigured == other.customizationConfigured && ratingAverage == other.ratingAverage && ratingCount == other.ratingCount &&
    _groupsEqual(customizationGroups, other.customizationGroups);
  bool _groupsEqual(List<MealOptionGroup> a, List<MealOptionGroup> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].name != b[i].name || a[i].required != b[i].required || a[i].selectionType != b[i].selectionType || a[i].minSelections != b[i].minSelections || a[i].maxSelections != b[i].maxSelections || a[i].options.length != b[i].options.length) return false;
      for (var j = 0; j < a[i].options.length; j++) {
        if (a[i].options[j].name != b[i].options[j].name || a[i].options[j].priceAdjustment != b[i].options[j].priceAdjustment) return false;
      }
    }
    return true;
  }
  @override
  int get hashCode => Object.hash(id, name, category, price, imageUrl, description, isAvailable, ratingAverage, ratingCount);

  factory MealModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return MealModel(
      id: doc.id, name: d['name'] as String? ?? '',
      category: MealCategory.fromKey(d['category'] as String?),
      price: (d['price'] as num?)?.toDouble() ?? 0,
      imageUrl: d['imageUrl'] as String? ?? '', description: d['description'] as String? ?? '',
      isAvailable: d['isAvailable'] as bool? ?? true,
      customizationConfigured: d['customizationConfigured'] as bool? ?? false,
      customizationGroups: (d['customizationGroups'] as List? ?? const []).whereType<Map>()
        .map((e) => MealOptionGroup.fromMap(Map<String, dynamic>.from(e))).toList(),
      ratingAverage: (d['ratingAverage'] as num?)?.toDouble() ?? 0,
      ratingCount: (d['ratingCount'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name, 'nameLower': name.trim().toLowerCase(), 'category': category.key,
    'price': price, 'imageUrl': imageUrl, 'description': description,
    'isAvailable': isAvailable,
    'customizationGroups': customizationGroups.map((g) => g.toMap()).toList(),
    'customizationConfigured': customizationConfigured,
  };

  MealModel copyWith({String? id, String? name, MealCategory? category, double? price,
    String? imageUrl, String? description, bool? isAvailable, String? localImagePath,
    String? localImageName, List<MealOptionGroup>? customizationGroups, bool? customizationConfigured,
    double? ratingAverage, int? ratingCount, bool clearLocalImagePath = false}) => MealModel(
      id: id ?? this.id, name: name ?? this.name, category: category ?? this.category,
      price: price ?? this.price, imageUrl: imageUrl ?? this.imageUrl,
      description: description ?? this.description, isAvailable: isAvailable ?? this.isAvailable,
      localImagePath: clearLocalImagePath ? null : localImagePath ?? this.localImagePath,
      localImageName: clearLocalImagePath ? null : localImageName ?? this.localImageName,
      customizationGroups: customizationGroups ?? this.customizationGroups,
      customizationConfigured: customizationConfigured ?? this.customizationConfigured,
      ratingAverage: ratingAverage ?? this.ratingAverage, ratingCount: ratingCount ?? this.ratingCount,
    );
}
