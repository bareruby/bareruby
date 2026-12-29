#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Range_1;
struct ArgumentError_2;
struct Range_3;
struct Range_4;
struct Range_5;
struct Range_6;
struct Object {};
struct Range_1 {
  float begin{};
  float end{};
  bool exclude_end{};
};
struct ArgumentError_2 {};
struct Range_3 {
  int32_t begin{};
  float end{};
  bool exclude_end{};
};
struct Range_4 {
  float begin{};
  ::BareRuby::Nilable<int32_t> end{};
  bool exclude_end{};
};
struct Range_5 {
  ::BareRuby::Nilable<float> begin{};
  int32_t end{};
  bool exclude_end{};
};
struct Range_6 {
  float begin{};
  bool exclude_end{};
};
[[noreturn]] void fail_ArgumentError_7();
void initialize_8(::BareRuby::aot::ArgumentError_2*);
int32_t both_9(::BareRuby::aot::Object*, float, float);
int32_t both_10(::BareRuby::aot::Object*, int32_t, float);
int32_t optional_11(::BareRuby::aot::Object*, float, ::BareRuby::Nilable<int32_t>);
int32_t begun_12(::BareRuby::aot::Object*, ::BareRuby::Nilable<float>, int32_t);
[[noreturn]] void fail_ArgumentError_7() {
  ::BareRuby::aot::ArgumentError_2* region_13 = ::BareRuby::allocate_exception<::BareRuby::aot::ArgumentError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_8(region_13);
  throw region_13;
}
void initialize_8(::BareRuby::aot::ArgumentError_2* self_14) {
}
int32_t both_9(::BareRuby::aot::Object* self_15, float a_16, float b_17) {
  ::BareRuby::aot::Range_1* c_18{};
  float arg_20{};
  float arg_21{};
  int32_t value_24{};
  {
    const std::size_t top_25 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Range_1 region_19{};
      c_18 = (arg_20 = a_16, arg_21 = b_17, (!((arg_20 != arg_20 || arg_21 != arg_21)) ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_7()), &(region_19 = ::BareRuby::aot::Range_1{arg_20, arg_21, false}));
      return 1;
    } catch (::BareRuby::aot::ArgumentError_2* exception_22) {
      ::BareRuby::Handling handling_23{exception_22};
      value_24 = 5;
      ::BareRuby::exception_top = top_25;
      return value_24;
    }
  }
}
int32_t both_10(::BareRuby::aot::Object* self_26, int32_t a_27, float b_28) {
  ::BareRuby::aot::Range_3* c_29{};
  int32_t arg_31{};
  float arg_32{};
  int32_t value_35{};
  {
    const std::size_t top_36 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Range_3 region_30{};
      c_29 = (arg_31 = a_27, arg_32 = b_28, (!((arg_32 != arg_32)) ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_7()), &(region_30 = ::BareRuby::aot::Range_3{arg_31, arg_32, false}));
      return 1;
    } catch (::BareRuby::aot::ArgumentError_2* exception_33) {
      ::BareRuby::Handling handling_34{exception_33};
      value_35 = 5;
      ::BareRuby::exception_top = top_36;
      return value_35;
    }
  }
}
int32_t optional_11(::BareRuby::aot::Object* self_37, float a_38, ::BareRuby::Nilable<int32_t> b_39) {
  ::BareRuby::aot::Range_4* c_40{};
  float arg_42{};
  ::BareRuby::Nilable<int32_t> arg_43{};
  int32_t value_46{};
  {
    const std::size_t top_47 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Range_4 region_41{};
      c_40 = (arg_42 = a_38, arg_43 = b_39, (!(arg_43.present && (arg_42 != arg_42)) ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_7()), &(region_41 = ::BareRuby::aot::Range_4{arg_42, arg_43, true}));
      return 1;
    } catch (::BareRuby::aot::ArgumentError_2* exception_44) {
      ::BareRuby::Handling handling_45{exception_44};
      value_46 = 5;
      ::BareRuby::exception_top = top_47;
      return value_46;
    }
  }
}
int32_t begun_12(::BareRuby::aot::Object* self_48, ::BareRuby::Nilable<float> a_49, int32_t b_50) {
  ::BareRuby::aot::Range_5* c_51{};
  ::BareRuby::Nilable<float> arg_53{};
  int32_t arg_54{};
  int32_t value_57{};
  {
    const std::size_t top_58 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Range_5 region_52{};
      c_51 = (arg_53 = a_49, arg_54 = b_50, (!(arg_53.present && (arg_53.value != arg_53.value)) ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_7()), &(region_52 = ::BareRuby::aot::Range_5{arg_53, arg_54, true}));
      return 1;
    } catch (::BareRuby::aot::ArgumentError_2* exception_55) {
      ::BareRuby::Handling handling_56{exception_55};
      value_57 = 5;
      ::BareRuby::exception_top = top_58;
      return value_57;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_59{&main_object};
      ::BareRuby::aot::Range_1* c_60{};
      ::BareRuby::aot::Range_6* d_61{};
      float arg_64{};
      float arg_65{};
      float arg_66{};
      float arg_67{};
      float arg_68{};
      float arg_69{};
      float arg_70{};
      float arg_71{};
      ::BareRuby::Nilable<int32_t> arg_72{};
      float arg_73{};
      ::BareRuby::Nilable<int32_t> arg_74{};
      ::BareRuby::aot::Range_1 region_62{};
      ::BareRuby::aot::Range_6 region_63{};
      ::BareRuby::Object::show((arg_64 = ::BareRuby::Object::number(1), arg_65 = ::BareRuby::Object::number(2), ::BareRuby::aot::both_9(self_59, arg_64, arg_65)));
      ::BareRuby::Object::show((arg_66 = ::BareRuby::Object::number(0), arg_67 = ::BareRuby::Object::number(2), ::BareRuby::aot::both_9(self_59, arg_66, arg_67)));
      ::BareRuby::Object::show((arg_68 = ::BareRuby::Object::number(2), arg_69 = ::BareRuby::Object::number(0), ::BareRuby::aot::both_9(self_59, arg_68, arg_69)));
      ::BareRuby::Object::show(::BareRuby::aot::both_10(self_59, 1, ::BareRuby::Object::number(0)));
      c_60 = &(region_62 = ::BareRuby::aot::Range_1{1.5f, 2.5f, false});
      d_61 = (arg_70 = ::BareRuby::Object::number(0), ::BareRuby::Object::show(2), &(region_63 = ::BareRuby::aot::Range_6{arg_70, false}));
      ::BareRuby::Object::show((arg_71 = ::BareRuby::Object::number(0), arg_72 = ::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::aot::optional_11(self_59, arg_71, arg_72)));
      ::BareRuby::Object::show((arg_73 = ::BareRuby::Object::number(0), arg_74 = ::BareRuby::Nilable<int32_t>{}, ::BareRuby::aot::optional_11(self_59, arg_73, arg_74)));
      ::BareRuby::Object::show(::BareRuby::aot::begun_12(self_59, ::BareRuby::Nilable<float>{true, ::BareRuby::Object::number(1)}, 2));
      ::BareRuby::Object::show(::BareRuby::aot::begun_12(self_59, ::BareRuby::Nilable<float>{true, ::BareRuby::Object::number(0)}, 2));
      ::BareRuby::Object::show(::BareRuby::aot::begun_12(self_59, ::BareRuby::Nilable<float>{}, 2));
    }
  } catch (...) {
    std::terminate();
  }
}
