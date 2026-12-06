import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  final int id;
  final String name;
  final String email;
  final String role;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: _asInt(json['id_user']),
      name: json['nama']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'pelanggan',
    );
  }

  Map<String, dynamic> toJson() => {
    'id_user': id,
    'nama': name,
    'email': email,
    'role': role,
  };
}

class Car {
  const Car({
    required this.id,
    required this.name,
    required this.brand,
    required this.plate,
    required this.year,
    required this.pricePerDay,
    required this.description,
    required this.status,
  });

  final int id;
  final String name;
  final String brand;
  final String plate;
  final int year;
  final double pricePerDay;
  final String description;
  final String status;

  factory Car.fromJson(Map<String, dynamic> json) {
    return Car(
      id: _asInt(json['id_mobil']),
      name: json['nama_mobil']?.toString() ?? 'Mobil',
      brand: json['merk']?.toString() ?? '',
      plate: json['nomor_polisi']?.toString() ?? '',
      year: _asInt(json['tahun']),
      pricePerDay: _asDouble(json['harga_per_hari']),
      description: json['deskripsi']?.toString() ?? '',
      status: json['status']?.toString() ?? 'tersedia',
    );
  }
}

class Rental {
  const Rental({
    required this.id,
    required this.carName,
    required this.brand,
    required this.startDate,
    required this.endDate,
    required this.duration,
    required this.totalPrice,
    required this.status,
    required this.paymentStatus,
    required this.paymentProof,
  });

  final int id;
  final String carName;
  final String brand;
  final String startDate;
  final String endDate;
  final int duration;
  final double totalPrice;
  final String status;
  final String paymentStatus;
  final String? paymentProof;

  factory Rental.fromJson(Map<String, dynamic> json) {
    return Rental(
      id: _asInt(json['id_penyewaan']),
      carName: json['nama_mobil']?.toString() ?? 'Mobil',
      brand: json['merk']?.toString() ?? '',
      startDate: _dateOnly(json['tanggal_sewa']),
      endDate: _dateOnly(json['tanggal_kembali']),
      duration: _asInt(json['lama_sewa']),
      totalPrice: _asDouble(json['total_harga']),
      status: json['status']?.toString() ?? 'menunggu',
      paymentStatus: json['status_pembayaran']?.toString() ?? 'belum_bayar',
      paymentProof: json['bukti_pembayaran']?.toString(),
    );
  }
}

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  static const _apiOverride = String.fromEnvironment('API_BASE_URL');

  final http.Client _client;

  String get baseUrl {
    final configured = _apiOverride.trim();
    final host = configured.isNotEmpty
        ? configured
        : defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000/api'
        : 'http://localhost:3000/api';
    final normalized = host.replaceFirst(RegExp(r'/+$'), '');
    return normalized.endsWith('/api') ? normalized : '$normalized/api';
  }

  Future<Map<String, dynamic>> login(String email, String password) {
    return _request(
      'POST',
      '/auth/login',
      body: {'email': email, 'password': password},
    );
  }

  Future<void> register(String name, String email, String password) async {
    await _request(
      'POST',
      '/auth/register',
      body: {'nama': name, 'email': email, 'password': password},
    );
  }

  Future<List<Car>> getCars() async {
    final result = await _request('GET', '/mobil');
    final data = result['data'];
    if (data is! List) {
      throw const ApiException('Format daftar mobil dari server tidak valid');
    }
    return data.whereType<Map<String, dynamic>>().map(Car.fromJson).toList();
  }

  Future<void> saveCar({
    int? carId,
    required String name,
    required String brand,
    required String plate,
    required int year,
    required num pricePerDay,
    required String description,
    required String status,
  }) async {
    final request =
        http.MultipartRequest(
            carId == null ? 'POST' : 'PUT',
            Uri.parse('$baseUrl/mobil${carId == null ? '' : '/$carId'}'),
          )
          ..headers['Accept'] = 'application/json'
          ..fields.addAll({
            'nama_mobil': name,
            'merk': brand,
            'nomor_polisi': plate,
            'tahun': year.toString(),
            'harga_per_hari': pricePerDay.toString(),
            'deskripsi': description,
            'status': status,
          });

    final token = await _getToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Sesi login berakhir. Silakan masuk kembali.');
    }
    request.headers['Authorization'] = 'Bearer $token';

    final response = await http.Response.fromStream(
      await _client.send(request),
    );
    _decodeResponse(response);
  }

  Future<void> deleteCar(int carId) async {
    await _request('DELETE', '/mobil/$carId', authenticated: true);
  }

  Future<Map<String, dynamic>> createRental({
    required int carId,
    required String startDate,
    required String endDate,
  }) {
    return _request(
      'POST',
      '/penyewaan',
      authenticated: true,
      body: {
        'id_mobil': carId,
        'tanggal_sewa': startDate,
        'tanggal_kembali': endDate,
      },
    );
  }

  Future<List<Rental>> getRentals() async {
    final result = await _request('GET', '/penyewaan', authenticated: true);
    final data = result['data'];
    if (data is! List) {
      throw const ApiException(
        'Format riwayat penyewaan dari server tidak valid',
      );
    }
    return data.whereType<Map<String, dynamic>>().map(Rental.fromJson).toList();
  }

  Future<void> updateRentalStatus(int rentalId, String status) async {
    await _request(
      'PUT',
      '/penyewaan/$rentalId/status',
      authenticated: true,
      body: {'status': status},
    );
  }

  Future<void> verifyPayment(int rentalId, String status) async {
    await _request(
      'PUT',
      '/penyewaan/$rentalId/verifikasi',
      authenticated: true,
      body: {'status': status},
    );
  }

  Future<void> saveSession(String token, AppUser user) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('auth_token', token);
    await preferences.setString('auth_user', jsonEncode(user.toJson()));
  }

  Future<(String, AppUser)?> readSession() async {
    final preferences = await SharedPreferences.getInstance();
    final token = preferences.getString('auth_token');
    final encodedUser = preferences.getString('auth_user');
    if (token == null || encodedUser == null) return null;

    try {
      final decoded = jsonDecode(encodedUser);
      if (decoded is Map<String, dynamic>) {
        return (token, AppUser.fromJson(decoded));
      }
    } on FormatException {
      await clearSession();
      return null;
    }
    await clearSession();
    return null;
  }

  Future<void> clearSession() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove('auth_token');
    await preferences.remove('auth_user');
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = false,
  }) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (authenticated) {
      final token = await _getToken();
      if (token == null || token.isEmpty) {
        throw const ApiException('Sesi login berakhir. Silakan masuk kembali.');
      }
      request.headers['Authorization'] = 'Bearer $token';
    }

    final response = await http.Response.fromStream(
      await _client.send(request),
    );
    return _decodeResponse(response);
  }

  Future<String?> _getToken() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString('auth_token');
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    dynamic decoded;
    try {
      decoded = response.bodyBytes.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException('Respons server tidak valid (${response.statusCode})');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map<String, dynamic>
          ? decoded['message']?.toString()
          : null;
      throw ApiException(
        message ?? 'Permintaan gagal (${response.statusCode})',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const ApiException('Format respons server tidak valid');
    }
    return decoded;
  }
}

int _asInt(dynamic value) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

String _dateOnly(dynamic value) {
  final text = value?.toString() ?? '';
  return text.length >= 10 ? text.substring(0, 10) : text;
}

String formatRupiah(num amount) {
  final digits = amount.toStringAsFixed(0);
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  );
  return 'Rp $grouped';
}
