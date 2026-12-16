import 'package:foundations/foundations.dart';
import 'package:switchable_state_bloc/switchable_state_bloc.dart';
import 'package:switchable_state_riverpod/switchable_state_riverpod.dart';

/// State adapters that tests make the keeper's session state store with.
abstract final class AuthTestStateAdapters {
  /// Adapter for tests that need only one: Riverpod, which calls a store's
  /// listeners inside the write.
  static const StateAdapter riverpod = RiverpodStateAdapter();

  /// Every adapter the keeper and the publisher are tested on, by name. A
  /// Cubit calls a store's listeners shortly after the write, through its
  /// stream.
  static const Map<String, StateAdapter> all = {
    'Riverpod': RiverpodStateAdapter(),
    'Cubit': CubitStateAdapter(),
  };
}
