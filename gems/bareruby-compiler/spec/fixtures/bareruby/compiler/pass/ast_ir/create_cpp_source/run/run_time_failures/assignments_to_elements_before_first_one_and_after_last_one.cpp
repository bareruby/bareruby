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
  int32_t arg_22{};
  int32_t arg_23{};
  int32_t* element_24{};
  return (arg_22 = index_20, arg_23 = value_21, element_24 = self_19->at(arg_22), (element_24 != nullptr ? static_cast<void>(0) : arg_22 < 0 ? ::BareRuby::aot::fail_IndexError_3() : ::BareRuby::aot::fail_RangeError_4()), *element_24 = arg_23, arg_23);
}
int32_t first_set_9(::BareRuby::Array<int32_t>* self_25, int32_t value_26) {
  int32_t arg_27{};
  int32_t* element_28{};
  return (arg_27 = ::BareRuby::aot::stepped_10(self_25, value_26), element_28 = self_25->at(0), (element_28 != nullptr ? static_cast<void>(0) : 0 < 0 ? ::BareRuby::aot::fail_IndexError_3() : ::BareRuby::aot::fail_RangeError_4()), *element_28 = arg_27, arg_27);
}
int32_t stepped_10(::BareRuby::Array<int32_t>* self_29, int32_t value_30) {
  ::BareRuby::Object::show(value_30);
  return value_30;
}
int32_t stored_11(::BareRuby::aot::Object* self_31, ::BareRuby::Array<int32_t>* array_32, int32_t index_33) {
  ::BareRuby::Array<int32_t>* arg_34{};
  int32_t arg_35{};
  ::BareRuby::Array<int32_t>* arg_36{};
  int32_t arg_37{};
  ::BareRuby::Nilable<int32_t> left_38{};
  int32_t value_41{};
  int32_t value_45{};
  {
    const std::size_t top_42 = ::BareRuby::exception_top;
    try {
      (arg_34 = array_32, arg_35 = index_33, ::BareRuby::aot::aset_8(arg_34, arg_35, 9));
      if ((left_38 = (arg_36 = array_32, arg_37 = index_33, ::BareRuby::aot::aref_7(arg_36, arg_37))).present) {
        return left_38.value;
      } else {
        return 0;
      }
    } catch (::BareRuby::aot::IndexError_1* exception_39) {
      ::BareRuby::Handling handling_40{exception_39};
      value_41 = 5;
      ::BareRuby::exception_top = top_42;
      return value_41;
    } catch (::BareRuby::aot::RangeError_2* exception_43) {
      ::BareRuby::Handling handling_44{exception_43};
      value_45 = 6;
      ::BareRuby::exception_top = top_42;
      return value_45;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_46{&main_object};
      ::BareRuby::Array<int32_t>* a_47{};
      ::BareRuby::Nilable<int32_t> left_49{};
      ::BareRuby::Nilable<int32_t> left_50{};
      ::BareRuby::Nilable<int32_t> left_51{};
      ::BareRuby::ArrayRegion<int32_t, 2> region_48{};
      a_47 = region_48.assign({1, 2});
      ::BareRuby::Object::show(::BareRuby::aot::stored_11(self_46, a_47, 1));
      ::BareRuby::aot::aset_8(a_47, -2, 8);
      ::BareRuby::Object::show(((left_49 = ::BareRuby::aot::aref_7(a_47, 0)).present ? left_49.value : 0));
      ::BareRuby::Object::show(::BareRuby::aot::stored_11(self_46, a_47, -3));
      ::BareRuby::Object::show(::BareRuby::aot::stored_11(self_46, a_47, 2));
      ::BareRuby::Object::show(((left_50 = ::BareRuby::aot::aref_7(a_47, 0)).present ? left_50.value : 0));
      ::BareRuby::aot::first_set_9(a_47, 7);
      ::BareRuby::Object::show(((left_51 = ::BareRuby::aot::aref_7(a_47, 0)).present ? left_51.value : 0));
    }
  } catch (...) {
    std::terminate();
  }
}
