import 'package:flutter/widgets.dart';

import '../data/garage_store.dart';

/// Hands the book down the widget tree and rebuilds the screens above it when
/// it changes. One small [InheritedNotifier] instead of a state-management
/// package: the app has exactly one piece of shared state.
class GarageScope extends InheritedNotifier<GarageStore> {
  const GarageScope({
    required GarageStore super.notifier,
    required super.child,
    super.key,
  });

  static GarageStore of(BuildContext context) {
    final store = context
        .dependOnInheritedWidgetOfExactType<GarageScope>()
        ?.notifier;
    assert(store != null, 'No GarageScope above this widget');
    return store!;
  }

  static GarageStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<GarageScope>();
    assert(scope?.notifier != null, 'No GarageScope above this widget');
    return scope!.notifier!;
  }
}
