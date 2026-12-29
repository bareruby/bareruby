#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Object {};
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_1{&main_object};
      ::BareRuby::Object::show(1);
      if (::BareRuby::current == nullptr) std::terminate();
      throw;
    }
  } catch (...) {
    std::terminate();
  }
}
