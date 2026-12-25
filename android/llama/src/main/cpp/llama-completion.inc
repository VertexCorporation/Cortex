// JNI generation entry points share the active sampler and KV state with llama-android.cpp.
extern "C"
JNIEXPORT jint JNICALL
        Java_android_llama_cpp_LLamaAndroid_completion_1init(
        JNIEnv *env,
        jobject,
        jlong context_pointer,
jlong batch_pointer,
        jstring jtext,
jboolean format_chat,
        jint n_len
) {
g_stop_requested = false;

cached_token_chars.clear();

const auto context = reinterpret_cast<llama_context *>(context_pointer);
const auto batch = reinterpret_cast<llama_batch *>(batch_pointer);
common_batch_clear(*batch);
const auto text = env->GetStringUTFChars(jtext, 0);
if (!text) return 0;

// Clear the native KV cache before every generation — exact parity with
// iOS (LibLlama.swift completion_init clears before tokenizing). The Dart
// layer re-sends the FULL formatted conversation on every turn, so a dirty
// cache would accumulate stale turns from OTHER conversations (the
// cross-conversation context leak) on top of duplicated context, degraded
// output, and eventual n_ctx overflow → llama_decode failures.
llama_memory_clear(llama_get_memory(context), true);
LOGi("KV memory cleared before generation (conversation isolation).");

bool parse_special = (format_chat == JNI_TRUE);
const auto tokens_list = common_tokenize(context, text, true, parse_special);
env->ReleaseStringUTFChars(jtext, text);

if (!g_image_bytes.empty()) {
LOGi("completion_init: %zu image bytes available for multimodal processing.",
     static_cast<size_t>(g_image_bytes.size()));
// Hygiene: the image buffer belongs to THIS turn only. Without this, a
// photo attached in conversation A would be retained (memory) and reused
// by every subsequent generation until another image arrives.
{
    std::lock_guard<std::mutex> lock(g_image_mutex);
    g_image_bytes.clear();
    g_image_bytes.shrink_to_fit();
    LOGi("completion_init: released per-turn image buffer.");
}
}

// Kotlin allocates new_batch(nCtx, 0, 1) and passes that same capacity
// as n_len. llama_n_ctx can be rounded up; never use it alone as a bound.
// Reserve at least one generation slot. An empty batch ends completion_loop
// before sampling; partial or failed decodes must never expose old logits.
const auto limit = llama_n_batch(context);
if (n_len <= 0 || tokens_list.empty() || !limit ||
    tokens_list.size() >= static_cast<size_t>(n_len) ||
    tokens_list.size() >= llama_n_ctx(context)) {
    LOGe("Prompt does not fit the active context");
    return 0;
}

for (size_t offset = 0; offset < tokens_list.size();) {
    common_batch_clear(*batch);
    while (offset < tokens_list.size() && static_cast<size_t>(batch->n_tokens) < limit) {
        common_batch_add(*batch, tokens_list[offset], static_cast<int>(offset),
                         { 0 }, offset + 1 == tokens_list.size());
        ++offset;
    }
    if (g_stop_requested || llama_decode(context, *batch) != 0) {
        common_batch_clear(*batch);
        return 0;
    }
}
// The next position follows the WHOLE prompt, not just the final batch.
return static_cast<jint>(tokens_list.size());
}

