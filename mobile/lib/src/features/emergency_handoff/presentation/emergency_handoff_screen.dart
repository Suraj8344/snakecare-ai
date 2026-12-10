import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:snakecare_mobile/src/core/audio/wav_audio_player.dart';
import 'package:snakecare_mobile/src/features/emergency_handoff/data/emergency_handoff_repository.dart';
import 'package:snakecare_mobile/src/features/emergency_handoff/domain/emergency_handoff.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

enum _CallerQuestion {
  outOfScope,
  identity,
  location,
  symptoms,
  incidentTime,
  consciousness,
  allergies,
  medicines,
  callback,
  emergencyContact,
  language,
}

String? selectPreferredSpeechLanguage(Iterable<Object?> languages) {
  final available = languages
      .whereType<String>()
      .where((language) => language.trim().isNotEmpty)
      .toList(growable: false);
  if (available.isEmpty) return null;

  for (final preferred in const ['en-IN', 'en-US', 'en-GB']) {
    for (final language in available) {
      if (language.toLowerCase() == preferred.toLowerCase()) return language;
    }
  }
  for (final language in available) {
    if (language.toLowerCase().startsWith('en')) return language;
  }
  return null;
}

class EmergencyHandoffScreen extends ConsumerStatefulWidget {
  const EmergencyHandoffScreen({
    required this.accessToken,
    super.key,
    this.emergencyId,
  });

  final String accessToken;
  final String? emergencyId;

  @override
  ConsumerState<EmergencyHandoffScreen> createState() =>
      _EmergencyHandoffScreenState();
}

