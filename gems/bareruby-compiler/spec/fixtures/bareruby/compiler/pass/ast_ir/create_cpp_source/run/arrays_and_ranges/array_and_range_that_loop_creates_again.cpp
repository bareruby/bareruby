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
::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>*, int32_t);
int32_t begin_3(::BareRuby::aot::Range_1*);
int32_t end_4(::BareRuby::aot::Range_1*);
::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>* self_5, int32_t index_6) {
  ::BareRuby::Nilable<int32_t>* element_7{};
  return (element_7 = self_5->at(index_6), element_7 != nullptr ? *element_7 : ::BareRuby::Nilable<int32_t>{});
}
int32_t begin_3(::BareRuby::aot::Range_1* self_8) {
  return self_8->begin;
}
int32_t end_4(::BareRuby::aot::Range_1* self_9) {
  return self_9->end;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_10{&main_object};
    ::BareRuby::Array<::BareRuby::Nilable<int32_t>>* list_11{};
    ::BareRuby::aot::Range_1* range_12{};
    bool i_13{};
    ::BareRuby::Nilable<int32_t> a_14{};
    int32_t b_15{};
    ::BareRuby::Nilable<int32_t> arg_20{};
    ::BareRuby::Nilable<int32_t> arg_21{};
    int32_t arg_22{};
    int32_t arg_23{};
    ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 2> region_16{};
    ::BareRuby::aot::Range_1 region_17{};
    ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 2> region_18{};
    ::BareRuby::aot::Range_1 region_19{};
    list_11 = region_16.assign({::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::Nilable<int32_t>{true, 2}});
    range_12 = &(region_17 = ::BareRuby::aot::Range_1{1, 2, false});
    i_13 = true;
    while (i_13) {
      list_11 = (arg_20 = ::BareRuby::aot::aref_2(list_11, 1), arg_21 = ::BareRuby::aot::aref_2(list_11, 0), region_18.assign({arg_20, arg_21}));
      range_12 = (arg_22 = ::BareRuby::aot::end_4(range_12), arg_23 = ::BareRuby::aot::begin_3(range_12), &(region_19 = ::BareRuby::aot::Range_1{arg_22, arg_23, false}));
      i_13 = false;
    }
    a_14 = ::BareRuby::aot::aref_2(list_11, 0);
    b_15 = ::BareRuby::aot::begin_3(range_12);
  }
}
