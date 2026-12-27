import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../bloc/app_bloc.dart';
import '../../bloc/app_event.dart';
import '../../bloc/app_state.dart';

/// Prompts the user to create a PIN (first run) or unlock their AES-256-GCM
/// encrypted `credentials.enc` vault before accessing API keys and chats.
class PinLockScreen extends StatefulWidget {
  const PinLockScreen({
    super.key,
    required this.isSetupMode,
  });

  final bool isSetupMode;

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  final _pinCtrl = TextEditingController();
  final _confirmPinCtrl = TextEditingController();
  String? _localError;
  bool _obscure = true;

  @override
  void dispose() {
    _pinCtrl.dispose();
    _confirmPinCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _pinCtrl.text.trim();
    if (pin.length < 4) {
      setState(() => _localError = 'PIN must be at least 4 characters.');
      return;
    }

    if (widget.isSetupMode) {
      if (pin != _confirmPinCtrl.text.trim()) {
        setState(() => _localError = 'PINs do not match.');
        return;
      }
      setState(() => _localError = null);
      context.read<AppBloc>().add(AppEvent.vaultPinCreated(pin));
    } else {
      setState(() => _localError = null);
      context.read<AppBloc>().add(AppEvent.vaultUnlocked(pin));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return BlocBuilder<AppBloc, AppState>(
      builder: (context, state) {
        final errorText = _localError ?? state.vaultError;
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(
                                widget.isSetupMode
                                    ? Icons.enhanced_encryption_rounded
                                    : Icons.lock_outline_rounded,
                                size: 28,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            widget.isSetupMode
                                ? 'Protect Your API Keys'
                                : 'Unlock Credentials Vault',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.isSetupMode
                                ? 'Set a PIN to encrypt your API keys locally in credentials.enc (AES-256-GCM).'
                                : 'Enter your PIN to decrypt credentials.enc and load your AI platforms.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                            textAlign: TextAlign.center,
                          ),
                          if (widget.isSetupMode) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest
                                    .withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.info_outline_rounded,
                                    size: 18,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Why is a PIN needed on desktop?\n'
                                      'Unlike Android or iOS where apps run in isolated sandboxes, in desktop platforms (Linux, Windows, macOS) other programs/scripts/malwares etc can read your API Keys of different AI Platforms. Encrypting your API keys with a PIN prevents other programs or scripts from reading them in plain text. Your PIN is never saved to disk.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            height: 1.4,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          TextField(
                            controller: _pinCtrl,
                            obscureText: _obscure,
                            autofocus: true,
                            decoration: InputDecoration(
                              labelText:
                                  widget.isSetupMode ? 'Create PIN' : 'PIN',
                              hintText: 'At least 4 digits or characters',
                              prefixIcon: const Icon(Icons.pin_outlined),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                              ),
                            ),
                            onSubmitted: (_) {
                              if (!widget.isSetupMode) _submit();
                            },
                          ),
                          if (widget.isSetupMode) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: _confirmPinCtrl,
                              obscureText: _obscure,
                              decoration: const InputDecoration(
                                labelText: 'Confirm PIN',
                                prefixIcon: Icon(Icons.check_circle_outline),
                              ),
                              onSubmitted: (_) => _submit(),
                            ),
                          ],
                          if (errorText != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              errorText,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: scheme.error),
                              textAlign: TextAlign.center,
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            onPressed: _submit,
                            icon: Icon(
                              widget.isSetupMode
                                  ? Icons.shield_outlined
                                  : Icons.lock_open_rounded,
                              size: 18,
                            ),
                            label: Text(
                              widget.isSetupMode
                                  ? 'Encrypt & Continue'
                                  : 'Unlock',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
