#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Foo_1;
struct Environment_2;
struct Object {};
struct Foo_1 {};
struct Environment_2 {
  int32_t t_14{};
};
void initialize_3(::BareRuby::aot::Foo_1*);
::BareRuby::Proc keep_4(::BareRuby::aot::Object*, ::BareRuby::Proc);
::BareRuby::Proc keep_5(::BareRuby::aot::Object*, ::BareRuby::Proc);
int32_t guard_6(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t guard_7(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t guard_8(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t block_9();
[[noreturn]] void block_10();
int32_t block_11(int32_t);
int32_t block_12(::BareRuby::aot::Environment_2*, int32_t);
[[noreturn]] void block_13(::BareRuby::aot::Environment_2*, int32_t);
void initialize_3(::BareRuby::aot::Foo_1* self_15) {
}
::BareRuby::Proc keep_4(::BareRuby::aot::Object* self_16, ::BareRuby::Proc b_17) {
  return b_17;
}
::BareRuby::Proc keep_5(::BareRuby::aot::Object* self_18, ::BareRuby::Proc b_19) {
  return b_19;
}
int32_t guard_6(::BareRuby::aot::Object* self_20, int32_t n_21, ::BareRuby::Proc block_22) {
  int32_t value_25{};
  {
    const std::size_t top_26 = ::BareRuby::exception_top;
    try {
      return ::BareRuby::Integer::plus((block_22.literal == 4 ? ::BareRuby::aot::block_9() : (::BareRuby::aot::block_10(), int32_t{})), 1);
    } catch (::BareRuby::aot::Foo_1* exception_23) {
      ::BareRuby::Handling handling_24{exception_23};
      value_25 = ::BareRuby::Integer::plus(n_21, 100);
      ::BareRuby::exception_top = top_26;
      return value_25;
    }
  }
}
int32_t guard_7(::BareRuby::aot::Object* self_27, int32_t n_28, ::BareRuby::Proc block_29) {
  int32_t value_32{};
  {
    const std::size_t top_33 = ::BareRuby::exception_top;
    try {
      return ::BareRuby::Integer::plus((block_29.literal == 1 ? ::BareRuby::aot::block_11(n_28) : ::BareRuby::aot::block_12(static_cast<::BareRuby::aot::Environment_2*>(block_29.environment), n_28)), 1);
    } catch (::BareRuby::aot::Foo_1* exception_30) {
      ::BareRuby::Handling handling_31{exception_30};
      value_32 = ::BareRuby::Integer::plus(n_28, 100);
      ::BareRuby::exception_top = top_33;
      return value_32;
    }
  }
}
int32_t guard_8(::BareRuby::aot::Object* self_34, int32_t n_35, ::BareRuby::Proc block_36) {
  int32_t value_39{};
  {
    const std::size_t top_40 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::block_13(static_cast<::BareRuby::aot::Environment_2*>(block_36.environment), n_35);
    } catch (::BareRuby::aot::Foo_1* exception_37) {
      ::BareRuby::Handling handling_38{exception_37};
      value_39 = ::BareRuby::Integer::plus(n_35, 100);
      ::BareRuby::exception_top = top_40;
      return value_39;
    }
  }
}
int32_t block_9() {
  return 1;
}
[[noreturn]] void block_10() {
  ::BareRuby::aot::Foo_1* region_41 = ::BareRuby::allocate_exception<::BareRuby::aot::Foo_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_3(region_41);
  throw region_41;
}
int32_t block_11(int32_t x_42) {
  if (::BareRuby::Integer::less(x_42, 2)) {
    ::BareRuby::aot::Foo_1* region_43 = ::BareRuby::allocate_exception<::BareRuby::aot::Foo_1>();
    if (::BareRuby::handled != nullptr) std::terminate();
    ::BareRuby::aot::initialize_3(region_43);
    throw region_43;
  }
  return x_42;
}
int32_t block_12(::BareRuby::aot::Environment_2* environment_44, int32_t x_45) {
  int32_t value_49{};
  int32_t arg_50{};
  int32_t arg_51{};
  {
    const std::size_t top_52 = ::BareRuby::exception_top;
    try {
      if (::BareRuby::Integer::less(x_45, 9)) {
        ::BareRuby::aot::Foo_1* region_46 = ::BareRuby::allocate_exception<::BareRuby::aot::Foo_1>();
        if (::BareRuby::handled != nullptr) std::terminate();
        ::BareRuby::aot::initialize_3(region_46);
        throw region_46;
      }
      return 1;
    } catch (::BareRuby::aot::Foo_1* exception_47) {
      ::BareRuby::Handling handling_48{exception_47};
      value_49 = (arg_50 = x_45, arg_51 = environment_44->t_14, ::BareRuby::Integer::plus(arg_50, arg_51));
      ::BareRuby::exception_top = top_52;
      return value_49;
    }
  }
}
[[noreturn]] void block_13(::BareRuby::aot::Environment_2* environment_53, int32_t x_54) {
  ::BareRuby::aot::Foo_1* region_55 = ::BareRuby::allocate_exception<::BareRuby::aot::Foo_1>();
  environment_53->t_14 = 50;
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_3(region_55);
  throw region_55;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_56{&main_object};
      int32_t r_57{};
      ::BareRuby::Proc k_58{};
      ::BareRuby::aot::Environment_2 region_59{};
      region_59 = ::BareRuby::aot::Environment_2{};
      region_59.t_14 = 1;
      ::BareRuby::Kernel::show(::BareRuby::aot::guard_7(self_56, 1, ::BareRuby::Proc{1, nullptr}));
      ::BareRuby::Kernel::show(::BareRuby::aot::guard_8(self_56, 5, ::BareRuby::Proc{2, &region_59}));
      ::BareRuby::Kernel::show(region_59.t_14);
      r_57 = ::BareRuby::aot::guard_7(self_56, 7, ::BareRuby::Proc{3, &region_59});
      ::BareRuby::Kernel::show(r_57);
      k_58 = ::BareRuby::aot::keep_4(self_56, ::BareRuby::Proc{4, nullptr});
      if (::BareRuby::Integer::less(9, region_59.t_14)) {
        k_58 = ::BareRuby::aot::keep_5(self_56, ::BareRuby::Proc{5, nullptr});
      }
      ::BareRuby::Kernel::show(::BareRuby::aot::guard_6(self_56, 3, k_58));
    }
  } catch (...) {
    std::terminate();
  }
}
