#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Boom_1;
struct Stop_2;
struct Object {};
struct Boom_1 {
  ::BareRuby::Nilable<int32_t> code{};
};
struct Stop_2 {};
void initialize_3(::BareRuby::aot::Stop_2*);
int32_t initialize_4(::BareRuby::aot::Boom_1*);
int32_t code_5(::BareRuby::aot::Boom_1*);
int32_t risky_6(::BareRuby::aot::Object*, bool, bool);
int32_t value_7(::BareRuby::aot::Object*, bool, bool);
void initialize_3(::BareRuby::aot::Stop_2* self_8) {
}
int32_t initialize_4(::BareRuby::aot::Boom_1* self_9) {
  return (self_9->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t code_5(::BareRuby::aot::Boom_1* self_10) {
  if (self_10->code.present) {
    return self_10->code.value;
  } else {
    return 0;
  }
}
int32_t risky_6(::BareRuby::aot::Object* self_11, bool a_12, bool b_13) {
  if (a_12) {
    ::BareRuby::aot::Boom_1* region_14 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
    if (::BareRuby::handled != nullptr) std::terminate();
    ::BareRuby::aot::initialize_4(region_14);
    throw region_14;
  }
  if (b_13) {
    ::BareRuby::aot::Stop_2* region_15 = ::BareRuby::allocate_exception<::BareRuby::aot::Stop_2>();
    if (::BareRuby::handled != nullptr) std::terminate();
    ::BareRuby::aot::initialize_3(region_15);
    throw region_15;
  }
  return 3;
}
int32_t value_7(::BareRuby::aot::Object* self_16, bool a_17, bool b_18) {
  int32_t x_19{};
  bool arg_20{};
  bool arg_21{};
  {
    const std::size_t top_24 = ::BareRuby::exception_top;
    try {
      (arg_20 = a_17, arg_21 = b_18, ::BareRuby::aot::risky_6(self_16, arg_20, arg_21));
    } catch (::BareRuby::aot::Boom_1* e_22) {
      ::BareRuby::Handling handling_23{e_22};
      x_19 = ::BareRuby::aot::code_5(e_22);
      ::BareRuby::exception_top = top_24;
      goto end_1;
    } catch (::BareRuby::aot::Stop_2* e_25) {
      ::BareRuby::Handling handling_26{e_25};
      x_19 = 7;
      ::BareRuby::exception_top = top_24;
      goto end_1;
    }
    {
      x_19 = 6;
    }
    end_1:;
  }
  return x_19;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_27{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::value_7(self_27, false, false));
      ::BareRuby::Object::show(::BareRuby::aot::value_7(self_27, true, false));
      ::BareRuby::Object::show(::BareRuby::aot::value_7(self_27, false, true));
    }
  } catch (...) {
    std::terminate();
  }
}
