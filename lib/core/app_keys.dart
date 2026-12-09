import 'package:flutter/material.dart';

/// Key navigator & messenger global agar bisa dipakai dari service
/// (misalnya saat sesi login kedaluwarsa di tengah request API).
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> appScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
