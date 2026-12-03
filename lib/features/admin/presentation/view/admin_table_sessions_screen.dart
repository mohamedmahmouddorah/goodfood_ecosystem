import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../core/firebase/firebase_environment.dart';
import '../../../../core/localization/goodfood_localizations.dart';
import '../../../../core/theme/light_colors.dart';
import '../widgets/admin_widgets.dart';

class AdminTableSessionsScreen extends StatelessWidget {
  const AdminTableSessionsScreen({super.key});

  String _date(dynamic value) {
    if (value is Timestamp) return value.toDate().toLocal().toString();
    return 'Not available';
  }

  Future<void> _endSession(
    BuildContext context,
    DocumentReference<Map<String, dynamic>> reference,
    int tableNo,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('End table session?'),
        content: Text(
          'This will return Table $tableNo to the welcome screen. '
          'Existing orders will not be changed or cancelled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('End session'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await reference.update({
        'status': 'ended',
        'endedAt': FieldValue.serverTimestamp(),
        'endReason': 'ended_by_admin',
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Table session ended.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not end session: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessions = FirebaseEnvironment.store
        .collection('table_sessions')
        .where('status', isEqualTo: 'active')
        .snapshots();

    return Scaffold(
      backgroundColor: adminBackground.inTheme(
        context,
        LightColors.background,
      ),
      appBar: AppBar(
        title: AppText('Table Sessions'),
        backgroundColor: adminBackground.inTheme(
          context,
          LightColors.background,
        ),
      ),
      body: AdminPageWidth(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: sessions,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return AdminMessage(
                message: 'Could not load table sessions: ${snapshot.error}',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final docs = [...snapshot.data!.docs]
              ..sort((a, b) {
                final aTime = a.data()['startedAt'];
                final bTime = b.data()['startedAt'];
                final aMillis = aTime is Timestamp
                    ? aTime.millisecondsSinceEpoch
                    : 0;
                final bMillis = bTime is Timestamp
                    ? bTime.millisecondsSinceEpoch
                    : 0;
                return bMillis.compareTo(aMillis);
              });

            if (docs.isEmpty) {
              return const AdminMessage(message: 'No active table sessions.');
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: docs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final doc = docs[index];
                final data = doc.data();
                final tableNo = (data['tableNo'] as num?)?.toInt() ?? 0;
                return AdminPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: AppText(
                              'Table $tableNo',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'ACTIVE',
                              style: TextStyle(
                                color: Colors.green,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      AppText('Started: ${_date(data['startedAt'])}'),
                      const SizedBox(height: 4),
                      AppText('Last activity: ${_date(data['lastActivityAt'])}'),
                      const SizedBox(height: 12),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FilledButton.tonalIcon(
                          onPressed: () => _endSession(
                            context,
                            doc.reference,
                            tableNo,
                          ),
                          icon: const Icon(Icons.logout, size: 18),
                          label: const Text('End Session'),
                        ),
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
