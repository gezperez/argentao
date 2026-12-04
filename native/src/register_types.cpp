#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

#include "argentao_engine.h"
#include "argentao_password.h"
#include "argentao_snapshot.h"
#include "argentao_space.h"
#include "argentao_think.h"

using namespace godot;

static void initialize_argentao(ModuleInitializationLevel level) {
    if (level != MODULE_INITIALIZATION_LEVEL_SCENE) {
        return;
    }
    GDREGISTER_CLASS(ArgentaoEngine);
    GDREGISTER_CLASS(ArgentaoSpace);
    GDREGISTER_CLASS(ArgentaoPassword);
    GDREGISTER_CLASS(ArgentaoThink);
    GDREGISTER_CLASS(ArgentaoSnapshot);
}

static void uninitialize_argentao(ModuleInitializationLevel level) {
    (void)level;
}

extern "C" {
GDExtensionBool GDE_EXPORT argentao_init(GDExtensionInterfaceGetProcAddress get_proc_address, GDExtensionClassLibraryPtr library, GDExtensionInitialization *initialization) {
    GDExtensionBinding::InitObject init_obj(get_proc_address, library, initialization);
    init_obj.register_initializer(initialize_argentao);
    init_obj.register_terminator(uninitialize_argentao);
    init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init_obj.init();
}
}
