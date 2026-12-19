import 'package:flutter/material.dart';

export 'app_motion.dart';

const kSpace4 = 4.0;
const kSpace8 = 8.0;
const kSpace12 = 12.0;
const kSpace16 = 16.0;
const kSpace20 = 20.0;
const kSpace24 = 24.0;
const kSpace32 = 32.0;

abstract final class AppRadii {
  static const small = BorderRadius.all(Radius.circular(8));
  static const medium = BorderRadius.all(Radius.circular(12));
  static const field = BorderRadius.all(Radius.circular(16));
  static const card = BorderRadius.all(Radius.circular(24));
  static const sheet = BorderRadius.vertical(top: Radius.circular(32));
}
