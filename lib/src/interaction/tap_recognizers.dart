import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

import 'pointer_hub.dart';

/// Recognizes a tap that nothing else wants.
///
/// It enters the gesture arena after every other recognizer that a pointer
/// reaches, those of the widgets around the chart included, and so it loses
/// to any of them that takes the tap: a marker with a button, a card that
/// opens when it is tapped.
///
/// Where a [ChartDoubleTapGestureRecognizer] of the same chart waits for a
/// second tap, the first one is reported at once, without the usual delay of
/// 300 milliseconds. Should the second one come, [onTapUndone] is called.
class ChartFreeTapGestureRecognizer extends TapGestureRecognizer {
  /// Creates a recognizer. A `ChartGestureDetector` adds the pointers.
  ChartFreeTapGestureRecognizer({super.debugOwner, super.supportedDevices});

  /// The hub of the chart, which knows about its other taps.
  ChartPointerHub? hub;

  /// Called when the last tap turns out to be the first half of a double tap,
  /// which means something else.
  VoidCallback? onTapUndone;

  bool _disposed = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    // The arena of a pointer closes when its down event has been through all
    // widgets, and the routes of the pointer are called right before that.
    final PointerRouter router = GestureBinding.instance.pointerRouter;
    late final PointerRoute enter;
    enter = (PointerEvent _) {
      router.removeRoute(event.pointer, enter);
      final ChartPointerHub? hub = this.hub;
      if (_disposed || (hub != null && hub.isTapShielded(event.pointer))) return;
      final _Tap? tap = hub?.doubleTaps[event.pointer]?._taps[event.pointer];
      if (tap == null) {
        super.addAllowedPointer(event);
      } else {
        tap.waiting = this;
      }
    };
    router.addRoute(event.pointer, enter);
  }

  void _report(PointerUpEvent event) {
    final GestureTapUpCallback? callback = onTapUp;
    if (_disposed || callback == null) return;
    invokeCallback<void>(
      'onTapUp',
      () => callback(
        TapUpDetails(
          kind: event.kind,
          globalPosition: event.position,
          localPosition: event.localPosition,
        ),
      ),
    );
  }

  void _undo() {
    final VoidCallback? callback = onTapUndone;
    if (!_disposed && callback != null) invokeCallback<void>('onTapUndone', callback);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  String get debugDescription => 'free tap';
}

/// Recognizes two taps at about the same place in quick succession.
///
/// It behaves as Flutter's `DoubleTapGestureRecognizer`: while it waits for
/// the second tap, no other recognizer gets the first one. The exception is a
/// [ChartFreeTapGestureRecognizer] of the same chart. It is told about the
/// first tap as soon as no other recognizer is left that wants it.
class ChartDoubleTapGestureRecognizer extends GestureRecognizer {
  /// Creates a recognizer for double taps with the primary button.
  ChartDoubleTapGestureRecognizer({super.debugOwner, super.supportedDevices})
    : super(allowedButtonsFilter: _isPrimary);

  static bool _isPrimary(int buttons) => buttons == kPrimaryButton;

  /// Called when the second tap is complete.
  GestureDoubleTapCallback? onDoubleTap;

  /// The hub of the chart, which knows about its other taps.
  ChartPointerHub? hub;

  // The taps in progress, and the one a second tap may follow.
  final Map<int, _Tap> _taps = <int, _Tap>{};
  _Tap? _first;
  Timer? _timer;

  @override
  bool isPointerAllowed(PointerDownEvent event) {
    if (_first == null && onDoubleTap == null) return false;
    final bool allowed = super.isPointerAllowed(event);
    if (!allowed) _reset();
    return allowed;
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    final _Tap? first = _first;
    if (first != null) {
      // A second tap elsewhere is not one.
      if ((event.position - first.position).distance > kDoubleTapSlop) return;
      // Touch screens sometimes report one touch as two.
      if (!first.isOldEnough || first.buttons != event.buttons) _reset();
    }
    _timer?.cancel();
    _timer = null;
    final _Tap tap = _Tap(event, GestureBinding.instance.gestureArena.add(event.pointer, this));
    if (_taps.isNotEmpty) {
      // Two fingers mean something else.
      tap.isFree = false;
      for (final _Tap other in _taps.values) {
        other.isFree = false;
      }
    }
    _taps[event.pointer] = tap;
    hub?.doubleTaps[event.pointer] = this;
    GestureBinding.instance.pointerRouter.addRoute(event.pointer, _handleEvent, event.transform);
  }