extern "C"
JNIEXPORT jstring JNICALL
        Java_android_llama_cpp_LLamaAndroid_completion_1loop(
        JNIEnv * env,
        jobject,
        jlong context_pointer,
jlong batch_pointer,
        jlong sampler_pointer,
jint n_len,
        jobject intvar_ncur
) {
if (g_stop_requested) {
LOGi("Stop flag detected. Terminating completion_loop.");
g_stop_requested = false; // Reset flag for the next run.
return nullptr; // Signal completion to the Kotlin Flow.
}

const auto context = reinterpret_cast<llama_context *>(context_pointer);
const auto batch   = reinterpret_cast<llama_batch   *>(batch_pointer);
const auto sampler = reinterpret_cast<llama_sampler *>(sampler_pointer);
const auto model = llama_get_model(context);
const auto vocab = llama_model_get_vocab(model);

if (!la_int_var) {
    jclass localClass = env->GetObjectClass(intvar_ncur);
    la_int_var = static_cast<jclass>(env->NewGlobalRef(localClass));
    env->DeleteLocalRef(localClass);
}
if (!la_int_var_value) la_int_var_value = env->GetMethodID(la_int_var, "getValue", "()I");
if (!la_int_var_inc) la_int_var_inc = env->GetMethodID(la_int_var, "inc", "()V");

// check that batch has tokens before sampling
if (batch->n_tokens == 0) {
    LOGe("completion_loop() called with empty batch");
    return nullptr;
}

// sample the most likely token
const auto new_token_id = llama_sampler_sample(sampler, context, -1);

const auto n_cur = env->CallIntMethod(intvar_ncur, la_int_var_value);
if (llama_vocab_is_eog(vocab, new_token_id) || n_cur == n_len) {
return nullptr;
}

auto new_token_chars = common_token_to_piece(context, new_token_id);
cached_token_chars += new_token_chars;

// Check for common stop sequences in the accumulated output.
// Backstop for stop tokens whose GGUF may not mark them as end-of-generation;
// it covers the union of every supported chat-template family (ChatML,
// Llama 2/3, Gemma, Phi/GLM). The primary, per-architecture stop remains
// llama_vocab_is_eog() above.
const auto has_stop =
cached_token_chars.find("<|im_end|>") != std::string::npos ||
cached_token_chars.find("<end_of_turn>") != std::string::npos ||
cached_token_chars.find("<|endoftext|>") != std::string::npos ||
cached_token_chars.find("<|eot_id|>") != std::string::npos ||
cached_token_chars.find("<|end|>") != std::string::npos ||
cached_token_chars.find("</s>") != std::string::npos;
if (has_stop) {
cached_token_chars.clear();
return nullptr;
}

jstring new_token = nullptr;
if (is_valid_utf8(cached_token_chars.c_str())) {
    // Generated content is intentionally NOT logged (privacy): the piece is
    // still returned to the Kotlin flow for the UI.
    new_token = env->NewStringUTF(cached_token_chars.c_str());
    cached_token_chars.clear();
} else {
    new_token = env->NewStringUTF("");
}

common_batch_clear(*batch);
common_batch_add(*batch, new_token_id, n_cur, { 0 }, true);

env->CallVoidMethod(intvar_ncur, la_int_var_inc);

if (env->ExceptionCheck()) {
    LOGe("JNI exception after CallVoidMethod, cleaning up");
    if (new_token) env->DeleteLocalRef(new_token);
    env->ExceptionClear();
    return nullptr;
}

if (llama_decode(context, *batch) != 0) {
    LOGe("llama_decode() returned null");
    if (new_token) env->DeleteLocalRef(new_token);
    return nullptr;
}

return new_token;
}

extern "C"
JNIEXPORT void JNICALL
Java_android_llama_cpp_LLamaAndroid_clear_1image(JNIEnv *, jobject) {
    std::lock_guard<std::mutex> lock(g_image_mutex);
    g_image_bytes.clear();
    g_image_bytes.shrink_to_fit();
    LOGi("clear_image() released image buffer");
}

extern "C"
JNIEXPORT void JNICALL
Java_android_llama_cpp_LLamaAndroid_kv_1cache_1clear(JNIEnv *, jobject, jlong context) {
if (context == 0) {
__android_log_print(ANDROID_LOG_ERROR, "llama-android", "clearKv() FAILED: context pointer is null.");
return;
}

auto ctx = reinterpret_cast<llama_context *>(context);
llama_memory_clear(llama_get_memory(ctx), true);
__android_log_print(ANDROID_LOG_INFO, "llama-android", "KV cache successfully cleared.");
}
