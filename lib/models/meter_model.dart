part of '../main.dart';

/// Model data meter. Dibuat agar struktur data meter mudah dirawat.
class MeterModel {
  final String id;
  final String? engineNumber;
  final String? sourceId;
  final String? name;

  const MeterModel({required this.id, this.engineNumber, this.sourceId, this.name});

  factory MeterModel.fromJson(Map<String, dynamic> json) => MeterModel(
    id: (json['id'] ?? json['id_meter'] ?? json['id_master_meteran'] ?? '').toString(),
    engineNumber: (json['n_engine'] ?? json['nomor_engine'])?.toString(),
    sourceId: (json['fk_sumber'] ?? json['id_sumber'] ?? json['fk_master_sumber'])?.toString(),
    name: (json['nama_meter'] ?? json['nm_meter'])?.toString(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    if (engineNumber != null) 'n_engine': engineNumber,
    if (sourceId != null) 'fk_sumber': sourceId,
    if (name != null) 'nama_meter': name,
  };
}
