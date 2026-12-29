#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct KeepError_1;
struct NoMethodError_2;
struct Object {};
struct KeepError_1 {
  ::BareRuby::Nilable<int32_t> code{};
};
struct NoMethodError_2 {
  ::BareRuby::Nilable<int32_t> code{};
};
::BareRuby::aot::NoMethodError_2* failed_12{};
::BareRuby::aot::KeepError_1* kept_13{};
[[noreturn]] void fail_NoMethodError_3(::BareRuby::aot::NoMethodError_2*);
::BareRuby::Nilable<int32_t> code_4(::BareRuby::aot::NoMethodError_2*);
::BareRuby::aot::NoMethodError_2* initialize_5(::BareRuby::aot::NoMethodError_2*);
::BareRuby::Nilable<int32_t> code_6(::BareRuby::aot::KeepError_1*);
::BareRuby::aot::KeepError_1* initialize_7(::BareRuby::aot::KeepError_1*);
int32_t next_8(int32_t);
::BareRuby::Nilable<int32_t> maybe_9(::BareRuby::aot::Object*, bool);
int32_t handle_10(::BareRuby::aot::Object*, ::BareRuby::aot::KeepError_1*);
::BareRuby::Nilable<int32_t> count_11(::BareRuby::aot::Object*, ::BareRuby::aot::NoMethodError_2*, bool);
[[noreturn]] void fail_NoMethodError_3(::BareRuby::aot::NoMethodError_2* region_14) {
  if (::BareRuby::handled != nullptr) std::terminate();
  *region_14 = ::BareRuby::aot::NoMethodError_2{};
  ::BareRuby::aot::initialize_5(region_14);
  throw region_14;
}
::BareRuby::Nilable<int32_t> code_4(::BareRuby::aot::NoMethodError_2* self_15) {
  return self_15->code;
}
::BareRuby::aot::NoMethodError_2* initialize_5(::BareRuby::aot::NoMethodError_2* self_16) {
  self_16->code = ::BareRuby::Nilable<int32_t>{true, 5};
  return (failed_12 = self_16);
}
::BareRuby::Nilable<int32_t> code_6(::BareRuby::aot::KeepError_1* self_17) {
  return self_17->code;
}
::BareRuby::aot::KeepError_1* initialize_7(::BareRuby::aot::KeepError_1* self_18) {
  if (kept_13 != nullptr) {
  } else {
    self_18->code = ::BareRuby::Nilable<int32_t>{true, 3};
  }
  return (kept_13 = self_18);
}
int32_t next_8(int32_t self_19) {
  return ::BareRuby::Integer::plus(self_19, 1);
}
::BareRuby::Nilable<int32_t> maybe_9(::BareRuby::aot::Object* self_20, bool flag_21) {
  if (flag_21) {
    return ::BareRuby::Nilable<int32_t>{true, 3};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
int32_t handle_10(::BareRuby::aot::Object* self_22, ::BareRuby::aot::KeepError_1* region_23) {
  int32_t value_26{};
  {
    const std::size_t top_27 = ::BareRuby::exception_top;
    try {
      if (::BareRuby::handled != nullptr) std::terminate();
      *region_23 = ::BareRuby::aot::KeepError_1{};
      ::BareRuby::aot::initialize_7(region_23);
      throw region_23;
    } catch (::BareRuby::aot::KeepError_1* exception_24) {
      ::BareRuby::Handling handling_25{exception_24};
      value_26 = 0;
      ::BareRuby::exception_top = top_27;
      return value_26;
    }
  }
}
::BareRuby::Nilable<int32_t> count_11(::BareRuby::aot::Object* self_28, ::BareRuby::aot::NoMethodError_2* region_29, bool flag_30) {
  ::BareRuby::Nilable<int32_t> arg_31{};
  ::BareRuby::Nilable<int32_t> value_34{};
  {
    const std::size_t top_35 = ::BareRuby::exception_top;
    try {
      return (::BareRuby::Object::show((arg_31 = ::BareRuby::aot::maybe_9(self_28, flag_30), (arg_31.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_3(region_29)), ::BareRuby::aot::next_8(arg_31.value))), ::BareRuby::Nilable<int32_t>{});
    } catch (::BareRuby::aot::NoMethodError_2* exception_32) {
      ::BareRuby::Handling handling_33{exception_32};
      value_34 = ::BareRuby::Nilable<int32_t>{true, 0};
      ::BareRuby::exception_top = top_35;
      return value_34;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  ::BareRuby::aot::KeepError_1 region_36{};
  ::BareRuby::aot::KeepError_1 region_37{};
  ::BareRuby::aot::NoMethodError_2 region_38{};
  ::BareRuby::aot::NoMethodError_2 region_39{};
  ::BareRuby::aot::KeepError_1 region_40{};
  try {
    {
      ::BareRuby::aot::Object* self_41{&main_object};
      int32_t i_42{};
      ::BareRuby::aot::KeepError_1* kept_43{};
      ::BareRuby::aot::NoMethodError_2* failed_44{};
      std::size_t choice_45{};
      ::BareRuby::Nilable<int32_t> left_46{};
      ::BareRuby::Nilable<int32_t> left_47{};
      i_42 = 0;
      while (::BareRuby::Integer::less(i_42, 3)) {
        choice_45 = ::BareRuby::moving::unused({{&region_36}, {&region_37}}, {::BareRuby::aot::kept_13});
        ::BareRuby::aot::handle_10(self_41, ::BareRuby::moving::chosen({&region_36, &region_37}, choice_45));
        kept_43 = ::BareRuby::aot::kept_13;
        ::BareRuby::Object::show((kept_43 != nullptr ? ((left_46 = ::BareRuby::aot::code_6(kept_43)).present ? left_46.value : 0) : 1));
        i_42 = ::BareRuby::Integer::plus(i_42, 1);
      }
      ::BareRuby::aot::count_11(self_41, &region_38, true);
      ::BareRuby::aot::count_11(self_41, &region_39, false);
      ::BareRuby::aot::handle_10(self_41, &region_40);
      failed_44 = ::BareRuby::aot::failed_12;
      if (failed_44 != nullptr) {
        ::BareRuby::Object::show(((left_47 = ::BareRuby::aot::code_4(failed_44)).present ? left_47.value : 0));
      }
    }
  } catch (...) {
    std::terminate();
  }
}
