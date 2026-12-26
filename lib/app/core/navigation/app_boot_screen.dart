import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../services/auth_service.dart';
import '../ui/app_tokens.dart';
import '../../features/auth/account_recovery_screen.dart';
import '../../features/auth/auth_welcome_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/shell/app_root_shell.dart';

/// Resolves the first screen after app bootstrap based on auth/onboarding state.
class AppBootScreen extends StatelessWidget {
  const AppBootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<AppController>(
      builder: (controller) {
        if (controller.hasCompletedOnboarding || controller.isGuestMode) {
          return const AppRootShell();
        }

        // Compte déjà effacé, session encore ouverte (retrait du jeton push,
        // jusqu'à 3 s) : la suite prenait ce compte sans profil pour un
        // nouveau et montrait « Créons ton profil » à l'élève qui part.
        if (controller.isSigningOut) return const _SigningOutView();

        final authService =
            Get.isRegistered<AuthService>() ? Get.find<AuthService>() : null;
        final isAuthenticated = authService?.isLoggedIn ?? false;

        if (!isAuthenticated) {
          return const AuthWelcomeScreen();
        }

        // Connecté, mais le profil n'a pas pu être lu : on ne sait pas si ce
        // compte est déjà rempli. L'onboarding réécrirait le profil serveur.
        if (controller.accountLoadFailed) {
          return const AccountRecoveryScreen();
        }

        return const OnboardingScreen();
      },
    );
  }
}

/// Le temps de fermer la session ; l'appelant de `logout` ouvre ensuite l'écran
/// d'entrée.
class _SigningOutView extends StatelessWidget {
  const _SigningOutView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KpbColors.canvas,
      body: Center(
        child: Semantics(
          liveRegion: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: KpbColors.actionPrimary),
              const SizedBox(height: 16),
              Text(
                'logout_in_progress'.tr,
                style: const TextStyle(
                  color: KpbColors.brandNavy,
                  fontSize: KpbFontSize.md,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
