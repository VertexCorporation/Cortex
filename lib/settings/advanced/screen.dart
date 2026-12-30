import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../brand/icon.dart';
import '../../glass.dart';
import '../../l10n/app_localizations.dart';
import '../../sheet.dart';
import '../../theme.dart';
import '../services/auth.dart';
import '../widgets/panel.dart';
import 'keys.dart';

/// Settings > Advanced. See [advancedSettingsEnabled].
class AdvancedSection extends StatelessWidget {
  const AdvancedSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      children: [
        SettingLabel(l.advancedTitle),
        SettingGroup([
          SettingRow(l.apiKeysTitle, () {
            final auth = context.read<AuthService>();
            final uid = auth.currentUser?.uid;
            if (uid == null) return;
            showPreferencePanel<void>(
              context,
              l.apiKeysTitle,
              (_) => ApiKeysPanel(
                uid: uid,
                isCurrent: () => auth.currentUser?.uid == uid,
              ),
            );
          }, icon: Icons.key_rounded),
        ]),
      ],
    );
  }
}

class ApiKeysPanel extends StatefulWidget {
  const ApiKeysPanel({
    super.key,
    required this.uid,
    required this.isCurrent,
    this.keys,
  });

  final String uid;

  /// False once another account signed in while the panel was open.
  final bool Function() isCurrent;
  final ApiKeys? keys;

  @override
  State<ApiKeysPanel> createState() => _ApiKeysPanelState();
}

class _ApiKeysPanelState extends State<ApiKeysPanel> {
  late final _keys = widget.keys ?? ApiKeys();
  final _saved = <KeyProvider, ApiKey>{};
  final _status = <KeyProvider, KeyCheck>{};
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      for (final provider in KeyProvider.values) {
        final key = await _keys.read(widget.uid, provider);
        if (key != null) _saved[provider] = key;
      }
    } catch (_) {
      _failed = true;
    }
    if (!mounted) return;
    setState(() => _loading = false);
    for (final entry in {..._saved}.entries) {
      unawaited(_refresh(entry.key, entry.value));
    }
  }

  Future<void> _refresh(KeyProvider provider, ApiKey key) async {
    final status = await _keys.check(provider, key);
    // The key may have been replaced or removed meanwhile.
    if (!mounted || !identical(_saved[provider], key)) return;
    setState(() => _status[provider] = status);
  }

  Future<void> _edit(KeyProvider provider) async {
    final result = await showPreferencePanel<({ApiKey? key})>(
      context,
      provider.title,
      (_) => _KeyForm(
        provider: provider,
        saved: _saved[provider],
        status: _status[provider],
        uid: widget.uid,
        isCurrent: widget.isCurrent,
        keys: _keys,
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      final key = result.key;
      if (key == null) {
        _saved.remove(provider);
        _status.remove(provider);
      } else {
        _saved[provider] = key;
        _status[provider] = KeyCheck.works;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final l = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetBusy(_loading),
        if (_failed)
          _Note(l.anErrorOccurred, error: true)
        else if (!_loading)
          SettingGroup([
            for (final provider in KeyProvider.values)
              SettingRow(
                provider.title,
                () => _edit(provider),
                value: _saved[provider]?.masked ?? l.apiKeysAdd,
                trailing: _status[provider] == null
                    ? null
                    : Padding(
                        padding: const EdgeInsetsDirectional.only(start: 8),
                        child: _StatusIcon(_status[provider]!),
                      ),
              ),
          ]),
        const SizedBox(height: 12),
        _Note(l.apiKeysNote),
      ],
    );
  }
}

String _statusText(AppLocalizations l, KeyCheck status) => switch (status) {
  KeyCheck.works => l.apiKeysWorks,
  KeyCheck.rejected => l.apiKeysRejected,
  KeyCheck.unavailable => l.apiKeysUnavailable,
};

class _StatusIcon extends StatelessWidget {
  const _StatusIcon(this.status);
  final KeyCheck status;

