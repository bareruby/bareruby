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
  ::BareRuby::Nilable<int32_t> arg_24{};
  int32_t* element_25{};
  return (arg_24 = index_23, (arg_24.present ? static_cast<void>(0) : ::BareRuby::aot::fail_TypeError_4()), (element_25 = self_22->at(arg_24.value), element_25 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_25} : ::BareRuby::Nilable<int32_t>{}));
}
uint8_t aref_11(::BareRuby::Array<bool>* self_26, ::BareRuby::Nilable<int32_t> index_27) {
  ::BareRuby::Nilable<int32_t> arg_28{};
  bool* element_29{};
  return (arg_28 = index_27, (arg_28.present ? static_cast<void>(0) : ::BareRuby::aot::fail_TypeError_4()), (element_29 = self_26->at(arg_28.value), element_29 != nullptr ? static_cast<uint8_t>(*element_29) : 2));
}
int32_t aset_12(::BareRuby::Array<int32_t>* self_30, ::BareRuby::Nilable<int32_t> index_31, int32_t value_32) {
  ::BareRuby::Nilable<int32_t> arg_33{};
  int32_t arg_34{};
  int32_t* element_35{};
  return (arg_33 = index_31, arg_34 = value_32, (arg_33.present ? static_cast<void>(0) : ::BareRuby::aot::fail_TypeError_4()), element_35 = self_30->at(arg_33.value), (element_35 != nullptr ? static_cast<void>(0) : arg_33.value < 0 ? ::BareRuby::aot::fail_IndexError_5() : ::BareRuby::aot::fail_RangeError_6()), *element_35 = arg_34, arg_34);
}
int32_t read_13(::BareRuby::aot::Object* self_36, ::BareRuby::Array<int32_t>* array_37, ::BareRuby::Nilable<int32_t> index_38) {
  ::BareRuby::Array<int32_t>* arg_39{};
  ::BareRuby::Nilable<int32_t> arg_40{};
  ::BareRuby::Nilable<int32_t> left_41{};
  int32_t value_44{};
  {
    const std::size_t top_45 = ::BareRuby::exception_top;
    try {
      if ((left_41 = (arg_39 = array_37, arg_40 = index_38, ::BareRuby::aot::aref_10(arg_39, arg_40))).present) {
        return left_41.value;
      } else {
        return 0;
      }
    } catch (::BareRuby::aot::TypeError_1* exception_42) {
      ::BareRuby::Handling handling_43{exception_42};
      value_44 = 5;
      ::BareRuby::exception_top = top_45;
      return value_44;
    }
  }
}
int32_t stored_14(::BareRuby::aot::Object* self_46, ::BareRuby::Array<int32_t>* array_47, ::BareRuby::Nilable<int32_t> index_48) {
  ::BareRuby::Array<int32_t>* arg_49{};
  ::BareRuby::Nilable<int32_t> arg_50{};
  ::BareRuby::Nilable<int32_t> left_51{};
  int32_t value_54{};
  {
    const std::size_t top_55 = ::BareRuby::exception_top;
    try {
      (arg_49 = array_47, arg_50 = index_48, ::BareRuby::aot::aset_12(arg_49, arg_50, 3));
      if ((left_51 = ::BareRuby::aot::aref_10(array_47, ::BareRuby::Nilable<int32_t>{true, 1})).present) {
        return left_51.value;
      } else {
        return 0;
      }
    } catch (::BareRuby::aot::TypeError_1* exception_52) {
      ::BareRuby::Handling handling_53{exception_52};
      value_54 = 6;
      ::BareRuby::exception_top = top_55;
      return value_54;
    }
  }
}
int32_t flagged_15(::BareRuby::aot::Object* self_56, ::BareRuby::Array<bool>* array_57, ::BareRuby::Nilable<int32_t> index_58) {
  ::BareRuby::Array<bool>* arg_59{};
  ::BareRuby::Nilable<int32_t> arg_60{};
  int32_t value_63{};
  {
    const std::size_t top_64 = ::BareRuby::exception_top;
    try {
      if (((arg_59 = array_57, arg_60 = index_58, ::BareRuby::aot::aref_11(arg_59, arg_60))) == 1) {
        return 1;
      } else {
        return 0;
      }
    } catch (::BareRuby::aot::TypeError_1* exception_61) {
      ::BareRuby::Handling handling_62{exception_61};
      value_63 = 5;
      ::BareRuby::exception_top = top_64;
      return value_63;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_65{&main_object};
      ::BareRuby::Array<int32_t>* a_66{};
      ::BareRuby::Array<bool>* b_67{};
      ::BareRuby::Array<int32_t>* arg_70{};
      ::BareRuby::Nilable<int32_t> arg_71{};
      ::BareRuby::Array<int32_t>* arg_72{};
      ::BareRuby::Nilable<int32_t> arg_73{};
      ::BareRuby::Array<int32_t>* arg_74{};
      ::BareRuby::Nilable<int32_t> arg_75{};
      ::BareRuby::Array<int32_t>* arg_76{};
      ::BareRuby::Nilable<int32_t> arg_77{};
      ::BareRuby::Array<bool>* arg_78{};
      ::BareRuby::Nilable<int32_t> arg_79{};
      ::BareRuby::Array<bool>* arg_80{};
      ::BareRuby::Nilable<int32_t> arg_81{};
      ::BareRuby::Array<bool>* arg_82{};
      ::BareRuby::Nilable<int32_t> arg_83{};
      ::BareRuby::ArrayRegion<int32_t, 2> region_68{};
      ::BareRuby::ArrayRegion<bool, 2> region_69{};
      a_66 = region_68.assign({1, 2});
      b_67 = region_69.assign({true, false});
      ::BareRuby::Object::show((arg_70 = a_66, arg_71 = ::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::aot::read_13(self_65, arg_70, arg_71)));
      ::BareRuby::Object::show((arg_72 = a_66, arg_73 = ::BareRuby::Nilable<int32_t>{}, ::BareRuby::aot::read_13(self_65, arg_72, arg_73)));
      ::BareRuby::Object::show((arg_74 = a_66, arg_75 = ::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::aot::stored_14(self_65, arg_74, arg_75)));
      ::BareRuby::Object::show((arg_76 = a_66, arg_77 = ::BareRuby::Nilable<int32_t>{}, ::BareRuby::aot::stored_14(self_65, arg_76, arg_77)));
      ::BareRuby::Object::show((arg_78 = b_67, arg_79 = ::BareRuby::Nilable<int32_t>{true, 0}, ::BareRuby::aot::flagged_15(self_65, arg_78, arg_79)));
      ::BareRuby::Object::show((arg_80 = b_67, arg_81 = ::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::aot::flagged_15(self_65, arg_80, arg_81)));
      ::BareRuby::Object::show((arg_82 = b_67, arg_83 = ::BareRuby::Nilable<int32_t>{}, ::BareRuby::aot::flagged_15(self_65, arg_82, arg_83)));
    }
  } catch (...) {
    std::terminate();
  }
}
