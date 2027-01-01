# Cortex — Agent Working Guide

Cortex is part of a three-system architecture: this Flutter client, the Fulcrum Firebase Functions backend (sibling repo `../Fulcrum`), and the Synapse Cloudflare Workers model catalogue (sibling repo `../Synapse`).

## Required reading protocol

1. Read `architecture/general.md` first — system map, critical data flows, boundaries and the routing table.
2. Open only the architecture documents relevant to the current task:
   - Chat bugs/features → `architecture/cortex/chat.md`
   - RAG/retrieval → `architecture/cortex/rag.md`
   - Model library/downloads → `architecture/cortex/library.md`
   - Login/accounts → `architecture/cortex/auth.md`
   - Cloud sync / Data & Sync settings / chat DB schema → `architecture/cortex/sync.md`
   - Purchases/credits → `architecture/cortex/payments.md`
   - Backend generation/SSE → `architecture/fulcrum/generation.md`
   - Backend accounts/billing → `architecture/fulcrum/billing.md`
   - Model catalogue pipeline → `architecture/synapse/*.md`
3. Locate code with `architecture/cortex/file-map.md` (a partial index, not an exhaustive inventory) and `architecture/fulcrum/functions-map.md` instead of scanning the repository.
4. Open only the source files needed for the change. Do not read the whole repository, and do not read every architecture file.

## Current ownership

- Main tabs mount lazily in `lib/screen/layout.dart` and stay alive. Gate monitoring by the active tab, route and app lifecycle.
- Chat input is split across `lib/chat/screen/widgets/bottom/input/input.dart` and its parts under `input/`. Keep feature activation in `composerFeatureActive`. Skills live in `lib/skills/`, are selected per draft by InputProvider and enter the send pipeline through `services/send/`.
- Follow streaming events through `lib/chat/services/api/events.dart` and `send/tool_loop.dart`. Keep the conversation's routing choice separate from per-response attribution.
- Personal Cortex API keys use `lib/security/api_keys.dart` and Fulcrum's `cortexApiKeys`. Provider keys under advanced settings are separate.
- Use targeted symbol searches for files added since the architecture index was generated. Match the Flutter version pinned in `.github/workflows/chat_experience.yml` and run `flutter gen-l10n` before analysis.

## Project conventions

- Run `flutter analyze` before finishing a change; tests live in `test/`.
- l10n classes are generated — edit the ARB sources, never the generated `app_localizations_*.dart` files.
- Sibling repos (`../Fulcrum`, `../Synapse`) are separate projects with their own toolchains; do not mix their dependencies into this one.
