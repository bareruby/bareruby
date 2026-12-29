#include <cstdint>
#include "nilable.hpp"
#include "array.hpp"

namespace BareRuby::aot {
struct Range_1;
struct Object {};
struct Range_1 {
  int32_t begin{};
  int32_t end{};
  bool exclude_end{};
};
::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<int32_t>*, int32_t);
int32_t end_3(::BareRuby::aot::Range_1*);
::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object*, int32_t, bool);
int32_t last_5(::BareRuby::aot::Object*, int32_t, bool);
int32_t never_6(::BareRuby::aot::Object*, int32_t);
::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<int32_t>* self_7, int32_t index_8) {
  int32_t* element_9{};
  return (element_9 = self_7->at(index_8), element_9 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_9} : ::BareRuby::Nilable<int32_t>{});
}
int32_t end_3(::BareRuby::aot::Range_1* self_10) {
  return self_10->end;
}
::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object* self_11, int32_t n_12, bool c_13) {
  ::BareRuby::Array<int32_t>* list_14{};
  int32_t arg_16{};
  int32_t arg_17{};
  ::BareRuby::ArrayRegion<int32_t, 3> region_15{};
  arg_16 = n_12;
  {
    if (c_13) {
      return ::BareRuby::Nilable<int32_t>{true, 7};
    } else {
      arg_17 = 8;
    }
  }
  list_14 = region_15.assign({arg_16, arg_17, n_12});
  return ::BareRuby::aot::aref_2(list_14, 1);
}
int32_t last_5(::BareRuby::aot::Object* self_18, int32_t n_19, bool c_20) {
  ::BareRuby::aot::Range_1* range_21{};
  int32_t arg_23{};
  ::BareRuby::aot::Range_1 region_22{};
  arg_23 = n_19;
  if (c_20) {
    return 5;
  }
  range_21 = &(region_22 = ::BareRuby::aot::Range_1{arg_23, 4, false});
  return ::BareRuby::aot::end_3(range_21);
}
int32_t never_6(::BareRuby::aot::Object* self_24, int32_t n_25) {
  ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 3> region_26{};
  {
    return 6;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_27{&main_object};
    ::BareRuby::Nilable<int32_t> a_28{};
    ::BareRuby::Nilable<int32_t> b_29{};
    int32_t c_30{};
    int32_t d_31{};
    int32_t e_32{};
    a_28 = ::BareRuby::aot::pick_4(self_27, 1, true);
    b_29 = ::BareRuby::aot::pick_4(self_27, 1, false);
    c_30 = ::BareRuby::aot::last_5(self_27, 1, true);
    d_31 = ::BareRuby::aot::last_5(self_27, 1, false);
    e_32 = ::BareRuby::aot::never_6(self_27, 1);
  }
}
