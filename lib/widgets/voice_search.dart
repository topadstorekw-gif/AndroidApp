import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../core/i18n.dart';
import '../core/theme.dart';

/// البحث الصوتي 🎤: نافذة «تكلّم الآن» تحوّل الكلام العربي إلى نص (خدمة التعرف على الكلام في الجوال)
Future<String?> listenForSearch(BuildContext context) => showModalBottomSheet<String>(
  context: context,
  backgroundColor: AppColors.card,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
  builder: (_) => const _VoiceSheet(),
);

/// زر الميكروفون
class VoiceSearchButton extends StatelessWidget {
  const VoiceSearchButton({super.key, required this.onText, this.color});

  final ValueChanged<String> onText;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tr('البحث بالصوت'),
    icon: Icon(Icons.mic_none_rounded, color: color),
    onPressed: () async {
      final t = await listenForSearch(context);
      if (t != null && t.trim().isNotEmpty) onText(t.trim());
    },
  );
}

class _VoiceSheet extends StatefulWidget {
  const _VoiceSheet();

  @override
  State<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<_VoiceSheet> with SingleTickerProviderStateMixin {
  static final _stt = SpeechToText();
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  String _text = '';
  String? _error;
  bool _listening = false;
  double _level = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _error = null;
      _text = '';
    });
    try {
      final ok = await _stt.initialize(
        onError: (e) {
          if (!mounted) return;
          setState(() {
            _listening = false;
            _error = e.errorMsg.contains('no_match') || e.errorMsg.contains('speech_timeout')
                ? tr('لم أسمع شيئاً. اضغط على الميكروفون وجرّب مرة ثانية.')
                : tr('تعذّر التعرف على الصوت. حاول مرة أخرى.');
          });
        },
        onStatus: (s) {
          if (!mounted) return;
          if (s == 'done' || s == 'notListening') {
            setState(() => _listening = false);
            if (_text.isNotEmpty && _error == null) Navigator.pop(context, _text);
          }
        },
      );
      if (!ok) {
        if (mounted) {
          setState(() => _error = tr('البحث الصوتي غير متاح. اسمح للتطبيق باستخدام الميكروفون من إعدادات الجوال.'));
        }
        return;
      }
      // العربية: لهجة الجهاز العربية إن وُجدت، وإلا العربية السعودية
      final locales = await _stt.locales();
      final ar = locales.where((l) => l.localeId.toLowerCase().startsWith('ar')).toList();
      final locale = ar.isEmpty
          ? 'ar-SA'
          : (ar.where((l) => l.localeId.contains('KW')).firstOrNull ?? ar.first).localeId;
      setState(() => _listening = true);
      await _stt.listen(
        onResult: (r) {
          if (!mounted) return;
          setState(() => _text = r.recognizedWords);
          if (r.finalResult && _text.isNotEmpty) Navigator.pop(context, _text);
        },
        onSoundLevelChange: (l) {
          if (mounted) setState(() => _level = l.clamp(0, 10) / 10);
        },
        listenOptions: SpeechListenOptions(
          localeId: locale,
          listenFor: const Duration(seconds: 12),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: true,
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _error = tr('البحث الصوتي غير متاح على هذا الجهاز.'));
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _stt.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            textAlign: TextAlign.center,
            _error != null ? tr('البحث بالصوت') : (_listening ? tr('تكلّم الآن…') : tr('جاري التجهيز…')),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            tr('قل اسم المنتج، مثل: «سماعة بلوتوث»'),
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 22),
          Center(
            child: GestureDetector(
              onTap: _listening ? () => _stt.stop() : _start,
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (_, _) {
                  final grow = _listening ? 10 + _pulse.value * 10 + _level * 18 : 0.0;
                  return Container(
                    width: 84 + grow,
                    height: 84 + grow,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (_listening ? AppColors.orange : AppColors.border).withValues(alpha: 0.25),
                    ),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _listening ? AppColors.orange : AppColors.nav,
                      ),
                      child: const Icon(Icons.mic_rounded, color: Colors.white, size: 36),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (_error != null)
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.sale, height: 1.5),
            )
          else
            Text(
              _text.isEmpty ? ' ' : '«$_text»',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
        ],
      ),
    ),
  );
}
