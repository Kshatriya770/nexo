import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../../providers/app_providers.dart';
import '../../theme/nexo_theme.dart';
import '../../widgets/identity_glyph.dart';

/// Send text to a paired device.
class SendScreen extends ConsumerStatefulWidget {
  const SendScreen({super.key, required this.peer});

  final PairedDevice peer;

  @override
  ConsumerState<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends ConsumerState<SendScreen> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text;
    if (text.isEmpty || _sending) return;

    setState(() {
      _sending = true;
      _error = null;
    });

    final service = await ref.read(transferServiceProvider.future);
    final result = await service.sendText(to: widget.peer, text: text);

    if (!mounted) return;
    result.fold(
      (transfer) {
        _controller.clear();
        setState(() => _sending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Sending to ${widget.peer.name}'),
          ),
        );
      },
      (failure) => setState(() {
        _sending = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reachable =
        ref
            .watch(discoveredPeersProvider)
            .value
            ?.containsKey(widget.peer.deviceId) ??
        false;
    final muted = Theme.of(context).textTheme.labelSmall?.color;

    return Scaffold(
      appBar: AppBar(
        title: Text('Send to ${widget.peer.name}'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(NexoSpace.lg),
              children: [
                Row(
                  children: [
                    IdentityGlyph(fingerprint: widget.peer.deviceId, size: 40),
                    const SizedBox(width: NexoSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.peer.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            reachable
                                ? 'on this network'
                                : 'not seen on this network',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: reachable ? NexoColors.ok : muted,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: NexoSpace.lg),
                TextField(
                  controller: _controller,
                  maxLines: 8,
                  minLines: 4,
                  autofocus: true,
                  style: NexoType.mono.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Text, a link, a command…',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ),
                  onSubmitted: (_) => _send(),
                ),
                if (!reachable) ...[
                  const SizedBox(height: NexoSpace.md),
                  Text(
                    // Not a blocker: the transport can still reach a device by a
                    // known address, and discovery can be blocked by the network
                    // while the device is perfectly reachable.
                    'This device has not been seen on the network recently. '
                    'Sending will still be attempted.',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: muted),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: NexoSpace.md),
                  Container(
                    padding: const EdgeInsets.all(NexoSpace.md),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: NexoColors.fail.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      _error!,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
                const SizedBox(height: NexoSpace.lg),
                FilledButton(
                  onPressed: _sending ? null : _send,
                  child: Text(_sending ? 'Sending…' : 'Send'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
