import 'package:flutter/material.dart';
import 'core/app_controller.dart';
import 'pages/edit_page.dart';
import 'runtime/app_canvas.dart';

void main() => runApp(const MyApp());

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final controller = AppController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: controller.app.name,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: appColor(controller.app.primaryColor),
        ),
        useMaterial3: true,
      ),
      home: EditPage(controller: controller),
    ),
  );
}
