import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user.dart';
import 'article_service.dart';
import 'cart_service.dart';
import 'consultation_service.dart';
import 'interaction_service.dart';
import 'medicine_service.dart';
import 'notification_service.dart';
import 'order_service.dart';
import 'reminder_service.dart';

/// Hasil operasi autentikasi
class AuthResult {
  final bool success;
  final String? message;
  final User? user;

  const AuthResult({required this.success, this.message, this.user});
}

/// Service autentikasi & manajemen pengguna multi-role (Pengguna, Apoteker, Pegawai, Admin):
/// - Firebase Auth (Email/Password, Google Sign-In, Phone Auth OTP)
/// - Cloud Firestore ('users') untuk menyimpan profil & role setiap akun
/// - Akun bawaan untuk semua 4 role agar siap diuji kapan saja.
class AuthService extends ChangeNotifier {
  // ─── Singleton ─────────────────────────────────────────────────────────────
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;

  AuthService._internal() {
    syncUsersFromFirestore();
  }

  /// Sinkronkan state layanan dependen (Keranjang, Pesanan & Konsultasi) sesuai sesi user aktif
  void _syncSessionServices(User? user) {
    if (user == null) {
      CartService().setUserAndSync(null);
      OrderService().setUserSession(userId: null);
      ConsultationService().setUserSession(userId: null);
      NotificationService().setUserSession(null);
      ReminderService().setUserSession(null);
      return;
    }
    _isGuestMode = false;
    CartService().setUserAndSync(user.id);
    OrderService().setUserSession(
      userId: user.id,
      isStaff: user.role != UserRole.user,
    );
    ConsultationService().setUserSession(
      userId: user.id,
      isApotekerOrAdmin:
          user.role == UserRole.apoteker || user.role == UserRole.admin,
    );
    NotificationService().setUserSession(user.id);
    ReminderService().setUserSession(user.id);
    unawaited(_syncStaffRecipientDoc(user.id, user.role));

    if (user.role == UserRole.admin) {
      unawaited(MedicineService().seedIfEmpty());
      unawaited(ArticleService().seedIfEmpty());
      unawaited(InteractionService().seedIfEmpty());
    }
  }

  /// Menjaga direktori UID non-PII `staff_recipients` agar user biasa yang checkout
  /// dapat mengirim notifikasi stok menipis ke Admin/Pegawai tanpa membaca koleksi `users`.
  Future<void> _syncStaffRecipientDoc(String userId, UserRole role) async {
    if (!_isFirebaseReady || userId.isEmpty) return;
    try {
      final docRef = FirebaseFirestore.instance
          .collection('staff_recipients')
          .doc(userId);
      if (role == UserRole.admin || role == UserRole.pegawai) {
        await docRef.set({
          'uid': userId,
          'role': role.name,
        }, SetOptions(merge: true));
      } else {
        await docRef.delete();
      }
    } catch (e) {
      debugPrint('staff_recipients sync notice: $e');
    }
  }

  // ─── State ─────────────────────────────────────────────────────────────────
  User? _currentUser;
  User? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool _isGuestMode = false;
  bool get isGuestMode => _isGuestMode && _currentUser == null;
  bool _hasCompletedIntro = false;
  bool get hasCompletedIntro => _hasCompletedIntro;
  bool _isLoggingOut = false;
  bool get isLoggingOut => _isLoggingOut;
  bool _isRegistering = false;
  bool get isRegistering => _isRegistering;

  void completeIntro() {
    if (_hasCompletedIntro) return;
    _hasCompletedIntro = true;
    notifyListeners();
  }

  void reopenIntro() {
    if (!_hasCompletedIntro) return;
    _hasCompletedIntro = false;
    notifyListeners();
  }

  void enterGuestMode() {
    _hasCompletedIntro = true;
    _isGuestMode = true;
    notifyListeners();
  }

  void exitGuestMode() {
    _isGuestMode = false;
    notifyListeners();
  }

  /// Web Client ID dari file google-services.json (client -> oauth_client dengan client_type: 3)
  static const String serverClientId =
      '419520945853-7h181sj6m6mk9j8a5om939umoleh0843.apps.googleusercontent.com';

  bool _isGoogleSignInInitialized = false;

  Future<void> _ensureGoogleSignInInitialized() async {
    if (!_isGoogleSignInInitialized) {
      try {
        await GoogleSignIn.instance.initialize(serverClientId: serverClientId);
        _isGoogleSignInInitialized = true;
      } catch (e) {
        debugPrint('GoogleSignIn.initialize notice: $e');
      }
    }
  }

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  fb_auth.FirebaseAuth? get _firebaseAuth {
    if (_isFirebaseReady) {
      try {
        return fb_auth.FirebaseAuth.instance;
      } catch (e) {
        debugPrint('FirebaseAuth instance error: $e');
      }
    }
    return null;
  }

  CollectionReference<Map<String, dynamic>>? get _usersRef {
    if (_isFirebaseReady) {
      try {
        return FirebaseFirestore.instance.collection('users');
      } catch (_) {}
    }
    return null;
  }

