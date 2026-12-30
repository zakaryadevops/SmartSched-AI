import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import 'app_shell.dart';
import 'theme.dart';

class SmartSchedApp extends StatelessWidget {
  const SmartSchedApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const AppShell(),
    );
  }
}
