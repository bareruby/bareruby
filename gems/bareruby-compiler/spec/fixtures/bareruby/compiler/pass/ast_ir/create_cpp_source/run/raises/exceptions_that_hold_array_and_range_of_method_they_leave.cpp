#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "array.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct ListError_1;
struct Range_2;
struct Object {};
struct ListError_1 {
  ::BareRuby::Array<int32_t>* list{};
  ::BareRuby::aot::Range_2* range{};
};
struct Range_2 {
  int32_t begin{};
  int32_t end{};
  bool exclude_end{};
};
::BareRuby::aot::ListError_1* new_3(::BareRuby::aot::ListError_1*, ::BareRuby::Array<int32_t>*, ::BareRuby::aot::Range_2*);
::BareRuby::Nilable<int32_t> aref_4(::BareRuby::Array<int32_t>*, int32_t);
int32_t begin_5(::BareRuby::aot::Range_2*);
::BareRuby::aot::Range_2* initialize_6(::BareRuby::aot::ListError_1*, ::BareRuby::Array<int32_t>*, ::BareRuby::aot::Range_2*);
int32_t second_7(::BareRuby::aot::ListError_1*);
int32_t start_8(::BareRuby::aot::ListError_1*);
[[noreturn]] void failed_9(::BareRuby::aot::Object*, int32_t);
int32_t second_10(::BareRuby::aot::Object*);
int32_t start_11(::BareRuby::aot::Object*);
::BareRuby::aot::ListError_1* new_3(::BareRuby::aot::ListError_1* region_12, ::BareRuby::Array<int32_t>* forwarded_13, ::BareRuby::aot::Range_2* forwarded_14) {
  *region_12 = ::BareRuby::aot::ListError_1{};
  ::BareRuby::aot::initialize_6(region_12, forwarded_13, forwarded_14);
  return region_12;
}
::BareRuby::Nilable<int32_t> aref_4(::BareRuby::Array<int32_t>* self_15, int32_t index_16) {
  int32_t* element_17{};
  return (element_17 = self_15->at(index_16), element_17 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_17} : ::BareRuby::Nilable<int32_t>{});
}
int32_t begin_5(::BareRuby::aot::Range_2* self_18) {
  return self_18->begin;
}
::BareRuby::aot::Range_2* initialize_6(::BareRuby::aot::ListError_1* self_19, ::BareRuby::Array<int32_t>* list_20, ::BareRuby::aot::Range_2* range_21) {
  self_19->list = list_20;
  return (self_19->range = range_21);
}
int32_t second_7(::BareRuby::aot::ListError_1* self_22) {
  ::BareRuby::Nilable<int32_t> left_23{};
  if ((left_23 = ::BareRuby::aot::aref_4(self_22->list, 1)).present) {
    return left_23.value;
  } else {
    return 0;
  }
}
int32_t start_8(::BareRuby::aot::ListError_1* self_24) {
  return ::BareRuby::aot::begin_5(self_24->range);
}
[[noreturn]] void failed_9(::BareRuby::aot::Object* self_25, int32_t value_26) {
  ::BareRuby::aot::ListError_1* exception_30{};
  ::BareRuby::Array<int32_t>* arg_31{};
  ::BareRuby::aot::Range_2* arg_32{};
  ::BareRuby::aot::ListError_1* region_27 = ::BareRuby::allocate_exception<::BareRuby::aot::ListError_1>();
  ::BareRuby::ArrayRegion<int32_t, 2>* region_28 = ::BareRuby::allocate_exception<::BareRuby::ArrayRegion<int32_t, 2>>();
  ::BareRuby::aot::Range_2* region_29 = ::BareRuby::allocate_exception<::BareRuby::aot::Range_2>();
  exception_30 = (arg_31 = region_28->assign({4, value_26}), arg_32 = &(*region_29 = ::BareRuby::aot::Range_2{value_26, 6, false}), ::BareRuby::aot::new_3(region_27, arg_31, arg_32));
  if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_30) std::terminate();
  throw exception_30;
}
int32_t second_10(::BareRuby::aot::Object* self_33) {
  int32_t value_36{};
  {
    const std::size_t top_37 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::failed_9(self_33, 5);
    } catch (::BareRuby::aot::ListError_1* e_34) {
      ::BareRuby::Handling handling_35{e_34};
      value_36 = ::BareRuby::aot::second_7(e_34);
      ::BareRuby::exception_top = top_37;
      return value_36;
    }
  }
}
int32_t start_11(::BareRuby::aot::Object* self_38) {
  int32_t value_41{};
  {
    const std::size_t top_42 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::failed_9(self_38, 3);
    } catch (::BareRuby::aot::ListError_1* e_39) {
      ::BareRuby::Handling handling_40{e_39};
      value_41 = ::BareRuby::aot::start_8(e_39);
      ::BareRuby::exception_top = top_42;
      return value_41;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_43{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::second_10(self_43));
      ::BareRuby::Object::show(::BareRuby::aot::start_11(self_43));
    }
  } catch (...) {
    std::terminate();
  }
}
