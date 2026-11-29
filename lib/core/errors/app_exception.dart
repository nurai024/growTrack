/// Base class for all expected, user-presentable failures.
class AppException implements Exception {
  const AppException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => 'AppException(code: $code, message: $message)';
}

class NetworkException extends AppException {
  const NetworkException([super.message = 'No internet connection.'])
    : super(code: 'network');
}

class ServerException extends AppException {
  const ServerException([super.message = 'The server could not be reached.'])
    : super(code: 'server');
}

class NotFoundException extends AppException {
  const NotFoundException([super.message = 'Item not found.'])
    : super(code: 'not_found');
}

class ValidationException extends AppException {
  const ValidationException(super.message) : super(code: 'validation');
}

/// A planner time block collides with another block. The message names the
/// conflicting block so the user can fix the schedule without guessing.
class ScheduleConflictException extends ValidationException {
  const ScheduleConflictException(super.message, {this.conflictingBlockId});

  final int? conflictingBlockId;
}

/// Converts any thrown object into a message that is safe to show in the UI.
String messageFor(Object error) {
  return switch (error) {
    AppException(:final message) => message,
    _ => 'Something went wrong. Please try again.',
  };
}
