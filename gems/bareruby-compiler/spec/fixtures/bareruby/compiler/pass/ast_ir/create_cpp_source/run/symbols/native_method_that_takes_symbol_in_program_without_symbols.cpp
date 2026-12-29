#include <cstdint>
#include "nilable.hpp"
#include "symbol_table.hpp"
#include "main.native.hpp"

const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
  {"", 0},
};

namespace BareRuby::aot {
struct Object {};
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_1{&main_object};
  }
}
