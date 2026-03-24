// settings_page.dart
import 'package:flutter/material.dart';
import 'package:linkedout_v2/core/dialogs.dart';
import 'package:provider/provider.dart';
import 'package:linkedout_v2/features/auth/auth.dart';

/// A page for displaying app settings.
/// Currently, it only has a toggle for the theme.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          final isDarkMode = auth.themeMode == ThemeMode.dark;
          return ListView(
            children: [
              ListTile(
                leading: Icon(isDarkMode ? Icons.dark_mode : Icons.light_mode),
                title: const Text('Dark Mode'),
                subtitle: Text(
                    isDarkMode ? 'Dark theme enabled' : 'Light theme enabled'),
                trailing: Switch(
                  value: isDarkMode,
                  onChanged: (_) => context.read<AuthProvider>().toggleTheme(),
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('About'),
                subtitle: const Text('LinkedOut v1.5.0'),
                onTap: () {
                  showAboutDialog(
                    context: context,
                    applicationName: 'LinkedOut',
                    applicationVersion: '1.5.0',
                    applicationLegalese: '© 2026 LinkedOut',
                  );
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.delete_forever, color: Colors.red),
                title: const Text('Delete Account',
                    style: TextStyle(color: Colors.red)),
                subtitle: const Text('This action is permanent'),
                onTap: () {
                  // Show confirmation dialog
                  final passwordController = TextEditingController();
                  final authProvider = context.read<AuthProvider>();
                  bool isLoading = false;

                  showDialog(
                    context: context,
                    builder: (dialogContext) {
                      return StatefulBuilder(
                        builder: (context, setState) {
                          return AlertDialog(
                            title: const Text('Delete Account'),
                            content: SingleChildScrollView(
                              child: ListBody(
                                children: <Widget>[
                                  const Text(
                                      'This is a permanent action and cannot be undone. To continue, please enter your password.'),
                                  const SizedBox(height: 16),
                                  TextField(
                                    controller: passwordController,
                                    obscureText: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Password',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            actions: <Widget>[
                              TextButton(
                                child: const Text('Cancel'),
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                ),
                                onPressed: isLoading
                                    ? null
                                    : () async {
                                        final navigator =
                                            Navigator.of(dialogContext);
                                        final messenger =
                                            ScaffoldMessenger.of(context);

                                        setState(() => isLoading = true);
                                        try {
                                          await authProvider.deleteAccount(
                                              passwordController.text);

                                          navigator.popUntil(
                                              (route) => route.isFirst);
                                        } catch (e) {
                                          if (context.mounted) {
                                            showCustomDialog(context,
                                                title: "Deletion Failed",
                                                message: e.toString(),
                                                isError: true);
                                          }
                                        } finally {
                                          if (context.mounted) {
                                            setState(() => isLoading = false);
                                          }
                                        }
                                      },
                                child: isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white))
                                    : const Text('Delete',
                                        style: TextStyle(color: Colors.white)),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
