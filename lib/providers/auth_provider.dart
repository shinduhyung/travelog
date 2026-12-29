import 'dart:async';
import 'dart:io' show Platform;
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:crypto/crypto.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:jidoapp/services/country_regions_notice_service.dart';
import 'package:jidoapp/services/game_scores_sync_service.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/social/services/social_repository.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late final GoogleSignIn _googleSignIn = _createGoogleSignIn();

  GoogleSignIn _createGoogleSignIn() {
    if (kIsWeb) {
      return GoogleSignIn(
        clientId: '127546533956-dgquefldu0671hkjbd0obr357ke078he.apps.googleusercontent.com',
      );
    } else if (Platform.isIOS) {
      return GoogleSignIn(
        clientId: '127546533956-i1o2tnjc9uf65m6t0p4lp7hl2tak15s5.apps.googleusercontent.com',
        serverClientId: '127546533956-dgquefldu0671hkjbd0obr357ke078he.apps.googleusercontent.com',
      );
    } else {
      return GoogleSignIn();
    }
  }

  User? _user;
  bool _isAuthReady = false;
  bool _isSigningIn = false;
  bool _isNewAccountForRegionsUpdate = false;
  bool get isNewAccountForRegionsUpdate => _isNewAccountForRegionsUpdate;

  // 로그인 후 기록을 맞춘 다음 'reload'가 된다: AuthGateRoot가 Provider 트리를
  // 새로 만들고 clearPendingLoginAction()을 부른다. null이면 할 일 없음.
  String? _pendingLoginAction;
  String? get pendingLoginAction => _pendingLoginAction;

  // 로그인 처리(기록 맞추기) 중인가 — login_prompt_screen에서 대기용
  bool _isHandlingLoginAction = false;
  bool get isHandlingLoginAction => _isHandlingLoginAction;

  User? get user => _user;
  bool get isAuthenticated => _user != null;
  bool get isGuest => _user == null;
  bool get isAuthReady => _isAuthReady;
  bool get isSigningIn => _isSigningIn;

  AuthProvider() {
    UserRecords.instance.onBackfilled = (uid) async {
      final user = _auth.currentUser;
      if (user?.uid == uid) await SocialRepository.instance.refreshMyProfile(user!);
    };
    _auth.authStateChanges().listen(_onAuthStateChanged);
  }

  Future<void> _onAuthStateChanged(User? firebaseUser) async {
    if (firebaseUser == null) _isNewAccountForRegionsUpdate = false;

    // 로그인 화면에서 온 로그인은 _finishSignIn이 기록을 연다.
    if (!_isHandlingLoginAction) {
      try {
        if (firebaseUser == null) {
          await UserRecords.instance.openGuest();
        } else {
          await UserRecords.instance.open(firebaseUser.uid);
        }
      } catch (e) {
        debugPrint('[Auth] 기록 열기 실패: $e');
      }
      // 기다리는 동안 로그인 상태가 또 바뀌었으면 그쪽이 처리한다.
      if (_auth.currentUser?.uid != firebaseUser?.uid) return;
      if (firebaseUser != null) _saveUserToFirestore(firebaseUser);
    }

    _user = firebaseUser;
    _isAuthReady = true;
    notifyListeners();
  }

  /// 로그인이 시작될 때(Firebase 로그인 전) 부른다. 이때부터 로그인 전 화면의
  /// Provider가 남기는 저장은 새 계정으로 나가지 않는다.
  void _beginSignIn() {
    _isHandlingLoginAction = true;
    UserRecords.instance.pause();
  }

  void _cancelSignIn() {
    _pendingLoginAction = null;
    _isHandlingLoginAction = false;
    UserRecords.instance.resume();
  }

  /// Firebase 로그인 뒤 실제 uid로 기기 기록과 서버 기록을 맞추고, Provider 트리를
  /// 새로 만들게 한다. 화면은 isHandlingLoginAction으로 끝을 기다린다.
  Future<void> _finishSignIn(UserCredential credential) async {
    final user = credential.user ?? _auth.currentUser;
    if (user == null) {
      _cancelSignIn();
      notifyListeners();
      return;
    }
    try {
      await _recordRegionsNoticeEligibility(credential);
      await UserRecords.instance.open(user.uid, limit: const Duration(seconds: 12));
    } catch (e) {
      debugPrint('[Auth] 로그인 기록 처리 오류: $e');
    }
    unawaited(_saveUserToFirestore(user, signedIn: true));
    unawaited(GameScoresSyncService.instance.reloadFromServer());
    _user = user;
    _isAuthReady = true;
    _pendingLoginAction = 'reload';
    notifyListeners();
  }

  // AuthGateRoot가 Provider 트리를 새로 만든 뒤 호출
  void clearPendingLoginAction() {
    _cancelSignIn();
    notifyListeners();
  }

  Future<void> _saveUserToFirestore(User user, {bool signedIn = false}) async {
    // users/{uid}를 서버에서 한 번 읽은 뒤에 쓴다. 이 기기 캐시에 문서가
    // 없는 상태(새로 설치 → 튜토리얼에서 로그인)에서 merge 쓰기가 먼저
    // 나가면, Firestore 캐시에 이 6개 필드만 있는 문서가 생기고 이후
    // 조회가 그 반쪽 문서를 돌려줘서 방문 기록이 전부 0으로 보였다.
    // 프로바이더들도 같은 조회를 공유하므로 추가 읽기는 생기지 않는다.
    try {
      await UserDocLoader.instance.load(user.uid);
    } catch (_) {}
    try {
      await _firestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        // 로그인 방식에 따라 값이 없을 수 있다. 없는 값으로 있던 값을 지우지 않는다.
        if (user.email != null) 'email': user.email,
        if (user.displayName != null) 'displayName': user.displayName,
        if (user.photoURL != null) 'photoURL': user.photoURL,
        if (signedIn) 'onboardingCompleted': true,
        'lastSignInAt': FieldValue.serverTimestamp(),
        // 기기 로케일 기준 국가코드 — homeCountryIsoA3를 직접 설정 안 한
        // 유저의 국적을 관리자 통계에서 추정하는 용도. GPS/IP 아님, 어디까지나
        // 추정치.
        'localeCountryCode':
        WidgetsBinding.instance.platformDispatcher.locale.countryCode ??
            'unknown',
      }, SetOptions(merge: true));

    } catch (e) {
      print("⚠️ Firestore user 저장 시도 중 에러: $e");
    }
  }

  /// Use Firebase account creation, not onboarding/history availability,
  /// to exclude users who register after this feature ships.
  Future<void> _recordRegionsNoticeEligibility(UserCredential credential) async {
    _isNewAccountForRegionsUpdate = credential.additionalUserInfo?.isNewUser == true;
    final user = credential.user;
    if (!_isNewAccountForRegionsUpdate || user == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(CountryRegionsNoticeService.seenKey(user.uid), true);
    try {
      await _firestore.collection('users').doc(user.uid).set({
        'countryRegionsNoticeV1': 'new_account',
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 5));
    } catch (error) {
      // Keep the local exclusion; Firestore can also flush the queued write
      // when connectivity returns. Notice storage failure does not fail login.
      debugPrint('[CountryRegionsNotice] New-account marker deferred: $error');
    }
  }

  // 🍎 Apple 로그인. 사용자가 취소하면 false.
  Future<bool> signInWithApple() async {
    if (_isSigningIn) return false;
    _isSigningIn = true;
    notifyListeners();
    try {
      final UserCredential userCredential;
      if (Platform.isAndroid) {
        final provider = OAuthProvider("apple.com");
        provider.addScope('email');
        provider.addScope('name');
        _beginSignIn();
        userCredential = await _auth.signInWithProvider(provider);
      } else {
        final rawNonce = _generateNonce();
        final nonce = _sha256ofString(rawNonce);

        final appleCredential = await SignInWithApple.getAppleIDCredential(
          scopes: [
            AppleIDAuthorizationScopes.email,
            AppleIDAuthorizationScopes.fullName,
          ],
          nonce: nonce,
        );

        final OAuthCredential credential = OAuthProvider("apple.com").credential(
          idToken: appleCredential.identityToken,
          rawNonce: rawNonce,
          accessToken: appleCredential.authorizationCode,
        );

        _beginSignIn();
        userCredential = await _auth.signInWithCredential(credential);
        await _saveAppleName(userCredential.user, appleCredential);
      }
      unawaited(_finishSignIn(userCredential));
      return true;
    } catch (e) {
      debugPrint("Error signing in with Apple: ${e.runtimeType}");
      _cancelSignIn();
      if (_isCancelled(e)) return false;
      rethrow;
    } finally {
      _isSigningIn = false;
      notifyListeners();
    }
  }

  /// Apple은 이름을 첫 로그인 때 한 번만 준다.
  Future<void> _saveAppleName(
    User? user,
    AuthorizationCredentialAppleID apple,
  ) async {
    final name = [apple.givenName, apple.familyName]
        .where((part) => part != null && part.trim().isNotEmpty)
        .join(' ');
    if (user == null || name.isEmpty || (user.displayName ?? '').isNotEmpty) return;
    try {
      await user.updateDisplayName(name).timeout(const Duration(seconds: 5));
      await user.reload().timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('[Auth] Apple 이름 저장 실패: ${e.runtimeType}');
    }
  }

  static bool _isCancelled(Object e) =>
      (e is SignInWithAppleAuthorizationException &&
          e.code == AuthorizationErrorCode.canceled) ||
      (e is FirebaseAuthException &&
          const {'canceled', 'web-context-canceled', 'web-context-cancelled', 'user-cancelled'}
              .contains(e.code));

  String _generateNonce([int length = 32]) {
    const charset = '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)]).join();
  }

  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // 🔐 Google 로그인. 사용자가 취소하면 false.
  Future<bool> signInWithGoogle() async {
    if (_isSigningIn) return false;
    _isSigningIn = true;
    notifyListeners();

    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return false;

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
        accessToken: googleAuth.accessToken,
      );

      _beginSignIn();
      final userCredential = await _auth.signInWithCredential(credential);
      unawaited(_finishSignIn(userCredential));
      return true;
    } catch (e, st) {
      debugPrint("Google 로그인 실패: ${e.runtimeType}");
      debugPrintStack(stackTrace: st);
      _cancelSignIn();
      rethrow;
    } finally {
      _isSigningIn = false;
      notifyListeners();
    }
  }

  // 🔥 로그아웃
  // 케이스 3: 로그아웃
  // → _onAuthStateChanged(null) 호출 → main.dart에서 _sessionKey++ → MultiProvider 재생성
  // → 메모리는 Provider 재생성으로 초기화됨
  // → 로컬 SharedPreferences/SQLite는 지우지 않음. 주인 uid가 적혀 있어서 다른
  //   계정으로 로그인하면 UserRecords가 치워 두고, 같은 계정이면 그대로 이어진다.
  Future<void> signOut() async {
    print("🔥 로그아웃 실행");
    try {
      try {
        await _googleSignIn.signOut();
      } catch (e) {
        print("⚠️ GoogleSignIn 로그아웃 실패: $e");
      }

      await _auth.signOut();
      print("✅ 로그아웃 완료");
    } catch (e, st) {
      print("❌ 로그아웃 실패: $e");
      debugPrintStack(stackTrace: st);
      rethrow;
    }
  }
}