import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A runnable Flutter app for the current editor contents. Encode every line
/// as data, including quotes, backslashes and Dart's interpolation marker.
String mainForJson(String document) {
  final lines = document.split('\n');
  final literal = [
    for (int i = 0; i < lines.length; i++)
      jsonEncode(i == lines.length - 1 ? lines[i] : '${lines[i]}\n').replaceAll(r'$', r'\$'),
  ].join('\n    ');
  return '''// Run flutter pub add plot_twist, then save this file as lib/main.dart.
import 'package:flutter/widgets.dart';
import 'package:plot_twist/plot_twist.dart';

const source =
    $literal;

void main() => runApp(
  const Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: Color(0xFFFFFFFF),
      child: SafeArea(
        minimum: EdgeInsets.all(16),
        child: JsonChart(source),
      ),
    ),
  ),
);
''';
}

/// Shares the copy action between the source dialog and the JSON editor.
class CopyCode extends StatefulWidget {
  const CopyCode(this.code, {super.key, this.label = 'Copy main.dart'});

  final String Function()? code;
  final String label;

  @override
  State<CopyCode> createState() => _CopyCodeState();
}

class _CopyCodeState extends State<CopyCode> {
  Timer? _reset;
  bool _copied = false;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    final source = widget.code!();
    try {
      await Clipboard.setData(ClipboardData(text: source));
    } on PlatformException {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Select and copy the code'),
          content: SingleChildScrollView(child: SelectableText(source)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          ],
        ),
      );
      return;
    }
    if (!mounted) return;
    _reset?.cancel();
    setState(() => _copied = true);
    _reset = Timer(const Duration(seconds: 2), () => setState(() => _copied = false));
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: widget.code == null ? null : _copy,
    icon: Icon(_copied ? Icons.check : Icons.copy, size: 18),
    label: Text(_copied ? 'Copied' : widget.label),
  );
}
