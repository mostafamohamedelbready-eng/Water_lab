import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() {
  runApp(const WaterLabApp());
}

class WaterLabApp extends StatelessWidget {
  const WaterLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'معمل مياه الشرب',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0277BD)),
        useMaterial3: true,
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: SamplesHomePage(),
      ),
    );
  }
}

class WaterSample {
  final String id;
  final String sampleCode;
  final String location;
  final String turbidity;
  final String freeChlorine;
  final String ph;
  final String notes;
  final DateTime createdAt;

  WaterSample({
    required this.id,
    required this.sampleCode,
    required this.location,
    required this.turbidity,
    required this.freeChlorine,
    required this.ph,
    required this.notes,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'sampleCode': sampleCode,
        'location': location,
        'turbidity': turbidity,
        'freeChlorine': freeChlorine,
        'ph': ph,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
      };

  factory WaterSample.fromJson(Map<String, dynamic> json) => WaterSample(
        id: json['id'],
        sampleCode: json['sampleCode'],
        location: json['location'],
        turbidity: json['turbidity'] ?? '',
        freeChlorine: json['freeChlorine'] ?? '',
        ph: json['ph'] ?? '',
        notes: json['notes'] ?? '',
        createdAt: DateTime.parse(json['createdAt']),
      );
}

class SamplesHomePage extends StatefulWidget {
  const SamplesHomePage({super.key});

  @override
  State<SamplesHomePage> createState() => _SamplesHomePageState();
}

class _SamplesHomePageState extends State<SamplesHomePage> {
  static const _storageKey = 'water_samples_v1';
  List<WaterSample> _samples = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSamples();
  }

  Future<void> _loadSamples() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_storageKey) ?? [];
    final loaded = raw
        .map((item) => WaterSample.fromJson(jsonDecode(item) as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    setState(() {
      _samples = loaded;
      _loading = false;
    });
  }

  Future<void> _saveSamples() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = _samples.map((s) => jsonEncode(s.toJson())).toList();
    await prefs.setStringList(_storageKey, raw);
  }

  void _openAddSampleSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: AddSampleSheet(
          nextNumber: _samples.length + 1,
          onSave: (sample) async {
            setState(() => _samples.insert(0, sample));
            await _saveSamples();
          },
        ),
      ),
    );
  }

  Future<void> _deleteSample(String id) async {
    setState(() => _samples.removeWhere((s) => s.id == id));
    await _saveSamples();
  }

  int get _todayCount {
    final now = DateTime.now();
    return _samples
        .where((s) =>
            s.createdAt.year == now.year &&
            s.createdAt.month == now.month &&
            s.createdAt.day == now.day)
        .length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('سجل عينات المياه'),
        backgroundColor: const Color(0xFF0277BD),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSampleSheet,
        icon: const Icon(Icons.mic),
        label: const Text('تسجيل عينة'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE1F5FE),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _StatBox(title: 'عينات اليوم', value: '$_todayCount'),
                      _StatBox(title: 'إجمالي السجل', value: '${_samples.length}'),
                    ],
                  ),
                ),
                Expanded(
                  child: _samples.isEmpty
                      ? const Center(
                          child: Text('لا توجد عينات مسجلة بعد. اضغط "تسجيل عينة".'),
                        )
                      : ListView.builder(
                          itemCount: _samples.length,
                          itemBuilder: (context, index) {
                            final s = _samples[index];
                            final timeText = DateFormat('yyyy/MM/dd - HH:mm').format(s.createdAt);
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              child: ListTile(
                                title: Text('${s.sampleCode} — ${s.location}'),
                                subtitle: Text(
                                  'عكارة: ${s.turbidity.isEmpty ? "-" : s.turbidity} | '
                                  'كلور: ${s.freeChlorine.isEmpty ? "-" : s.freeChlorine} | '
                                  'pH: ${s.ph.isEmpty ? "-" : s.ph}\n'
                                  '${s.notes.isNotEmpty ? "ملاحظات: ${s.notes}\n" : ""}'
                                  '$timeText',
                                ),
                                isThreeLine: true,
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  onPressed: () => _deleteSample(s.id),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String title;
  final String value;
  const _StatBox({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF01579B))),
        Text(title, style: const TextStyle(color: Colors.black87)),
      ],
    );
  }
}

