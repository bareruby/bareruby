#include <cstdint>
#include "nilable.hpp"
#include "array.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t length_1(::BareRuby::Array<int32_t>*);
int32_t length_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>*);
int32_t ends_3(::BareRuby::Array<int32_t>*);
int32_t length_1(::BareRuby::Array<int32_t>* self_4) {
  return self_4->length;
}
int32_t length_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>* self_5) {
  return self_5->length;
}
int32_t ends_3(::BareRuby::Array<int32_t>* self_6) {
  int32_t* element_8{};
  ::BareRuby::Nilable<int32_t> arg_9{};
  int32_t* element_10{};
  ::BareRuby::Nilable<int32_t> arg_11{};
  ::BareRuby::Nilable<int32_t> arg_12{};
  ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 3> region_7{};
  return ::BareRuby::aot::length_2((arg_9 = (element_8 = self_6->at(0), element_8 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_8} : ::BareRuby::Nilable<int32_t>{}), arg_11 = (element_10 = self_6->at(-1), element_10 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_10} : ::BareRuby::Nilable<int32_t>{}), arg_12 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::length_1(self_6)}, region_7.assign({arg_9, arg_11, arg_12})));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_13{&main_object};
    int32_t a_14{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_15{};
    a_14 = ::BareRuby::aot::ends_3(region_15.assign({1, 2}));
  }
}
