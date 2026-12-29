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
int32_t end_2(::BareRuby::aot::Range_1*);
int32_t second_3(::BareRuby::aot::Object*, ::BareRuby::aot::Range_1*, ::BareRuby::aot::Range_1*);
int32_t end_2(::BareRuby::aot::Range_1* self_4) {
  return self_4->end;
}
int32_t second_3(::BareRuby::aot::Object* self_5, ::BareRuby::aot::Range_1* first_6, ::BareRuby::aot::Range_1* second_7) {
  return ::BareRuby::aot::end_2(second_7);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_8{&main_object};
    int32_t a_9{};
    ::BareRuby::aot::Range_1* arg_12{};
    ::BareRuby::aot::Range_1* arg_13{};
    ::BareRuby::aot::Range_1 region_10{};
    ::BareRuby::aot::Range_1 region_11{};
    a_9 = (arg_12 = &(region_10 = ::BareRuby::aot::Range_1{1, 2, false}), arg_13 = &(region_11 = ::BareRuby::aot::Range_1{3, 4, false}), ::BareRuby::aot::second_3(self_8, arg_12, arg_13));
  }
}
