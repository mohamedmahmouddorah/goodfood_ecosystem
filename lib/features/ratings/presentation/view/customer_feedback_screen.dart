import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import '../../../../core/firebase/firebase_environment.dart';
import '../../../../core/firebase/customer_identity_service.dart';
import '../../../../core/session/customer_session_service.dart';
import '../../../../core/localization/goodfood_localizations.dart';
import '../../../menu/presentation/widgets/meal_image.dart';
import '../../../notifications/data/services/notifications_service.dart';

class CustomerFeedbackScreen extends StatefulWidget {
  const CustomerFeedbackScreen({
    super.key,
    required this.orderId,
    this.store,
    this.auth,
  });
  final String orderId;
  final FirebaseFirestore? store;
  final FirebaseAuth? auth;

  @override
  State<CustomerFeedbackScreen> createState() => _CustomerFeedbackScreenState();
}

class _CustomerFeedbackScreenState extends State<CustomerFeedbackScreen> {
  static const _bg = Color(0xFF001014);
  static const _surface = Color(0xFF061A20);
  static const _gold = Color(0xFFFFB83F);
  final _notes = TextEditingController();
  FirebaseFirestore get _store => widget.store ?? FirebaseEnvironment.store;
  FirebaseAuth get _auth => widget.auth ?? FirebaseEnvironment.auth;
  final Map<String, int> _mealRatings = {};
  int _overall = 0;
  bool _loading = true;
  bool _saving = false;
  bool _alreadyRated = false;
  String? _error;
  Map<String, dynamic>? _order;
  List<Map<String, dynamic>> _meals = [];
  String? _sessionId;
  bool _legacySessionOwned = false;

  @override
  void initState() {
    super.initState();
    _loadOrder();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadOrder() async {
    try {
      final snap = await _store.collection('orders').doc(widget.orderId).get();
      if (!snap.exists) throw StateError('Order not found.');
      final data = snap.data()!;
      if ((data['status']?.toString().trim().toLowerCase() ?? '') !=
          'delivered') {
        throw StateError('Feedback is available after the order is delivered.');
      }
      // Restore Firebase's anonymous customer identity if needed. New orders
      // are always written with this UID; legacy orders may be matched by the
      // device's still-active session ID only when customerId is absent.
      final customer = _auth.currentUser ??
          await CustomerIdentityService(_auth).ensureSignedIn();
      final uid = customer.uid;
      final customerId = data['customerId']?.toString();
      final activeSessionId =
          await CustomerSessionService.existingSessionId();
      final legacySessionOwned = (customerId == null || customerId.isEmpty) &&
          activeSessionId != null &&
          data['sessionId']?.toString() == activeSessionId;
      if (customerId != uid && !legacySessionOwned) {
        throw StateError(
          'Only the customer who placed this order can rate it.',
        );
      }
      final previousRating = await _store
          .collection('ratings')
          .doc(widget.orderId)
          .get();
      final meals = (data['meals'] as List<dynamic>? ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        _order = data;
        _meals = meals;
        _sessionId = activeSessionId;
        _legacySessionOwned = legacySessionOwned;
        _alreadyRated = previousRating.exists;
        _loading = false;
      });
    } catch (e) {
      if (mounted)
        setState(() {
          _error = e.toString();
          _loading = false;
        });
    }
  }

