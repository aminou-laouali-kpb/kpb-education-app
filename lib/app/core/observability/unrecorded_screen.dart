import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

import '../config/app_config.dart';
import '../utils/app_logger.dart';

/// L'enregistrement d'écran de PostHog. Une classe à part : hors d'un téléphone,
/// le SDK ne répond pas, et un test ne verrait rien.
class ScreenRecorder {
  const ScreenRecorder();

  Future<bool> isRecording() => Posthog().isSessionReplayActive();

  Future<void> stop() => Posthog().stopSessionRecording();

  /// Le SDK refuse de lui-même si l'élève a dit non à la mesure, ou si cette
  /// session n'était pas à enregistrer.
  Future<void> resume() => Posthog().startSessionRecording();
}

/// Ce que montre [child] n'est pas enregistré par PostHog : ni l'image, ni la place
/// du doigt.
///
/// POURQUOI. Les enregistrements masquent déjà les textes. Cela ne suffit pas là où
/// l'app promet « Ton choix reste sur ton téléphone » : la largeur d'un nom de pays
/// masqué, la couleur d'un refus et l'endroit touché dans la liste en disent trop.
///
/// L'enregistrement reprend quand [child] a quitté l'écran. Un écran ouvert
/// par-dessus reste donc hors enregistrement lui aussi.
class UnrecordedScreen extends StatefulWidget {
  const UnrecordedScreen({super.key, required this.child});

  final Widget child;

  /// `null` : PostHog n'est pas branché, il n'y a rien à arrêter.
  @visibleForTesting
  static ScreenRecorder? recorder =
      AppConfig.posthogEnabled ? const ScreenRecorder() : null;

  @override
  State<UnrecordedScreen> createState() => _UnrecordedScreenState();
}

class _UnrecordedScreenState extends State<UnrecordedScreen> {
  /// Deux écrans peuvent se superposer : un résultat, une fiche pays, puis un autre
  /// quiz. L'enregistrement attend que le dernier soit parti.
  static int _shown = 0;

  /// PostHog relance l'enregistrement tout seul quand sa configuration arrive enfin
  /// (réseau lent) ou quand la session change (retour dans l'app sur Android). Plus
  /// aucune image ne part alors, mais les touchers, si : dès que le doigt se pose.
  /// D'où une question tous les dixièmes de seconde.
  static Timer? _watch;

  final ScreenRecorder? _recorder = UnrecordedScreen.recorder;

  @override
  void initState() {
    super.initState();
    final recorder = _recorder;
    if (recorder == null || ++_shown > 1) return;
    _send(recorder.stop);
    _watch = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _send(() async {
        // L'écran a pu partir pendant la question.
        if (await recorder.isRecording() && _shown > 0) await recorder.stop();
      });
    });
  }

  @override
  void dispose() {
    final recorder = _recorder;
    if (recorder != null && --_shown == 0) {
      _watch?.cancel();
      _send(recorder.resume);
    }
    super.dispose();
  }

  void _send(Future<void> Function() command) {
    unawaited(command().catchError((Object error, StackTrace stackTrace) =>
        AppLogger.error('UnrecordedScreen',
            error: error, stackTrace: stackTrace, tag: 'analytics')));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