class _EmergencyHandoffScreenState
    extends ConsumerState<EmergencyHandoffScreen> {
  late final TextEditingController emergencyId =
      TextEditingController(text: widget.emergencyId);
  late final TextEditingController demoPhone = TextEditingController(
    text: const String.fromEnvironment('DEMO_PHONE_NUMBER'),
  );
  final callerQuestion = TextEditingController();
  final speech = SpeechToText();
  final tts = FlutterTts();
  final consents = <String, bool>{
    'Share verified identity and callback': false,
    'Share emergency location': false,
    'Share symptoms, vitals, and reported consciousness': false,
    'Share Medical Passport summary': false,
    'Send a temporary caller-question transcript to Google Gemini for intent classification':
        false,
  };
  EmergencyHandoff? handoff;
  SimulatedOperatorAnswer? answer;
  VoiceAssistantAnswer? voiceAnswer;
  String selectedQuestion = operatorQuestions.keys.first;
  String? error;
  bool busy = false;
  bool listening = false;
  bool speaking = false;
  bool speechOutputReady = false;
  bool localOfflineAnswer = false;
  int? secondsRemaining;
  Timer? timer;

  bool get allConsented => consents.values.every((value) => value);

  @override
  void initState() {
    super.initState();
    tts.setStartHandler(() {
      if (mounted) setState(() => speaking = true);
    });
    tts.setCompletionHandler(() {
      if (mounted) setState(() => speaking = false);
    });
    tts.setCancelHandler(() {
      if (mounted) setState(() => speaking = false);
    });
    tts.setErrorHandler((_) {
      if (!mounted) return;
      setState(() {
        speaking = false;
        error = kIsWeb
            ? 'Chrome could not play the answer. Check that this tab and Windows are not muted, then press Play spoken answer again.'
            : 'Spoken output is unavailable on this device. The verified answer is shown as text.';
      });
    });
    unawaited(_configureSpeechOutput());
  }

  @override
  void dispose() {
    timer?.cancel();
    unawaited(speech.stop());
    unawaited(tts.stop());
    emergencyId.dispose();
    demoPhone.dispose();
    callerQuestion.dispose();
    super.dispose();
  }

  Future<void> prepare() async {
    if (!allConsented || emergencyId.text.trim().isEmpty) return;
    await _run(() async {
      handoff = await ref.read(emergencyHandoffRepositoryProvider).create(
            widget.accessToken,
            emergencyId: emergencyId.text.trim(),
          );
    });
  }

  Future<void> startCountdown() async {
    if (busy) return;
    final current = handoff;
    if (current == null) return;
    await _run(() async {
      final repository = ref.read(emergencyHandoffRepositoryProvider);
      try {
        handoff = await repository.action(
          widget.accessToken,
          current.id,
          'countdown',
        );
      } on DioException {
        // The first request may have succeeded while its response was lost, or
        // another action may have updated the workflow. Reconcile all failed
        // responses (including a browser-masked 500/CORS failure) before
        // deciding that the countdown actually failed.
        await Future<void>.delayed(const Duration(milliseconds: 250));
        try {
          handoff = await repository.get(widget.accessToken, current.id);
        } on DioException {
          rethrow;
        }
        if (handoff!.status != 'countdown_active' &&
            handoff!.status != 'simulation_active') {
          rethrow;
        }
      }
      if (handoff!.status == 'simulation_active') return;
      secondsRemaining = handoff!.countdownSeconds;
      timer?.cancel();
      timer = Timer.periodic(const Duration(seconds: 1), (ticker) {
        if (!mounted) return;
        final next = (secondsRemaining ?? 1) - 1;
        setState(() => secondsRemaining = next);
        if (next <= 0) {
          ticker.cancel();
          unawaited(recordNoResponse());
        }
      });
    });
  }

  Future<void> recordNoResponse() async {
    final current = handoff;
    if (current == null || current.status != 'countdown_active') return;
    await _run(() async {
      final repository = ref.read(emergencyHandoffRepositoryProvider);
      try {
        handoff = await repository.action(
          widget.accessToken,
          current.id,
          'no-response',
        );
      } on DioException {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        try {
          handoff = await repository.get(widget.accessToken, current.id);
        } on DioException {
          rethrow;
        }
        if (handoff!.status != 'simulation_active') rethrow;
      }
    });
  }

  Future<void> cancel() async {
    final current = handoff;
    if (current == null) return;
    timer?.cancel();
    await _run(() async {
      handoff = await ref.read(emergencyHandoffRepositoryProvider).action(
            widget.accessToken,
            current.id,
            'cancel',
          );
      secondsRemaining = null;
    });
  }

  Future<void> askQuestion() async {
    final current = handoff;
    if (current == null) return;
    timer?.cancel();
    await _run(() async {
      answer = await ref.read(emergencyHandoffRepositoryProvider).simulate(
            widget.accessToken,
            current.id,
            selectedQuestion,
          );
    });
  }

  Future<void> toggleListening() async {
    if (kIsWeb) {
      setState(() => error =
          'On-device caller-question listening is available in the Android/iOS app. Type a question here in the browser.');
      return;
    }
    if (listening) {
      await speech.stop();
      if (mounted) setState(() => listening = false);
      return;
    }
    try {
    final available = await speech.initialize(
      onStatus: (status) {
        if (mounted && (status == 'done' || status == 'notListening')) {
          setState(() => listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() {
          listening = false;
          error = 'On-device speech recognition is unavailable. Install the offline ${_voiceLocale()} speech pack or type the question.';
        });
      },
    );
    if (!available || !mounted) {
      setState(() {
        error =
            'Microphone speech recognition is unavailable. Type the caller question instead.';
      });
      return;
    }
    setState(() {
      listening = true;
      error = null;
    });
    await speech.listen(
      localeId: _voiceLocale(),
      listenOptions: SpeechListenOptions(
        onDevice: true,
        listenMode: ListenMode.dictation,
        partialResults: true,
      ),
      onResult: (result) {
        callerQuestion.text = result.recognizedWords;
        callerQuestion.selection = TextSelection.collapsed(
          offset: callerQuestion.text.length,
        );
        if (mounted) setState(() {});
      },
    );
    } catch (_) {
      if (mounted) setState(() {
        listening = false;
        error = 'Could not start on-device speech recognition. Install the offline ${_voiceLocale()} speech pack or type the question.';
      });
    }
  }

  Future<void> askGemini() async {
    final current = handoff;
    final transcript = callerQuestion.text.trim();
    if (current == null || transcript.length < 2) return;
    await speech.stop();
    if (mounted) setState(() => listening = false);
    localOfflineAnswer = false;
    await _run(() async {
      voiceAnswer = await ref
          .read(emergencyHandoffRepositoryProvider)
          .askVoiceAssistant(widget.accessToken, current.id, transcript);
      answer = voiceAnswer;
    });
    // Browsers permit speech most reliably when it starts directly from a
    // user gesture. The network request above consumes that gesture, so web
    // users explicitly press the playback button once the answer is ready.
    if (!kIsWeb && voiceAnswer != null && error == null) await speakAnswer();
  }

  String _voiceLocale() {
    final language = Localizations.localeOf(context).languageCode;
    return switch (language) {
      'hi' => 'hi-IN',
      'mr' => 'mr-IN',
      _ => 'en-IN',
    };
  }

  Future<void> answerOfflineCaller() async {
    final current = handoff;
    final transcript = callerQuestion.text.trim().toLowerCase();
    if (current == null || transcript.isEmpty) return;

    final intents = <_CallerQuestion, RegExp>{
      _CallerQuestion.identity: RegExp(r'patient name|who is the patient|name|मरीज का नाम|रुग्णाचे नाव|नाव काय'),
      _CallerQuestion.location: RegExp(r'where|location|address|कहां|कहाँ|स्थान|पत्ता|कुठे'),
      _CallerQuestion.symptoms: RegExp(r'symptom|what happened|लक्षण|तक्रार|काय झाले'),
      _CallerQuestion.incidentTime: RegExp(r'when|time|कब|कधी|वेळ'),
      _CallerQuestion.consciousness: RegExp(r'conscious|awake|होश|शुद्ध|जागे'),
      _CallerQuestion.allergies: RegExp(r'allerg|reaction|एलर्जी|अॅलर्जी|ऍलर्जी'),
      _CallerQuestion.medicines: RegExp(r'medicine|medication|drug|दवा|औषध'),
      _CallerQuestion.callback: RegExp(r'callback|phone number|contact number|फोन नंबर|दूरध्वनी'),
      _CallerQuestion.emergencyContact: RegExp(r'emergency contact|परिजन|आपत्कालीन संपर्क|आपत्कालीन संपर्क'),
      _CallerQuestion.language: RegExp(r'preferred language|which language|भाषा|कोणती भाषा'),
    };
    final matches = intents.entries
        .where((entry) => entry.value.hasMatch(transcript));
    final intent = matches.isEmpty ? null : matches.first.key;
    final language = Localizations.localeOf(context).languageCode;
    final hindi = language == 'hi';
    final marathi = language == 'mr';
    if (intent == null) {
      answer = SimulatedOperatorAnswer(
        question: _CallerQuestion.outOfScope.name,
        answer: hindi
            ? 'यह ऑफलाइन सहायक केवल सहेजे गए सारांश के सीमित प्रश्नों का उत्तर दे सकता है। अन्य जानकारी के लिए मरीज या चिकित्सक से पूछें।'
            : marathi
                ? 'हा ऑफलाइन सहाय्यक साठवलेल्या सारांशातील मर्यादित प्रश्नांचीच उत्तरे देऊ शकतो. इतर माहितीसाठी रुग्ण किंवा डॉक्टरांना विचारा.'
                : 'This offline helper can answer only allow-listed questions from the saved snapshot. Ask the patient or a clinician for anything else.',
        source: 'offline_allow_list',
        missing: true,
        simulationOnly: true,
      );
      voiceAnswer = null;
      localOfflineAnswer = true;
      if (mounted) setState(() => error = null);
      return;
    }
    final summary = current.structuredSummary;
    final section = switch (intent) {
      _CallerQuestion.identity || _CallerQuestion.callback => 'identity',
      _CallerQuestion.location ||
      _CallerQuestion.symptoms ||
      _CallerQuestion.incidentTime ||
      _CallerQuestion.consciousness => 'emergency',
      _ => 'medical_passport',
    };
    final fieldName = switch (intent) {
      _CallerQuestion.identity => 'name',
      _CallerQuestion.callback => 'callback',
      _CallerQuestion.location => 'location',
      _CallerQuestion.symptoms => 'symptoms',
      _CallerQuestion.incidentTime => 'occurred_at',
      _CallerQuestion.consciousness => 'consciousness',
      _CallerQuestion.allergies => 'allergies',
      _CallerQuestion.medicines => 'medicines',
      _CallerQuestion.emergencyContact => 'emergency_contact',
      _CallerQuestion.language => 'preferred_language',
      _CallerQuestion.outOfScope => '',
    };
    final data = summary[section] is Map
        ? Map<String, dynamic>.from(summary[section] as Map)
        : const <String, dynamic>{};
    final field = data[fieldName] is Map
        ? Map<String, dynamic>.from(data[fieldName] as Map)
        : const <String, dynamic>{};
    final labels = <_CallerQuestion, String>{
      _CallerQuestion.identity: hindi ? 'मरीज का नाम' : marathi ? 'रुग्णाचे नाव' : 'Patient name',
      _CallerQuestion.location: hindi ? 'आपातकालीन स्थान' : marathi ? 'आपत्कालीन ठिकाण' : 'Emergency location',
      _CallerQuestion.symptoms: hindi ? 'बताए गए लक्षण' : marathi ? 'नोंदवलेली लक्षणे' : 'Reported symptoms',
      _CallerQuestion.incidentTime: hindi ? 'घटना का समय' : marathi ? 'घटनेची वेळ' : 'Incident time',
      _CallerQuestion.consciousness: hindi ? 'बताई गई चेतना की स्थिति' : marathi ? 'नोंदवलेली शुद्धीची स्थिती' : 'Reported consciousness',
      _CallerQuestion.allergies: hindi ? 'दर्ज एलर्जी' : marathi ? 'नोंदवलेल्या अॅलर्जी' : 'Recorded allergies',
      _CallerQuestion.medicines: hindi ? 'वर्तमान दवाइयां' : marathi ? 'सध्याची औषधे' : 'Current medicines',
      _CallerQuestion.callback: hindi ? 'वापस कॉल करने का नंबर' : marathi ? 'परत संपर्क क्रमांक' : 'Callback number',
      _CallerQuestion.emergencyContact: hindi ? 'आपातकालीन संपर्क' : marathi ? 'आपत्कालीन संपर्क' : 'Emergency contact',
      _CallerQuestion.language: hindi ? 'पसंदीदा भाषा' : marathi ? 'पसंतीची भाषा' : 'Preferred language',
      _CallerQuestion.outOfScope: hindi ? 'अनुरोध' : marathi ? 'विनंती' : 'Request',
    };
    final missing = field['missing'] != false || field['value'] == null;
    final value = field['value'];
    String rendered;
    if (missing) {
      rendered = hindi
          ? 'सहेजे गए सारांश में ${labels[intent]} दर्ज नहीं है।'
          : marathi
              ? 'साठवलेल्या सारांशात ${labels[intent]} नोंदवलेले नाही.'
              : '${labels[intent]} is not recorded in the saved snapshot.';
    } else if (intent == _CallerQuestion.location && value is Map) {
      final location = Map<String, dynamic>.from(value);
      rendered = location['label'] is String && (location['label'] as String).isNotEmpty
          ? '${hindi ? 'निकटतम स्थान' : marathi ? 'जवळचे ठिकाण' : 'Nearest place'}: ${location['label']}; ${hindi ? 'निर्देशांक' : marathi ? 'निर्देशांक' : 'coordinates'}: ${location['latitude']}, ${location['longitude']}'
          : '${hindi ? 'निर्देशांक' : marathi ? 'निर्देशांक' : 'Coordinates'}: ${location['latitude']}, ${location['longitude']}; ${hindi ? 'निकटतम स्थान उपलब्ध नहीं है।' : marathi ? 'जवळचे ठिकाण उपलब्ध नाही.' : 'nearest place is unavailable.'}';
    } else {
      rendered = '${labels[intent]}: ${value is List ? value.join(', ') : value}';
    }
    answer = SimulatedOperatorAnswer(
      question: intent.name,
      answer: rendered,
      source: field['source'] as String? ?? 'patient-consented snapshot',
      missing: missing,
      simulationOnly: true,
    );
    voiceAnswer = null;
    localOfflineAnswer = true;
    if (mounted) setState(() => error = null);
  }

  Future<void> _configureSpeechOutput() async {
    try {
      final rawLanguages = await tts.getLanguages;
      final languages =
          rawLanguages is Iterable<Object?> ? rawLanguages : const <Object?>[];
      final language = selectPreferredSpeechLanguage(languages);
      if (language != null) await tts.setLanguage(language);
      await tts.setSpeechRate(0.45);
      await tts.setVolume(1.0);
      await tts.setPitch(1.0);
      // flutter_tts 4.2.5 can leave the web completion future unresolved when
      // Chrome rejects an utterance. Event handlers track web playback.
      await tts.awaitSpeakCompletion(!kIsWeb);
      if (mounted) setState(() => speechOutputReady = true);
    } catch (_) {
      if (mounted) setState(() => speechOutputReady = false);
    }
  }

  Future<void> speakAnswer() async {
    final text = voiceAnswer?.answer ?? answer?.answer;
    if (text == null || text.isEmpty) return;
    if (localOfflineAnswer) {
      await _speakLocalAnswer(text);
      return;
    }
    if (kIsWeb) {
      if (mounted) {
        setState(() {
          speaking = true;
          error = null;
        });
      }
      final spoken = await speakTextInBrowser(text);
      if (mounted) {
        setState(() {
          speaking = false;
          if (!spoken) {
            error =
                'Chrome could not start speech. Allow sound for localhost and press Play spoken answer again.';
          }
        });
      }
      return;
    }
    final cloudAudio = voiceAnswer?.audioBase64;
    if (cloudAudio != null && cloudAudio.isNotEmpty) {
      if (mounted) {
        setState(() {
          speaking = true;
          error = null;
        });
      }
      final played = await playWavBase64(cloudAudio);
      if (mounted) setState(() => speaking = false);
      if (played) return;
    }
    if (!speechOutputReady && !kIsWeb) {
      await _configureSpeechOutput();
      if (!speechOutputReady) {
        if (mounted) {
          setState(() {
            error =
                'Spoken output is not ready. Check the browser audio permission and try again.';
          });
        }
        return;
      }
    }
    try {
      if (!kIsWeb) await tts.stop();
      if (mounted) {
        setState(() {
          speaking = true;
          error = null;
        });
      }
      await tts.speak(text);
      if (!kIsWeb && mounted) setState(() => speaking = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          speaking = false;
          error = kIsWeb
              ? 'Secure audio and browser speech could not play. Allow sound for localhost, check the Windows volume mixer, and try again.'
              : 'Spoken output is unavailable. Check device sound, then try again.';
        });
      }
    }
  }

  Future<void> _speakLocalAnswer(String text) async {
    if (kIsWeb) {
      if (mounted) {
        setState(() => error =
            'Local speech output is available in the Android/iOS app, not in this browser rehearsal.');
      }
      return;
    }
    try {
      final locale = _voiceLocale().toLowerCase();
      final voices = (await tts.getVoices as List<dynamic>)
          .whereType<Map>()
          .map((voice) => Map<String, dynamic>.from(voice))
          .where((voice) =>
              (voice['locale'] as String? ?? '')
                  .toLowerCase()
                  .startsWith(locale.substring(0, 2)) &&
              voice['network_required']?.toString() != '1')
          .toList();
      if (voices.isEmpty) {
        throw StateError('No local TTS voice installed for $locale');
      }
      final voice = voices.firstWhere(
        (item) => (item['locale'] as String? ?? '').toLowerCase() == locale,
        orElse: () => voices.first,
      );
      await tts.setVoice({
        'name': voice['name'].toString(),
        'locale': voice['locale'].toString(),
      });
      await tts.setSpeechRate(0.42);
      await tts.awaitSpeakCompletion(true);
      await tts.speak(text);
    } catch (_) {
      if (mounted) setState(() {
        error = 'No local speech voice for ${_voiceLocale()} is installed. Read the answer on screen or install an offline device voice pack.';
      });
    }
  }

  Future<void> call112() async {
    final current = handoff;
    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: 'tel', path: '112'));
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dialler unavailable. Dial 112 manually now.'),
        ),
      );
    }
    if (current != null) {
      unawaited(_recordCallIntent(current.id));
    }
  }

  Future<void> _recordCallIntent(String handoffId) async {
    try {
      final updated = await ref
          .read(emergencyHandoffRepositoryProvider)
          .action(widget.accessToken, handoffId, 'manual-call-intent');
      if (mounted) setState(() => handoff = updated);
    } catch (_) {
      // Rehearsal logging must never delay or block the phone dialler.
    }
  }

  Future<void> callDemoNumber() async {
    final number = demoPhone.text.replaceAll(RegExp(r'[^+0-9]'), '');
    if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(number)) {
      setState(() => error =
          'Enter a valid demo phone number. This field is not saved to the project.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Open demo call?'),
        content: Text(
          'This opens your phone dialler for $number. It is a presentation demo and does not contact 112 or ERSS.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Open demo dialler'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final opened = await launchUrl(Uri(scheme: 'tel', path: number));
      if (!opened && mounted) {
        setState(() => error = 'Dialler unavailable. No call was placed.');
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Dialler unavailable. No call was placed.');
    }
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await operation();
    } catch (exception) {
      error = _errorMessage(exception);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _errorMessage(Object exception) {
    if (exception is DioException) {
      final data = exception.response?.data;
      if (exception.response?.statusCode == 409) {
        return 'This rehearsal has already moved to another step. Return and prepare a new rehearsal if needed.';
      }
      if (data is Map && data['detail'] is String) {
        return data['detail'] as String;
      }
    }
    return 'Unable to update the rehearsal. Please try again.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('112 Emergency Handoff')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'REHEARSAL ONLY — this screen does not contact ERSS or dispatch help. The separate Call 112 button opens the real 112 dialler only when pressed. Do not wait for this rehearsal in an emergency.',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('manual_call_112'),
                onPressed: call112,
                icon: const Icon(Icons.call),
                label: const Text('Call 112 now (opens dialler)'),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Presentation demo call',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      const Text(
                        'Separate from emergency calling. Opens the dialler for an authorized demo number only; it never pretends to call 112. Type the number here to keep it out of source files. A number supplied with DEMO_PHONE_NUMBER is included in that demo build.',
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: demoPhone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Demo phone number',
                          hintText: 'Enter at runtime or set DEMO_PHONE_NUMBER',
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const Key('demo_call_number'),
                        onPressed: callDemoNumber,
                        icon: const Icon(Icons.phone_forwarded_outlined),
                        label: const Text('Open demo dialler (not 112)'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (handoff == null)
                _consentForm(context)
              else
                _handoffBody(context),
              if (busy) ...[
                const SizedBox(height: 16),
                const Center(child: CircularProgressIndicator()),
              ],
              if (error != null) ...[
                const SizedBox(height: 16),
                Text(
                  error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
        ),
      );

  Widget _consentForm(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Prepare a handoff rehearsal',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Complete a Snakebite Emergency assessment first, then use its Emergency ID. Nothing is sent outside SnakeCare.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: emergencyId,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Snakebite Emergency ID',
              prefixIcon: Icon(Icons.emergency_share_outlined),
            ),
          ),
          const SizedBox(height: 12),
          ...consents.keys.map(
            (label) => CheckboxListTile(
              value: consents[label],
              title: Text(label),
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (value) =>
                  setState(() => consents[label] = value ?? false),
            ),
          ),
          const Text(
            'Real call recording and transcription are not enabled. Consent can be cancelled before the rehearsal starts.',
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('prepare_handoff'),
            onPressed:
                allConsented && emergencyId.text.trim().isNotEmpty && !busy
                    ? prepare
                    : null,
            child: const Text('Prepare simulation'),
          ),
        ],
      );

  Widget _handoffBody(BuildContext context) {
    final current = handoff!;
    final canStartCountdown = current.status == 'prepared' ||
        current.status == 'manual_call_requested';
    if (current.status == 'cancelled') {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('Handoff cancelled. No external service was contacted.'),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Consented summary ready',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text('Emergency ID: ${current.emergencyId}'),
        Text('State: ${current.status} • Response: ${current.responseStatus}'),
        const Text(
          'Every answer is source-labelled; missing information stays unknown.',
        ),
        const SizedBox(height: 16),
        if (canStartCountdown) ...[
          FilledButton.icon(
            onPressed: busy ? null : startCountdown,
            icon: const Icon(Icons.timer_outlined),
            label: const Text('Start 15-second rehearsal countdown'),
          ),
          TextButton(
            onPressed: cancel,
            child: const Text('Cancel and revoke consent'),
          ),
        ],
        if (current.status == 'countdown_active') ...[
          Text(
            '${secondsRemaining ?? current.countdownSeconds}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displayMedium,
          ),
          const Text(
            'If the timer ends, SnakeCare records “no response”; it does not infer unconsciousness and does not make a call.',
            textAlign: TextAlign.center,
          ),
          TextButton(onPressed: cancel, child: const Text('Cancel countdown')),
        ],
        if (!canStartCountdown) ...[
          const SizedBox(height: 20),
          const Divider(),
          Text(
            'Mock 112 operator',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text('This is a local rehearsal. No operator is connected.'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Gemini voice rehearsal',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Text(
                    'With your consent, the temporary question transcript is sent to Google Gemini for intent classification only. SnakeCare builds the answer from consented facts and never lets AI invent medical information.',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Supported questions: patient name, emergency location, reported symptoms, incident time, consciousness, allergies, medicines, callback number, emergency contact, and preferred language.',
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'This is a rehearsal, not an ERSS connection. The app cannot receive normal phone-call audio. With consent, use speakerphone and tap Listen; recognition is requested on-device.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('voice_question'),
                    controller: callerQuestion,
                    minLines: 1,
                    maxLines: 3,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Caller question transcript',
                      hintText: 'For example: Where is the emergency?',
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('voice_listen'),
                    onPressed: busy ? null : toggleListening,
                    icon: Icon(listening ? Icons.stop : Icons.mic_none),
                    label: Text(
                      listening
                          ? 'Stop listening'
                          : 'Listen to caller question',
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const Key('ask_gemini'),
                    onPressed: !busy && callerQuestion.text.trim().length >= 2
                        ? askGemini
                        : null,
                    icon: const Icon(Icons.psychology_alt_outlined),
                    label: const Text('Classify with Gemini and answer'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('answer_offline_snapshot'),
                    onPressed: busy ? null : answerOfflineCaller,
                    icon: const Icon(Icons.offline_bolt_outlined),
                    label: const Text('Answer from local snapshot (offline)'),
                  ),
                  if (voiceAnswer != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      voiceAnswer!.answer,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text('Source: ${voiceAnswer!.source}'),
                    Text(
                      'Recognized intent: ${voiceAnswer!.question} '
                      '(${(voiceAnswer!.confidence * 100).round()}% confidence)',
                    ),
                    const Text(
                      'AI classified the question; AI did not generate the medical facts.',
                    ),
                    TextButton.icon(
                      key: const Key('speak_voice_answer'),
                      onPressed: speaking ? null : speakAnswer,
                      icon: Icon(speaking ? Icons.volume_off : Icons.volume_up),
                      label: Text(
                        speaking
                            ? 'Speaking...'
                            : kIsWeb
                                ? 'Play secure spoken answer'
                                : 'Speak answer again',
                      ),
                    ),
                    if (kIsWeb)
                      const Text(
                        'Chrome requires this tap before it can play speech.',
                        textAlign: TextAlign.center,
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: selectedQuestion,
            decoration: const InputDecoration(labelText: 'Simulated question'),
            items: operatorQuestions.entries
                .map(
                  (entry) => DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => selectedQuestion = value!),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: busy ? null : askQuestion,
            icon: const Icon(Icons.record_voice_over_outlined),
            label: const Text('Rehearse answer'),
          ),
          if (answer != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(answer!.answer),
                    const SizedBox(height: 8),
                    Text('Source: ${answer!.source}'),
                    const Text('Simulation only — not sent to 112 or ERSS.'),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}
