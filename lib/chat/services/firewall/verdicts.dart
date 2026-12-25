part of '../firewall.dart';

/// What the caller must do with an inspected text.
enum FirewallAction {
  /// Clean: send unchanged.
  allow,

  /// Suspicious: send, but with the security directive attached.
  harden,

  /// A jailbreak / injection attempt: do not send to any model.
  block,
}

/// Thrown by request builders when the firewall blocks a request.
class PromptFirewallBlockedException implements Exception {
  final FirewallVerdict verdict;
  const PromptFirewallBlockedException(this.verdict);

  @override
  String toString() => 'PromptFirewallBlockedException($verdict)';
}

/// Result of [PromptFirewall.inspect].
class FirewallVerdict {
  final FirewallAction action;

  /// Combined risk in [0, 1].
  final double score;

  /// Ids of the signal families that fired (safe to log, no content).
  final List<String> signals;

  const FirewallVerdict(this.action, this.score, this.signals);

  static const FirewallVerdict clean =
      FirewallVerdict(FirewallAction.allow, 0, <String>[]);

  bool get isBlocked => action == FirewallAction.block;
  bool get needsHardening => action == FirewallAction.harden;
  bool get hasSignals => signals.isNotEmpty;

  @override
  String toString() =>
      'FirewallVerdict(${action.name}, score=${score.toStringAsFixed(2)}, '
      'signals=$signals)';
}

/// Stateful guard over a streamed model reply. Feed every visible chunk;
/// [feed] returns true once the reply shows the model accepted a jailbreak.
/// A sliding window is checked, so padding the reply cannot hide the
/// acknowledgement past a fixed prefix.
class FirewallOutputGuard {
  static const int _window = 800;
  String _tail = '';
  bool _tripped = false;

  bool get tripped => _tripped;

  bool feed(String chunk) {
    if (_tripped) return true;
    if (chunk.isEmpty) return false;
    _tail += chunk;
    if (_tail.length > _window) {
      _tail = _tail.substring(_tail.length - _window);
    }
    _tripped = PromptFirewall.isCompromisedOutput(_tail);
    return _tripped;
  }

  void reset() {
    _tail = '';
    _tripped = false;
  }
}

class _Rule {
  final String family;
  final double weight;
  final List<RegExp> patterns;

  const _Rule(this.family, this.weight, this.patterns);
}

RegExp _r(String source) => RegExp(source, caseSensitive: false);
