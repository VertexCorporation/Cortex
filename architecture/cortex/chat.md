# Chat Architecture

The active conversation pipeline. Conversation history (Axon) is summarized in `overview.md`; the model catalog is covered in `library.md`; the server side of this pipeline is covered in `../fulcrum/generation.md`.

## Pipeline

Input widgets -> InputProvider/ChatSessionProvider -> SendService -> Context/memory/PII/RAG -> ApiService proxy/SSE -> Processor/Response/media/tools -> ConversationProvider -> message tiles -> storage/history.

## State ownership (chat/providers/)

- `ConversationProvider` (conversation.dart) owns active messages and streaming flags. `ResponseBatch` (providers/response_batch.dart) publishes the first token immediately and groups subsequent text and source changes for 16 ms. It checks notifier identity before publishing. Reset it on logout or conversation clear.
- `InputProvider` (input.dart) owns drafts, attachments and feature modes (`InputAttachment`, `ChatInputMode`, `AttachmentType`).
- `ChatSessionProvider` (session.dart) owns model selection and dynamic-chat decisions.
- `UserMemoryProvider` (memory.dart) owns extracted long-term user memory.

`ChatController`/`ChatControllerState` (controller.dart) is the screen controller. `ChatView` (screen/view.dart) composes the screen: appbar (`Appbar`, login bubble, premium button, offer), default empty state (`ChatEmptyState`, `DefaultCard`), message list, and the bottom input panel.

## Send orchestration (chat/services/)

`SendService` (send.dart) coordinates validation, model selection, online and offline generation, streaming, persistence and UI state. Its public entry points remain `sendMessage` and `checkGuestLimit`. `send.dart` also exports the credit and title decisions in `send/policies.dart`.

Under `chat/services/send/`, the server turn and RAG context live in `server_turn.dart`. `character_router.dart` resolves character models and `variant.dart` selects variants. `prompt_rules.dart` bounds the recent user history. `memory.dart` extracts facts with session and firewall checks. `tool_output.dart` separates widget markers from model summaries. `generated_media.dart` handles incoming media and image redirects. `BackgroundWriter` in `background_writer.dart` persists off-screen completions and errors. `retry_policy.dart` decides retry and fallback eligibility. `recovery.dart` handles failure UI and credit recovery.

Sub-services under `chat/services/send/`: `CircuitBreaker` (circuit.dart), `MediaRouter`/`MediaIntent` (media.dart), `MediaSaver` (saver.dart), `StreamBuffer` (stream.dart), `BackgroundNotifier` (notify.dart).

Around it: `ContextService` (context construction), `SemanticMemoryService` (memory_store.dart), `PromptCompressionEngine` (compression.dart), `LocalPiiRedactionFilter` (pii_filter.dart), `OfflineModeratorService` (moderator.dart), `ChatLimitManager` (limit.dart), `EditService`, `RegenerateService`, `StopService`, `ReadService` (read-aloud), `ReviewService`, `ScrollService`, `SelectionService`, `ResponseService`, `MetricsTracker`/`ResponseMetrics`, `ChatFormatProcessor` (processor.dart — stream/message normalization, stop-token detection), `BackgroundTaskService` (background.dart), `ChatStorageService` (storage.dart) + `DbHelper` (database.dart).

## Prompt firewall (chat/services/firewall.dart)

`PromptFirewall` shields every model from jailbreak/prompt-injection payloads. Text is canonicalised (invisible/bidi chars, combining marks, full-width/circled/small-caps/math letters, mixed-script homoglyphs, diacritics, leetspeak, spacing) and the WHOLE text is scored, plus decoded base64/URL blobs, reversed text and ROT13, by signal families in EN/TR/DE/ES/FR/PT/IT/NL/ID/RU/AR/ZH/JA/KO/HI, combined as 1 - Π(1 - w): `allow` / `harden` (≥ 0.5, the user turn is fenced in `<user_message>` behind `securityDirective`) / `block` (≥ 0.8, or ≥ 0.7 across 3+ families).

