#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "array.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct IndexError_1;
struct RangeError_2;
struct Object {};
struct IndexError_1 {};
struct RangeError_2 {};
[[noreturn]] void fail_IndexError_3();
[[noreturn]] void fail_RangeError_4();
void initialize_5(::BareRuby::aot::IndexError_1*);
void initialize_6(::BareRuby::aot::RangeError_2*);
::BareRuby::Nilable<int32_t> aref_7(::BareRuby::Array<int32_t>*, int32_t);
int32_t aset_8(::BareRuby::Array<int32_t>*, int32_t, int32_t);
int32_t first_set_9(::BareRuby::Array<int32_t>*, int32_t);
int32_t stepped_10(::BareRuby::Array<int32_t>*, int32_t);
int32_t stored_11(::BareRuby::aot::Object*, ::BareRuby::Array<int32_t>*, int32_t);
[[noreturn]] void fail_IndexError_3() {
  ::BareRuby::aot::IndexError_1* region_12 = ::BareRuby::allocate_exception<::BareRuby::aot::IndexError_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_5(region_12);
  throw region_12;
}
[[noreturn]] void fail_RangeError_4() {
  ::BareRuby::aot::RangeError_2* region_13 = ::BareRuby::allocate_exception<::BareRuby::aot::RangeError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_6(region_13);
  throw region_13;
}
void initialize_5(::BareRuby::aot::IndexError_1* self_14) {
}
void initialize_6(::BareRuby::aot::RangeError_2* self_15) {
}
::BareRuby::Nilable<int32_t> aref_7(::BareRuby::Array<int32_t>* self_16, int32_t index_17) {
  int32_t* element_18{};
  return (element_18 = self_16->at(index_17), element_18 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_18} : ::BareRuby::Nilable<int32_t>{});
}
int32_t aset_8(::BareRuby::Array<int32_t>* self_19, int32_t index_20, int32_t value_21) {
  int32_t* element_22{};
  return (element_22 = self_19->at(index_20), (element_22 != nullptr ? static_cast<void>(0) : index_20 < 0 ? ::BareRuby::aot::fail_IndexError_3() : ::BareRuby::aot::fail_RangeError_4()), *element_22 = value_21, value_21);
}
int32_t first_set_9(::BareRuby::Array<int32_t>* self_23, int32_t value_24) {
  int32_t arg_25{};
  int32_t* element_26{};
  return (arg_25 = ::BareRuby::aot::stepped_10(self_23, value_24), element_26 = self_23->at(0), (element_26 != nullptr ? static_cast<void>(0) : 0 < 0 ? ::BareRuby::aot::fail_IndexError_3() : ::BareRuby::aot::fail_RangeError_4()), *element_26 = arg_25, arg_25);
}
int32_t stepped_10(::BareRuby::Array<int32_t>* self_27, int32_t value_28) {
  ::BareRuby::Object::show(value_28);
  return value_28;
}
int32_t stored_11(::BareRuby::aot::Object* self_29, ::BareRuby::Array<int32_t>* array_30, int32_t index_31) {
  ::BareRuby::Nilable<int32_t> left_32{};
  int32_t value_35{};
  int32_t value_39{};
  {
    const std::size_t top_36 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::aset_8(array_30, index_31, 9);
      if ((left_32 = ::BareRuby::aot::aref_7(array_30, index_31)).present) {
        return left_32.value;
      } else {
        return 0;
      }
    } catch (::BareRuby::aot::IndexError_1* exception_33) {
      ::BareRuby::Handling handling_34{exception_33};
      value_35 = 5;
      ::BareRuby::exception_top = top_36;
      return value_35;
    } catch (::BareRuby::aot::RangeError_2* exception_37) {
      ::BareRuby::Handling handling_38{exception_37};
      value_39 = 6;
      ::BareRuby::exception_top = top_36;
      return value_39;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_40{&main_object};
      ::BareRuby::Array<int32_t>* a_41{};
      ::BareRuby::Nilable<int32_t> left_43{};
      ::BareRuby::Nilable<int32_t> left_44{};
      ::BareRuby::Nilable<int32_t> left_45{};
      ::BareRuby::ArrayRegion<int32_t, 2> region_42{};
      a_41 = region_42.assign({1, 2});
      ::BareRuby::Object::show(::BareRuby::aot::stored_11(self_40, a_41, 1));
      ::BareRuby::aot::aset_8(a_41, -2, 8);
      ::BareRuby::Object::show(((left_43 = ::BareRuby::aot::aref_7(a_41, 0)).present ? left_43.value : 0));
      ::BareRuby::Object::show(::BareRuby::aot::stored_11(self_40, a_41, -3));
      ::BareRuby::Object::show(::BareRuby::aot::stored_11(self_40, a_41, 2));
      ::BareRuby::Object::show(((left_44 = ::BareRuby::aot::aref_7(a_41, 0)).present ? left_44.value : 0));
      ::BareRuby::aot::first_set_9(a_41, 7);
      ::BareRuby::Object::show(((left_45 = ::BareRuby::aot::aref_7(a_41, 0)).present ? left_45.value : 0));
    }
  } catch (...) {
    std::terminate();
  }
}
