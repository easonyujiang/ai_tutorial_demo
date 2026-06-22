class AppConfig {
  /// 后端地址。本地调试时使用 localhost:8000，部署到服务器使用服务器 IP。
  /// 运行方式：flutter run --dart-define=BACKEND_URL=http://localhost:8000
  static const String backendUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: 'http://localhost:8000',
  );
}
