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
  ::BareRuby::Array<int32_t>* arg_25{};
  ::BareRuby::Nilable<int32_t> left_26{};
  if ((left_26 = (arg_25 = self_24->list, (arg_25 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::aref_4(arg_25, 1))).present) {
    return left_26.value;
  } else {
    return 0;
  }
}
int32_t start_8(::BareRuby::aot::ListError_1* self_27) {
  ::BareRuby::aot::Range_2* arg_28{};
  return (arg_28 = self_27->range, (arg_28 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::begin_5(arg_28));
}
[[noreturn]] void failed_9(::BareRuby::aot::Object* self_29, int32_t value_30) {
  ::BareRuby::aot::ListError_1* exception_34{};
  ::BareRuby::Array<int32_t>* arg_35{};
  ::BareRuby::aot::Range_2* arg_36{};
  ::BareRuby::aot::ListError_1* region_31 = ::BareRuby::allocate_exception<::BareRuby::aot::ListError_1>();
  ::BareRuby::ArrayRegion<int32_t, 2>* region_32 = ::BareRuby::allocate_exception<::BareRuby::ArrayRegion<int32_t, 2>>();
  ::BareRuby::aot::Range_2* region_33 = ::BareRuby::allocate_exception<::BareRuby::aot::Range_2>();
  exception_34 = (arg_35 = region_32->assign({4, value_30}), arg_36 = &(*region_33 = ::BareRuby::aot::Range_2{value_30, 6, false}), ::BareRuby::aot::new_3(region_31, arg_35, arg_36));
  if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_34) std::terminate();
  throw exception_34;
}
int32_t second_10(::BareRuby::aot::Object* self_37) {
  int32_t value_40{};
  {
    const std::size_t top_41 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::failed_9(self_37, 5);
    } catch (::BareRuby::aot::ListError_1* e_38) {
      ::BareRuby::Handling handling_39{e_38};
      value_40 = ::BareRuby::aot::second_7(e_38);
      ::BareRuby::exception_top = top_41;
      return value_40;
    }
  }
}
int32_t start_11(::BareRuby::aot::Object* self_42) {
  int32_t value_45{};
  {
    const std::size_t top_46 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::failed_9(self_42, 3);
    } catch (::BareRuby::aot::ListError_1* e_43) {
      ::BareRuby::Handling handling_44{e_43};
      value_45 = ::BareRuby::aot::start_8(e_43);
      ::BareRuby::exception_top = top_46;
      return value_45;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_47{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::second_10(self_47));
      ::BareRuby::Object::show(::BareRuby::aot::start_11(self_47));
    }
  } catch (...) {
    std::terminate();
  }
}
