import 'package:flutter/material.dart';
import 'package:linkedout_v2/features/auth/auth.dart';
import 'package:linkedout_v2/settings_page.dart';
import 'package:provider/provider.dart';

class AppDrawer extends StatelessWidget {
  final Function(int) onNavigate;

  const AppDrawer({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          UserAccountsDrawerHeader(
            accountName: Text(user?.name ?? "Guest"),
            accountEmail: Text(user?.email ?? ""),
            currentAccountPicture: CircleAvatar(
              backgroundImage: user?.avatarUrl != null
                  ? NetworkImage(user!.avatarUrl!)
                  : null,
              child: user?.avatarUrl == null
                  ? const Icon(Icons.person, size: 40)
                  : null,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor,
            ),
          ),
          ListTile(
              leading: const Icon(Icons.home),
              title: const Text('HOME'),
              onTap: () {
                Navigator.pop(context);
                onNavigate(0);
              }),
          ListTile(
              leading: const Icon(Icons.message),
              title: const Text('MESSAGES'),
              onTap: () {
                Navigator.pop(context);
                onNavigate(2);
              }),
          ListTile(
              leading: const Icon(Icons.people),
              title: const Text('NETWORK'),
              onTap: () {
                Navigator.pop(context);
                onNavigate(1);
              }),
          ListTile(
              leading: const Icon(Icons.work),
              title: const Text('JOBS'),
              onTap: () {
                Navigator.pop(context);
                onNavigate(3);
              }),
          ListTile(
              leading: const Icon(Icons.person),
              title: const Text('PROFILE'),
              onTap: () {
                Navigator.pop(context);
                onNavigate(4);
              }),
          const Divider(),
          ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('Settings'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const SettingsPage()));
              }),
          ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: () => context.read<AuthProvider>().logout()),
        ],
      ),
    );
  }
}