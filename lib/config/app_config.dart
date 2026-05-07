/// Single source of truth for backend configuration.
///
/// Change [backendUrl] here to update ALL services at once.
/// Both [QuestionService] and [AgentService] must use this value.
abstract final class AppConfig {
  /// Base URL of the Spring Boot backend.
  static const String backendUrl = 'http://192.168.11.129:8080';
}
