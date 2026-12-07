import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/localization/goodfood_localizations.dart';
import '../../../../core/widgets/app_snack_bar.dart';

class DeliveryConfirmationButton extends StatefulWidget {
  const DeliveryConfirmationButton({
    super.key,
    this.label = "I've Received My Order",
    required this.confirm,
  });

  final String label;
  final Future<void> Function() confirm;

  @override
  State<DeliveryConfirmationButton> createState() =>
      _DeliveryConfirmationButtonState();
}

class _DeliveryConfirmationButtonState
    extends State<DeliveryConfirmationButton> {
  bool _processing = false;

  Future<void> _confirm() async {
    if (_processing) return;
    setState(() => _processing = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        builder: (context) => AlertDialog(
          title: AppText(widget.label),
          content: const AppText('Confirm that this order has been delivered?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const AppText('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const AppText('Confirm Delivery'),
            ),
          ],
        ),
      );
      if (mounted && confirmed == true) await widget.confirm();
    } catch (error) {
      if (kDebugMode) debugPrint('Delivery confirmation failed: $error');
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: error is FirebaseException && error.code == 'permission-denied'
            ? 'You do not have permission to confirm delivery.'
            : 'Could not confirm delivery. Please try again.',
        kind: FeedbackKind.error,
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: _processing ? null : _confirm,
    icon: _processing
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.check_circle_outline),
    label: AppText(widget.label),
  );
}
