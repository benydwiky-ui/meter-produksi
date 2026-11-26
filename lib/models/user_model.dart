part of '../main.dart';

/// Model pengguna/petugas berdasarkan respons API Laravel.
class UserModel {
  final String? id;
  final String? name;
  final String? email;
  final String? phone;

  const UserModel({this.id, this.name, this.email, this.phone});

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
    id: (json['id'] ?? json['id_user'])?.toString(),
    name: json['name']?.toString(),
    email: json['email']?.toString(),
    phone: (json['no_hp'] ?? json['phone'])?.toString(),
  );

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    if (name != null) 'name': name,
    if (email != null) 'email': email,
    if (phone != null) 'no_hp': phone,
  };
}
