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
::BareRuby::aot::Boom_1* new_2(::BareRuby::aot::Boom_1*);
int32_t initialize_3(::BareRuby::aot::Boom_1*);
int32_t add_4(::BareRuby::aot::Boom_1*, int32_t);
int32_t code_5(::BareRuby::aot::Boom_1*);
[[noreturn]] void again_6(::BareRuby::aot::Object*);
[[noreturn]] void named_7(::BareRuby::aot::Object*);
[[noreturn]] void unnamed_8(::BareRuby::aot::Object*);
[[noreturn]] void outer_9(::BareRuby::aot::Object*);
[[noreturn]] void made_10(::BareRuby::aot::Object*);
::BareRuby::aot::Boom_1* new_2(::BareRuby::aot::Boom_1* region_11) {
  *region_11 = ::BareRuby::aot::Boom_1{};
  ::BareRuby::aot::initialize_3(region_11);
  return region_11;
}
int32_t initialize_3(::BareRuby::aot::Boom_1* self_12) {
  return (self_12->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t add_4(::BareRuby::aot::Boom_1* self_13, int32_t value_14) {
  return (self_13->code = ::BareRuby::Nilable<int32_t>{true, value_14}).value;
}
int32_t code_5(::BareRuby::aot::Boom_1* self_15) {
  if (self_15->code.present) {
    return self_15->code.value;
  } else {
    return 0;
  }
}
[[noreturn]] void again_6(::BareRuby::aot::Object* self_16) {
  if (::BareRuby::current == nullptr) std::terminate();
  throw;
}
[[noreturn]] void named_7(::BareRuby::aot::Object* self_17) {
  ::BareRuby::aot::Boom_1* exception_21{};
  {
    try {
      ::BareRuby::aot::Boom_1* region_18 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
      if (::BareRuby::handled != nullptr) std::terminate();
      ::BareRuby::aot::initialize_3(region_18);
      throw region_18;
    } catch (::BareRuby::aot::Boom_1* e_19) {
      ::BareRuby::Handling handling_20{e_19};
      ::BareRuby::Object::show(::BareRuby::aot::code_5(e_19));
      ::BareRuby::aot::add_4(e_19, 5);
      exception_21 = e_19;
      if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_21) std::terminate();
      throw exception_21;
    }
  }
}
[[noreturn]] void unnamed_8(::BareRuby::aot::Object* self_22) {
  {
    try {
      ::BareRuby::aot::named_7(self_22);
    } catch (::BareRuby::aot::Boom_1* e_23) {
      ::BareRuby::Handling handling_24{e_23};
      ::BareRuby::Object::show(::BareRuby::aot::code_5(e_23));
      ::BareRuby::aot::add_4(e_23, 6);
      throw;
    }
  }
}
[[noreturn]] void outer_9(::BareRuby::aot::Object* self_25) {
  {
    try {
      ::BareRuby::aot::unnamed_8(self_25);
    } catch (::BareRuby::aot::Boom_1* e_26) {
      ::BareRuby::Handling handling_27{e_26};
      ::BareRuby::Object::show(::BareRuby::aot::code_5(e_26));
      ::BareRuby::aot::add_4(e_26, 7);
      ::BareRuby::aot::again_6(self_25);
    }
  }
}
[[noreturn]] void made_10(::BareRuby::aot::Object* self_28) {
  ::BareRuby::aot::Boom_1* boom_29{};
  ::BareRuby::aot::Boom_1* exception_31{};
  ::BareRuby::aot::Boom_1* region_30 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
  boom_29 = ::BareRuby::aot::new_2(region_30);
  ::BareRuby::aot::add_4(boom_29, 5);
  exception_31 = boom_29;
  if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_31) std::terminate();
  throw exception_31;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_32{&main_object};
      int32_t x_33{};
      int32_t y_34{};
      {
        const std::size_t top_37 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::outer_9(self_32);
        } catch (::BareRuby::aot::Boom_1* e_35) {
          ::BareRuby::Handling handling_36{e_35};
          x_33 = ::BareRuby::aot::code_5(e_35);
          ::BareRuby::exception_top = top_37;
        }
      }
      ::BareRuby::Object::show(x_33);
      {
        const std::size_t top_40 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::made_10(self_32);
        } catch (::BareRuby::aot::Boom_1* e_38) {
          ::BareRuby::Handling handling_39{e_38};
          y_34 = ::BareRuby::aot::code_5(e_38);
          ::BareRuby::exception_top = top_40;
        }
      }
      ::BareRuby::Object::show(y_34);
    }
  } catch (...) {
    std::terminate();
  }
}