  // ─── Daftar Akun Bawaan 4 Role & Pengguna Terkelola ────────────────────────
  final List<Map<String, dynamic>> _users = [
    {
      'id': 'dev-001',
      'name': 'User ApoteKita',
      'email': 'user@apotekkita.com',
      'phone': '081234567890',
      'password': '123456',
      'role': 'user',
      'allergies': <String>['Penisilin'],
    },
    {
      'id': 'staff-apoteker-01',
      'name': 'apt. Siti Rahma, S.Farm.',
      'email': 'apoteker@apotekkita.com',
      'phone': '081298760001',
      'password': '123456',
      'role': 'apoteker',
      'allergies': <String>[],
    },
    {
      'id': 'staff-pegawai-01',
      'name': 'Budi Santoso',
      'email': 'pegawai@apotekkita.com',
      'phone': '081298760002',
      'password': '123456',
      'role': 'pegawai',
      'allergies': <String>[],
    },
    {
      'id': 'staff-admin-01',
      'name': 'Admin ApoteKita',
      'email': 'admin@apotekkita.com',
      'phone': '081298760003',
      'password': '123456',
      'role': 'admin',
      'allergies': <String>[],
    },
  ];

  /// Daftar seluruh pengguna untuk ditampilkan & dikelola Admin
  List<User> get allUsers =>
      _users.map((u) => User.fromMap(u)).toList(growable: false);

