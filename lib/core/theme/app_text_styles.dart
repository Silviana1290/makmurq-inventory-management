import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  static const h1 = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.emeraldTua,
  );
  static const h2 = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.emeraldTua,
  );
  static const body = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 14,
    color: AppColors.tinta,
  );
  static const bodySmall = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 12,
    color: AppColors.tinta,
  );
  static const label = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.8,
    color: AppColors.emeraldTua,
  );
  static const labelLight = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.8,
    color: AppColors.krem,
  );
  static const numberBig = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: Colors.white,
  );
}
