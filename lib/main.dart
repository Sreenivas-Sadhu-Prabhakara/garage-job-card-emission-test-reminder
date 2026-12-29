import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/garage_repository.dart';
import 'data/garage_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the device will not give the app its own storage, the app still runs —
  // it just cannot keep anything, and the store reports that.
  GarageRepository repository;
  try {
    repository = GarageRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = GarageRepository.unavailable();
  }

  runApp(GarageApp(store: GarageStore(repository)));
}

class GarageApp extends StatefulWidget {
  const GarageApp({required this.store, super.key});

  final GarageStore store;

  @override
  State<GarageApp> createState() => _GarageAppState();
}

class _GarageAppState extends State<GarageApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GarageScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'Garage Job Cards',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