  /// Sinkronkan daftar pengguna & role dari Firestore koleksi 'users'
  Future<void> syncUsersFromFirestore() async {
    final ref = _usersRef;
    if (ref == null) return;
    try {
      final snap = await ref.get();
      final existingIds = snap.docs.map((d) => d.id).toSet();

      // Pastikan akun bawaan 4 role selalu ada di Firestore agar Admin bisa melihat & mengelola semuanya
      for (final u in _users) {
        final uid = u['id'].toString();
        final isBuiltIn = uid == 'dev-001' || uid.startsWith('staff-');
        if (isBuiltIn && !existingIds.contains(uid)) {
          final safeMap = Map<String, dynamic>.from(u)..remove('password');
          await ref.doc(uid).set(safeMap, SetOptions(merge: true));
        }
      }

      if (snap.docs.isEmpty) {
        return;
      }

      for (final doc in snap.docs) {
        final data = doc.data();
        data.remove('password');
        data['id'] = doc.id;
        final email = (data['email'] ?? '').toString().toLowerCase();
        final idx = _users.indexWhere(
          (u) =>
              u['id'] == data['id'] ||
              (email.isNotEmpty &&
                  u['email'].toString().toLowerCase() == email),
        );
        if (idx != -1) {
          final existingPwd = _users[idx]['password'];
          _users[idx] = {
            ..._users[idx],
            ...data,
            if (existingPwd != null && data['password'] == null)
              'password': existingPwd,
          };
        } else {
          _users.add(data);
        }
      }

      // Perbarui currentUser jika rolenya berubah
      if (_currentUser != null) {
        final updated = _findLocalUserMapByIdOrEmail(
          id: _currentUser!.id,
          email: _currentUser!.email,
        );
        if (updated != null) {
          final nextUser = User.fromMap(updated);
          final roleChanged = nextUser.role != _currentUser!.role;
          _currentUser = nextUser;
          if (roleChanged) {
            _syncSessionServices(_currentUser);
          }
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('syncUsersFromFirestore notice: $e');
    }
  }

  Map<String, dynamic>? _findLocalUserMapByIdOrEmail({
    String? id,
    String? email,
  }) {
    final cleanEmail = email?.trim().toLowerCase() ?? '';
    for (final u in _users) {
      if (id != null && id.isNotEmpty && u['id'] == id) return u;
      if (cleanEmail.isNotEmpty &&
          u['email'].toString().toLowerCase() == cleanEmail) {
        return u;
      }
    }
    return null;
  }

  Future<User> _resolveAndPersistFirebaseUser({
    required String uid,
    required String name,
    required String email,
    required String phone,
    String? photoUrl,
  }) async {
    UserRole resolvedRole = UserRole.user;
    List<String> resolvedAllergies = const [];
    String resolvedAddress = '';
    bool resolvedIsActive = true;
    String resolvedName = name;
    String resolvedPhone = phone;

    final localMatch = _findLocalUserMapByIdOrEmail(id: uid, email: email);
    if (localMatch != null) {
      resolvedRole = UserRoleExtension.fromString(
        localMatch['role']?.toString(),
      );
      if (localMatch['allergies'] is List) {
        resolvedAllergies = List<String>.from(localMatch['allergies']);
      }
      if (localMatch['address'] != null) {
        resolvedAddress = localMatch['address'].toString();
      }
      if (localMatch['isActive'] == false) {
        resolvedIsActive = false;
      }
      if (localMatch['name'] != null &&
          localMatch['name'].toString().trim().isNotEmpty) {
        resolvedName = localMatch['name'].toString();
      }
      if (localMatch['phone'] != null &&
          localMatch['phone'].toString().trim().isNotEmpty) {
        resolvedPhone = localMatch['phone'].toString();
      }
    }

    final ref = _usersRef;
    if (ref != null) {
      try {
        final doc = await ref.doc(uid).get();
        Map<String, dynamic>? d;
        if (doc.exists && doc.data() != null) {
          d = doc.data()!;
        } else if (email.isNotEmpty) {
          final byEmail = await ref
              .where('email', isEqualTo: email.trim().toLowerCase())
              .limit(1)
              .get();
          if (byEmail.docs.isNotEmpty) {
            d = byEmail.docs.first.data();
          }
        }

        if (d != null) {
          resolvedRole = UserRoleExtension.fromString(d['role']?.toString());
          if (d['allergies'] is List) {
            resolvedAllergies = List<String>.from(d['allergies']);
          }
          if (d['address'] != null) {
            resolvedAddress = d['address'].toString();
          }
          resolvedIsActive = d['isActive'] != false;
          if (d['name'] != null && d['name'].toString().trim().isNotEmpty) {
            resolvedName = d['name'].toString();
          }
          if (d['phone'] != null && d['phone'].toString().trim().isNotEmpty) {
            resolvedPhone = d['phone'].toString();
          }
        }
      } catch (e) {
        debugPrint('Firestore role lookup notice: $e');
      }
    }

    final user = User(
      id: uid,
      name: resolvedName,
      email: email,
      phone: resolvedPhone,
      address: resolvedAddress,
      photoUrl: photoUrl,
      role: resolvedRole,
      allergies: resolvedAllergies,
      isActive: resolvedIsActive,
    );

    // Jangan tulis ulang ke Firestore jika akun dinonaktifkan oleh Admin
    if (resolvedIsActive) {
      await _upsertLocalAndFirestoreUser(user);
    }
    return user;
  }

  Future<void> _signOutExternalProvidersQuietly() async {
    if (_isGoogleSignInInitialized) {
      try {
        await GoogleSignIn.instance.signOut().timeout(
          const Duration(seconds: 3),
        );
      } catch (_) {}
    }
    try {
      await _firebaseAuth?.signOut().timeout(const Duration(seconds: 3));
    } catch (_) {}
  }

  Future<AuthResult> _completeExternalSignIn(
    User user, {
    String successMessage = 'Login berhasil.',
  }) async {
    if (!user.isActive) {
      await _signOutExternalProvidersQuietly();
      _currentUser = null;
      _syncSessionServices(null);
      notifyListeners();
      return const AuthResult(
        success: false,
        message: 'Akun ini telah dinonaktifkan oleh Admin.',
      );
    }

    _currentUser = user;
    _syncSessionServices(_currentUser);
    notifyListeners();
    return AuthResult(
      success: true,
      message: successMessage,
      user: _currentUser,
    );
  }

  Future<void> _upsertLocalAndFirestoreUser(
    User user, {
    String? password,
  }) async {
    final idx = _users.indexWhere(
      (u) =>
          u['id'] == user.id ||
          (user.email.isNotEmpty &&
              u['email'].toString().toLowerCase() == user.email.toLowerCase()),
    );

    final map = <String, dynamic>{
      if (idx != -1) ..._users[idx],
      ...user.toMap(),
      'password': ?password,
    };

    if (idx != -1) {
      _users[idx] = map;
    } else {
      _users.add(map);
    }
    notifyListeners();

    final ref = _usersRef;
    if (ref != null) {
      try {
        await ref.doc(user.id).set(user.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('Firestore upsert user notice: $e');
      }
    }
  }

  // ─── Manajemen Pengguna oleh Admin ─────────────────────────────────────────
  Future<void> updateUserRole(String userId, UserRole newRole) async {
    final idx = _users.indexWhere((u) => u['id'] == userId);
    if (idx == -1) return;

    _users[idx]['role'] = newRole.name;
    if (_currentUser?.id == userId) {
      _currentUser = _currentUser!.copyWith(role: newRole);
      _syncSessionServices(_currentUser);
    }
    notifyListeners();

    final ref = _usersRef;
    if (ref != null) {
      try {
        await ref.doc(userId).set({
          'role': newRole.name,
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Failed to update user role in Firestore: $e');
      }
    }
    unawaited(_syncStaffRecipientDoc(userId, newRole));
  }

  Future<AuthResult> addManagedUser({
    required String name,
    required String email,
    required String phone,
    required String password,
    required UserRole role,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final exists = _users.any(
      (u) => u['email'].toString().toLowerCase() == cleanEmail,
    );
    if (exists) {
      return const AuthResult(
        success: false,
        message: 'Email sudah digunakan oleh akun lain.',
      );
    }

    final id = 'usr-${DateTime.now().millisecondsSinceEpoch}';
    final user = User(
      id: id,
      name: name.trim(),
      email: cleanEmail,
      phone: phone.trim(),
      role: role,
    );

    await _upsertLocalAndFirestoreUser(user, password: password);
    unawaited(_syncStaffRecipientDoc(id, role));

    return AuthResult(
      success: true,
      message: 'Akun ${role.label} berhasil ditambahkan.',
      user: user,
    );
  }

  Future<bool> deleteManagedUser(String userId) async {
    if (_currentUser?.id == userId) return false;
    final before = _users.length;
    _users.removeWhere((u) => u['id'] == userId);
    if (_users.length == before) return false;
    notifyListeners();

    final ref = _usersRef;
    if (ref != null) {
      try {
        await ref.doc(userId).delete();
      } catch (e) {
        debugPrint('Failed to delete user from Firestore: $e');
      }
    }
    unawaited(_syncStaffRecipientDoc(userId, UserRole.user));
    return true;
  }

  Future<void> updateCurrentUserAllergies(List<String> allergies) async {
    if (_currentUser == null) return;
    _currentUser = _currentUser!.copyWith(allergies: allergies);
    await _upsertLocalAndFirestoreUser(_currentUser!);
  }

  /// Perbarui profil pengguna/apoteker yang sedang login (nama, telepon, alamat, foto)
  Future<void> updateCurrentUserProfile({
    required String name,
    required String phone,
    String? address,
    String? photoUrl,
  }) async {
    if (_currentUser == null) return;
    _currentUser = _currentUser!.copyWith(
      name: name.trim(),
      phone: phone.trim(),
      address: address?.trim() ?? _currentUser!.address,
      photoUrl: photoUrl ?? _currentUser!.photoUrl,
    );
    await _upsertLocalAndFirestoreUser(_currentUser!);
  }

  /// Admin: edit data lengkap pengguna & status aktif
  Future<bool> updateManagedUser({
    required String userId,
    required String name,
    required String email,
    required String phone,
    required UserRole role,
    required bool isActive,
  }) async {
    final idx = _users.indexWhere((u) => u['id'] == userId);
    if (idx == -1) return false;

    _users[idx]['name'] = name.trim();
    _users[idx]['email'] = email.trim().toLowerCase();
    _users[idx]['phone'] = phone.trim();
    _users[idx]['role'] = role.name;
    _users[idx]['isActive'] = isActive;

    if (_currentUser?.id == userId) {
      _currentUser = User.fromMap(_users[idx]);
      _syncSessionServices(_currentUser);
    }
    notifyListeners();

    final ref = _usersRef;
    if (ref != null) {
      try {
        await ref.doc(userId).set({
          'name': name.trim(),
          'email': email.trim().toLowerCase(),
          'phone': phone.trim(),
          'role': role.name,
          'isActive': isActive,
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Failed to update managed user in Firestore: $e');
      }
    }
    unawaited(_syncStaffRecipientDoc(userId, role));
    return true;
  }

  /// Admin: aktifkan / nonaktifkan akun pengguna
  Future<bool> toggleUserActive(String userId, bool isActive) async {
    if (_currentUser?.id == userId) return false;
    final idx = _users.indexWhere((u) => u['id'] == userId);
    if (idx == -1) return false;

    _users[idx]['isActive'] = isActive;
    notifyListeners();

    final ref = _usersRef;
    if (ref != null) {
      try {
        await ref.doc(userId).set({
          'isActive': isActive,
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Failed to toggle user active in Firestore: $e');
      }
    }
    return true;
  }

  /// Ambil profil pengguna berdasarkan userId (untuk Apoteker saat konsultasi)
  User? getUserByIdSync(String userId) {
    final map = _findLocalUserMapByIdOrEmail(id: userId);
    return map != null ? User.fromMap(map) : null;
  }

  Future<User?> fetchUserProfile(String userId) async {
    final local = getUserByIdSync(userId);
    final ref = _usersRef;
    if (ref != null && userId.isNotEmpty) {
      try {
        final doc = await ref.doc(userId).get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          data['id'] = doc.id;
          return User.fromMap(data);
        }
      } catch (e) {
        debugPrint('fetchUserProfile notice: $e');
      }
    }
    return local;
  }

  // ─── Login Email & Password ───────────────────────────────────────────────
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    // Sinkronkan perubahan akun/role terbaru dari Firestore terlebih dahulu
    await syncUsersFromFirestore();

    // 1. Prioritaskan Firebase Authentication jika tersedia agar sesi memiliki
    //    UID Firebase asli & lolos Firestore Security Rules (termasuk akun staf).
    final auth = _firebaseAuth;
    fb_auth.FirebaseAuthException? firebaseAuthError;
    if (auth != null) {
      try {
        final credential = await auth.signInWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        final fbUser = credential.user;
        if (fbUser != null) {
          final resolved = await _resolveAndPersistFirebaseUser(
            uid: fbUser.uid,
            name: fbUser.displayName ??
                fbUser.email?.split('@').first ??
                'Pengguna',
            email: fbUser.email ?? cleanEmail,
            phone: fbUser.phoneNumber ?? '',
            photoUrl: fbUser.photoURL,
          );
          return _completeExternalSignIn(resolved);
        }
      } on fb_auth.FirebaseAuthException catch (e) {
        firebaseAuthError = e;
      } catch (e) {
        debugPrint('Firebase login exception: $e');
      }
    }

    // 2. Fallback akun bawaan 4 role / akun terkelola lokal (jika belum ada di Firebase Auth)
    final localMap = _users.firstWhere(
      (u) =>
          u['email'].toString().toLowerCase() == cleanEmail &&
          u['password'] != null &&
          u['password'] == password,
      orElse: () => {},
    );

    if (localMap.isNotEmpty &&
        (firebaseAuthError == null ||
            firebaseAuthError.code == 'user-not-found' ||
            firebaseAuthError.code == 'invalid-credential' ||
            firebaseAuthError.code == 'operation-not-allowed')) {
      if (localMap['isActive'] == false) {
        return const AuthResult(
          success: false,
          message: 'Akun ini telah dinonaktifkan oleh Admin.',
        );
      }
      // Pastikan sesi Firebase lama (misal Google) di-signOut bila berbeda akun
      try {
        final fbCurrent = _firebaseAuth?.currentUser;
        if (fbCurrent != null && fbCurrent.email?.toLowerCase() != cleanEmail) {
          await _firebaseAuth?.signOut();
        }
      } catch (_) {}

      _currentUser = User.fromMap(localMap);
      _syncSessionServices(_currentUser);
      notifyListeners();
      return AuthResult(
        success: true,
        message: 'Login berhasil sebagai ${_currentUser!.role.label}.',
        user: _currentUser,
      );
    }

    if (firebaseAuthError != null) {
      return AuthResult(
        success: false,
        message: _mapFirebaseAuthError(
          firebaseAuthError.code,
          firebaseAuthError.message,
          provider: _AuthProviderType.emailPassword,
        ),
      );
    }

    return const AuthResult(
      success: false,
      message: 'Email atau password salah. Silakan coba lagi.',
    );
  }

  // ─── Register Akun Baru ────────────────────────────────────────────────────
  Future<AuthResult> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    bool autoLogin = false,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final auth = _firebaseAuth;
    if (auth != null) {
      if (!autoLogin) {
        _isRegistering = true;
      }
      try {
        final credential = await auth.createUserWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        final fbUser = credential.user;
        if (fbUser != null) {
          await fbUser.updateDisplayName(name.trim());
          final created = User(
            id: fbUser.uid,
            name: name.trim(),
            email: fbUser.email ?? cleanEmail,
            phone: phone.trim(),
            role: UserRole.user,
          );
          await _upsertLocalAndFirestoreUser(created);
          if (autoLogin) {
            _currentUser = created;
            _syncSessionServices(created);
          } else {
            await auth.signOut();
            _currentUser = null;
            _hasCompletedIntro = true;
          }
          notifyListeners();
          return AuthResult(
            success: true,
            message: autoLogin
                ? 'Akun berhasil dibuat. Selamat datang di ApoteKita!'
                : 'Akun berhasil dibuat. Silakan masuk dengan email dan password Anda.',
            user: created,
          );
        }
      } on fb_auth.FirebaseAuthException catch (e) {
        return AuthResult(
          success: false,
          message: _mapFirebaseAuthError(
            e.code,
            e.message,
            provider: _AuthProviderType.emailPassword,
          ),
        );
      } catch (e) {
        debugPrint('Firebase register exception: $e');
      } finally {
        _isRegistering = false;
      }
    }

    // Fallback: Local database register
    await Future.delayed(const Duration(milliseconds: 600));
    final exists = _users.any(
      (u) => u['email'].toString().toLowerCase() == cleanEmail,
    );

    if (exists) {
      return const AuthResult(
        success: false,
        message: 'Email sudah terdaftar. Gunakan email lain.',
      );
    }

    final newUser = User(
      id: 'usr-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      email: cleanEmail,
      phone: phone.trim(),
      role: UserRole.user,
    );
    await _upsertLocalAndFirestoreUser(newUser, password: password);
    if (autoLogin) {
      _currentUser = newUser;
      _syncSessionServices(newUser);
    } else {
      _currentUser = null;
      _hasCompletedIntro = true;
    }
    notifyListeners();

    return AuthResult(
      success: true,
      message: 'Akun berhasil dibuat. Silakan masuk.',
      user: newUser,
    );
  }

  // ─── Masuk dengan Google (Web Popup & Mobile Account Picker) ──────────────
  Future<AuthResult> signInWithGoogle() async {
    try {
      final auth = _firebaseAuth;

      // 1. Platform Web (Chrome/Edge di laptop mana pun):
      // Gunakan Firebase Auth signInWithPopup + prompt: 'select_account'
      // agar selalu menampilkan daftar email Google yang ada di browser laptop tersebut.
      if (kIsWeb) {
        if (auth == null) {
          return const AuthResult(
            success: false,
            message: 'Firebase belum siap. Pastikan koneksi internet aktif.',
          );
        }

        final googleProvider = fb_auth.GoogleAuthProvider()
          ..addScope('email')
          ..addScope('profile')
          ..setCustomParameters({'prompt': 'select_account'});

        final userCredential = await auth.signInWithPopup(googleProvider);
        final fbUser = userCredential.user;
        if (fbUser != null) {
          final resolved = await _resolveAndPersistFirebaseUser(
            uid: fbUser.uid,
            name:
                fbUser.displayName ??
                fbUser.email?.split('@').first ??
                'Pengguna Google',
            email: fbUser.email ?? '',
            phone: fbUser.phoneNumber ?? '',
            photoUrl: fbUser.photoURL,
          );
          return _completeExternalSignIn(
            resolved,
            successMessage: 'Berhasil masuk dengan akun Google.',
          );
        }

        return const AuthResult(
          success: false,
          message: 'Masuk dengan Google dibatalkan.',
        );
      }

      // 2. Platform Mobile (Android / iOS):
      if (serverClientId.isEmpty && !_isFirebaseReady) {
        await Future.delayed(const Duration(milliseconds: 700));
        _currentUser = const User(
          id: 'google-demo-user',
          name: 'Pengguna Google Demo',
          email: 'google.demo@apotekkita.com',
          phone: '08123456789',
        );
        _syncSessionServices(_currentUser);
        notifyListeners();
        return AuthResult(
          success: true,
          message: 'Berhasil masuk dengan Google (Mode Demo).',
          user: _currentUser,
        );
      }

      await _ensureGoogleSignInInitialized();

      // Hapus sesi cache GoogleSignIn agar dialog "Pilih akun" selalu muncul
      // dengan daftar semua akun Google yang terpasang di perangkat.
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}

      final GoogleSignInAccount googleUser = await GoogleSignIn.instance
          .authenticate();

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      if (auth != null && googleAuth.idToken != null) {
        final fb_auth.AuthCredential credential =
            fb_auth.GoogleAuthProvider.credential(idToken: googleAuth.idToken);

        final userCredential = await auth.signInWithCredential(credential);
        final fbUser = userCredential.user;

        if (fbUser != null) {
          final resolved = await _resolveAndPersistFirebaseUser(
            uid: fbUser.uid,
            name:
                fbUser.displayName ??
                googleUser.displayName ??
                'Pengguna Google',
            email: fbUser.email ?? googleUser.email,
            phone: fbUser.phoneNumber ?? '',
            photoUrl: fbUser.photoURL ?? googleUser.photoUrl,
          );
          return _completeExternalSignIn(
            resolved,
            successMessage: 'Berhasil masuk dengan akun Google.',
          );
        }
      }

      final resolved = await _resolveAndPersistFirebaseUser(
        uid: googleUser.id,
        name: googleUser.displayName ?? 'Pengguna Google',
        email: googleUser.email,
        phone: '',
        photoUrl: googleUser.photoUrl,
      );
      return _completeExternalSignIn(
        resolved,
        successMessage: 'Berhasil masuk dengan akun Google.',
      );
    } on GoogleSignInException catch (e) {
      debugPrint(
        'GoogleSignInException: code=${e.code}, description=${e.description}',
      );
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return const AuthResult(
          success: false,
          message: 'Masuk dengan Google dibatalkan.',
        );
      }
      if (e.description?.contains('serverClientId') == true) {
        await Future.delayed(const Duration(milliseconds: 600));
        _currentUser = const User(
          id: 'google-demo-user',
          name: 'Pengguna Google Demo',
          email: 'google.demo@apotekkita.com',
          phone: '08123456789',
        );
        notifyListeners();
        return AuthResult(
          success: true,
          message:
              'Berhasil masuk (Mode Demo - isi serverClientId untuk akun Google asli).',
          user: _currentUser,
        );
      }
      return AuthResult(
        success: false,
        message: 'Google Sign-In gagal: ${e.description ?? e.code.name}',
      );
    } on fb_auth.FirebaseAuthException catch (e) {
      debugPrint(
        'FirebaseAuthException (Google): code=${e.code}, message=${e.message}',
      );
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        return const AuthResult(
          success: false,
          message: 'Masuk dengan Google dibatalkan.',
        );
      }
      return AuthResult(
        success: false,
        message: _mapFirebaseAuthError(
          e.code,
          e.message,
          provider: _AuthProviderType.google,
        ),
      );
    } catch (e) {
      debugPrint('Google Sign-In Error: $e');
      // Fallback demo hanya untuk desktop/simulator yang belum mendukung native Google SDK
      if (kDebugMode &&
          !kIsWeb &&
          (e.toString().contains('PlatformException') ||
              e.toString().contains('UnsupportedError') ||
              e.toString().contains('UnimplementedError'))) {
        await Future.delayed(const Duration(milliseconds: 600));
        _currentUser = const User(
          id: 'google-demo-user',
          name: 'Pengguna Google Demo',
          email: 'google.user@example.com',
          phone: '081298765432',
        );
        await _upsertLocalAndFirestoreUser(_currentUser!);
        _syncSessionServices(_currentUser);
        notifyListeners();
        return AuthResult(
          success: true,
          message: 'Berhasil masuk dengan akun Google (Demo Mode).',
          user: _currentUser,
        );
      }
      return AuthResult(
        success: false,
        message: 'Gagal terhubung dengan akun Google: ${e.toString()}',
      );
    }
  }

  // ─── Phone Auth via Firebase (Kirim OTP) ──────────────────────────────────
  Future<void> sendPhoneOtp({
    required String phoneNumber,
    required Function(String verificationId) onCodeSent,
    required Function(String errorMessage) onError,
    required Function(User user) onAutoVerified,
  }) async {
    final auth = _firebaseAuth;
    if (auth != null) {
      try {
        await auth.verifyPhoneNumber(
          phoneNumber: phoneNumber,
          timeout: const Duration(seconds: 60),
          verificationCompleted:
              (fb_auth.PhoneAuthCredential credential) async {
                try {
                  final userCredential = await auth.signInWithCredential(
                    credential,
                  );
                  final fbUser = userCredential.user;
                  if (fbUser != null) {
                    final user = await _resolveAndPersistFirebaseUser(
                      uid: fbUser.uid,
                      name: fbUser.displayName ?? 'Pengguna Telepon',
                      email: fbUser.email ?? '',
                      phone: fbUser.phoneNumber ?? phoneNumber,
                    );
                    _currentUser = user;
                    _syncSessionServices(user);
                    notifyListeners();
                    onAutoVerified(user);
                  }
                } catch (e) {
                  onError('Gagal verifikasi otomatis: $e');
                }
              },
          verificationFailed: (fb_auth.FirebaseAuthException e) {
            onError(
              _mapFirebaseAuthError(
                e.code,
                e.message,
                provider: _AuthProviderType.phone,
              ),
            );
          },
          codeSent: (String verificationId, int? resendToken) {
            onCodeSent(verificationId);
          },
          codeAutoRetrievalTimeout: (String verificationId) {},
        );
        return;
      } catch (e) {
        debugPrint('Phone verify error: $e');
      }
    }

    await Future.delayed(const Duration(milliseconds: 800));
    const simulatedVerificationId = 'demo-verification-id-apotekita';
    onCodeSent(simulatedVerificationId);
  }

  // ─── Verifikasi Kode OTP ──────────────────────────────────────────────────
  Future<AuthResult> verifyOtp({
    required String verificationId,
    required String smsCode,
    String? phoneNumber,
  }) async {
    final auth = _firebaseAuth;
    if (auth != null && verificationId != 'demo-verification-id-apotekita') {
      try {
        final credential = fb_auth.PhoneAuthProvider.credential(
          verificationId: verificationId,
          smsCode: smsCode,
        );
        final userCredential = await auth.signInWithCredential(credential);
        final fbUser = userCredential.user;
        if (fbUser != null) {
          _currentUser = await _resolveAndPersistFirebaseUser(
            uid: fbUser.uid,
            name: fbUser.displayName ?? 'Pengguna Telepon',
            email: fbUser.email ?? '',
            phone: fbUser.phoneNumber ?? phoneNumber ?? '',
          );
          _syncSessionServices(_currentUser);
          notifyListeners();
          return AuthResult(
            success: true,
            message: 'Verifikasi nomor HP berhasil.',
            user: _currentUser,
          );
        }
      } on fb_auth.FirebaseAuthException catch (e) {
        return AuthResult(
          success: false,
          message: _mapFirebaseAuthError(
            e.code,
            e.message,
            provider: _AuthProviderType.phone,
          ),
        );
      } catch (e) {
        return AuthResult(success: false, message: 'Verifikasi OTP gagal: $e');
      }
    }

    await Future.delayed(const Duration(milliseconds: 600));
    if (smsCode.trim().length == 6) {
      _currentUser = User(
        id: 'phone-user-${DateTime.now().millisecondsSinceEpoch}',
        name: 'Pengguna ApoteKita',
        email: '',
        phone: phoneNumber ?? '081234567890',
      );
      await _upsertLocalAndFirestoreUser(_currentUser!);
      _syncSessionServices(_currentUser);
      notifyListeners();
      return AuthResult(
        success: true,
        message: 'Verifikasi OTP berhasil.',
        user: _currentUser,
      );
    } else {
      return const AuthResult(
        success: false,
        message: 'Kode OTP tidak valid. Masukkan 6 digit yang benar.',
      );
    }
  }

  // ─── Lupa Password ─────────────────────────────────────────────────────────
  Future<AuthResult> forgotPassword({required String email}) async {
    final auth = _firebaseAuth;
    if (auth != null) {
      try {
        await auth.sendPasswordResetEmail(email: email.trim());
        return const AuthResult(
          success: true,
          message: 'Tautan pemulihan password telah dikirim ke email Anda.',
        );
      } on fb_auth.FirebaseAuthException catch (e) {
        return AuthResult(
          success: false,
          message: _mapFirebaseAuthError(
            e.code,
            e.message,
            provider: _AuthProviderType.emailPassword,
          ),
        );
      } catch (_) {}
    }

    await Future.delayed(const Duration(milliseconds: 600));
    return const AuthResult(
      success: true,
      message:
          'Jika email terdaftar, instruksi pemulihan password akan dikirim ke email Anda.',
    );
  }

  // ─── Ganti Password ────────────────────────────────────────────────────────
  Future<AuthResult> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));
    if (_currentUser == null) {
      return const AuthResult(
        success: false,
        message: 'Sesi habis. Silakan login kembali.',
      );
    }

    final fbUser = _firebaseAuth?.currentUser;
    final userMap = _users.firstWhere(
      (u) =>
          u['email'].toString().toLowerCase() ==
              _currentUser!.email.toLowerCase() &&
          u['password'] == oldPassword,
      orElse: () => {},
    );

    if (fbUser != null && fbUser.uid == _currentUser!.id) {
      final email = fbUser.email;
      if (email == null || email.isEmpty) {
        return const AuthResult(
          success: false,
          message: 'Akun ini tidak mendukung perubahan password.',
        );
      }

      try {
        final credential = fb_auth.EmailAuthProvider.credential(
          email: email,
          password: oldPassword,
        );
        await fbUser.reauthenticateWithCredential(credential);
        await fbUser.updatePassword(newPassword);
      } on fb_auth.FirebaseAuthException catch (e) {
        return AuthResult(
          success: false,
          message: _mapFirebaseAuthError(
            e.code,
            e.message,
            provider: _AuthProviderType.emailPassword,
          ),
        );
      }
    } else if (userMap.isEmpty) {
      return const AuthResult(
        success: false,
        message: 'Password lama tidak sesuai.',
      );
    }

    if (userMap.isNotEmpty) {
      userMap['password'] = newPassword;
    }

    return const AuthResult(
      success: true,
      message: 'Password berhasil diubah.',
    );
  }

  // ─── Sync dari Firebase User (dipakai AuthGate) ────────────────────────────
  void syncFromFirebaseUser(fb_auth.User fbUser) {
    if (_isLoggingOut) return;
    final localMatch = _findLocalUserMapByIdOrEmail(
      id: fbUser.uid,
      email: fbUser.email,
    );
    if (localMatch != null && localMatch['isActive'] == false) {
      unawaited(logout());
      return;
    }

    final role = localMatch != null
        ? UserRoleExtension.fromString(localMatch['role']?.toString())
        : UserRole.user;
    final allergies = (localMatch != null && localMatch['allergies'] is List)
        ? List<String>.from(localMatch['allergies'])
        : const <String>[];
    final address = localMatch?['address']?.toString() ?? '';

    _currentUser = User(
      id: fbUser.uid,
      name: fbUser.displayName ?? fbUser.email?.split('@').first ?? 'Pengguna',
      email: fbUser.email ?? '',
      phone: fbUser.phoneNumber ?? '',
      address: address,
      photoUrl: fbUser.photoURL,
      role: role,
      allergies: allergies,
      isActive: true,
    );
    _syncSessionServices(_currentUser);

    // Sinkronkan profil, role, dan status aktif dari Firestore di latar belakang
    _resolveAndPersistFirebaseUser(
      uid: fbUser.uid,
      name: _currentUser!.name,
      email: _currentUser!.email,
      phone: _currentUser!.phone,
      photoUrl: _currentUser!.photoUrl,
    ).then((resolved) {
      if (!resolved.isActive) {
        unawaited(logout());
        return;
      }
      if (_currentUser?.id == resolved.id &&
          (_currentUser?.role != resolved.role ||
              _currentUser?.address != resolved.address ||
              _currentUser?.name != resolved.name)) {
        _currentUser = resolved;
        _syncSessionServices(resolved);
        notifyListeners();
      }
    });
  }

  // ─── Logout ────────────────────────────────────────────────────────────────
  Future<void> logout() async {
    _isLoggingOut = true;
    notifyListeners();
    try {
      if (_isGoogleSignInInitialized) {
        try {
          await GoogleSignIn.instance.signOut().timeout(
            const Duration(seconds: 3),
          );
        } catch (_) {}
      }
      try {
        await _firebaseAuth?.signOut().timeout(const Duration(seconds: 3));
      } catch (_) {}
      _currentUser = null;
      _isGuestMode = false;
      await CartService().setUserAndSync(null);
      await OrderService().setUserSession(userId: null);
      await ConsultationService().setUserSession(userId: null);
      await NotificationService().setUserSession(null);
      await ReminderService().setUserSession(null);
    } finally {
      _isLoggingOut = false;
      notifyListeners();
    }
  }

  // ─── Helper Pemetaan Pesan Error Firebase ──────────────────────────────────
  String _mapFirebaseAuthError(
    String code,
    String? originalMessage, {
    _AuthProviderType provider = _AuthProviderType.emailPassword,
  }) {
    switch (code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau kata sandi tidak sesuai.';
      case 'email-already-in-use':
        return 'Email ini sudah digunakan oleh akun lain.';
      case 'invalid-email':
        return 'Format alamat email tidak valid.';
      case 'weak-password':
        return 'Kata sandi terlalu lemah. Minimal 6 karakter.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Periksa jaringan Anda.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan gagal. Silakan coba lagi nanti.';
      case 'invalid-verification-code':
        return 'Kode OTP yang dimasukkan salah.';
      case 'invalid-phone-number':
        return 'Nomor telepon tidak valid. Pastikan format nomor benar.';
      case 'session-expired':
        return 'Masa berlaku kode OTP telah habis. Silakan kirim ulang.';
      case 'popup-blocked':
        return 'Popup login Google diblokir browser. Izinkan popup untuk situs ini.';
      case 'unauthorized-domain':
        return 'Domain belum diizinkan di Firebase Authentication.';
      case 'operation-not-allowed':
        switch (provider) {
          case _AuthProviderType.emailPassword:
            return 'Daftar/masuk Email & Password belum diaktifkan di Firebase Console.';
          case _AuthProviderType.google:
            return 'Login Google belum diaktifkan di Firebase Console.';
          case _AuthProviderType.phone:
            return 'Login Nomor HP belum diaktifkan di Firebase Console.';
        }
      default:
        return originalMessage ?? 'Terjadi kesalahan autentikasi ($code).';
    }
  }
}

enum _AuthProviderType { emailPassword, google, phone }
