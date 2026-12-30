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
  ::BareRuby::ArrayRegion<int32_t, 3> region_15{};
  {
    if (c_13) {
      return ::BareRuby::Nilable<int32_t>{true, 7};
    } else {
      arg_16 = 8;
    }
  }
  list_14 = region_15.assign({n_12, arg_16, n_12});
  return ::BareRuby::aot::aref_2(list_14, 1);
}
int32_t last_5(::BareRuby::aot::Object* self_17, int32_t n_18, bool c_19) {
  ::BareRuby::aot::Range_1* range_20{};
  ::BareRuby::aot::Range_1 region_21{};
  if (c_19) {
    return 5;
  }
  range_20 = &(region_21 = ::BareRuby::aot::Range_1{n_18, 4, false});
  return ::BareRuby::aot::end_3(range_20);
}
int32_t never_6(::BareRuby::aot::Object* self_22, int32_t n_23) {
  ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 3> region_24{};
  {
    return 6;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_25{&main_object};
    ::BareRuby::Nilable<int32_t> a_26{};
    ::BareRuby::Nilable<int32_t> b_27{};
    int32_t c_28{};
    int32_t d_29{};
    int32_t e_30{};
    a_26 = ::BareRuby::aot::pick_4(self_25, 1, true);
    b_27 = ::BareRuby::aot::pick_4(self_25, 1, false);
    c_28 = ::BareRuby::aot::last_5(self_25, 1, true);
    d_29 = ::BareRuby::aot::last_5(self_25, 1, false);
    e_30 = ::BareRuby::aot::never_6(self_25, 1);
  }
}
