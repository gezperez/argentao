#include "argentao_engine.h"

#include <godot_cpp/core/class_db.hpp>

#include "engine/version.h"

using namespace godot;

void ArgentaoEngine::_bind_methods() {
    ClassDB::bind_method(D_METHOD("version"), &ArgentaoEngine::version);
}

String ArgentaoEngine::version() const {
    return String::utf8(engine::version().c_str());
}
