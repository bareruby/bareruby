#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "array.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct TypeError_1;
struct IndexError_2;
struct RangeError_3;
struct Object {};
struct TypeError_1 {};
struct IndexError_2 {};
struct RangeError_3 {};
[[noreturn]] void fail_TypeError_4();
[[noreturn]] void fail_IndexError_5();
[[noreturn]] void fail_RangeError_6();
void initialize_7(::BareRuby::aot::TypeError_1*);
void initialize_8(::BareRuby::aot::IndexError_2*);
void initialize_9(::BareRuby::aot::RangeError_3*);
::BareRuby::Nilable<int32_t> aref_10(::BareRuby::Array<int32_t>*, ::BareRuby::Nilable<int32_t>);
uint8_t aref_11(::BareRuby::Array<bool>*, ::BareRuby::Nilable<int32_t>);
int32_t aset_12(::BareRuby::Array<int32_t>*, ::BareRuby::Nilable<int32_t>, int32_t);
int32_t read_13(::BareRuby::aot::Object*, ::BareRuby::Array<int32_t>*, ::BareRuby::Nilable<int32_t>);
int32_t stored_14(::BareRuby::aot::Object*, ::BareRuby::Array<int32_t>*, ::BareRuby::Nilable<int32_t>);
int32_t flagged_15(::BareRuby::aot::Object*, ::BareRuby::Array<bool>*, ::BareRuby::Nilable<int32_t>);
[[noreturn]] void fail_TypeError_4() {
  ::BareRuby::aot::TypeError_1* region_16 = ::BareRuby::allocate_exception<::BareRuby::aot::TypeError_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_7(region_16);
  throw region_16;
}
[[noreturn]] void fail_IndexError_5() {
  ::BareRuby::aot::IndexError_2* region_17 = ::BareRuby::allocate_exception<::BareRuby::aot::IndexError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_8(region_17);
  throw region_17;
}
[[noreturn]] void fail_RangeError_6() {
  ::BareRuby::aot::RangeError_3* region_18 = ::BareRuby::allocate_exception<::BareRuby::aot::RangeError_3>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_9(region_18);
  throw region_18;
}
void initialize_7(::BareRuby::aot::TypeError_1* self_19) {
}
void initialize_8(::BareRuby::aot::IndexError_2* self_20) {
}
void initialize_9(::BareRuby::aot::RangeError_3* self_21) {
}
::BareRuby::Nilable<int32_t> aref_10(::BareRuby::Array<int32_t>* self_22, ::BareRuby::Nilable<int32_t> index_23) {
  int32_t* element_24{};
  return ((index_23.present ? static_cast<void>(0) : ::BareRuby::aot::fail_TypeError_4()), (element_24 = self_22->at(index_23.value), element_24 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_24} : ::BareRuby::Nilable<int32_t>{}));
}
uint8_t aref_11(::BareRuby::Array<bool>* self_25, ::BareRuby::Nilable<int32_t> index_26) {
  bool* element_27{};
  return ((index_26.present ? static_cast<void>(0) : ::BareRuby::aot::fail_TypeError_4()), (element_27 = self_25->at(index_26.value), element_27 != nullptr ? static_cast<uint8_t>(*element_27) : 2));
}
int32_t aset_12(::BareRuby::Array<int32_t>* self_28, ::BareRuby::Nilable<int32_t> index_29, int32_t value_30) {
  int32_t* element_31{};
  return ((index_29.present ? static_cast<void>(0) : ::BareRuby::aot::fail_TypeError_4()), element_31 = self_28->at(index_29.value), (element_31 != nullptr ? static_cast<void>(0) : index_29.value < 0 ? ::BareRuby::aot::fail_IndexError_5() : ::BareRuby::aot::fail_RangeError_6()), *element_31 = value_30, value_30);
}
int32_t read_13(::BareRuby::aot::Object* self_32, ::BareRuby::Array<int32_t>* array_33, ::BareRuby::Nilable<int32_t> index_34) {
  ::BareRuby::Nilable<int32_t> left_35{};
  int32_t value_38{};
  {
    const std::size_t top_39 = ::BareRuby::exception_top;
    try {
      if ((left_35 = ::BareRuby::aot::aref_10(array_33, index_34)).present) {
        return left_35.value;
      } else {
        return 0;
      }
    } catch (::BareRuby::aot::TypeError_1* exception_36) {
      ::BareRuby::Handling handling_37{exception_36};
      value_38 = 5;
      ::BareRuby::exception_top = top_39;
      return value_38;
    }
  }
}
int32_t stored_14(::BareRuby::aot::Object* self_40, ::BareRuby::Array<int32_t>* array_41, ::BareRuby::Nilable<int32_t> index_42) {
  ::BareRuby::Nilable<int32_t> left_43{};
  int32_t value_46{};
  {
    const std::size_t top_47 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::aset_12(array_41, index_42, 3);
      if ((left_43 = ::BareRuby::aot::aref_10(array_41, ::BareRuby::Nilable<int32_t>{true, 1})).present) {
        return left_43.value;
      } else {
        return 0;
      }
    } catch (::BareRuby::aot::TypeError_1* exception_44) {
      ::BareRuby::Handling handling_45{exception_44};
      value_46 = 6;
      ::BareRuby::exception_top = top_47;
      return value_46;
    }
  }
}
int32_t flagged_15(::BareRuby::aot::Object* self_48, ::BareRuby::Array<bool>* array_49, ::BareRuby::Nilable<int32_t> index_50) {
  int32_t value_53{};
  {
    const std::size_t top_54 = ::BareRuby::exception_top;
    try {
      if ((::BareRuby::aot::aref_11(array_49, index_50)) == 1) {
        return 1;
      } else {
        return 0;
      }
    } catch (::BareRuby::aot::TypeError_1* exception_51) {
      ::BareRuby::Handling handling_52{exception_51};
      value_53 = 5;
      ::BareRuby::exception_top = top_54;
      return value_53;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_55{&main_object};
      ::BareRuby::Array<int32_t>* a_56{};
      ::BareRuby::Array<bool>* b_57{};
      ::BareRuby::Nilable<int32_t> arg_60{};
      ::BareRuby::Nilable<int32_t> arg_61{};
      ::BareRuby::Nilable<int32_t> arg_62{};
      ::BareRuby::Nilable<int32_t> arg_63{};
      ::BareRuby::Nilable<int32_t> arg_64{};
      ::BareRuby::Nilable<int32_t> arg_65{};
      ::BareRuby::Nilable<int32_t> arg_66{};
      ::BareRuby::ArrayRegion<int32_t, 2> region_58{};
      ::BareRuby::ArrayRegion<bool, 2> region_59{};
      a_56 = region_58.assign({1, 2});
      b_57 = region_59.assign({true, false});
      ::BareRuby::Object::show((arg_60 = ::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::aot::read_13(self_55, a_56, arg_60)));
      ::BareRuby::Object::show((arg_61 = ::BareRuby::Nilable<int32_t>{}, ::BareRuby::aot::read_13(self_55, a_56, arg_61)));
      ::BareRuby::Object::show((arg_62 = ::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::aot::stored_14(self_55, a_56, arg_62)));
      ::BareRuby::Object::show((arg_63 = ::BareRuby::Nilable<int32_t>{}, ::BareRuby::aot::stored_14(self_55, a_56, arg_63)));
      ::BareRuby::Object::show((arg_64 = ::BareRuby::Nilable<int32_t>{true, 0}, ::BareRuby::aot::flagged_15(self_55, b_57, arg_64)));
      ::BareRuby::Object::show((arg_65 = ::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::aot::flagged_15(self_55, b_57, arg_65)));
      ::BareRuby::Object::show((arg_66 = ::BareRuby::Nilable<int32_t>{}, ::BareRuby::aot::flagged_15(self_55, b_57, arg_66)));
    }
  } catch (...) {
    std::terminate();
  }
}
