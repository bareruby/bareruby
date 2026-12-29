#include <cstdint>
#include "nilable.hpp"
#include "symbol_table.hpp"
#include "main.native.hpp"

const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
  {"", 0},
  {"ready", 5},
  {"\042a\134\012\0001\303\251", 8},
  {"[]=", 3},
};

namespace BareRuby::aot {
struct Object {};
uint32_t pick_1(::BareRuby::aot::Object*, bool);
uint32_t pick_1(::BareRuby::aot::Object* self_2, bool first_3) {
  if (first_3) {
    return 1u;
  } else {
    return 2u;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_4{&main_object};
    uint32_t kept_5{};
    kept_5 = 1u;
    ::BareRuby::Object::show(kept_5);
    ::BareRuby::Object::show(::BareRuby::aot::pick_1(self_4, true));
    ::BareRuby::Object::show(::BareRuby::aot::pick_1(self_4, false));
    ::BareRuby::Object::show(::BareRuby::Object::picked(3u));
  }
}
