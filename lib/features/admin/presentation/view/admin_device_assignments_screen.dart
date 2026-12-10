import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/core/theme/light_colors.dart';

import '../../../../core/firebase/firebase_environment.dart';
import '../../../../core/localization/goodfood_localizations.dart';
import '../../../../core/session/tablet_device_service.dart';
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
  final _service = TabletDeviceService.instance;
  bool _initialized = false;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _devicesStream;
  late final Stream<List<int>> _tablesStream;

  @override
  void initState() {
    super.initState();
    _devicesStream = FirebaseEnvironment.store
        .collection(TabletDeviceService.collectionName)
        .snapshots();
    _tablesStream = _service.watchTableNumbers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _service.ensureDefaultTables().catchError((_) {});
    }
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr(success))));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr(error.toString().replaceFirst('Bad state: ', '')))),
      );
    }
  }

  Future<void> _saveAssignment(String tabletId, int tableNo) async {
    setState(() => _savingDevices.add(tabletId));
    await _run(() => _service.reassignDevice(tabletId: tabletId, tableNo: tableNo),
        'Tablet assigned to Table $tableNo.');
    _pendingTables.remove(tabletId);
    if (mounted) setState(() => _savingDevices.remove(tabletId));
  }

  Future<int?> _askTableNumber({int? initial, required String title}) {
    return showDialog<int>(
      context: context,
      useRootNavigator: false,
      builder: (_) => _TableNumberDialog(initial: initial, title: title),
    );
  }

  Future<void> _addTable() async {
    final number = await _askTableNumber(title: 'Add table');
    if (number == null) return;
    await _run(() => _service.addTable(number), 'Table $number added.');
  }

  Future<void> _renameTable(int oldNumber) async {
    final number = await _askTableNumber(initial: oldNumber, title: 'Edit table number');
    if (number == null) return;
    await _run(() => _service.renameTable(oldTableNo: oldNumber, newTableNo: number),
        'Table updated.');
  }

  Future<void> _deleteTable(int number) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete table?'),
        content: Text('Delete Table $number? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(() => _service.deleteTable(number), 'Table $number deleted.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminBackground.inTheme(context, const Color(0xFF0B1015)),
      appBar: AppBar(
        title: const AppText('Tablet Assignments'),
        backgroundColor: adminBackground.inTheme(context, const Color(0xFF0B1015)),
      ),
      body: AdminPageWidth(
        child: StreamBuilder<List<int>>(
          stream: _tablesStream,
          builder: (context, tableSnapshot) {
            if (tableSnapshot.hasError) {
              return AdminMessage(message: 'Could not load tables: ${tableSnapshot.error}');
            }
            if (!tableSnapshot.hasData) return const Center(child: CircularProgressIndicator());
            final tableNumbers = tableSnapshot.data!;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AdminPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(child: AppText('Manage tables', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                          FilledButton.icon(onPressed: _addTable, icon: const Icon(Icons.add, size: 18), label: const Text('Add table')),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (tableNumbers.isEmpty)
                        const AppText('No tables created yet.')
                      else
                        ...tableNumbers.map((number) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Expanded(child: AppText('Table $number', style: const TextStyle(fontWeight: FontWeight.w600))),
                              IconButton(tooltip: 'Edit table', onPressed: () => _renameTable(number), icon: const Icon(Icons.edit_outlined)),
                              IconButton(tooltip: 'Delete table', onPressed: () => _deleteTable(number), icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
                            ],
                          ),
                        )),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const AppText('Tablet assignments', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _devicesStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) return AdminMessage(message: 'Could not load tablet assignments: ${snapshot.error}');
                    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                    final docs = snapshot.data!.docs.toList()..sort((a, b) => a.id.compareTo(b.id));
                    if (docs.isEmpty) return const AdminMessage(message: 'No tablets have been set up yet.');
                    return Column(
                      children: docs.map((doc) {
                        final savedTable = (doc.data()['tableNo'] as num?)?.toInt();
                        final selectedTable = _pendingTables[doc.id] ?? savedTable;
                        final isSaving = _savingDevices.contains(doc.id);
                        final available = tableNumbers.where((number) =>
                          number == selectedTable ||
                          !docs.any((other) => other.id != doc.id && (other.data()['tableNo'] as num?)?.toInt() == number)
                        ).toList();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AdminPanel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const AppText('Tablet ID', style: TextStyle(fontWeight: FontWeight.w700)),
                                const SizedBox(height: 4),
                                SelectableText(doc.id, style: Theme.of(context).textTheme.bodySmall),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: DropdownButtonFormField<int>(
                                        value: available.contains(selectedTable) ? selectedTable : null,
                                        isExpanded: true,
                                        menuMaxHeight: 320,
                                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                                        borderRadius: BorderRadius.circular(16),
                                        dropdownColor: const Color(0xFF182631).inTheme(context, LightColors.surface),
                                        style: TextStyle(
                                          color: Colors.white.inTheme(context, LightColors.text),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: context.tr('Assigned table'),
                                          hintText: 'Choose a table',
                                          prefixIcon: const Icon(Icons.table_restaurant_rounded, size: 19),
                                          filled: true,
                                          fillColor: const Color(0xFF101B24).inTheme(context, LightColors.background),
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
                                          isDense: false,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(14),
                                            borderSide: BorderSide(color: const Color(0xFF344653).inTheme(context, LightColors.border)),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(14),
                                            borderSide: BorderSide(color: const Color(0xFF344653).inTheme(context, LightColors.border)),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(14),
                                            borderSide: const BorderSide(color: Color(0xFFE5A93C), width: 1.5),
                                          ),
                                        ),
                                        hint: const Text('Unassigned'),
                                        selectedItemBuilder: (context) => available.map((number) {
                                          return Row(
                                            children: [
                                              const Icon(Icons.table_restaurant_rounded, size: 18, color: Color(0xFFE5A93C)),
                                              const SizedBox(width: 9),
                                              Text(
                                                'Table $number',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: Colors.white.inTheme(context, LightColors.text),
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          );
                                        }).toList(),
                                        items: available.map((number) => DropdownMenuItem<int>(
                                          value: number,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                                            child: Row(
                                            children: [
                                              Container(
                                                width: 30,
                                                height: 30,
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFE5A93C).withValues(alpha: .13),
                                                  borderRadius: BorderRadius.circular(9),
                                                ),
                                                alignment: Alignment.center,
                                                child: Text('$number', style: const TextStyle(color: Color(0xFFE5A93C), fontWeight: FontWeight.w800, fontSize: 12)),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(child: Text('Table $number', style: const TextStyle(fontWeight: FontWeight.w600))),
                                              if (number == selectedTable)
                                                const Icon(Icons.check_circle_rounded, color: Color(0xFF36B879), size: 17),
                                            ],
                                          ),
                                          ),
                                        )).toList(),
                                        onChanged: isSaving ? null : (value) {
                                          if (value != null) setState(() => _pendingTables[doc.id] = value);
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton(
                                      onPressed: isSaving || selectedTable == null || selectedTable == savedTable
                                          ? null
                                          : () => _saveAssignment(doc.id, selectedTable),
                                      child: isSaving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save'),
                                    ),
                                  ],
                                ),
                                if (savedTable != null) Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: isSaving ? null : () async {
                                      setState(() => _savingDevices.add(doc.id));
                                      await _run(() => _service.unassignDevice(doc.id), 'Tablet unassigned.');
                                      _pendingTables.remove(doc.id);
                                      if (mounted) setState(() => _savingDevices.remove(doc.id));
                                    },
                                    icon: const Icon(Icons.link_off, size: 18),
                                    label: const Text('Unassign table'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TableNumberDialog extends StatefulWidget {
  const _TableNumberDialog({required this.initial, required this.title});

  final int? initial;
  final String title;

  @override
  State<_TableNumberDialog> createState() => _TableNumberDialogState();
}

class _TableNumberDialogState extends State<_TableNumberDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial?.toString() ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(int.parse(_controller.text.trim()));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: _formKey,
      child: TextFormField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Table number',
          prefixText: 'Table ',
        ),
        validator: (value) {
          final number = int.tryParse(value?.trim() ?? '');
          return number == null || number < 1
              ? 'Enter a valid table number.'
              : null;
        },
        onFieldSubmitted: (_) => _save(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
