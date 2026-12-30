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
  int32_t value_22{};
  {
    const std::size_t top_23 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Range_1 region_19{};
      c_18 = ((!((a_16 != a_16 || b_17 != b_17)) ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_7()), &(region_19 = ::BareRuby::aot::Range_1{a_16, b_17, false}));
      return 1;
    } catch (::BareRuby::aot::ArgumentError_2* exception_20) {
      ::BareRuby::Handling handling_21{exception_20};
      value_22 = 5;
      ::BareRuby::exception_top = top_23;
      return value_22;
    }
  }
}
int32_t both_10(::BareRuby::aot::Object* self_24, int32_t a_25, float b_26) {
  ::BareRuby::aot::Range_3* c_27{};
  int32_t value_31{};
  {
    const std::size_t top_32 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Range_3 region_28{};
      c_27 = ((!((b_26 != b_26)) ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_7()), &(region_28 = ::BareRuby::aot::Range_3{a_25, b_26, false}));
      return 1;
    } catch (::BareRuby::aot::ArgumentError_2* exception_29) {
      ::BareRuby::Handling handling_30{exception_29};
      value_31 = 5;
      ::BareRuby::exception_top = top_32;
      return value_31;
    }
  }
}
int32_t optional_11(::BareRuby::aot::Object* self_33, float a_34, ::BareRuby::Nilable<int32_t> b_35) {
  ::BareRuby::aot::Range_4* c_36{};
  int32_t value_40{};
  {
    const std::size_t top_41 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Range_4 region_37{};
      c_36 = ((!(b_35.present && (a_34 != a_34)) ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_7()), &(region_37 = ::BareRuby::aot::Range_4{a_34, b_35, true}));
      return 1;
    } catch (::BareRuby::aot::ArgumentError_2* exception_38) {
      ::BareRuby::Handling handling_39{exception_38};
      value_40 = 5;
      ::BareRuby::exception_top = top_41;
      return value_40;
    }
  }
}
int32_t begun_12(::BareRuby::aot::Object* self_42, ::BareRuby::Nilable<float> a_43, int32_t b_44) {
  ::BareRuby::aot::Range_5* c_45{};
  int32_t value_49{};
  {
    const std::size_t top_50 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Range_5 region_46{};
      c_45 = ((!(a_43.present && (a_43.value != a_43.value)) ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_7()), &(region_46 = ::BareRuby::aot::Range_5{a_43, b_44, true}));
      return 1;
    } catch (::BareRuby::aot::ArgumentError_2* exception_47) {
      ::BareRuby::Handling handling_48{exception_47};
      value_49 = 5;
      ::BareRuby::exception_top = top_50;
      return value_49;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_51{&main_object};
      ::BareRuby::aot::Range_1* c_52{};
      ::BareRuby::aot::Range_6* d_53{};
      float arg_56{};
      float arg_57{};
      float arg_58{};
      float arg_59{};
      float arg_60{};
      float arg_61{};
      float arg_62{};
      float arg_63{};
      ::BareRuby::Nilable<int32_t> arg_64{};
      float arg_65{};
      ::BareRuby::Nilable<int32_t> arg_66{};
      ::BareRuby::aot::Range_1 region_54{};
      ::BareRuby::aot::Range_6 region_55{};
      ::BareRuby::Object::show((arg_56 = ::BareRuby::Object::number(1), arg_57 = ::BareRuby::Object::number(2), ::BareRuby::aot::both_9(self_51, arg_56, arg_57)));
      ::BareRuby::Object::show((arg_58 = ::BareRuby::Object::number(0), arg_59 = ::BareRuby::Object::number(2), ::BareRuby::aot::both_9(self_51, arg_58, arg_59)));
      ::BareRuby::Object::show((arg_60 = ::BareRuby::Object::number(2), arg_61 = ::BareRuby::Object::number(0), ::BareRuby::aot::both_9(self_51, arg_60, arg_61)));
      ::BareRuby::Object::show(::BareRuby::aot::both_10(self_51, 1, ::BareRuby::Object::number(0)));
      c_52 = &(region_54 = ::BareRuby::aot::Range_1{1.5f, 2.5f, false});
      d_53 = (arg_62 = ::BareRuby::Object::number(0), ::BareRuby::Object::show(2), &(region_55 = ::BareRuby::aot::Range_6{arg_62, false}));
      ::BareRuby::Object::show((arg_63 = ::BareRuby::Object::number(0), arg_64 = ::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::aot::optional_11(self_51, arg_63, arg_64)));
      ::BareRuby::Object::show((arg_65 = ::BareRuby::Object::number(0), arg_66 = ::BareRuby::Nilable<int32_t>{}, ::BareRuby::aot::optional_11(self_51, arg_65, arg_66)));
      ::BareRuby::Object::show(::BareRuby::aot::begun_12(self_51, ::BareRuby::Nilable<float>{true, ::BareRuby::Object::number(1)}, 2));
      ::BareRuby::Object::show(::BareRuby::aot::begun_12(self_51, ::BareRuby::Nilable<float>{true, ::BareRuby::Object::number(0)}, 2));
      ::BareRuby::Object::show(::BareRuby::aot::begun_12(self_51, ::BareRuby::Nilable<float>{}, 2));
    }
  } catch (...) {
    std::terminate();
  }
}
