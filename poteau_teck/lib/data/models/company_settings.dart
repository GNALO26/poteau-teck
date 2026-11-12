import 'dart:typed_data';

import 'package:hive/hive.dart';

import '../../core/constants.dart';

part 'company_settings.g.dart';

/// Paramètres de l'entreprise : identité, logo, textes par défaut et
/// compteurs de numérotation. Une seule instance est stockée.
@HiveType(typeId: 0)
class CompanySettings {
  CompanySettings({
    this.name = AppConstants.companyName,
    this.activities = AppConstants.companyActivities,
    this.address = AppConstants.companyAddress,
    this.phone1 = AppConstants.companyPhone1,
    this.phone2 = AppConstants.companyPhone2,
    this.email = AppConstants.companyEmail,
    this.rccm = AppConstants.companyRccm,
    this.ifu = AppConstants.companyIfu,
    this.footerText = AppConstants.defaultFooter,
    this.contractText = AppConstants.defaultContractText,
    this.logoBytes,
    this.logoFileName,
    this.accentColorValue = 0xFF1F7A4D,
    this.ownerName = AppConstants.ownerNameDefault,
    this.employeeName = AppConstants.employeeNameDefault,
    this.facNext = 1,
    this.devNext = 1,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  @HiveField(0)
  String name;

  @HiveField(1)
  String activities;

  @HiveField(2)
  String address;

  @HiveField(3)
  String phone1;

  @HiveField(4)
  String phone2;

  @HiveField(5)
  String email;

  @HiveField(6)
  String rccm;

  @HiveField(7)
  String ifu;

  @HiveField(8)
  String footerText;

  @HiveField(9)
  String contractText;

  @HiveField(10)
  Uint8List? logoBytes;

  @HiveField(11)
  String? logoFileName;

  @HiveField(12)
  int accentColorValue;

  @HiveField(13)
  String ownerName;

  @HiveField(14)
  String employeeName;

  @HiveField(15)
  int facNext;

  @HiveField(16)
  int devNext;

  @HiveField(17)
  DateTime updatedAt;

  bool get hasLogo => logoBytes != null && logoBytes!.isNotEmpty;

  String get ownerDisplayName => ownerName.trim().isEmpty
      ? AppConstants.ownerNameDefault
      : ownerName.trim();

  String get employeeDisplayName => employeeName.trim().isEmpty
      ? AppConstants.employeeNameDefault
      : employeeName.trim();

  String get contactLine {
    final List<String> parts = <String>[
      if (phone1.trim().isNotEmpty) phone1.trim(),
      if (phone2.trim().isNotEmpty) phone2.trim(),
    ];
    return parts.join(' · ');
  }

  String get legalLine {
    final List<String> parts = <String>[
      if (rccm.trim().isNotEmpty) 'RCCM ${rccm.trim()}',
      if (ifu.trim().isNotEmpty) 'IFU ${ifu.trim()}',
    ];
    return parts.join(' · ');
  }

  CompanySettings copyWith({
    String? name,
    String? activities,
    String? address,
    String? phone1,
    String? phone2,
    String? email,
    String? rccm,
    String? ifu,
    String? footerText,
    String? contractText,
    Uint8List? logoBytes,
    String? logoFileName,
    bool clearLogo = false,
    int? accentColorValue,
    String? ownerName,
    String? employeeName,
    int? facNext,
    int? devNext,
    DateTime? updatedAt,
  }) {
    return CompanySettings(
      name: name ?? this.name,
      activities: activities ?? this.activities,
      address: address ?? this.address,
      phone1: phone1 ?? this.phone1,
      phone2: phone2 ?? this.phone2,
      email: email ?? this.email,
      rccm: rccm ?? this.rccm,
      ifu: ifu ?? this.ifu,
      footerText: footerText ?? this.footerText,
      contractText: contractText ?? this.contractText,
      logoBytes: clearLogo ? null : (logoBytes ?? this.logoBytes),
      logoFileName: clearLogo ? null : (logoFileName ?? this.logoFileName),
      accentColorValue: accentColorValue ?? this.accentColorValue,
      ownerName: ownerName ?? this.ownerName,
      employeeName: employeeName ?? this.employeeName,
      facNext: facNext ?? this.facNext,
      devNext: devNext ?? this.devNext,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}
