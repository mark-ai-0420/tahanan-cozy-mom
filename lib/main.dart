import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SemanticsBinding.instance.ensureSemantics();
  runApp(const TahananApp());
}
