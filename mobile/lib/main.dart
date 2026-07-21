import 'package:flutter/material.dart';

import 'screens/books_screen.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/book_service.dart';
import 'state/auth_controller.dart';
import 'state/books_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BookShelfApp());
}

class BookShelfApp extends StatefulWidget {
  const BookShelfApp({super.key});

  @override
  State<BookShelfApp> createState() => _BookShelfAppState();
}

class _BookShelfAppState extends State<BookShelfApp> {
  late final ApiClient _api;
  late final AuthService _authService;
  late final AuthController _auth;
  late final BooksController _books;

  @override
  void initState() {
    super.initState();
    _api = ApiClient();
    _authService = AuthService(_api);
    _auth = AuthController(_authService, _api);
    _books = BooksController(BookService(_api));
    _auth.restore();
  }

  @override
  void dispose() {
    _auth.dispose();
    _books.dispose();
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BookShelf',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E5A3C),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: ListenableBuilder(
        listenable: _auth,
        builder: (context, _) {
          switch (_auth.status) {
            case AuthStatus.unknown:
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            case AuthStatus.unauthenticated:
              if (_books.items.isNotEmpty ||
                  _books.tituloFilter.isNotEmpty ||
                  _books.indiceFilter.isNotEmpty) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _books.clear();
                });
              }
              return LoginScreen(auth: _auth);
            case AuthStatus.authenticated:
              return BooksScreen(auth: _auth, books: _books);
          }
        },
      ),
    );
  }
}
