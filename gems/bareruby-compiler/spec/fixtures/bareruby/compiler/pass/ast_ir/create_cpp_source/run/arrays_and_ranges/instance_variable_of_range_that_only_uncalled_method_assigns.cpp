#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Range_1;
struct Object {};
struct Range_1 {
  int32_t begin{};
  int32_t end{};
  bool exclude_end{};
};
int32_t tag_2(::BareRuby::aot::Range_1*);
int32_t tag_2(::BareRuby::aot::Range_1* self_3) {
  return 2;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_4{&main_object};
    int32_t a_5{};
    ::BareRuby::aot::Range_1 region_6{};
    a_5 = ::BareRuby::aot::tag_2(&(region_6 = ::BareRuby::aot::Range_1{1, 2, false}));
  }
}
