#include <cstdint>
#include "nilable.hpp"
#include "array.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t one_1(::BareRuby::aot::Object*, ::BareRuby::Proc);
int32_t one_2(::BareRuby::aot::Object*, ::BareRuby::Array<int32_t>*, ::BareRuby::Proc);
int32_t two_3(::BareRuby::aot::Object*, ::BareRuby::Array<int32_t>*, ::BareRuby::Proc);
int32_t block_4();
int32_t block_5(::BareRuby::Array<int32_t>*);
int32_t block_6(::BareRuby::Array<int32_t>*);
int32_t one_1(::BareRuby::aot::Object* self_7, ::BareRuby::Proc block_8) {
  return ::BareRuby::aot::block_4();
}
int32_t one_2(::BareRuby::aot::Object* self_9, ::BareRuby::Array<int32_t>* v_10, ::BareRuby::Proc block_11) {
  return ::BareRuby::aot::block_5(v_10);
}
int32_t two_3(::BareRuby::aot::Object* self_12, ::BareRuby::Array<int32_t>* v_13, ::BareRuby::Proc block_14) {
  return ::BareRuby::aot::block_6(v_13);
}
int32_t block_4() {
  int32_t b_15{};
  b_15 = 8;
  return b_15;
}
int32_t block_5(::BareRuby::Array<int32_t>* values_16) {
  ::BareRuby::Nilable<int32_t> a_17{};
  int32_t b_18{};
  int32_t length_19{};
  int32_t arg_20{};
  int32_t arg_21{};
  length_19 = values_16 == nullptr ? 0 : values_16->length;
  if (length_19 > 0) {
    a_17 = ::BareRuby::Nilable<int32_t>{true, values_16->elements[0]};
  } else if (values_16 != nullptr) {
    a_17 = ::BareRuby::Nilable<int32_t>{true, 7};
  }
  if (length_19 > 1) {
    b_18 = values_16->elements[1];
  } else {
    b_18 = 8;
  }
  if (a_17.present) {
    return (arg_20 = a_17.value, arg_21 = b_18, ::BareRuby::Integer::plus(arg_20, arg_21));
  } else {
    return b_18;
  }
}
int32_t block_6(::BareRuby::Array<int32_t>* values_22) {
  ::BareRuby::Nilable<int32_t> a_23{};
  int32_t b_24{};
  ::BareRuby::Nilable<int32_t> c_25{};
  int32_t length_26{};
  int32_t taken_27{};
  int32_t arg_28{};
  int32_t arg_29{};
  length_26 = values_22->length;
  taken_27 = length_26 < 2 ? 0 : length_26 < 3 ? length_26 - 2 : 1;
  if (length_26 > 0) {
    a_23 = ::BareRuby::Nilable<int32_t>{true, values_22->elements[0]};
  }
  if (taken_27 > 0) {
    b_24 = values_22->elements[1];
  } else {
    b_24 = 5;
  }
  if (length_26 > 1 + taken_27) {
    c_25 = ::BareRuby::Nilable<int32_t>{true, values_22->elements[1 + taken_27]};
  }
  if (c_25.present) {
    return (arg_28 = c_25.value, arg_29 = b_24, ::BareRuby::Integer::plus(arg_28, arg_29));
  } else {
    return 0;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_30{&main_object};
    ::BareRuby::Array<int32_t>* v_31{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_33{};
    ::BareRuby::ArrayRegion<int32_t, 1> region_32{};
    v_31 = nullptr;
    ::BareRuby::Kernel::show(::BareRuby::aot::one_1(self_30, ::BareRuby::Proc{1, nullptr}));
    if (::BareRuby::Integer::less(::BareRuby::aot::two_3(self_30, region_33.assign({1, 2}), ::BareRuby::Proc{2, nullptr}), 8)) {
      v_31 = region_32.assign({5});
    }
    ::BareRuby::Kernel::show(::BareRuby::aot::one_2(self_30, v_31, ::BareRuby::Proc{3, nullptr}));
  }
}
