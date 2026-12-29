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
int32_t returned_5(::BareRuby::aot::Object*);
::BareRuby::Nilable<int32_t> broken_6(::BareRuby::aot::Object*);
int32_t repeated_7(::BareRuby::aot::Object*);
int32_t nested_8(::BareRuby::aot::Object*);
int32_t initialize_2(::BareRuby::aot::Boom_1* self_9) {
  return (self_9->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t code_3(::BareRuby::aot::Boom_1* self_10) {
  if (self_10->code.present) {
    return self_10->code.value;
  } else {
    return 0;
  }
}
int32_t fail_with_4(::BareRuby::aot::Object* self_11, bool a_12) {
  if (a_12) {
    ::BareRuby::aot::Boom_1* region_13 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
    if (::BareRuby::handled != nullptr) std::terminate();
    ::BareRuby::aot::initialize_2(region_13);
    throw region_13;
  }
  return 1;
}
int32_t returned_5(::BareRuby::aot::Object* self_14) {
  int32_t value_17{};
  {
    const std::size_t top_18 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::fail_with_4(self_14, true);
    } catch (::BareRuby::aot::Boom_1* e_15) {
      ::BareRuby::Handling handling_16{e_15};
      value_17 = ::BareRuby::aot::code_3(e_15);
      ::BareRuby::exception_top = top_18;
      return value_17;
    }
  }
  return 2;
}
::BareRuby::Nilable<int32_t> broken_6(::BareRuby::aot::Object* self_19) {
  ::BareRuby::Nilable<int32_t> value_22{};
  while (true) {
    if (!(true)) {
      return ::BareRuby::Nilable<int32_t>{};
    }
    {
      const std::size_t top_23 = ::BareRuby::exception_top;
      try {
        ::BareRuby::aot::fail_with_4(self_19, true);
      } catch (::BareRuby::aot::Boom_1* e_20) {
        ::BareRuby::Handling handling_21{e_20};
        value_22 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::code_3(e_20)};
        ::BareRuby::exception_top = top_23;
        return value_22;
      }
    }
  }
}
int32_t repeated_7(::BareRuby::aot::Object* self_24) {
  bool first_25{};
  first_25 = true;
  while (true) {
    {
      const std::size_t top_28 = ::BareRuby::exception_top;
      try {
        ::BareRuby::aot::fail_with_4(self_24, first_25);
      } catch (::BareRuby::aot::Boom_1* exception_26) {
        ::BareRuby::Handling handling_27{exception_26};
        first_25 = false;
        ::BareRuby::exception_top = top_28;
        continue;
      }
    }
    break;
  }
  return 8;
}
int32_t nested_8(::BareRuby::aot::Object* self_29) {
  int32_t value_32{};
  {
    const std::size_t top_33 = ::BareRuby::exception_top;
    try {
      return ::BareRuby::aot::fail_with_4(self_29, true);
    } catch (::BareRuby::aot::Boom_1* exception_30) {
      ::BareRuby::Handling handling_31{exception_30};
      {
        ::BareRuby::aot::fail_with_4(self_29, false);
        value_32 = 9;
        ::BareRuby::exception_top = top_33;
        return value_32;
      }
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_34{&main_object};
      ::BareRuby::Nilable<int32_t> left_35{};
      ::BareRuby::Object::show(::BareRuby::aot::returned_5(self_34));
      ::BareRuby::Object::show(((left_35 = ::BareRuby::aot::broken_6(self_34)).present ? left_35.value : 0));
      ::BareRuby::Object::show(::BareRuby::aot::repeated_7(self_34));
      ::BareRuby::Object::show(::BareRuby::aot::nested_8(self_34));
    }
  } catch (...) {
    std::terminate();
  }
}
