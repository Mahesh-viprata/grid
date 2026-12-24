import 'package:equatable/equatable.dart';

class Property extends Equatable {
  final String id;
  final String name;
  final String phone;
  final String upiId;
  final int reminderWindowDays;
  final int graceDays;
  final double dailyLateFine;
  final int noticePeriodDays;
  final int maxUnpaidDays;
  final String houseRules;
  final String address;
  final String location;
  final String city;
  final String state;
  final String pincode;
  final double? latitude;
  final double? longitude;

  const Property({
    required this.id,
    required this.name,
    this.phone = '',
    this.upiId = '',
    this.reminderWindowDays = 4,
    this.graceDays = 3,
    this.dailyLateFine = 50.0,
    this.noticePeriodDays = 15,
    this.maxUnpaidDays = 15,
    this.houseRules = 'Tenant explicitly acknowledged 13 House Rules (₹500 linen damage, ban on heaters/cooking/liquor, and vacating notice policy).',
    this.address = '',
    this.location = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.latitude,
    this.longitude,
  });

  Property copyWith({
    String? id,
    String? name,
    String? phone,
    String? upiId,
    int? reminderWindowDays,
    int? graceDays,
    double? dailyLateFine,
    int? noticePeriodDays,
    int? maxUnpaidDays,
    String? houseRules,
    String? address,
    String? location,
    String? city,
    String? state,
    String? pincode,
    double? latitude,
    double? longitude,
  }) {
    return Property(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      upiId: upiId ?? this.upiId,
      reminderWindowDays: reminderWindowDays ?? this.reminderWindowDays,
      graceDays: graceDays ?? this.graceDays,
      dailyLateFine: dailyLateFine ?? this.dailyLateFine,
      noticePeriodDays: noticePeriodDays ?? this.noticePeriodDays,
      maxUnpaidDays: maxUnpaidDays ?? this.maxUnpaidDays,
      houseRules: houseRules ?? this.houseRules,
      address: address ?? this.address,
      location: location ?? this.location,
      city: city ?? this.city,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    phone,
    upiId,
    reminderWindowDays,
    graceDays,
    dailyLateFine,
    noticePeriodDays,
    maxUnpaidDays,
    houseRules,
    address,
    location,
    city,
    state,
    pincode,
    latitude,
    longitude,
  ];
}
