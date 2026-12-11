// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'order_item_model.dart';

class OrderItemModelAdapter extends TypeAdapter<OrderItemModel> {
  @override
  final int typeId = 12;

  @override
  OrderItemModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read()};
    return OrderItemModel(
      mealId: fields[0] as String,
      mealName: fields[1] as String,
      mealImage: fields[2] as String,
      quantity: fields[3] as int,
      unitPrice: fields[4] as double,
      cartKey: fields[5] as String?,
      selectedOptions: Map<String, String>.from((fields[6] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())) ?? const {}),
      isAvailable: fields[7] as bool? ?? true,
    );
  }

  @override
  void write(BinaryWriter writer, OrderItemModel obj) {
    writer
      ..writeByte(8)
      ..writeByte(0)..write(obj.mealId)
      ..writeByte(1)..write(obj.mealName)
      ..writeByte(2)..write(obj.mealImage)
      ..writeByte(3)..write(obj.quantity)
      ..writeByte(4)..write(obj.unitPrice)
      ..writeByte(5)..write(obj.cartKey)
      ..writeByte(6)..write(obj.selectedOptions)
      ..writeByte(7)..write(obj.isAvailable);
  }

  @override
  int get hashCode => typeId.hashCode;
  @override
  bool operator ==(Object other) => identical(this, other) || other is OrderItemModelAdapter && runtimeType == other.runtimeType && typeId == other.typeId;
}