  Future<void> _submit() async {
    if (_saving || _alreadyRated) return;
    if (_overall == 0 ||
        _mealRatings.length !=
            _meals
                .map((m) => (m['meal_id'] ?? '').toString())
                .where((id) => id.isNotEmpty)
                .toSet()
                .length) {
      setState(() => _error = 'Please rate the restaurant and every meal.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final customer = _auth.currentUser ??
          await CustomerIdentityService(_auth).ensureSignedIn();
      final uid = customer.uid;
      final customerId = _order?['customerId']?.toString();
      if (customerId != uid &&
          !(_legacySessionOwned &&
              (customerId == null || customerId.isEmpty) &&
              _sessionId != null &&
              _order?['sessionId']?.toString() == _sessionId)) {
        throw StateError(
          'Only the customer who placed this order can submit feedback.',
        );
      }
      final ratingRef = _store.collection('ratings').doc(widget.orderId);
      final orderRef = _store.collection('orders').doc(widget.orderId);
      final notes = _notes.text.trim();
      final orderData = _order ?? const <String, dynamic>{};
      await _store.runTransaction((transaction) async {
        // Re-check ownership and delivery inside the transaction so an order
        // cannot be rated after its state/owner changes while this screen is open.
        final latestOrderSnapshot = await transaction.get(orderRef);
        if (!latestOrderSnapshot.exists) {
          throw StateError('Order not found.');
        }
        final latestOrder = latestOrderSnapshot.data()!;
        final latestStatus = latestOrder['status']
            ?.toString()
            .trim()
            .toLowerCase();
        if (latestStatus != 'delivered') {
          throw StateError('Feedback is available only after delivery.');
        }
        final latestCustomerId = latestOrder['customerId']?.toString();
        final stillOwnsOrder = _auth.currentUser?.uid == uid &&
            (latestCustomerId == uid ||
                (_legacySessionOwned &&
                    (latestCustomerId == null || latestCustomerId.isEmpty) &&
                    _sessionId != null &&
                    latestOrder['sessionId']?.toString() == _sessionId));
        if (!stillOwnsOrder) {
          throw StateError(
            'Only the customer who placed this order can submit feedback.',
          );
        }

        final existing = await transaction.get(ratingRef);
        if (existing.exists) {
          throw StateError(
            'Feedback has already been submitted for this order.',
          );
        }
        transaction.set(ratingRef, {
          'orderId': widget.orderId,
          'customerId': uid,
          if (_legacySessionOwned && _sessionId != null)
            'sessionId': _sessionId,
          'overallRating': _overall,
          // Keep order/table and meal snapshots inside the feedback document.
          // This preserves the details even if a meal is removed from the menu.
          'tableNo': orderData['table_no'] ?? orderData['tableNo'],
          if ((orderData['customerName'] ?? orderData['customer_name'] ?? orderData['client_name']) != null)
            'customerName': orderData['customerName'] ?? orderData['customer_name'] ?? orderData['client_name'],
          'mealRatings': _mealRatings.entries.map((e) {
            final orderedMeals = (orderData['meals'] as List?) ?? const [];
            final matching = orderedMeals.whereType<Map>().where((meal) =>
              (meal['meal_id'] ?? meal['mealId'] ?? meal['id'])?.toString() == e.key).firstOrNull;
            return {
              'mealId': e.key,
              'mealName': matching?['meal_name'] ?? matching?['mealName'] ?? matching?['name'] ?? 'Meal',
              'mealImage': matching?['meal_image'] ?? matching?['mealImage'] ?? matching?['imageUrl'] ?? matching?['image_url'] ?? '',
              'rating': e.value,
            };
          }).toList(),
          'notes': notes,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
      await NotificationsService(store: _store, auth: _auth).notifyNewReview(
        orderId: widget.orderId,
        orderDispId: orderData['disp_id']?.toString() ?? '',
        tableNo: (orderData['table_no'] as num?)?.toInt() ?? 0,
        rating: _overall,
        notes: notes,
        chefId: orderData['acceptedByChefId']?.toString(),
      );
      // Best-effort denormalized totals for fast menu cards. Feedback itself is
      // already saved; a rules-denied aggregate update must not lose the rating.
      try {
        final mealIds = _mealRatings.keys.toSet();
        await _store.runTransaction((transaction) async {
          final snapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
          for (final id in mealIds) {
            snapshots[id] = await transaction.get(_store.collection('meals').doc(id));
          }
          for (final entry in _mealRatings.entries) {
            final ref = _store.collection('meals').doc(entry.key);
            final data = snapshots[entry.key]?.data();
            if (data == null) continue;
            final count = (data['ratingCount'] as num?)?.toInt() ?? 0;
            final average = (data['ratingAverage'] as num?)?.toDouble() ?? 0;
            final nextCount = count + 1;
            transaction.set(ref, {
              'ratingAverage': ((average * count) + entry.value) / nextCount,
              'ratingCount': nextCount,
            }, SetOptions(merge: true));
          }
        });
      } catch (aggregateError, aggregateStack) {
        debugPrint('Meal rating summary could not be updated; feedback was saved: $aggregateError\n$aggregateStack');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thank you for your feedback!')),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted)
        setState(() {
          _saving = false;
          _error = 'Could not submit feedback. Please try again. ($e)';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg.inTheme(context, LightColors.background),
      appBar: AppBar(
        backgroundColor: _bg.inTheme(context, LightColors.background),
        foregroundColor: Colors.white.inTheme(context, LightColors.text),
        elevation: 0,
        title: const Text(
          'Customer Feedback',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(
                color: _gold.inTheme(context, LightColors.goldText),
              ),
            )
          : _alreadyRated
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'You have already submitted feedback for this order.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70.inTheme(
                      context,
                      LightColors.secondaryText,
                    ),
                    fontSize: 16,
                  ),
                ),
              ),
            )
          : _error != null && _order == null
          ? Center(
              child: Text(
                _error!,
                style: TextStyle(
                  color: Colors.white70.inTheme(
                    context,
                    LightColors.secondaryText,
                  ),
                ),
              ),
            )
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                    children: [
                      Text(
                        'Order #${_order?['disp_id'] ?? widget.orderId}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.inTheme(
                            context,
                            LightColors.text,
                          ),
                          fontSize: 23,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'RESTAURANT',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.blueGrey.inTheme(
                            context,
                            LightColors.secondaryText,
                          ),
                          fontSize: 11,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'How was your experience?',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.inTheme(
                            context,
                            LightColors.text,
                          ),
                          fontSize: 22,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Your feedback helps us improve',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.blueGrey.inTheme(
                            context,
                            LightColors.secondaryText,
                          ),
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 18),
                      _panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Overall Rating',
                              style: TextStyle(
                                color: Colors.white.inTheme(
                                  context,
                                  LightColors.text,
                                ),
                                fontSize: 18,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Center(
                              child: _stars(
                                _overall,
                                (v) => setState(() => _overall = v),
                              ),
                            ),
                            Center(
                              child: Text(
                                _overall == 0 ? 'Tap to rate' : '$_overall / 5',
                                style: TextStyle(
                                  color: Colors.white.inTheme(
                                    context,
                                    LightColors.text,
                                  ),
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 9),
                      _panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Rate Your Meals',
                              style: TextStyle(
                                color: Colors.white.inTheme(
                                  context,
                                  LightColors.text,
                                ),
                                fontSize: 18,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ..._mealRows(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      AppText(
                        'Tell us about your order',
                        style: TextStyle(
                          color: Colors.white.inTheme(
                            context,
                            LightColors.text,
                          ),
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 7),
                      TextField(
                        controller: _notes,
                        maxLines: 3,
                        maxLength: 500,
                        maxLengthEnforcement: MaxLengthEnforcement.enforced,
                        style: TextStyle(
                          color: Colors.white.inTheme(
                            context,
                            LightColors.text,
                          ),
                        ),
                        decoration: InputDecoration(
                          hintText: context.tr(
                            'How was your food and service?',
                          ),
                          hintStyle: TextStyle(
                            color: Colors.blueGrey.inTheme(
                              context,
                              LightColors.secondaryText,
                            ),
                          ),
                          filled: true,
                          fillColor: _surface.inTheme(
                            context,
                            LightColors.surface,
                          ),
                          counterStyle: TextStyle(
                            color: Colors.blueGrey.inTheme(
                              context,
                              LightColors.secondaryText,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: const Color(
                                0xFF18323A,
                              ).inTheme(context, LightColors.border),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: _gold.inTheme(
                                context,
                                LightColors.goldText,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Colors.redAccent.inTheme(
                                context,
                                LightColors.error,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 54,
                        child: ElevatedButton(
                          onPressed: _saving ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _gold.inTheme(
                              context,
                              LightColors.gold,
                            ),
                            foregroundColor: Colors.black.inTheme(
                              context,
                              LightColors.onGold,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: _saving
                              ? SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.black.inTheme(
                                      context,
                                      LightColors.onGold,
                                    ),
                                  ),
                                )
                              : const Text(
                                  'Submit',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  List<Widget> _mealRows() {
    final unique = <String, Map<String, dynamic>>{};
    for (final meal in _meals) {
      final id = (meal['meal_id'] ?? '').toString();
      if (id.isNotEmpty) unique.putIfAbsent(id, () => meal);
    }
    return unique.entries.map((entry) {
      final meal = entry.value;
      final rating = _mealRatings[entry.key] ?? 0;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                width: 48,
                height: 48,
                child: MealImage(
                  url: (meal['meal_image'] ?? '').toString(),
                  cacheWidth: 96,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${meal['meal_name'] ?? 'Meal'}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                  fontSize: 14,
                ),
              ),
            ),
            _stars(
              rating,
              (v) => setState(() => _mealRatings[entry.key] = v),
              compact: true,
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _stars(
    int value,
    ValueChanged<int> onChanged, {
    bool compact = false,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: List.generate(
      5,
      (i) => IconButton(
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          minimumSize: Size(compact ? 22 : 42, compact ? 34 : 46),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: EdgeInsets.zero,
        ),
        constraints: BoxConstraints.tightFor(
          width: compact ? 22 : 42,
          height: compact ? 34 : 46,
        ),
        onPressed: () => onChanged(i + 1),
        icon: Icon(
          i < value ? Icons.star : Icons.star_border,
          color: _gold.inTheme(context, LightColors.goldText),
          size: compact ? 19 : 36,
        ),
      ),
    ),
  );
  Widget _panel({required Widget child}) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: _surface.inTheme(context, LightColors.surface),
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );
}
