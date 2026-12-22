import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';

/// "Say a salon or a service" bottom sheet. Returns the recognised text, or
/// null if nothing was said, the user closed it, or speech isn't available.
Future<String?> showVoiceSearch(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: HomeDesignTokens.surface,
    isDismissible: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(HomeDesignTokens.sheetTopRadius),
      ),
    ),
    builder: (_) => const _VoiceSearchSheet(),
  );
}

class _VoiceSearchSheet extends StatefulWidget {
  const _VoiceSearchSheet();

  @override
  State<_VoiceSearchSheet> createState() => _VoiceSearchSheetState();
}

class _VoiceSearchSheetState extends State<_VoiceSearchSheet> {
  final SpeechToText _speech = SpeechToText();
  String _heard = '';
  String? _error;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final ok = await _speech.initialize(
        onError: (e) {
          if (!mounted) return;
          setState(() {
            _listening = false;
            _error = "Couldn't hear that. Tap the mic to try again.";
          });
        },
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            setState(() => _listening = false);
            if (_heard.trim().isNotEmpty) {
              Navigator.of(context).pop(_heard.trim());
            }
          }
        },
      );
      if (!mounted) return;
      if (!ok) {
        setState(() => _error = 'Voice search isn\'t available. Allow microphone access in Settings.');
        return;
      }
      setState(() {
        _listening = true;
        _error = null;
      });
      await _speech.listen(
        onResult: (r) {
          if (!mounted) return;
          setState(() => _heard = r.recognizedWords);
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          listenFor: const Duration(seconds: 10),
          pauseFor: const Duration(seconds: 2),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Voice search isn\'t available on this device.');
      }
    }
  }

  @override
  void dispose() {
    unawaited(_speech.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _listening ? 'Listening…' : 'Search by voice',
              style: GoogleFonts.inter(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: HomeDesignTokens.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _error ?? (_heard.isEmpty ? 'Say a salon or a service, like "haircut"' : _heard),
              key: const Key('voice_text'),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: _error != null
                    ? const Color(0xFFB45309)
                    : HomeDesignTokens.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            GestureDetector(
              key: const Key('voice_mic'),
              onTap: _listening ? null : _start,
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _listening
                      ? HomeDesignTokens.accentBlue
                      : HomeDesignTokens.accentBlueBg,
                ),
                child: Icon(
                  Icons.mic_rounded,
                  size: 32,
                  color: _listening ? Colors.white : HomeDesignTokens.accentBlue,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
