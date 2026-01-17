import 'package:flutter/material.dart';

/// Utility class for displaying consistent dialogs and snackbars throughout the app
///
/// Provides methods for showing errors, confirmations, warnings, and info messages

class DialogUtil {
  // Private constructor to prevent instantiation
  DialogUtil._();

  /// Show an error dialog
  ///
  /// Parameters:
  ///   - context: BuildContext for navigation
  ///   - title: Dialog title
  ///   - message: Error message to display
  ///   - buttonText: Text for the action button (default: "OK")
  ///   - onPressed: Callback when button is pressed
  static void showErrorDialog(
    BuildContext context, {
    required String title,
    required String message,
    String buttonText = 'OK',
    VoidCallback? onPressed,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 28),
            const SizedBox(width: 12),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              onPressed?.call();
            },
            child: Text(buttonText),
          ),
        ],
      ),
    );
  }

  /// Show a warning dialog
  ///
  /// Parameters:
  ///   - context: BuildContext for navigation
  ///   - title: Dialog title
  ///   - message: Warning message to display
  ///   - onConfirm: Callback if user confirms
  ///   - onCancel: Callback if user cancels
  static void showWarningDialog(
    BuildContext context, {
    required String title,
    required String message,
    VoidCallback? onConfirm,
    VoidCallback? onCancel,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.warning_amber, color: Colors.orange, size: 28),
            const SizedBox(width: 12),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              onCancel?.call();
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () {
              Navigator.pop(context);
              onConfirm?.call();
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  /// Show a confirmation dialog
  ///
  /// Parameters:
  ///   - context: BuildContext for navigation
  ///   - title: Dialog title
  ///   - message: Confirmation message
  ///   - onConfirm: Callback if user confirms
  ///   - onCancel: Callback if user cancels
  ///   - confirmButtonText: Text for confirm button
  ///   - cancelButtonText: Text for cancel button
  static void showConfirmationDialog(
    BuildContext context, {
    required String title,
    required String message,
    VoidCallback? onConfirm,
    VoidCallback? onCancel,
    String confirmButtonText = 'Confirm',
    String cancelButtonText = 'Cancel',
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.help_outline, color: Colors.blue, size: 28),
            const SizedBox(width: 12),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              onCancel?.call();
            },
            child: Text(cancelButtonText),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
            onPressed: () {
              Navigator.pop(context);
              onConfirm?.call();
            },
            child: Text(confirmButtonText),
          ),
        ],
      ),
    );
  }

  /// Show a snackbar message at the bottom
  ///
  /// Parameters:
  ///   - context: BuildContext for navigation
  ///   - message: Message to display
  ///   - isError: If true, shows red background; if false, shows green
  ///   - duration: How long to show (default: 3 seconds)
  static void showSnackbar(
    BuildContext context,
    String message, {
    bool isError = false,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error : Icons.check_circle,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
        backgroundColor: isError ? Colors.red[700] : Colors.green[700],
        duration: duration,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  /// Show a permission denied dialog with option to open settings
  ///
  /// Parameters:
  ///   - context: BuildContext for navigation
  ///   - permissionType: Name of permission (e.g., "Location")
  ///   - message: Why the permission is needed
  ///   - onOpenSettings: Callback when user taps "Open Settings"
  static void showPermissionDeniedDialog(
    BuildContext context, {
    required String permissionType,
    required String message,
    VoidCallback? onOpenSettings,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.lock_outline, color: Colors.orange, size: 28),
            const SizedBox(width: 12),
            Expanded(child: Text('$permissionType Permission')),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Not Now'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () {
              Navigator.pop(context);
              onOpenSettings?.call();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  /// Show a loading dialog that doesn't auto-dismiss
  ///
  /// Parameters:
  ///   - context: BuildContext for navigation
  ///   - message: Loading message to display
  ///
  /// Note: You must call Navigator.pop(context) to dismiss
  static void showLoadingDialog(
    BuildContext context, {
    String message = 'Loading...',
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD32F2F)),
              ),
            ),
            const SizedBox(height: 16),
            Text(message),
          ],
        ),
      ),
    );
  }
}
