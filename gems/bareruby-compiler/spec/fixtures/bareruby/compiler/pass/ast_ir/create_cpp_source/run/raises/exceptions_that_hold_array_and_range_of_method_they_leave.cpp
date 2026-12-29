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
  ::BareRuby::Array<int32_t>* arg_15{};
  ::BareRuby::aot::Range_2* arg_16{};
  arg_15 = forwarded_13;
  arg_16 = forwarded_14;
  *region_12 = ::BareRuby::aot::ListError_1{};
  ::BareRuby::aot::initialize_6(region_12, arg_15, arg_16);
  return region_12;
}
::BareRuby::Nilable<int32_t> aref_4(::BareRuby::Array<int32_t>* self_17, int32_t index_18) {
  int32_t* element_19{};
  return (element_19 = self_17->at(index_18), element_19 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_19} : ::BareRuby::Nilable<int32_t>{});
}
int32_t begin_5(::BareRuby::aot::Range_2* self_20) {
  return self_20->begin;
}
::BareRuby::aot::Range_2* initialize_6(::BareRuby::aot::ListError_1* self_21, ::BareRuby::Array<int32_t>* list_22, ::BareRuby::aot::Range_2* range_23) {
  self_21->list = list_22;
  return (self_21->range = range_23);
}
int32_t second_7(::BareRuby::aot::ListError_1* self_24) {
  ::BareRuby::Nilable<int32_t> left_25{};
  if ((left_25 = ::BareRuby::aot::aref_4(self_24->list, 1)).present) {
    return left_25.value;
  } else {
    return 0;
  }
}
int32_t start_8(::BareRuby::aot::ListError_1* self_26) {
  return ::BareRuby::aot::begin_5(self_26->range);
}
[[noreturn]] void failed_9(::BareRuby::aot::Object* self_27, int32_t value_28) {
  ::BareRuby::aot::ListError_1* exception_32{};
  ::BareRuby::Array<int32_t>* arg_33{};
  ::BareRuby::aot::Range_2* arg_34{};
  ::BareRuby::aot::ListError_1* region_29 = ::BareRuby::allocate_exception<::BareRuby::aot::ListError_1>();
  ::BareRuby::ArrayRegion<int32_t, 2>* region_30 = ::BareRuby::allocate_exception<::BareRuby::ArrayRegion<int32_t, 2>>();
  ::BareRuby::aot::Range_2* region_31 = ::BareRuby::allocate_exception<::BareRuby::aot::Range_2>();
  exception_32 = (arg_33 = region_30->assign({4, value_28}), arg_34 = &(*region_31 = ::BareRuby::aot::Range_2{value_28, 6, false}), ::BareRuby::aot::new_3(region_29, arg_33, arg_34));
  if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_32) std::terminate();
  throw exception_32;
}
int32_t second_10(::BareRuby::aot::Object* self_35) {
  int32_t value_38{};
  {
    const std::size_t top_39 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::failed_9(self_35, 5);
    } catch (::BareRuby::aot::ListError_1* e_36) {
      ::BareRuby::Handling handling_37{e_36};
      value_38 = ::BareRuby::aot::second_7(e_36);
      ::BareRuby::exception_top = top_39;
      return value_38;
    }
  }
}
int32_t start_11(::BareRuby::aot::Object* self_40) {
  int32_t value_43{};
  {
    const std::size_t top_44 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::failed_9(self_40, 3);
    } catch (::BareRuby::aot::ListError_1* e_41) {
      ::BareRuby::Handling handling_42{e_41};
      value_43 = ::BareRuby::aot::start_8(e_41);
      ::BareRuby::exception_top = top_44;
      return value_43;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_45{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::second_10(self_45));
      ::BareRuby::Object::show(::BareRuby::aot::start_11(self_45));
    }
  } catch (...) {
    std::terminate();
  }
}
