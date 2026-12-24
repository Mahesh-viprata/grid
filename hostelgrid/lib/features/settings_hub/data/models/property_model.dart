import '../../domain/entities/property.dart';

class PropertyModel extends Property {
  const PropertyModel({
    required super.id,
    required super.name,
    super.phone = '',
    super.upiId = '',
    super.reminderWindowDays = 4,
    super.graceDays = 3,
    super.dailyLateFine = 50.0,
    super.noticePeriodDays = 15,
    super.maxUnpaidDays = 15,
    super.houseRules = 'Tenant explicitly acknowledged 13 House Rules (₹500 linen damage, ban on heaters/cooking/liquor, and vacating notice policy).',
    super.address = '',
    super.location = '',
    super.city = '',
    super.state = '',
    super.pincode = '',
    super.latitude,
    super.longitude,
  });

  factory PropertyModel.fromMap(Map<String, dynamic> map) {
    return PropertyModel(
      id: map['id'] as String,
      name: map['name'] as String,
      phone: (map['phone'] as String?) ?? '',
      upiId: (map['upi_id'] as String?) ?? '',
      reminderWindowDays: (map['reminder_window_days'] as num?)?.toInt() ?? 4,
      graceDays: (map['grace_days'] as num?)?.toInt() ?? 3,
      dailyLateFine: (map['daily_late_fine'] as num?)?.toDouble() ?? 50.0,
      noticePeriodDays: (map['notice_period_days'] as num?)?.toInt() ?? 15,
      maxUnpaidDays: (map['max_unpaid_days'] as num?)?.toInt() ?? 15,
      houseRules: (map['house_rules'] as String?) ??
          'Tenant explicitly acknowledged 13 House Rules (₹500 linen damage, ban on heaters/cooking/liquor, and vacating notice policy).',
      address: (map['address'] as String?) ?? '',
      location: (map['location'] as String?) ?? '',
      city: (map['city'] as String?) ?? '',
      state: (map['state'] as String?) ?? '',
      pincode: (map['pincode'] as String?) ?? '',
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'upi_id': upiId,
      'reminder_window_days': reminderWindowDays,
      'grace_days': graceDays,
      'daily_late_fine': dailyLateFine,
      'notice_period_days': noticePeriodDays,
      'max_unpaid_days': maxUnpaidDays,
      'house_rules': houseRules,
      'address': address,
      'location': location,
      'city': city,
      'state': state,
      'pincode': pincode,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  factory PropertyModel.fromEntity(Property entity) {
    return PropertyModel(
      id: entity.id,
      name: entity.name,
      phone: entity.phone,
      upiId: entity.upiId,
      reminderWindowDays: entity.reminderWindowDays,
      graceDays: entity.graceDays,
      dailyLateFine: entity.dailyLateFine,
      noticePeriodDays: entity.noticePeriodDays,
      maxUnpaidDays: entity.maxUnpaidDays,
      houseRules: entity.houseRules,
      address: entity.address,
      location: entity.location,
      city: entity.city,
      state: entity.state,
      pincode: entity.pincode,
      latitude: entity.latitude,
      longitude: entity.longitude,
    );
  }
}
