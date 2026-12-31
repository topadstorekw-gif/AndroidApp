import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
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

  /// النتيجة النهائية توصل بعد توقف الاستماع بلحظة: ننتظرها، وإذا تأخرت نبحث بالكلام الذي وصل
  Timer? _late;
  bool _closed = false;
  ModalRoute<Object?>? _route;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  /// يسكّر النافذة مرة واحدة فقط (وليس الصفحة التي تحتها إذا كانت النافذة تتسكر الآن)
  void _finish(String text) {
    if (_closed || !mounted || !(_route?.isCurrent ?? true)) return;
    _closed = true;
    _late?.cancel();
    Navigator.pop(context, text);
  }

  /// انتهى الاستماع ولا توجد نتيجة نهائية: الكلام الذي وصل، أو «لم أسمع شيئاً»
  void _giveUp() {
    if (!mounted || _closed) return;
    if (_text.isNotEmpty) return _finish(_text);
    _late?.cancel();
    setState(() {
      _listening = false;
      _error ??= tr('لم أسمع شيئاً. اضغط على الميكروفون وجرّب مرة ثانية.');
    });
  }

  /// المكتبة نفسها ترسل آخر كلام كنتيجة نهائية بعد ثانيتين من stop، فننتظر أكثر منها بقليل
  void _waitFinal() {
    if (!mounted || _closed) return;
    setState(() => _listening = false);
    if (!(_late?.isActive ?? false)) _late = Timer(const Duration(milliseconds: 2300), _giveUp);
  }

  void _stop() {
    _stt.stop();
    _waitFinal();
  }

  void _onError(SpeechRecognitionError e) {
    if (!mounted || _closed) return;
    if (_text.isNotEmpty) return _finish(_text);
    _late?.cancel();
    setState(() {
      _listening = false;
      _error = e.errorMsg.contains('no_match') || e.errorMsg.contains('speech_timeout')
          ? tr('لم أسمع شيئاً. اضغط على الميكروفون وجرّب مرة ثانية.')
          : tr('تعذّر التعرف على الصوت. حاول مرة أخرى.');
    });
  }

  void _onStatus(String s) {
    if (!mounted || _closed) return;
    if (!_listening && _late == null) return; // من نافذة سابقة قبل ما يبدأ الاستماع هنا
    if (_error != null) return;
    if (s == SpeechToText.listeningStatus) {
      _late?.cancel();
      if (!_listening) setState(() => _listening = true);
    }
    if (s == SpeechToText.notListeningStatus) _waitFinal();
    if (s == SpeechToText.doneStatus) _giveUp();
  }

  Future<void> _start() async {
    _late?.cancel();
    _late = null;
    setState(() {
      _error = null;
      _text = '';
    });
    try {
      final ok = await _stt.initialize(onError: _onError, onStatus: _onStatus);
      if (!mounted) return;
      // المكتبة تتجاهل المستمعين الجدد بعد أول تشغيل، فنربطها بهذه النافذة كل مرة
      _stt
        ..errorListener = _onError
        ..statusListener = _onStatus;
      if (!ok) {
        setState(() => _error = tr('البحث الصوتي غير متاح. اسمح للتطبيق باستخدام الميكروفون من إعدادات الجوال.'));
        return;
      }
      // العربية: لهجة الجهاز العربية إن وُجدت، وإلا العربية السعودية
      final locales = await _stt.locales();
      if (!mounted) return;
      final ar = locales.where((l) => l.localeId.toLowerCase().startsWith('ar')).toList();
      final locale = ar.isEmpty
          ? 'ar-SA'
          : (ar.where((l) => l.localeId.contains('KW')).firstOrNull ?? ar.first).localeId;
      setState(() => _listening = true);
      await _stt.listen(
        onResult: (r) {
          if (!mounted || _closed) return;
          setState(() {
            if (r.recognizedWords.isNotEmpty) _text = r.recognizedWords;
          });
          if (r.finalResult) _giveUp();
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
    _late?.cancel();
    _pulse.dispose();
    // نافذة جديدة انفتحت قبل ما تختفي هذه: الاستماع صار لها
    if (_stt.statusListener == _onStatus) {
      _stt
        ..errorListener = null
        ..statusListener = null
        ..cancel();
    }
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
              onTap: _listening ? _stop : _start,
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
