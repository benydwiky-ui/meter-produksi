import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

String baseUrl = 'http://172.17.10.86:8000/api';

Future<void> loadBaseUrl() async {
  final prefs = await SharedPreferences.getInstance();
  baseUrl = prefs.getString('api_base_url') ?? baseUrl;
}

Future<String?> readToken() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('token');
}

const Color primaryColor = Color(0xFF008F89);
const Color darkColor = Color(0xFF173F49);
const Color pageColor = Color(0xFFF3F6F7);