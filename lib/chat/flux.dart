/// Stable across mode changes and late completions. Never reuse a Flux id.
bool isFluxId(String? id) => id?.startsWith('flux:') ?? false;
String chatId(String uuid, {required bool flux}) => flux ? 'flux:$uuid' : uuid;
