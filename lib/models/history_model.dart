part of '../main.dart';

/// Model ringkas riwayat pencatatan meter.
class HistoryModel {
  final String? id;
  final String? sourceName;
  final String? engineNumber;
  final num? m3Awal;
  final num? m3Akhir;
  final num? m3Angkat;
  final String? readingDate;

  const HistoryModel({this.id, this.sourceName, this.engineNumber, this.m3Awal,
    this.m3Akhir, this.m3Angkat, this.readingDate});

  factory HistoryModel.fromJson(Map<String, dynamic> json) => HistoryModel(
    id: json['id']?.toString(),
    sourceName: (json['nm_sumber'] ?? json['nama_sumber'])?.toString(),
    engineNumber: json['fk_n_engine']?.toString(),
    m3Awal: num.tryParse((json['m3_awal'] ?? '').toString()),
    m3Akhir: num.tryParse((json['m3_akhir'] ?? '').toString()),
    m3Angkat: num.tryParse((json['m3_angkat'] ?? json['m3_angkut'] ?? '').toString()),
    readingDate: json['tgl_baca_meter']?.toString(),
  );
}