  @override
  Widget build(BuildContext context) => VertexIcon(
    status == KeyCheck.works ? Icons.check : Icons.error_outline,
    size: 18,
    color: status == KeyCheck.rejected
        ? Theme.of(context).colorScheme.error
        : CortexGlass.ink,
    semanticLabel: _statusText(AppLocalizations.of(context)!, status),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.error = false});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Text(
      text,
      style: TextStyle(
        color: error
            ? Theme.of(context).colorScheme.error
            : AppColors.quinaryColor,
        fontSize: 14,
        height: 1.4,
      ),
    ),
  );
}

class _KeyForm extends StatefulWidget {
  const _KeyForm({
    required this.provider,
    required this.saved,
    required this.status,
    required this.uid,
    required this.isCurrent,
    required this.keys,
  });

  final KeyProvider provider;
  final ApiKey? saved;
  final KeyCheck? status;
  final String uid;
  final bool Function() isCurrent;
  final ApiKeys keys;

  @override
  State<_KeyForm> createState() => _KeyFormState();
}

class _KeyFormState extends State<_KeyForm> {
  final _secret = TextEditingController();
  late final _account = TextEditingController(text: widget.saved?.account);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _secret.dispose();
    _account.dispose();
    super.dispose();
  }

  void _close(ApiKey? key) {
    if (ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context, (key: key));
    }
  }

  Future<void> _run(Future<void> Function(AppLocalizations l) action) async {
    if (_busy) return;
    final l = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(l);
    } catch (_) {
      _error = l.anErrorOccurred;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() => _run((l) async {
    final key = ApiKey.parse(widget.provider, _secret.text, _account.text);
    if (key == null) {
      _error = l.apiKeysRejected;
      return;
    }
    final status = await widget.keys.check(widget.provider, key);
    // Closing the panel or switching accounts cancels the save.
    if (!mounted || !widget.isCurrent()) return;
    if (status != KeyCheck.works) {
      _error = _statusText(l, status);
      return;
    }
    await widget.keys.save(widget.uid, widget.provider, key);
    if (mounted) _close(key);
  });

  Future<void> _remove() async {
    final confirmed = await showPreferencePanel<bool>(
      context,
      AppLocalizations.of(context)!.apiKeysRemoveConfirm,
      (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PanelButton(
            AppLocalizations.of(sheet)!.remove,
            () => Navigator.pop(sheet, true),
            danger: true,
          ),
          TextButton(
            onPressed: () => Navigator.pop(sheet),
            child: Text(
              AppLocalizations.of(sheet)!.cancel,
              style: TextStyle(color: AppColors.quinaryColor),
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _run((_) async {
      await widget.keys.remove(widget.uid, widget.provider);
      if (mounted) _close(null);
    });
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool secret = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      enabled: !_busy,
      obscureText: secret,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: TextInputType.visiblePassword,
      textDirection: TextDirection.ltr,
      style: TextStyle(color: CortexGlass.ink),
      decoration: panelFieldDecoration(context).copyWith(labelText: label),
      onChanged: (_) => setState(() => _error = null),
    ),
  );

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final l = AppLocalizations.of(context)!;
    final saved = widget.saved;
    final status = widget.status;
    final ready =
        _secret.text.trim().isNotEmpty &&
        (!widget.provider.needsAccount || _account.text.trim().isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (saved != null) ...[
          _Note(
            status == null
                ? saved.masked
                : '${saved.masked} · ${_statusText(l, status)}',
          ),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 6),
        if (widget.provider.needsAccount) _field(_account, l.apiKeysAccountId),
        _field(_secret, l.apiKeysField, secret: true),
        if (_error != null)
          Semantics(liveRegion: true, child: _Note(_error!, error: true)),
        SheetBusy(_busy),
        PanelButton(l.apiKeysSave, _busy || !ready ? null : _save),
        if (saved != null)
          PanelButton(l.remove, _busy ? null : _remove, danger: true, top: 10),
      ],
    );
  }
}
