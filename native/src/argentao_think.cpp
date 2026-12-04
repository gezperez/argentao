#include "argentao_think.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void ArgentaoThink::_bind_methods() {
    ClassDB::bind_method(D_METHOD("load", "root"), &ArgentaoThink::load);
    ClassDB::bind_method(D_METHOD("check", "line"), &ArgentaoThink::check);
    ClassDB::bind_method(D_METHOD("act_consts", "json"), &ArgentaoThink::act_consts);
    ClassDB::bind_method(D_METHOD("counts"), &ArgentaoThink::counts);
    ClassDB::bind_method(D_METHOD("reset_counts"), &ArgentaoThink::reset_counts);
}

bool ArgentaoThink::load(const String &root) {
    try {
        tables_ = std::make_unique<engine::think::Tables>(root.utf8().get_data());
    } catch (const std::exception &) {
        tables_.reset();
        return false;
    }
    return true;
}

String ArgentaoThink::check(const String &line) {
    if (!tables_) return "not loaded";
    try {
        return String::utf8(engine::think::check(*tables_, line.utf8().get_data(), counts_).c_str());
    } catch (const std::exception &e) {
        return String("exception: ") + String::utf8(e.what());
    }
}

String ArgentaoThink::act_consts(const String &json) {
    if (!tables_) return "not loaded";
    try {
        return String::utf8(engine::act::check_consts(tables_->act_k, engine::json::parse(json.utf8().get_data())).c_str());
    } catch (const std::exception &e) {
        return String("exception: ") + String::utf8(e.what());
    }
}

Dictionary ArgentaoThink::counts() const {
    Dictionary out;
    for (const auto &kv : counts_) out[String::utf8(kv.first.c_str())] = int64_t(kv.second);
    return out;
}

void ArgentaoThink::reset_counts() {
    counts_.clear();
}
