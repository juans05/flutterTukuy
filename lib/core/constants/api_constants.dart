class ApiConstants {
  static const String baseUrl = 'https://proyectoambubackend-production.up.railway.app'; // Default for emulator
  static const String loginUrl = '/auth/login';
  static const String registerUrl = '/auth/register';
  static const String meUrl = '/auth/me';
  static const String logoutUrl = '/auth/logout';
  static const String emergenciesUrl = '/emergencies';
  
  // Timeout settings
  static const int connectTimeout = 30000;
  static const int receiveTimeout = 30000;
}
