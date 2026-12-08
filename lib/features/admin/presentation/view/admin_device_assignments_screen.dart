import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../core/firebase/firebase_environment.dart';
import '../../../../core/localization/goodfood_localizations.dart';
import '../../../../core/session/tablet_device_service.dart';
import '../../../../core/theme/light_colors.dart';
import '../widgets/admin_widgets.dart';

class AdminDeviceAssignmentsScreen extends StatefulWidget {
  const AdminDeviceAssignmentsScreen({super.key});

  @override
  State<AdminDeviceAssignmentsScreen> createState() =>
      _AdminDeviceAssignmentsScreenState();
}

class _AdminDeviceAssignmentsScreenState
    extends State<AdminDeviceAssignmentsScreen> {
  final Map<String, int> _pendingTables = {};
  final Set<String> _savingDevices = {};

  Future<void> _saveAssignment(String tabletId, int tableNo) async {
    setState(() => _savingDevices.add(tabletId));
    try {
      await TabletDeviceService.instance.reassignDevice(
        tabletId: tabletId,
        tableNo: tableNo,
      );
      _pendingTables.remove(tabletId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('Tablet assigned to Table $tableNo.')),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr('Could not update tablet assignment: $error'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingDevices.remove(tabletId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final devices = FirebaseEnvironment.store
        .collection(TabletDeviceService.collectionName)
        .snapshots();

    return Scaffold(
      backgroundColor: adminBackground.inTheme(context, const Color(0xFF0B1015)),
      appBar: AppBar(
        title: const AppText('Tablet Assignments'),
        backgroundColor: adminBackground.inTheme(
          context,
          const Color(0xFF0B1015),
        ),
      ),
      body: AdminPageWidth(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: devices,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return AdminMessage(
                message:
                    'Could not load tablet assignments: ${snapshot.error}',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final docs = snapshot.data!.docs.toList()
              ..sort((a, b) => a.id.compareTo(b.id));
            if (docs.isEmpty) {
              return const AdminMessage(
                message: 'No tablets have been set up yet.',
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: docs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final doc = docs[index];
                final savedTable = (doc.data()['tableNo'] as num?)?.toInt();
                final selectedTable = _pendingTables[doc.id] ?? savedTable;
                if (selectedTable == null) {
                  return AdminPanel(
                    child: AppText(
                      'Tablet ${doc.id} has an invalid table number.',
                    ),
                  );
                }
                final isSaving = _savingDevices.contains(doc.id);

                return AdminPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AppText(
                        'Tablet ID',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        doc.id,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: selectedTable,
                              decoration: InputDecoration(
                                labelText: context.tr('Assigned table'),
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: List.generate(
                                TabletDeviceService.maxTableNumber,
                                (tableIndex) => DropdownMenuItem<int>(
                                  value: tableIndex + 1,
                                  child: AppText('Table ${tableIndex + 1}'),
                                ),
                              ),
                              onChanged: isSaving
                                  ? null
                                  : (value) {
                                      if (value != null) {
                                        setState(
                                          () => _pendingTables[doc.id] = value,
                                        );
                                      }
                                    },
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton(
                            onPressed: isSaving || selectedTable == savedTable
                                ? null
                                : () => _saveAssignment(
                                      doc.id,
                                      selectedTable,
                                    ),
                            child: isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const AppText('Save'),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
