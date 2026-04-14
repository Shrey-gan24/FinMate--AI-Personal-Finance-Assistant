import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AppState extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isOnboarded = false;
  int _bottomNavIndex = 0;

  AppState() {
    _auth.authStateChanges().listen((user) {
      notifyListeners();
    });
  }

  bool get isOnboarded => _isOnboarded;
  bool get isLoggedIn => _auth.currentUser != null;
  int get bottomNavIndex => _bottomNavIndex;

  User? get currentUser => _auth.currentUser;

  void setOnboarded(bool value) {
    _isOnboarded = value;
    notifyListeners();
  }

  void setBottomNavIndex(int index) {
    _bottomNavIndex = index;
    notifyListeners();
  }

  Future<void> logout() async {
    await _auth.signOut();
    notifyListeners();
  }

  static List<ChangeNotifierProvider> get providers => [
        ChangeNotifierProvider(create: (_) => AppState()),
      ];
}