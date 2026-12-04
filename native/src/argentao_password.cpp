#include "argentao_password.h"

#include <godot_cpp/core/class_db.hpp>

extern "C" {
#include "argon2.h"
}

using namespace godot;

void ArgentaoPassword::_bind_methods() {
    ClassDB::bind_method(D_METHOD("argon2id", "password", "salt", "memory_kib", "iterations", "lanes", "length"), &ArgentaoPassword::argon2id);
}

PackedByteArray ArgentaoPassword::argon2id(const PackedByteArray &password, const PackedByteArray &salt, int memory_kib, int iterations, int lanes, int length) const {
    PackedByteArray out;
    if (memory_kib < 8 || iterations < 1 || lanes < 1 || length < 4 || password.size() == 0 || salt.size() < 8) {
        return out;
    }
    out.resize(length);
    int rc = argon2id_hash_raw(static_cast<uint32_t>(iterations), static_cast<uint32_t>(memory_kib), static_cast<uint32_t>(lanes),
            password.ptr(), static_cast<size_t>(password.size()), salt.ptr(), static_cast<size_t>(salt.size()),
            out.ptrw(), static_cast<size_t>(length));
    if (rc != ARGON2_OK) {
        out.resize(0);
    }
    return out;
}
