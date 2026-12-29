#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Counter_1;
struct Flag_2;
struct Environment_3;
struct Object {};
struct Counter_1 {
  ::BareRuby::Nilable<int32_t> value{};
};
struct Flag_2 {
  uint8_t value{2};
};
struct Environment_3 {
  ::BareRuby::aot::Counter_1* self_11{};
};
::BareRuby::aot::Counter_1* new_4(::BareRuby::aot::Counter_1*);
::BareRuby::aot::Flag_2* new_5(::BareRuby::aot::Flag_2*);
bool initialize_6(::BareRuby::aot::Flag_2*);
int32_t initialize_7(::BareRuby::aot::Counter_1*);
void again_8(::BareRuby::aot::Counter_1*, int32_t, ::BareRuby::Proc);
void count_9(::BareRuby::aot::Counter_1*, int32_t);
void block_10(::BareRuby::aot::Environment_3*, int32_t);
::BareRuby::aot::Counter_1* new_4(::BareRuby::aot::Counter_1* region_12) {
  *region_12 = ::BareRuby::aot::Counter_1{};
  ::BareRuby::aot::initialize_7(region_12);
  return region_12;
}
::BareRuby::aot::Flag_2* new_5(::BareRuby::aot::Flag_2* region_13) {
  *region_13 = ::BareRuby::aot::Flag_2{};
  ::BareRuby::aot::initialize_6(region_13);
  return region_13;
}
bool initialize_6(::BareRuby::aot::Flag_2* self_14) {
  return ((self_14->value = static_cast<uint8_t>(true)) == 1);
}
int32_t initialize_7(::BareRuby::aot::Counter_1* self_15) {
  return (self_15->value = ::BareRuby::Nilable<int32_t>{true, 7}).value;
}
void again_8(::BareRuby::aot::Counter_1* self_16, int32_t n_17, ::BareRuby::Proc block_18) {
  ::BareRuby::aot::block_10(static_cast<::BareRuby::aot::Environment_3*>(block_18.environment), n_17);
  if (::BareRuby::Integer::less(1, n_17)) {
    ::BareRuby::aot::again_8(self_16, ::BareRuby::Integer::plus(n_17, -1), block_18);
  }
}
void count_9(::BareRuby::aot::Counter_1* self_19, int32_t n_20) {
  ::BareRuby::aot::Environment_3 region_21{};
  region_21 = ::BareRuby::aot::Environment_3{};
  region_21.self_11 = self_19;
  ::BareRuby::aot::again_8(self_19, n_20, ::BareRuby::Proc{1, &region_21});
}
void block_10(::BareRuby::aot::Environment_3* environment_22, int32_t v_23) {
  ::BareRuby::aot::Flag_2* self_24{};
  int32_t w_25{};
  int32_t arg_27{};
  int32_t arg_28{};
  ::BareRuby::Nilable<int32_t> arg_29{};
  ::BareRuby::Nilable<int32_t> arg_30{};
  {
    ::BareRuby::aot::Flag_2 region_26{};
    self_24 = ::BareRuby::aot::new_5(&region_26);
    {
      w_25 = 5;
      ::BareRuby::Kernel::show((arg_27 = w_25, arg_28 = v_23, ::BareRuby::Integer::plus(arg_27, arg_28)));
    }
  }
  environment_22->self_11->value = ::BareRuby::Nilable<int32_t>{true, (arg_29 = environment_22->self_11->value, (arg_29.present ? static_cast<void>(0) : std::terminate()), ::BareRuby::Integer::plus(arg_29.value, 1))};
  (arg_30 = environment_22->self_11->value, (arg_30.present ? static_cast<void>(::BareRuby::Kernel::show(arg_30.value)) : std::terminate()));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_31{&main_object};
    ::BareRuby::aot::Counter_1 region_32{};
    ::BareRuby::aot::count_9(::BareRuby::aot::new_4(&region_32), 2);
  }
}