class AddSampleSheet extends StatefulWidget {
  final int nextNumber;
  final Future<void> Function(WaterSample sample) onSave;

  const AddSampleSheet({super.key, required this.nextNumber, required this.onSave});

  @override
  State<AddSampleSheet> createState() => _AddSampleSheetState();
}

class _AddSampleSheetState extends State<AddSampleSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeCtrl;
  final _locationCtrl = TextEditingController();
  final _turbidityCtrl = TextEditingController();
  final _chlorineCtrl = TextEditingController();
  final _phCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String? _activeField;

  @override
  void initState() {
    super.initState();
    _codeCtrl = TextEditingController(text: 'S-${widget.nextNumber}');
  }

  @override
  void dispose() {
    _speech.stop();
    _codeCtrl.dispose();
    _locationCtrl.dispose();
    _turbidityCtrl.dispose();
    _chlorineCtrl.dispose();
    _phCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleVoice(TextEditingController target, String fieldKey) async {
    if (_isListening) {
      await _speech.stop();
      setState(() {
        _isListening = false;
        _activeField = null;
      });
      return;
    }

    final available = await _speech.initialize();
    if (!available) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تشغيل التعرف على الصوت على هذا الجهاز')),
      );
      return;
    }

    setState(() {
      _isListening = true;
      _activeField = fieldKey;
    });

    await _speech.listen(
      localeId: 'ar-EG',
      onResult: (result) {
        if (result.finalResult) {
          final spoken = result.recognizedWords.trim();
          if (spoken.isNotEmpty) {
            target.text = target.text.isEmpty ? spoken : '${target.text} $spoken';
            target.selection = TextSelection.fromPosition(
              TextPosition(offset: target.text.length),
            );
          }
          setState(() {
            _isListening = false;
            _activeField = null;
          });
        }
      },
    );
  }

  Widget _voiceField({
    required String keyId,
    required String label,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    bool required = false,
  }) {
    final listeningHere = _isListening && _activeField == keyId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        validator: required
            ? (v) => (v == null || v.trim().isEmpty) ? 'هذا الحقل مطلوب' : null
            : null,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            icon: Icon(listeningHere ? Icons.mic : Icons.mic_none),
            color: listeningHere ? Colors.red : null,
            onPressed: () => _toggleVoice(controller, keyId),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final sample = WaterSample(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      sampleCode: _codeCtrl.text.trim(),
      location: _locationCtrl.text.trim(),
      turbidity: _turbidityCtrl.text.trim(),
      freeChlorine: _chlorineCtrl.text.trim(),
      ph: _phCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
      createdAt: DateTime.now(),
    );
    await widget.onSave(sample);
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 16),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'تسجيل عينة جديدة (اضغط الميكروفون للإملاء)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              _voiceField(keyId: 'code', label: 'رقم العينة', controller: _codeCtrl, required: true),
              _voiceField(keyId: 'loc', label: 'الموقع / المحطة', controller: _locationCtrl, required: true),
              Row(
                children: [
                  Expanded(
                    child: _voiceField(
                      keyId: 'turb',
                      label: 'العكارة',
                      controller: _turbidityCtrl,
                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _voiceField(
                      keyId: 'cl',
                      label: 'الكلور الحر',
                      controller: _chlorineCtrl,
                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                ],
              ),
              _voiceField(
                keyId: 'ph',
                label: 'pH',
                controller: _phCtrl,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
              ),
              _voiceField(keyId: 'notes', label: 'ملاحظات صوتية', controller: _notesCtrl),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.save),
                label: const Text('حفظ العينة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