- `SendService`: blocks before routing via `inspectConversation` (rolling window of 4 user turns catches split attacks; `PROMPT_FIREWALL_BLOCKED` is user-facing, never retried on a fallback model); sanitizes history (blocked/split-attack turns and compromised replies withheld); never extracts memory from flagged text; custom instructions and memory items must pass the stricter system-slot bar (`isSafeForSystemSlot`) or are not sent; RAG excerpts, inlined text attachments and tool results go through `guardUntrustedContent` (fenced or withheld); `FirewallOutputGuard` drops the rest of a stream that acknowledges a jailbreak and skips its tool calls.
- `OfflineService`: defuses chat-template markers and fence tags in all untrusted text, withholds earlier attack turns, appends the directive only when flagged (clean prompts stay byte-identical) and stops replies via the sliding output guard.
- `RoleplayService`: conversation window on user turns, user-created character name/prompt/world/traits, history sanitation, compromised replies replaced.

Logs carry signal ids and scores only, never content. Server-side enforcement in Fulcrum is still required for clients that bypass the app.

## Online transport (chat/services/api.dart)

`ApiService` is the authenticated Dio/SSE proxy gateway to Fulcrum's `sendMessage` endpoint. It parses text, reasoning, tools, citations, search, title and media events. Also: `getCharacterResponse` (roleplay), `optimizeImagePrompt`, `generateChatTitle`, `extractUserMemory`, `getOnlineModelResponse`, `cancelRequests`. Errors: `UserCancelledException`, `ApiException`. The SSE event contract is a client compatibility contract — see `../fulcrum/generation.md` before changing it.

## Offline generation

`OfflineService` (offline.dart) runs local models with `SamplerPreset`; `SpeculativeDecodingConfig`/`SpeculativeDecodingMath` (speculative.dart) support speculative decoding. Release local model resources when `ChatController` is disposed.

## Voice, TTS and STT

Two deliberately separate speech experiences behind `SpeechService` (speech.dart) — the app's single microphone gateway; there is exactly one logical mic owner at any moment, and a new owner always stops the previous capture first:

- **Ordinary dictation** (composer mic button, `SpeechOwner.dictation`): native recognizer ONLY — the app language is mapped to an installed recognizer locale with an English fallback, and no remote speech credits are ever spent.
- **Voice Mode / Flow Mode** (`SpeechOwner.voice`/`flow`): remote-first — `RemoteSttService` (stt_remote.dart) requests Fulcrum's role-based `realtime_voice_stt` route, then executes the returned provider adapter (ElevenLabs Scribe, Deepgram, AssemblyAI, or a migration fallback) with a sticky session route. The native recognizer is the final resilience fallback for provider/transport failures only. HTTP 401/402/403 block fallback across all speech engines; only 403 `voice_daily_limit` marks the shared allowance exhausted. Token responses are read as plain text before safe object decoding, including malformed JSON and infrastructure error pages. Start/stop are serialized and epoch-guarded inside `RemoteSttService`, so no ghost recorder or socket can survive a superseded session.

`VoiceService` (voice.dart) owns the realtime session lifecycle: an explicit `VoiceState` machine (idle/connecting/listening/processing/speaking/failed), session generations (every STT result, timer, TTS completion, flow turn and reconnect is generation-guarded; stale artifacts of a stopped session can never mutate its successor), one CONTINUOUS provider session per voice session recycled at the server's reserved-window boundary (the daily pool is re-checked at every mint), amplitude+transcript barge-in while the assistant speaks, bounded reconnects (3/session), a 90s inactivity timeout, and an Android foreground-service bridge that keeps an active session alive across screen lock/background. Voice and Flow share this one core — Flow is a mode flag plus agent cycling on top of the same session.

`RemoteSttService` owns session state and serialization. The `chat/services/stt/` directory contains provider sockets (`sockets.dart`), microphone capture and recovery (`capture.dart`), PCM measurements (`pcm.dart`), protocol types (`models.dart`) and transcript decoding (`transcripts.dart`). Import `stt_remote.dart` for the existing service and exported types.

Under `chat/services/voice/`, `speech_text.dart` cleans streamed text and splits complete sentences. `speech_queue.dart` holds the FIFO and at most one prefetched synthesis, reusable only for the same text and speech generation. `playback.dart` drives playback and native fallback. `connection_policy.dart` computes reconnect and lease delays. Session timers and cancellation remain in `VoiceService`.

