#include "napi/native_api.h"
#include "client_bridge.h"

#include <charconv>
#include <cstdio>
#include <cstring>
#include <new>
#include <memory>
#include <string>
#include <vector>

namespace {
struct Work {
    napi_async_work task = nullptr;
    napi_deferred promise = nullptr;
    uint32_t op = 0, a = 0, b = 0, c = 0;
    uint64_t id = 0;
    std::vector<uint8_t> input, output;
    std::vector<std::string> paths;
    std::string destination;
    c1_reply reply{};
};
bool text(napi_env env, napi_value value, std::string &out) {
    size_t size = 0;
    if (napi_get_value_string_utf8(env, value, nullptr, 0, &size) != napi_ok || size > 8192) return false;
    std::vector<char> bytes(size + 1);
    if (napi_get_value_string_utf8(env, value, bytes.data(), bytes.size(), &size) != napi_ok) return false;
    out.assign(bytes.data(), size);
    return out.find('\0') == std::string::npos;
}
bool handle(napi_env env, napi_value value, uint64_t &id) {
    std::string s;
    if (!text(env, value, s)) return false;
    auto converted = std::from_chars(s.data(), s.data() + s.size(), id);
    return converted.ec == std::errc{} && converted.ptr == s.data() + s.size();
}
napi_value invalid(napi_env env, const char *reason) {
    napi_throw_error(env, nullptr, reason);
    return nullptr;
}
napi_value pack(napi_env env, c1_reply r, const std::vector<uint8_t> &data) {
    napi_value obj, fields, bytes;
    if (napi_create_object(env, &obj) != napi_ok ||
        napi_create_array_with_length(env, 12, &fields) != napi_ok) return nullptr;
    for (uint32_t i = 0; i < 12; ++i) {
        napi_value value;
        char digits[21];
        const int length = std::snprintf(digits, sizeof(digits), "%llu",
                                         static_cast<unsigned long long>(c1_value(r, i)));
        if (length < 0 || size_t(length) >= sizeof(digits) ||
            napi_create_string_utf8(env, digits, size_t(length), &value) != napi_ok ||
            napi_set_element(env, fields, i, value) != napi_ok) return nullptr;
    }
    void *out = nullptr;
    if (napi_create_arraybuffer(env, data.size(), &out, &bytes) != napi_ok) return nullptr;
    if (!data.empty()) {
        if (!out) return nullptr;
        std::memcpy(out, data.data(), data.size());
    }
    if (napi_set_named_property(env, obj, "fields", fields) != napi_ok ||
        napi_set_named_property(env, obj, "bytes", bytes) != napi_ok) return nullptr;
    return obj;
}
void execute(napi_env, void *ctx) try {
    auto &w = *static_cast<Work *>(ctx);
    if (w.op == 19) {
        if (w.b == 0 || w.b > wnpd_capabilities().max_pdf_bytes) {
            w.reply.values[0] = WNPD_RESOURCE_LIMIT; return;
        }
        w.output.resize(w.b);
        auto result = c1_read(w.id, w.a, w.output.data(), w.output.size());
        w.reply.values[0] = result.code;
        if (result.code != WNPD_OK || result.bytes != w.b) {
            w.output.clear();
            if (result.code == WNPD_OK) w.reply.values[0] = WNPD_OUTPUT_VALIDATION;
        }
        return;
    }
    std::vector<const char *> paths;
    for (auto &p : w.paths) paths.push_back(p.c_str());
    w.reply = c1_call(w.op, w.id, w.a, w.b, w.c, w.input.data(), w.input.size(),
                      paths.data(), static_cast<uint32_t>(paths.size()),
                      w.destination.empty() ? nullptr : w.destination.c_str());
} catch (const std::bad_alloc &) {
    static_cast<Work *>(ctx)->reply.values[0] = WNPD_WORKING_MEMORY_LIMIT;
} catch (...) {
    static_cast<Work *>(ctx)->reply.values[0] = WNPD_INTERNAL;
}
void complete(napi_env env, napi_status status, void *ctx) {
    std::unique_ptr<Work> w(static_cast<Work *>(ctx));
    if (status != napi_ok) w->reply.values[0] = WNPD_INTERNAL;
    napi_value result = pack(env, w->reply, w->output);
    if (result) napi_resolve_deferred(env, w->promise, result);
    else {
        napi_value reason;
        if (napi_get_undefined(env, &reason) == napi_ok)
            napi_reject_deferred(env, w->promise, reason);
    }
    napi_delete_async_work(env, w->task);
}
napi_value invoke(napi_env env, napi_callback_info info) try {
    size_t count = 8;
    napi_value args[8];
    if (napi_get_cb_info(env, info, &count, args, nullptr, nullptr) != napi_ok || count != 8)
        return invalid(env, "Invalid bridge arguments");
    auto w = std::make_unique<Work>();
    if (napi_get_value_uint32(env, args[0], &w->op) != napi_ok || !handle(env, args[1], w->id) ||
        napi_get_value_uint32(env, args[2], &w->a) != napi_ok ||
        napi_get_value_uint32(env, args[3], &w->b) != napi_ok ||
        napi_get_value_uint32(env, args[4], &w->c) != napi_ok)
        return invalid(env, "Invalid bridge parameters");
    void *bytes = nullptr;
    size_t len = 0;
    uint32_t paths = 0;
    const auto cap = wnpd_capabilities();
    if (napi_get_arraybuffer_info(env, args[5], &bytes, &len) != napi_ok || len > cap.max_raw_bytes ||
        napi_get_array_length(env, args[6], &paths) != napi_ok || paths > cap.max_items ||
        !text(env, args[7], w->destination)) return invalid(env, "Invalid resource bounds");
    if (len) {
        auto *start = static_cast<uint8_t *>(bytes);
        w->input.assign(start, start + len);
    }
    for (uint32_t i = 0; i < paths; ++i) {
        napi_value el;
        std::string path;
        if (napi_get_element(env, args[6], i, &el) != napi_ok || !text(env, el, path))
            return invalid(env, "Invalid source path");
        w->paths.push_back(path);
    }
    napi_value promise, name;
    if (napi_create_promise(env, &w->promise, &promise) != napi_ok ||
        napi_create_string_utf8(env, "PrivateDocs Rust job", NAPI_AUTO_LENGTH, &name) != napi_ok ||
        napi_create_async_work(env, nullptr, name, execute, complete, w.get(), &w->task) != napi_ok)
        return invalid(env, "Cannot prepare Rust worker");
    if (napi_queue_async_work(env, w->task) != napi_ok) {
        napi_delete_async_work(env, w->task);
        return invalid(env, "Cannot start Rust worker");
    }
    w.release();
    return promise;
} catch (...) {
    return invalid(env, "Cannot allocate bridge worker");
}
napi_value inspect(napi_env env, napi_callback_info info) try {
    size_t n = 3;
    napi_value args[3];
    uint32_t op = 0, a = 0;
    uint64_t id = 0;
    if (napi_get_cb_info(env, info, &n, args, nullptr, nullptr) != napi_ok || n != 3 ||
        napi_get_value_uint32(env, args[0], &op) != napi_ok || !handle(env, args[1], id) ||
        napi_get_value_uint32(env, args[2], &a) != napi_ok) return invalid(env, "Invalid inspection");
    if (op != C1_CAPS && op != C1_POLL && op != C1_CANCEL && op != C1_ITEM && op != C1_RELEASE &&
        op != C1_RESULT && op != C1_EDIT_STATE && op != C1_SESSION)
        return invalid(env, "Operation must use a worker");
    napi_value result = pack(env, c1_call(op, id, a, 0, 0, nullptr, 0, nullptr, 0, nullptr), {});
    return result ? result : invalid(env, "Cannot allocate bridge reply");
} catch (...) {
    return invalid(env, "Cannot inspect bridge");
}
napi_value init(napi_env env, napi_value exports) {
    napi_property_descriptor functions[] = {
        {"invoke", nullptr, invoke, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"inspect", nullptr, inspect, nullptr, nullptr, nullptr, napi_default, nullptr},
    };
    napi_define_properties(env, exports, sizeof(functions)/sizeof(functions[0]), functions);
    return exports;
}
napi_module module = {1, 0, nullptr, init, "entry", nullptr, {0}};
}
extern "C" __attribute__((constructor)) void register_private_docs() { napi_module_register(&module); }
