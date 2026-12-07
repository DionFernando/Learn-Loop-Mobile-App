import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../services/auth_service.dart';
import '../../../services/data_service.dart';
import '../../home/screens/home_screen.dart';
import 'login_screen.dart';

/// Shows the home screen when signed in, otherwise the login screen.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();

    return StreamBuilder<User?>(
      stream: auth.userChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user != null) {
          // Not const: passing the user makes the screen rebuild when the
          // profile changes (e.g. the display name is saved after sign-up).
          return HomeScreen(user: user, data: DataService(uid: user.uid));
        }
        return const LoginScreen();
      },
    );
  }
}
