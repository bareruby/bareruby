#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Boom_1;
struct Object {};
struct Boom_1 {
  ::BareRuby::Nilable<int32_t> code{};
};
int32_t initialize_2(::BareRuby::aot::Boom_1*);
int32_t code_3(::BareRuby::aot::Boom_1*);
int32_t fail_with_4(::BareRuby::aot::Object*, bool);
void pair_5(::BareRuby::aot::Object*, int32_t, int32_t);
int32_t initialize_2(::BareRuby::aot::Boom_1* self_6) {
  return (self_6->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t code_3(::BareRuby::aot::Boom_1* self_7) {
  if (self_7->code.present) {
    return self_7->code.value;
  } else {
    return 0;
  }
}
int32_t fail_with_4(::BareRuby::aot::Object* self_8, bool a_9) {
  if (a_9) {
    ::BareRuby::aot::Boom_1* region_10 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
    if (::BareRuby::handled != nullptr) std::terminate();
    ::BareRuby::aot::initialize_2(region_10);
    throw region_10;
  }
  return 1;
}
void pair_5(::BareRuby::aot::Object* self_11, int32_t a_12, int32_t b_13) {
  ::BareRuby::Object::show(a_12);
  ::BareRuby::Object::show(b_13);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_14{&main_object};
      ::BareRuby::Nilable<int32_t> y_15{};
      int32_t arg_16{};
      int32_t arg_17{};
      bool value_21{};
      int32_t arg_28{};
      arg_16 = ::BareRuby::aot::fail_with_4(self_14, false);
      {
        const std::size_t top_20 = ::BareRuby::exception_top;
        try {
          arg_17 = ::BareRuby::aot::fail_with_4(self_14, true);
        } catch (::BareRuby::aot::Boom_1* e_18) {
          ::BareRuby::Handling handling_19{e_18};
          arg_17 = ::BareRuby::aot::code_3(e_18);
          ::BareRuby::exception_top = top_20;
        }
      }
      ::BareRuby::aot::pair_5(self_14, arg_16, arg_17);
      {
        const std::size_t top_24 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::fail_with_4(self_14, true);
          value_21 = false;
        } catch (::BareRuby::aot::Boom_1* exception_22) {
          ::BareRuby::Handling handling_23{exception_22};
          value_21 = true;
          ::BareRuby::exception_top = top_24;
        }
      }
      if (value_21) {
        ::BareRuby::Object::show(5);
      }
      y_15 = ::BareRuby::Nilable<int32_t>{};
      {
        const std::size_t top_27 = ::BareRuby::exception_top;
        try {
          y_15 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::fail_with_4(self_14, true)};
        } catch (::BareRuby::aot::Boom_1* exception_25) {
          ::BareRuby::Handling handling_26{exception_25};
          y_15 = ::BareRuby::Nilable<int32_t>{true, 6};
          ::BareRuby::exception_top = top_27;
        }
      }
      ::BareRuby::Object::show(y_15.value);
      {
        const std::size_t top_31 = ::BareRuby::exception_top;
        try {
          arg_28 = ::BareRuby::aot::fail_with_4(self_14, true);
        } catch (::BareRuby::aot::Boom_1* exception_29) {
          ::BareRuby::Handling handling_30{exception_29};
          arg_28 = 4;
          ::BareRuby::exception_top = top_31;
        }
      }
      ::BareRuby::Object::show(arg_28);
    }
  } catch (...) {
    std::terminate();
  }
}
