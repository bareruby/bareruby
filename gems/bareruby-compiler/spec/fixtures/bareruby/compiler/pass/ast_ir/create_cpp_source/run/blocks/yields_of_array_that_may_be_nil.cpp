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
    return ::BareRuby::Integer::plus(a_17.value, b_18);
  } else {
    return b_18;
  }
}
int32_t block_6(::BareRuby::Array<int32_t>* values_20) {
  ::BareRuby::Nilable<int32_t> a_21{};
  int32_t b_22{};
  ::BareRuby::Nilable<int32_t> c_23{};
  int32_t length_24{};
  int32_t taken_25{};
  length_24 = values_20->length;
  taken_25 = length_24 < 2 ? 0 : length_24 < 3 ? length_24 - 2 : 1;
  if (length_24 > 0) {
    a_21 = ::BareRuby::Nilable<int32_t>{true, values_20->elements[0]};
  }
  if (taken_25 > 0) {
    b_22 = values_20->elements[1];
  } else {
    b_22 = 5;
  }
  if (length_24 > 1 + taken_25) {
    c_23 = ::BareRuby::Nilable<int32_t>{true, values_20->elements[1 + taken_25]};
  }
  if (c_23.present) {
    return ::BareRuby::Integer::plus(c_23.value, b_22);
  } else {
    return 0;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_26{&main_object};
    ::BareRuby::Array<int32_t>* v_27{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_29{};
    ::BareRuby::ArrayRegion<int32_t, 1> region_28{};
    v_27 = nullptr;
    ::BareRuby::Kernel::show(::BareRuby::aot::one_1(self_26, ::BareRuby::Proc{1, nullptr}));
    if (::BareRuby::Integer::less(::BareRuby::aot::two_3(self_26, region_29.assign({1, 2}), ::BareRuby::Proc{2, nullptr}), 8)) {
      v_27 = region_28.assign({5});
    }
    ::BareRuby::Kernel::show(::BareRuby::aot::one_2(self_26, v_27, ::BareRuby::Proc{3, nullptr}));
  }
}