  void _handleEvent(PointerEvent event) {
    final _Tap? tap = _taps[event.pointer];
    if (tap == null) return;
    if (event is PointerUpEvent) {
      final _Tap? first = _first;
      if (first == null) {
        _keepFirst(tap, event);
      } else {
        _complete(first, tap);
      }
    } else if (event is PointerMoveEvent) {
      if ((event.position - tap.position).distance > kDoubleTapTouchSlop) _reject(tap);
    } else if (event is PointerCancelEvent) {
      _reject(tap);
    }
  }

  void _keepFirst(_Tap tap, PointerUpEvent event) {
    _timer ??= Timer(kDoubleTapTimeout, _reset);
    GestureBinding.instance.gestureArena.hold(tap.pointer);
    _stopTracking(tap);
    _rejectAll();
    _first = tap..up = event;
    _reportIfFree(tap);
  }

  void _complete(_Tap first, _Tap second) {
    // Winning now does not make either of them a tap of its own.
    first.isFree = false;
    second.isFree = false;
    first.entry.resolve(GestureDisposition.accepted);
    second.entry.resolve(GestureDisposition.accepted);
    _stopTracking(second);
    second.dispose();
    if (first.isReported) first.waiting?._undo();
    final GestureDoubleTapCallback? callback = onDoubleTap;
    if (callback != null) invokeCallback<void>('onDoubleTap', callback);
    _reset();
  }

  // Called when no other recognizer is left in the arena of [pointer], and
  // for both taps of a double tap.
  @override
  void acceptGesture(int pointer) {
    final _Tap? first = _first;
    final _Tap? tap = _taps[pointer] ?? (first?.pointer == pointer ? first : null);
    if (tap == null) return;
    tap.isAlone = true;
    _reportIfFree(tap);
  }

  void _reportIfFree(_Tap tap) {
    final PointerUpEvent? up = tap.up;
    final ChartFreeTapGestureRecognizer? waiting = tap.waiting;
    if (up == null || waiting == null) return;
    if (!tap.isAlone || !tap.isFree || tap.isReported) return;
    tap.isReported = true;
    waiting._report(up);
  }

  @override
  void rejectGesture(int pointer) {
    final _Tap? first = _first;
    final _Tap? tap = _taps[pointer] ?? (first?.pointer == pointer ? first : null);
    if (tap != null) _reject(tap);
  }

  void _reject(_Tap tap) {
    _stopTracking(tap);
    tap.dispose();
    tap.entry.resolve(GestureDisposition.rejected);
    if (_first != null && (identical(tap, _first) || _taps.isEmpty)) _reset();
  }

  void _rejectAll() => _taps.values.toList().forEach(_reject);

  void _stopTracking(_Tap tap) {
    if (_taps.remove(tap.pointer) == null) return;
    GestureBinding.instance.pointerRouter.removeRoute(tap.pointer, _handleEvent);
    if (identical(hub?.doubleTaps[tap.pointer], this)) hub?.doubleTaps.remove(tap.pointer);
  }

  void _reset() {
    _timer?.cancel();
    _timer = null;
    final _Tap? first = _first;
    if (first != null) {
      _first = null;
      _reject(first);
      GestureBinding.instance.gestureArena.release(first.pointer);
    }
    _rejectAll();
  }

  @override
  void dispose() {
    _reset();
    super.dispose();
  }

  @override
  String get debugDescription => 'double tap';
}

// One tap of a [ChartDoubleTapGestureRecognizer].
class _Tap {
  _Tap(PointerDownEvent event, this.entry)
    : pointer = event.pointer,
      position = event.position,
      buttons = event.buttons {
    _age = Timer(kDoubleTapMinTime, () => isOldEnough = true);
  }

  final int pointer;
  final Offset position;
  final int buttons;
  final GestureArenaEntry entry;
  late final Timer _age;

  // Whether a tap that follows can be the second one.
  bool isOldEnough = false;

  // Whether no other recognizer is left that wants the pointer.
  bool isAlone = false;

  // Whether it may be reported as a tap of its own, and whether it was.
  bool isFree = true;
  bool isReported = false;

  // The end of the tap.
  PointerUpEvent? up;

  // The recognizer that wants the tap if nothing else does.
  ChartFreeTapGestureRecognizer? waiting;

  void dispose() => _age.cancel();
}
