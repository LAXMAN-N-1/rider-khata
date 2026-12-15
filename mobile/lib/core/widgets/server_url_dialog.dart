import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';

/// Shared dialog to configure and verify the live backend API base URL.
Future<bool?> showServerUrlDialog(BuildContext context, WidgetRef ref) {
  return showDialog<bool>(
    context: context,
    builder: (_) => const _ServerUrlDialog(),
  );
}

class _ServerUrlDialog extends ConsumerStatefulWidget {
  const _ServerUrlDialog();

  @override
  ConsumerState<_ServerUrlDialog> createState() => _ServerUrlDialogState();
}

class _ServerUrlDialogState extends ConsumerState<_ServerUrlDialog> {
  late final TextEditingController _ctrl;
  bool _testing = false;
  String? _statusMsg;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: ref.read(serverUrlProvider));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String _normalizedUrl() => _ctrl.text.trim().replaceAll(RegExp(r'/+$'), '');

  Future<void> _testConnection() async {
    final url = _normalizedUrl();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      setState(() {
        _isError = true;
        _statusMsg = 'URL must start with http:// or https://';
      });
      return;
    }

    setState(() {
      _testing = true;
      _statusMsg = null;
      _isError = false;
    });

    try {
      final probe = Dio(
        BaseOptions(
          baseUrl: url,
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      final res = await probe.get<Map<String, dynamic>>(ApiPaths.health);
      final ok = res.statusCode == 200 && res.data?['status'] == 'ok';
      setState(() {
        _isError = !ok;
        _statusMsg = ok ? 'Connected! Backend /health OK' : 'Unexpected response (${res.statusCode})';
      });
    } on DioException catch (e) {
      setState(() {
        _isError = true;
        _statusMsg = ApiException.fromDio(e).detail;
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    final url = _normalizedUrl();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      setState(() {
        _isError = true;
        _statusMsg = 'URL must start with http:// or https://';
      });
      return;
    }
    await ref.read(serverUrlProvider.notifier).setServerUrl(url);
    await ref.read(authProvider.notifier).refreshAppConfig();
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Backend Server URL'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Use Wi-Fi LAN IP (no cable), USB 127.0.0.1 (adb reverse), Emulator 10.0.2.2, or your HTTPS domain.',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'API Base URL',
                hintText: AppEnv.apiBaseUrl,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                ActionChip(
                  label: const Text('Wi-Fi LAN'),
                  onPressed: _testing
                      ? null
                      : () => _ctrl.text = 'http://192.168.1.38:8000',
                ),
                ActionChip(
                  label: const Text('USB (127.0.0.1)'),
                  onPressed: _testing
                      ? null
                      : () => _ctrl.text = 'http://127.0.0.1:8000',
                ),
                ActionChip(
                  label: const Text('Default'),
                  onPressed: _testing
                      ? null
                      : () => _ctrl.text = AppEnv.apiBaseUrl,
                ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _testing ? null : _testConnection,
              icon: _testing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.wifi_tethering_outlined),
              label: const Text('Test connection'),
            ),
            if (_statusMsg != null) ...[
              const SizedBox(height: 8),
              Text(
                _statusMsg!,
                style: TextStyle(
                  color: _isError ? AppColors.primaryRed : AppColors.successGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _testing ? null : () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _testing ? null : _save,
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}