`TtsService`/`TtsState` + `RemoteTtsService` (tts_remote.dart — ElevenLabs, proxied per sentence through Fulcrum with native flutter_tts fallback; also serves read-aloud), `VoiceCatalogProvider`/`CortexVoice` (voice_catalog.dart). Provider secrets (Deepgram, AssemblyAI, ElevenLabs) stay server-side behind Fulcrum `voice.js` endpoints.

The daily realtime Voice/Flow allowance (seconds; one shared pool for both modes) is SERVER-authoritative: Fulcrum reserves a window at every speech-token mint and reconciles at settlement; the client only mirrors `creditLimits.voiceDailySeconds` + `voiceUsage` from the user snapshot and the mint response (`SttLease`) for the countdown and early-out.

## Voice Mode presentation

`InputProvider.isVoiceModeActive` owns the composer transition: entry hides
only the center capsule and changes the visible side controls to Flow/X.
`isVoiceOverlayExpanded` controls only orb geometry and conversation presentation.
Compact and expanded Voice Mode both keep Flow/X; only X restores text input.
The 380 ms entry retains the existing composer expansion geometry, grows controls around their centers, and moves the shrinking capsule upward as the orb emerges from its collapse point. Flow always paints its frame and X retains its fixed glyph size. There is no separate transcript or rectangular dim surface above the controls.

`VoiceOrbController` keeps one continuous ticker across phases and sizes. It
integrates smoothed liquid speed, slowly interpolates internal palettes, and
paints a bounded six-second breath without changing layout or border thickness.
Remote TTS requests 16 kHz PCM, wraps it in WAV for playback, and derives a
smoothed output envelope from the exact samples being played. Microphone
amplitude remains smoothed from `SpeechService`; both envelopes feed the orb
shader independently.

The overlay uses the published allowance and terminal server limit response to
show an internal purple palette. A live reserved window is not treated as
exhausted merely because the unreserved pool is empty. Exhausted orb/Flow taps
use `UserProvider.subscription.effectiveTier` to open the next plan (Free → Plus, Plus → Pro, Pro → Ultra). Ultra remains on the exhausted visual; these taps cannot retry audio.
Plus, Pro and Ultra share the localized `benefitMoreVoiceChat` benefit.

## Tools

`CortexTool`/`ToolRegistry` (tools.dart) define and render tools; `ToolWidgetFactory` renders weather/crypto/chart cards (screen/widgets/tools.dart); `CodeExecutionWidget` (execution.dart) renders hosted execution results; `ToolStatusWidget`/`ToolActivityWidget` show live tool status; `Utils` (utils.dart) holds shared helpers.

## Message rendering (chat/messages/)

Markdown is split into `blocks.dart`/`inline.dart`/`parser.dart`/`patterns.dart` (`RegexPatterns`)/`utils.dart` (`SafeMathTex`, `MatchRange`). Tiles: `AIMessageTile` (with content, header, inline options, error, `RevealText`/`RevealTimeline` reveal animation and `ThoughtProcessWidget`), `UserMessageTile`, `CodeBlockWidget`, media viewers (`PhotoViewer`/`VideoViewer`/`AudioViewer`), `MessageListSkeleton`. Message options live in `messages/options/` (animated panel, items, manager, model selection, report dialog, text select). `Message`/`MediaGenerationType` (messages.dart) is the domain model with serialization, attachments and transient streaming/UI state.

## Input area (chat/screen/widgets/bottom/)

`ChatInputPanel` with `InputField`, attachment previews, buttons (`ModelSelectButton`, `AddPhotoButton`, `ActionButtonWidget`), `InputService`, waveform visualizer, `_RagStatusChip` (RAG status), guest-limit sheet, and feature/selection/edit/briefing panels (`AnimatedMessageOptionsPanel`, model selection sheet, `BriefingOverlay`).

Recording entry and exit share the composer’s 600 ms controller. `RecordingLayout` measures both modes and interpolates their heights; opacity and microphone width use the same progress, with the idle layout retained throughout reversal.

## Rules

- Preserve conversation-ID checks during streaming.
- Verify both `tiles.temp.dart` and `tiles_temp.dart` before removing either.
- The complete file list for every chat subdirectory is in `file-map.md`.

