
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/repositories/user_repository.dart';
import 'package:smart_expense_ai/services/auth_service.dart';
import 'package:smart_expense_ai/services/session_service.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/providers/auth_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DatabaseHelper helper;
  late UserRepository userRepository;
  late AuthService authService;
  late SessionService sessionService;

  const testUsername = 'Ahmed';
  const testName = 'Ahmed Benali';
  const testEmail = 'ahmed@example.com';
  const testPassword = 'Password123';

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});

    helper = DatabaseHelper.forTesting(
      databasePath: ':memory:',
    );

    userRepository = UserRepository(
      databaseHelper: helper,
    );

    authService = AuthService(
      userRepository: userRepository,
    );

    sessionService = SessionService(
      storage: StorageService(),
      userRepository: userRepository,
    );
  });

  tearDown(() async {
    await helper.close();
  });

  Future<String> registerTestUser() {
    return authService.register(
      username: testUsername,
      name: testName,
      email: testEmail,
      password: testPassword,
    );
  }

  group('AuthService Tests', () {
    test('Register creates a new user with all fields', () async {
      final userId = await registerTestUser();
      final user = await userRepository.findById(userId);

      expect(user, isNotNull);
      expect(user!['username'], testUsername);
      expect(user['name'], testName);
      expect(user['email'], testEmail);
      expect(user['password_hash'], isNot(testPassword));
      expect(user['password_salt'], isNotEmpty);
    });

    test('Register rejects duplicate usernames', () async {
      await registerTestUser();

      expect(
        () => authService.register(
          username: 'ahmed',
          name: 'Another Ahmed',
          email: 'another@example.com',
          password: testPassword,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('Register rejects duplicate emails ignoring case', () async {
      await registerTestUser();

      expect(
        () => authService.register(
          username: 'OtherUser',
          name: 'Other User',
          email: 'AHMED@EXAMPLE.COM',
          password: testPassword,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('Register rejects short usernames', () async {
      expect(
        () => authService.register(
          username: 'ab',
          name: testName,
          email: testEmail,
          password: testPassword,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('Register rejects empty names', () async {
      expect(
        () => authService.register(
          username: testUsername,
          name: '',
          email: testEmail,
          password: testPassword,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('Register rejects invalid email addresses', () async {
      final invalidEmails = [
        'ahmed',
        'ahmed@',
        '@example.com',
        'ahmed@example',
        'ahmed example.com',
      ];

      for (var i = 0; i < invalidEmails.length; i++) {
        expect(
          () => authService.register(
            username: 'Ahmed$i',
            name: testName,
            email: invalidEmails[i],
            password: testPassword,
          ),
          throwsA(isA<ArgumentError>()),
        );
      }
    });

    test('Register rejects short passwords', () async {
      expect(
        () => authService.register(
          username: testUsername,
          name: testName,
          email: testEmail,
          password: '123',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('Login succeeds with correct email and password', () async {
      final registeredId = await registerTestUser();

      final loggedInId = await authService.login(
        email: testEmail,
        password: testPassword,
      );

      expect(loggedInId, registeredId);
    });

    test('Login accepts email with different letter case', () async {
      final registeredId = await registerTestUser();

      final loggedInId = await authService.login(
        email: 'AHMED@EXAMPLE.COM',
        password: testPassword,
      );

      expect(loggedInId, registeredId);
    });

    test('Login rejects incorrect password', () async {
      await registerTestUser();

      final result = await authService.login(
        email: testEmail,
        password: 'WrongPassword',
      );

      expect(result, isNull);
    });

    test('Login rejects unknown email', () async {
      final result = await authService.login(
        email: 'unknown@example.com',
        password: testPassword,
      );

      expect(result, isNull);
    });

    test('Login rejects invalid email format', () async {
      final result = await authService.login(
        email: 'invalid-email',
        password: testPassword,
      );

      expect(result, isNull);
    });
  });

  group('SessionService Tests', () {
    test('Save and restore session', () async {
      final userId = await registerTestUser();

      await sessionService.saveSession(userId);

      final restoredId =
          await sessionService.getCurrentUserId();

      expect(restoredId, userId);
    });

    test('Clear session removes current user', () async {
      final userId = await registerTestUser();

      await sessionService.saveSession(userId);
      await sessionService.clearSession();

      final restoredId =
          await sessionService.getCurrentUserId();

      expect(restoredId, isNull);
    });

    test('Invalid session is rejected', () async {
      await sessionService.saveSession('unknown_user');

      final restoredId =
          await sessionService.getCurrentUserId();

      expect(restoredId, isNull);
    });
  });

  group('AuthProvider Tests', () {
    test('Register automatically logs in the user', () async {
      final provider = AuthProvider(
        authService: authService,
        sessionService: sessionService,
        userRepository: userRepository,
      );

      final success = await provider.register(
        username: testUsername,
        name: testName,
        email: testEmail,
        password: testPassword,
      );

      expect(success, isTrue);
      expect(provider.isAuthenticated, isTrue);
      expect(provider.userId, isNotNull);
      expect(provider.username, testUsername);
      expect(provider.name, testName);
      expect(provider.email, testEmail);

      final savedId =
          await sessionService.getCurrentUserId();

      expect(savedId, provider.userId);
    });

    test('Initialize restores an existing session', () async {
      final userId = await registerTestUser();

      await sessionService.saveSession(userId);

      final provider = AuthProvider(
        authService: authService,
        sessionService: sessionService,
        userRepository: userRepository,
      );

      await provider.initialize();

      expect(provider.isAuthenticated, isTrue);
      expect(provider.userId, userId);
      expect(provider.email, testEmail);
      expect(provider.isInitialized, isTrue);
    });

    test('Logout clears authentication state', () async {
      final provider = AuthProvider(
        authService: authService,
        sessionService: sessionService,
        userRepository: userRepository,
      );

      await provider.register(
        username: testUsername,
        name: testName,
        email: testEmail,
        password: testPassword,
      );

      await provider.logout();

      expect(provider.isAuthenticated, isFalse);
      expect(provider.userId, isNull);
      expect(provider.email, isNull);

      expect(
        await sessionService.getCurrentUserId(),
        isNull,
      );

      final savedUser =
          await userRepository.findByEmail(testEmail);

      expect(savedUser, isNotNull);
    });
  });
}
