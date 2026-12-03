#pragma once
// Argon2id for the server's passwords (docs/SERVER.md section 15). A thin
// binding of the reference implementation in native/third_party/argon2/:
// the raw hash only. The stored text (`argon2id$v=19$m=..,t=..,p=..$salt$hash`)
// is built and read in GDScript (server/password.gd).
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

namespace godot {

class ArgentaoPassword : public RefCounted {
    GDCLASS(ArgentaoPassword, RefCounted)

protected:
    static void _bind_methods();

public:
    // The Argon2id (version 0x13) tag of `password` with `salt`: `memory_kib`
    // KiB, `iterations` passes, `lanes` lanes, `length` bytes. Empty when the
    // parameters are refused (salt under 8 bytes, memory under 8 * lanes, ...).
    PackedByteArray argon2id(const PackedByteArray &password, const PackedByteArray &salt, int memory_kib, int iterations, int lanes, int length) const;
};

}  // namespace godot
