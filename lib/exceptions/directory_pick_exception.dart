/// The destination folder could not be chosen: permission refused or picker error.
/// Closing the picker without a choice is not an error (the path is just null).
class DirectoryPickException implements Exception {
  /// Short reason, shown on screen.
  final String message;
  final Object? cause;

  DirectoryPickException(this.message, [this.cause]);

  @override
  String toString() => cause == null ? message : '$message: $cause';
}
