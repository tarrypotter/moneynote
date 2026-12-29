import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sembast_web/sembast_web.dart';
import 'providers/book_provider.dart';
import 'providers/expense_provider.dart';
import 'providers/note_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/home_screen.dart';
import 'services/backup_file.dart';
import 'services/local_store.dart';
import 'services/receipt_ocr_service.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LocalStore.instance = LocalStore(
    await databaseFactoryWeb.openDatabase('moneynote'),
  );
  await ReceiptOcrService.loadApiKey();
  requestPersistentStorage();
  await initializeDateFormatting('ko_KR');
  runApp(const MoneyNoteApp());
}

class MoneyNoteApp extends StatelessWidget {
  const MoneyNoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ExpenseProvider()..startListening(),
        ),
        ChangeNotifierProvider(create: (_) => NoteProvider()..startListening()),
        ChangeNotifierProvider(create: (_) => BookProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            title: 'MoneyNote',
            debugShowCheckedModeBanner: false,
            locale: const Locale('ko', 'KR'),
            supportedLocales: const [Locale('ko', 'KR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            themeMode: themeProvider.themeMode,
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
