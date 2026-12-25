import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/server/credits.dart';

import '../chat_failure.dart';

/// Whether the unified credit engine forces this send onto Dynamic Chat.
///
/// The invariant this encodes — credit restrictions ration SERVER-SIDE
/// inference only:
///
/// * credits below the `full` band + a server-side/manual selection →
///   Dynamic Chat (`cortex/auto`) answers, mirroring the gateway's
///   `manual_selection_disabled` policy for online models;
/// * credits below the `full` band + an OFFLINE selection → NEVER. Local
///   inference consumes no Fulcrum credits, so it must keep executing
///   on-device at any balance — including negative balances and the debt
///   floor — and its prompt must never be silently redirected to Cortex
///   servers through Dynamic Chat.
///
/// [selectedModelIsServerSide] is the canonical model execution property
/// (`ModelEntity.isServerSide`, i.e. `type != 'offline'`), not a fragile
/// model-ID list. Pure and side-effect free so the routing matrix is unit
/// tested directly (test/credit_routing_test.dart).
bool lowCreditsForcesDynamicChat({
  required bool canChooseModel,
  required bool selectedModelIsServerSide,
}) => !canChooseModel && selectedModelIsServerSide;

/// Whether a new chat should ask the remote TitleGen flow for a title.
///
/// Online chats always try — their message path already required
/// connectivity, using a dedicated request for text and the stream for media-only turns.
/// OFFLINE chats also try whenever the device has internet: TitleGen is the
/// single product-defined exception to offline locality, sharing only the
/// first user message as a short title prompt while the conversation itself
/// stays fully local. With no connectivity there is nothing to ask — the
/// chat simply keeps its local fallback title. A failed TitleGen call never
/// breaks the send: the caller treats errors as non-fatal and the fallback
/// title survives. Credits are never consulted here, so the exception holds
/// at any balance, including the debt floor.
///
/// Pure and side-effect free so the matrix is unit tested directly
/// (test/credit_routing_test.dart).
bool shouldGenerateTitleRemotely({
  required bool isServerSide,
  required bool hasInternet,
}) => isServerSide || hasInternet;

/// Composes the conversational recovery copy for a typed credit refusal, or
/// null when the refusal is not a credit one or the client credit state is
/// too thin to be deterministic (the caller keeps the plain limit message
/// then).
///
/// The wording is the canonical credit copy the briefing overlay uses,
/// selected by the same access bands that mirror the server's
/// `evaluateCreditPolicy`: at or below the debt floor nothing is sendable
/// until renewal (exhausted copy), below zero intelligence is degraded but
/// Dynamic Chat stays open (declining copy), and a non-negative balance means
/// the refusal was about a specific lane (media/dynamic pool) rather than the
/// daily allowance — the plain limit message already says that right.
///
/// Deterministic and side-effect free: it only reads the passed-in state and
/// only composes a string. No resend, no retry, no recursion.
String? creditRefusalRecoveryMessage({
  required String? code,
  required int? spendable,
  required int debtFloor,
  required String access,
  required String tier,
  required Duration renewalRemaining,
  required AppLocalizations localizations,
}) {
  final normalizedCode = code?.toUpperCase();
  if (normalizedCode == null || !chatCreditCodes.contains(normalizedCode)) {
    return null;
  }

  // The premium-model trial running out is its own product story, worded
  // independently of the daily balance bands.
  if (normalizedCode == 'PREMIUM_TRIAL_EXHAUSTED') {
    return localizations.premiumTrialExhaustedMessage;
  }

  // Without a live balance snapshot any band inference would be a guess;
  // fall back to the plain limit message rather than inventing one.
  if (spendable == null) return null;

  final String renewal = formatRenewalRemainingLocalized(
    renewalRemaining,
    localizations,
  );

  if (access == CreditAccess.blocked || spendable <= debtFloor) {
    // Nothing is sendable until the allowance renews. Ultra has no higher
    // plan, so its copy carries no upgrade nudge.
    return tier == 'ultra'
        ? localizations.creditWarningUltraExhaustedMessage(renewal)
        : localizations.creditWarningExhaustedMessage(renewal);
  }

  if (access == CreditAccess.lowOnly || spendable < 0) {
    // Below zero but above the floor: intelligence is degraded, the
    // conversation continues, and the tier decides the nudge.
    switch (tier) {
      case 'ultra':
        return localizations.creditWarningUltraMessage(renewal);
      case 'plus':
      case 'pro':
        return localizations.creditWarningPaidUpgradeMessage(renewal);
      default:
        return localizations.creditWarningFreeDecliningMessage(renewal);
    }
  }

  // `full` band with a positive balance: the refusal was about a specific
  // lane (media codes, dynamic pool), not the daily allowance — the generic
  // limit message is already the correct wording.
  return null;
}
