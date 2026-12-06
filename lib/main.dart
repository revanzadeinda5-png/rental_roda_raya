import 'package:flutter/material.dart';

import 'api.dart';
import 'home.dart';
import 'login.dart';

void main() {
  runApp(const RentalMobilApp());
}

class RentalMobilApp extends StatelessWidget {
  const RentalMobilApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rental Mobil',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
          surface: Colors.white,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  final ApiClient _api = ApiClient();
  AppUser? _user;
  bool _isLoading = true;
  String? _startupError;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final session = await _api.readSession();
      if (!mounted) return;
      setState(() {
        _user = session?.$2;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _startupError = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _signIn(String token, AppUser user) async {
    await _api.saveSession(token, user);
    if (!mounted) return;
    setState(() => _user = user);
  }

  Future<void> _signOut() async {
    await _api.clearSession();
    if (!mounted) return;
    setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_startupError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Gagal memuat sesi: $_startupError'),
          ),
        ),
      );
    }
    if (_user == null) {
      return LoginScreen(api: _api, onAuthenticated: _signIn);
    }
    return HomeScreen(api: _api, user: _user!, onLogout: _signOut);
  }
}
