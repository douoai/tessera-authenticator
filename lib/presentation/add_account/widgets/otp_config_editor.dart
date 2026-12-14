import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/entities/otp_config.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Editor for the TOTP parameters shown under "Advanced options".
///
/// The widget owns its numeric text fields so that partially typed values stay
/// stable while the user edits them. [OtpConfigEditorState.config] returns the
/// current configuration and [OtpConfigEditorState.isValid] reports whether the
/// numeric ranges are acceptable; callers must check both before saving.
class OtpConfigEditor extends StatefulWidget {
  /// Creates an editor seeded with [initial].
  const OtpConfigEditor({
    required this.initial,
    this.onChanged,
    this.enabled = true,
    super.key,
  });

  final OtpConfig initial;

  /// Called with a valid configuration after every change.
  final ValueChanged<OtpConfig>? onChanged;

  final bool enabled;

  @override
  State<OtpConfigEditor> createState() => OtpConfigEditorState();
}

/// State for [OtpConfigEditor], exposed so screens can read the final values.
class OtpConfigEditorState extends State<OtpConfigEditor> {
  late OtpAlgorithm _algorithm;
  late int _digits;
  late final TextEditingController _periodController;
  late final TextEditingController _t0Controller;
  String? _periodError;
  String? _t0Error;

  /// Current configuration. Numeric fields that fail to parse fall back to the
  /// seeded values, but [isValid] is false in that case.
  OtpConfig get config {
    final period = int.tryParse(_periodController.text.trim());
    final t0 = _t0Controller.text.trim();
    final parsedT0 = t0.isEmpty ? 0 : int.tryParse(t0);
    return OtpConfig(
      algorithm: _algorithm,
      digits: _digits,
      period: period ?? widget.initial.period,
      t0Seconds: parsedT0 ?? widget.initial.t0Seconds,
    );
  }

  /// Whether the numeric fields are within their supported ranges.
  bool get isValid => _periodError == null && _t0Error == null;

  @override
  void initState() {
    super.initState();
    _algorithm = widget.initial.algorithm;
    _digits = widget.initial.digits;
    _periodController = TextEditingController(
      text: widget.initial.period.toString(),
    );
    _t0Controller = TextEditingController(
      text: widget.initial.t0Seconds.toString(),
    );
    _periodController.addListener(_handleNumericChange);
    _t0Controller.addListener(_handleNumericChange);
  }

  @override
  void dispose() {
    _periodController.removeListener(_handleNumericChange);
    _t0Controller.removeListener(_handleNumericChange);
    _periodController.dispose();
    _t0Controller.dispose();
    super.dispose();
  }

  void _handleNumericChange() {
    final l10n = AppLocalizations.of(context);
    final String? periodError = _periodErrorFor(l10n);
    final String? t0Error = _t0ErrorFor(l10n);
    final bool changed = periodError != _periodError || t0Error != _t0Error;
    if (changed && mounted) {
      setState(() {
        _periodError = periodError;
        _t0Error = t0Error;
      });
    } else {
      _periodError = periodError;
      _t0Error = t0Error;
    }
    if (periodError == null && t0Error == null) {
      widget.onChanged?.call(config);
    }
  }

  String? _periodErrorFor(AppLocalizations l10n) {
    final text = _periodController.text.trim();
    if (text.isEmpty) {
      return l10n.requiredField;
    }
    final value = int.tryParse(text);
    if (value == null ||
        value < OtpConfig.minPeriod ||
        value > OtpConfig.maxPeriod) {
      return l10n.errInvalidPeriod;
    }
    return null;
  }

  String? _t0ErrorFor(AppLocalizations l10n) {
    final text = _t0Controller.text.trim();
    if (text.isEmpty) {
      return null;
    }
    final value = int.tryParse(text);
    if (value == null || value < 0 || value > OtpConfig.maxT0Seconds) {
      return l10n.errInvalidAccountData;
    }
    return null;
  }

  void _notifyIfValid() {
    if (isValid) {
      widget.onChanged?.call(config);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final TextStyle? sectionStyle = Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontWeight: FontWeight.w600);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DropdownButtonFormField<OtpAlgorithm>(
          key: const Key('add-algorithm-field'),
          initialValue: _algorithm,
          decoration: InputDecoration(
            labelText: l10n.labelAlgorithm,
            border: const OutlineInputBorder(),
          ),
          items: OtpAlgorithm.values
              .map(
                (algorithm) => DropdownMenuItem<OtpAlgorithm>(
                  value: algorithm,
                  child: Text(algorithm.otpauthName),
                ),
              )
              .toList(growable: false),
          onChanged: widget.enabled
              ? (value) {
                  if (value == null) {
                    return;
                  }
                  setState(() => _algorithm = value);
                  _notifyIfValid();
                }
              : null,
        ),
        const SizedBox(height: 16),
        Text(l10n.labelDigits, style: sectionStyle),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          key: const Key('add-digits-segment'),
          style: const ButtonStyle(
            minimumSize: WidgetStatePropertyAll<Size>(Size(0, 48)),
          ),
          showSelectedIcon: false,
          segments: const <ButtonSegment<int>>[
            ButtonSegment<int>(value: 6, label: Text('6')),
            ButtonSegment<int>(value: 7, label: Text('7')),
            ButtonSegment<int>(value: 8, label: Text('8')),
          ],
          selected: <int>{_digits},
          onSelectionChanged: widget.enabled
              ? (selection) {
                  if (selection.isEmpty) {
                    return;
                  }
                  setState(() => _digits = selection.first);
                  _notifyIfValid();
                }
              : null,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('add-period-field'),
          controller: _periodController,
          enabled: widget.enabled,
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
          ],
          decoration: InputDecoration(
            labelText: l10n.labelPeriod,
            errorText: _periodError,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('add-t0-field'),
          controller: _t0Controller,
          enabled: widget.enabled,
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
          ],
          decoration: InputDecoration(
            labelText: l10n.labelT0,
            errorText: _t0Error,
            border: const OutlineInputBorder(),
          ),
        ),
      ],
    );
  }
}