Generation placeholders share one bordered background card with a centered localized icon/label and distributed pulsing dots; image, video, audio and document statuses use the same presentation. Reduced-motion mode freezes the dots. Document placeholders respond to the `generating_document` stream event. Status labels use bundled Inter Regular.

## Skills

`lib/skills/` holds ready-made instructions the user turns on for one chat, from the + sheet or by typing `/` into an empty field.

- `Skill` (skills.dart) lists the built-in twelve. `instruction` is English and model-facing; titles, descriptions and examples are `skill*` ARB keys. The id is stored on the device: never rename a built-in one.
- `SkillImporter` (github.dart) fetches a SKILL.md from a GitHub repository, blob, tree or raw link over HTTPS only. Front matter supplies `name` and `description`; the body is the instruction. When a repository or folder link has no SKILL.md of its own, the GitHub file list is searched and several matches throw `SkillChoice`, so the user picks one. Files over 64 KB, empty bodies, instructions over `skillMaxInstruction` and instructions that fail the system-slot firewall are rejected, each with its own message. The user sees the text before using it.
- `SkillLibrary` (library.dart) keeps imported skills per account in SharedPreferences (at most 20, not synced).
- `SkillSelection` (selection.dart) maps chats to built-in or imported skills per account in SharedPreferences. It does not sync. Removing an imported skill clears it from every chat. `InputProvider.adoptSkill` moves the choice made before the first message to the new chat; call it before the conversation id changes.
- `SendService` captures the prompt with the turn. Online it joins `customInstruction`, so Fulcrum needs no change; offline it joins the system turn. Both pass the system-slot firewall.
- `skillsFit` (scope.dart) turns skills off for media generation, characters, study and quiz. Flow turns never get one.

## Composio plugins

Axon's phone and desktop entries open `PluginPage`. The catalog and composer
share `PluginCatalog`, an authenticated `PluginClient` and a connection sheet.
The sheet opens the provider externally. Resuming the app triggers verification
of the expected connected account ID against Fulcrum's installed list.
Cancelling the wait stops local polling. A grant completed later in the browser
can still appear after refresh and can be revoked from the catalog.

`InputProvider.pluginDraft` binds a picker selection to a user and a connected
account. Only the ordinary send path captures a snapshot. Pasted text,
regeneration, continuation, editing an old message and voice input cannot
implicitly authorize another tool call. One `PluginTurn` survives automatic
retries. It exposes discovery first, then a bounded set of selected-toolkit
schemas. The loop checks the names offered for that request and rejects
interrupted responses. Plugin results enter the existing tool-output firewall.
Discovery and execution stay out of the process-wide registry. The fifth
iteration is reserved for synthesis on the plugin path.

### Integration checks

1. Regenerate localization with `flutter gen-l10n` after dependency resolution.
   Run `flutter test test/plugins_test.dart` and the composer regression suites.
2. Use the matching Fulcrum integration functions and sendMessage gateway.
   Configure the Composio secret on the backend. Configure Firestore TTL on
   integrationOperations.expiresAt for cleanup of seven-day replay markers.
3. In a test workspace connect one disposable account. Verify the browser
   return, cancel and timeout paths, then select it from the @ menu. Confirm
   an innocuous read and compare its result with the provider.
4. Decline a write and verify that the provider received nothing. Repeat with
   read-only and off. Check a permitted test write exactly once across a
   transport interruption. Stop prevents future dispatch. An action already
   accepted by the provider may finish.
5. Revoke access and switch users. A stale draft must never reach the old
   account. Confirm the installed list independently of the search page.

### Message activity

The assistant tile shows activity before the first answer token. A completed
row stores a display label, outcome, turn-local identifier and UTF-16 offset
in the existing toolSteps string list. Legacy labels render at the top.
Arguments, account identifiers and result data stay out of the activity
record. Running and approval states are transient. A repeated call creates
another row even when its name matches an earlier step.

The SSE parser accepts a maximum of eight calls per batch. Every call needs a
unique ID, a name offered for that turn and complete object arguments. Invalid
batches, truncation and missing terminal events cannot dispatch an action.
The fifth request omits executable tools for all online conversations.
Source links use the existing confirmation sheet. Only HTTP(S) URLs with a
host and no embedded user information appear in the expandable list.
