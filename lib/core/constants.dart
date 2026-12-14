// ============================================================
// COLORS & CONFIGURATION
// ============================================================
import 'package:flutter/material.dart';

const Color primaryGreen = Color(0xFF176451);
const Color lightGreen = Color(0xFFE3F2E9);
const Color backgroundColor = Color(0xFFF5F5EF);
const Color inkGreen = Color(0xFF173E35);
const String stBelum = 'Belum Dibayar';
const String stProses = 'Menunggu Konfirmasi';
const String stLunas = 'Sudah Dibayar';
const String stKadaluarsa = 'Kadaluarsa';

// Demo payment settings are synthetic and are never connected to a bank or QRIS network.
String ownerPhone = const String.fromEnvironment('OWNER_PHONE');
const bool paymentSimulation = true;
String bankInfo = const String.fromEnvironment('BANK_ACCOUNT_NAME', defaultValue: 'BANK DEMO • KOSFINANCE');
String bankNumber = const String.fromEnvironment('BANK_ACCOUNT_NUMBER', defaultValue: '888012345678901');
String bankHolder = const String.fromEnvironment('BANK_ACCOUNT_HOLDER', defaultValue: 'PENGELOLA DEMO KOSFINANCE');
String qrisUrl = const String.fromEnvironment('QRIS_IMAGE_URL');

// Admin manages the actual property address and coordinates through the settings API.
String kosLocationName = 'Nama Kos Belum Diatur';
String kosAddress = '';
double? kosLatitude;
double? kosLongitude;
String get kosMapUrl {
  if (kosLatitude != null && kosLongitude != null) {
    return 'https://www.google.com/maps/search/?api=1&query=$kosLatitude,$kosLongitude';
  }
  return 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(kosAddress)}';
}

double utilityFee = 150000;

const List<String> incomeCategories = ['Iuran', 'Ganti Rugi Kerusakan', 'Lainnya'];
const List<String> expenseCategories = [
  'Listrik', 'Air', 'WiFi / Internet', 'Gaji Penjaga',
  'Lampu & Penerangan', 'Perbaikan Fasilitas', 'security_deposit_refund', 'Lainnya',
];
const List<String> routineExpenseCategories = ['Listrik', 'Air', 'WiFi / Internet', 'Gaji Penjaga'];
const List<String> complaintCategories = ['Air', 'Listrik', 'AC', 'Lampu', 'Lainnya'];
