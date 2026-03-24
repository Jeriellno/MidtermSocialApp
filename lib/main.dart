// main.dart
import 'package:firebase_auth/firebase_auth.dart'
    as firebase_auth; // Use alias to avoid conflict
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:linkedout_v2/core/env.dart';
import 'package:linkedout_v2/features/auth/auth.dart';
import 'package:linkedout_v2/features/auth/login_page.dart';
import 'package:linkedout_v2/features/feed/main_navigation.dart';
import 'package:linkedout_v2/firebase_options.dart';
import 'package:provider/provider.dart';
import 'core/theme.dart';

// The main entry point of the application.
void main() async {
  // Ensure bindings are initialized for async calls
  WidgetsFlutterBinding.ensureInitialized();
  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Print error to console so you can debug why it failed
    debugPrint("Firebase initialization failed: $e");
    // Ipakita ang error sa screen gamit ang Dialog-style UI
    runApp(MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.blueGrey.shade50,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 48, color: Colors.red),
                    const SizedBox(height: 16),
                    const Text("Connection Failed",
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(
                        "Could not connect to Firebase.\nPlease check your internet connection.\n\nError: $e",
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    return;
  }
  // runApp inflates the given widget and attaches it to the screen.
  runApp(const LinkedOutApp());
}

/// A widget that acts as a gatekeeper for authentication.
/// It listens to the authentication state and shows the appropriate screen.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  Widget build(BuildContext context) {
    // Makinig sa AuthProvider para malaman kung may laman na ang currentUser
    final authProvider = context.watch<AuthProvider>();

    return StreamBuilder<firebase_auth.User?>(
      stream: firebase_auth.FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Loading state habang inaalam kung may user
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const FeedSkeleton();
        }

        if (snapshot.hasData) {
          // Kung may Firebase User pero WALA pang local data (authProvider.currentUser),
          // fetch muna natin galing database.
          if (authProvider.currentUser == null) {
            return FutureBuilder<bool>(
              future: context.read<AuthProvider>().fetchUserProfile(),
              builder: (context, profileSnapshot) {
                if (profileSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const FeedSkeleton();
                }
                // After fetch attempt, check the result
                if (profileSnapshot.hasData && profileSnapshot.data == true) {
                  // Success, user profile is loaded.
                  return const MainNavigation(apiKey: Env.geminiApiKey);
                }
                // Failure, or future completed with 'false'.
                return const Scaffold(
                  body: Center(
                      child: Text("Session expired. Please log in again.")),
                );
              },
            );
          }

          // Kung may data na (halimbawa: galing sa kakagawa lang na sign up), diretso na.
          return const MainNavigation(apiKey: Env.geminiApiKey);
        }
        return const LoginPage();
      },
    );
  }
}

/// A skeleton loading screen that mimics the feed layout.
class FeedSkeleton extends StatelessWidget {
  const FeedSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("LinkedOut")),
      body: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Story Bar Skeleton
            SizedBox(
              height: 100,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: 5,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.grey.shade300,
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            // Post Skeleton
            ListView.builder(
              shrinkWrap: true,
              itemCount: 3,
              padding: const EdgeInsets.all(16),
              itemBuilder: (context, index) => Container(
                height: 200,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The root widget of the LinkedOut application.
/// It sets up the overall structure, including theme and routing.
class LinkedOutApp extends StatelessWidget {
  const LinkedOutApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Provides the AuthProvider to the entire widget tree.
    // Any widget below this in the tree can access the authentication state.
    return ChangeNotifierProvider(
      create: (_) => AuthProvider(),
      child: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          // MaterialApp is the root of the app's visual structure.
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'LinkedOut',
            // Defines the light theme for the app.
            theme: LinkedOutTheme.lightTheme,
            // Defines the dark theme for the app.
            darkTheme: LinkedOutTheme.darkTheme,
            // The current theme mode is controlled by the AuthProvider.
            themeMode: auth.themeMode,
            // The initial screen of the app is the AuthGate.
            home: const AuthGate(),
          );
        },
      ),
    );
  }
}
