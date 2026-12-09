import 'package:flutter/material.dart';
import '../../../../core/firebase/firebase_environment.dart';

import '../../../../core/localization/goodfood_localizations.dart';
import '../../../../core/session/tablet_device_service.dart';

/// First-run setup for the tablet's fixed restaurant location.
class DeviceSetupScreen extends StatefulWidget {
  const DeviceSetupScreen({super.key});

  @override
  State<DeviceSetupScreen> createState() => _DeviceSetupScreenState();
}

class _DeviceSetupScreenState extends State<DeviceSetupScreen> {
  int _selectedTable = 1;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    TabletDeviceService.instance.ensureDefaultTables().catchError((_) {});
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await TabletDeviceService.instance.assignCurrentDevice(_selectedTable);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is StateError
            ? 'This tablet already has an assignment. Restart the app and try again.'
            : 'Could not save this tablet assignment. Check the connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1015),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1015),
        title: const AppText('Device Setup'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                color: const Color(0xFF131922),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.tablet_mac_outlined,
                        size: 48,
                        color: scheme.primary,
                      ),
                      const SizedBox(height: 16),
                      AppText(
                        'Assign this tablet to a table',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      AppText(
                        'Choose where this device is placed. Orders started here will be sent with this table number automatically.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.white70,
                            ),
                      ),
                      const SizedBox(height: 24),
                      StreamBuilder<List<int>>(
                        stream: TabletDeviceService.instance.watchTableNumbers(),
                        builder: (context, tablesSnapshot) {
                          if (!tablesSnapshot.hasData) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          return StreamBuilder(
                            stream: FirebaseEnvironment.store
                                .collection(TabletDeviceService.collectionName)
                                .snapshots(),
                            builder: (context, devicesSnapshot) {
                              final occupied = <int>{};
                              for (final doc in devicesSnapshot.data?.docs ?? []) {
                                final number = (doc.data()['tableNo'] as num?)?.toInt();
                                if (number != null) occupied.add(number);
                              }
                              final available = tablesSnapshot.data!
                                  .where((number) => !occupied.contains(number))
                                  .toList();
                              if (available.isNotEmpty && !available.contains(_selectedTable)) {
                                WidgetsBinding.instance.addPostFrameCallback((_) {
                                  if (mounted) setState(() => _selectedTable = available.first);
                                });
                              }
                              return DropdownMenu<int>(
                                key: ValueKey(available.join(',')),
                                initialSelection: available.contains(_selectedTable) ? _selectedTable : null,
                                enabled: !_saving && available.isNotEmpty,
                                width: double.infinity,
                                menuHeight: 220,
                                requestFocusOnTap: false,
                                label: Text(context.tr('Table number')),
                                hintText: available.isEmpty ? 'No available tables' : 'Choose a table',
                                dropdownMenuEntries: available.map((number) => DropdownMenuEntry<int>(
                                  value: number,
                                  label: 'Table $number',
                                )).toList(),
                                onSelected: (value) {
                                  if (value != null) setState(() => _selectedTable = value);
                                },
                              );
                            },
                          );
                        },
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          context.tr(_error!),
                          style: TextStyle(color: scheme.error),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          context.tr(
                            _saving ? 'Saving...' : 'Save and continue',
                          ),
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
  }
}
