class ApiConfig {
  static const String baseUrl =
      "http://192.168.1.5:8000/api";

  static String get storageUrl =>
      baseUrl.replaceAll('/api', '');
}