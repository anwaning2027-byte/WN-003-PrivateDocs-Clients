#include <jni.h>
#include <string>
#include <vector>
#include "client_bridge.h"

static std::string string_value(JNIEnv *env, jstring value) {
    if (!value) return {};
    const char *utf = env->GetStringUTFChars(value, nullptr);
    if (!utf) return {};
    try {
        std::string result(utf);
        env->ReleaseStringUTFChars(value, utf);
        return result;
    } catch (...) {
        env->ReleaseStringUTFChars(value, utf);
        throw;
    }
}

extern "C" JNIEXPORT jlongArray JNICALL
Java_online_anwaning_privatedocs_NativeTransport_invoke(JNIEnv *env, jobject, jint op, jlong id,
    jint a, jint b, jint c, jbyteArray payload, jobjectArray paths, jstring directory) try {
    std::vector<uint8_t> data;
    if (payload) {
        const jsize size = env->GetArrayLength(payload);
        if (size < 0 || uint64_t(size) > wnpd_capabilities().max_raw_bytes)
            return nullptr;
        data.resize(size);
        if (size) env->GetByteArrayRegion(payload, 0, size, reinterpret_cast<jbyte *>(data.data()));
    }
    if (env->ExceptionCheck()) return nullptr;
    std::vector<std::string> owned;
    const jsize count = paths ? env->GetArrayLength(paths) : 0;
    if (count < 0 || uint32_t(count) > wnpd_capabilities().max_items) return nullptr;
    for (jsize i = 0; i < count; ++i) {
        auto string = static_cast<jstring>(env->GetObjectArrayElement(paths, i));
        owned.push_back(string_value(env, string));
        if (string) env->DeleteLocalRef(string);
        if (env->ExceptionCheck()) return nullptr;
    }
    std::vector<const char *> pointers;
    for (const auto &path : owned) pointers.push_back(path.c_str());
    const auto dest = string_value(env, directory);
    if (env->ExceptionCheck()) return nullptr;
    auto result = c1_call(op, id, a, b, c, data.data(), data.size(), pointers.data(), count,
                          directory ? dest.c_str() : nullptr);
    jlong values[12];
    for (unsigned i = 0; i < 12; ++i) values[i] = static_cast<jlong>(c1_value(result, i));
    jlongArray reply = env->NewLongArray(12);
    if (reply) env->SetLongArrayRegion(reply, 0, 12, values);
    return reply;
} catch (...) {
    return nullptr;
}

extern "C" JNIEXPORT jbyteArray JNICALL
Java_online_anwaning_privatedocs_NativeTransport_copy(JNIEnv *env, jobject, jlong job, jint slot, jint length) {
    if (length <= 0 || uint64_t(length) > wnpd_capabilities().max_pdf_bytes) return nullptr;
    jbyteArray result = env->NewByteArray(length);
    if (!result) return nullptr;
    auto *data = env->GetByteArrayElements(result, nullptr);
    if (!data) return nullptr;
    auto copied = c1_read(job, slot, reinterpret_cast<uint8_t *>(data), length);
    const bool ok = copied.code == WNPD_OK && copied.bytes == static_cast<uint64_t>(length);
    env->ReleaseByteArrayElements(result, data, ok ? 0 : JNI_ABORT);
    return ok ? result : nullptr;
}
