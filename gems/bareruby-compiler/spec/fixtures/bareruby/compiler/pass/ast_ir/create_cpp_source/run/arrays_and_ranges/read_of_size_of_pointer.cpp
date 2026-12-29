#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t pointer_size_1(::BareRuby::aot::Object*);
int32_t pointer_size_1(::BareRuby::aot::Object* self_2) {
  return static_cast<int32_t>(sizeof(void*));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_3{&main_object};
    int32_t a_4{};
    a_4 = ::BareRuby::aot::pointer_size_1(self_3);
  }
}
