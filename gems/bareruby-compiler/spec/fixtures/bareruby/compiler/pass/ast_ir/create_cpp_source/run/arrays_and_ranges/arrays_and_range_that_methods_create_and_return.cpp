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
int32_t length_2(::BareRuby::Array<int32_t>*);
int32_t length_3(::BareRuby::Array<int32_t>*);
int32_t end_4(::BareRuby::aot::Range_1*);
::BareRuby::Array<int32_t>* pair_5(::BareRuby::aot::Object*, ::BareRuby::ArrayRegion<int32_t, 2>*, int32_t);
::BareRuby::aot::Range_1* span_6(::BareRuby::aot::Object*, ::BareRuby::aot::Range_1*, int32_t);
::BareRuby::Array<int32_t>* last_7(::BareRuby::aot::Object*, ::BareRuby::ArrayRegion<int32_t, 1>*, bool);
int32_t length_2(::BareRuby::Array<int32_t>* self_8) {
  return self_8->length;
}
int32_t length_3(::BareRuby::Array<int32_t>* self_9) {
  return self_9->length;
}
int32_t end_4(::BareRuby::aot::Range_1* self_10) {
  return self_10->end;
}
::BareRuby::Array<int32_t>* pair_5(::BareRuby::aot::Object* self_11, ::BareRuby::ArrayRegion<int32_t, 2>* region_12, int32_t n_13) {
  return region_12->assign({n_13, 2});
}
::BareRuby::aot::Range_1* span_6(::BareRuby::aot::Object* self_14, ::BareRuby::aot::Range_1* region_15, int32_t n_16) {
  return &(*region_15 = ::BareRuby::aot::Range_1{1, n_16, false});
}
::BareRuby::Array<int32_t>* last_7(::BareRuby::aot::Object* self_17, ::BareRuby::ArrayRegion<int32_t, 1>* region_18, bool done_19) {
  if (done_19) {
    return region_18->assign({7});
  }
  return ::BareRuby::aot::last_7(self_17, region_18, true);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_20{&main_object};
    ::BareRuby::Array<int32_t>* a_21{};
    ::BareRuby::Array<int32_t>* b_22{};
    int32_t c_23{};
    int32_t d_24{};
    int32_t e_25{};
    int32_t f_26{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_27{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_28{};
    a_21 = ::BareRuby::aot::pair_5(self_20, &region_27, 3);
    b_22 = ::BareRuby::aot::pair_5(self_20, &region_28, 4);
    c_23 = ::BareRuby::aot::length_2(a_21);
    d_24 = ::BareRuby::aot::length_2(b_22);
    ::BareRuby::aot::Range_1 region_29{};
    e_25 = ::BareRuby::aot::end_4(::BareRuby::aot::span_6(self_20, &region_29, 9));
    ::BareRuby::ArrayRegion<int32_t, 1> region_30{};
    f_26 = ::BareRuby::aot::length_3(::BareRuby::aot::last_7(self_20, &region_30, false));
  }
}
